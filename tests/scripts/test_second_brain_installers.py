"""Behaviour tests for the Second Brain one-line installers.

Three rules the installers must obey, each learned from a real failure:

* Native-command stderr is not a failure. git reports routine success there
  ("Already on 'main'", "Switched to a new branch") and draws clone progress
  there, and under ``$ErrorActionPreference = 'Stop'`` Windows PowerShell 5.1
  promotes every such line into a terminating error -- which aborted the
  PowerShell installer on a command that had already succeeded.

* On Windows it refuses *before* cloning. It used to print a warning, sleep
  three seconds and continue, which cloned the repo and only then hit the
  POSIX-only wizard -- leaving a checkout with no venv, which reads as "Windows
  needs WSL".
* On POSIX it clones into ``$HERMES_HOME/hermes-agent``, the same directory the
  PowerShell installer and ``sb_platform.sh`` resolve. A path containing spaces
  must survive (``D:\\Hermes Data``, ``/home/john doe``).

The PowerShell installers are also *executed* here, on Linux, against a scripted
``git`` that writes success chatter to stderr. Those runs assert host-independent
flow only -- argv construction, exit-code propagation, and that native stderr is
never read as a failure -- so ``OS=Windows_NT`` just unlocks the installer's own
platform guard; it does not simulate Windows behaviour. The Windows PowerShell
5.1 quirk itself cannot be reproduced off-Windows (``pwsh`` 7 does not promote
native stderr to an error record), so that arm still needs the real machine.
"""

import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
BASH_INSTALLER = REPO_ROOT / "install-secondbrain.sh"
PWSH = shutil.which("pwsh") or (
    "/opt/pwsh/pwsh" if Path("/opt/pwsh/pwsh").exists() else None
)

pytestmark = pytest.mark.skipif(
    shutil.which("bash") is None, reason="bash is required to run the installer"
)


def _write_exe(path: Path, body: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    path.chmod(0o755)
    return path


def _fake_os_tools(tmp_path: Path, uname_out: str, git_body: str | None = None) -> Path:
    """A bin dir whose `uname` reports uname_out and whose `git` is scripted."""
    bin_dir = tmp_path / "fakebin"
    _write_exe(bin_dir / "uname", f"#!/bin/sh\nprintf '%s\\n' '{uname_out}'\n")
    if git_body is not None:
        _write_exe(bin_dir / "git", git_body)
    return bin_dir


def _run(tmp_path: Path, bin_dir: Path, env_extra: dict[str, str]) -> subprocess.CompletedProcess:
    env = {
        "HOME": str(tmp_path / "home"),
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
    }
    env.update(env_extra)
    return subprocess.run(
        ["bash", str(BASH_INSTALLER)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        timeout=120,
    )


def test_windows_refuses_before_creating_anything(tmp_path):
    """Git Bash must stop at the guard, not after a clone."""
    git_log = tmp_path / "git-calls.log"
    bin_dir = _fake_os_tools(
        tmp_path,
        "MINGW64_NT-10.0-22631",
        f"#!/bin/sh\necho \"$@\" >> '{git_log}'\nexit 0\n",
    )
    hermes_home = tmp_path / "hermes-data"

    result = _run(tmp_path, bin_dir, {"HERMES_HOME": str(hermes_home)})

    assert result.returncode == 1, result.stdout + result.stderr
    assert not hermes_home.exists(), "the guard must run before mkdir/clone"
    assert not git_log.exists(), "git must never be called on Windows"
    assert "install-secondbrain.ps1" in result.stdout
    # The old guard slept 3s and then continued into the POSIX-only wizard.
    assert "-HermesHome" in result.stdout


def test_posix_clones_into_hermes_home_and_runs_the_wizard(tmp_path):
    """The clone target follows HERMES_HOME, spaces in the path included."""
    clone_log = tmp_path / "clone.log"
    # A scripted git: record the clone target, materialise it, exit clean.
    git_body = (
        "#!/bin/sh\n"
        'if [ "$1" = "clone" ]; then\n'
        f'  echo "$3" > "{clone_log}"\n'
        '  mkdir -p "$3/.git"\n'
        '  printf \'#!/bin/sh\\necho WIZARD-RAN\\n\' > "$3/setup-secondbrain.sh"\n'
        '  chmod +x "$3/setup-secondbrain.sh"\n'
        "fi\n"
        "exit 0\n"
    )
    bin_dir = _fake_os_tools(tmp_path, "Linux", git_body)
    hermes_home = tmp_path / "D Hermes"  # spaces are common and used to break

    result = _run(tmp_path, bin_dir, {"HERMES_HOME": str(hermes_home)})

    assert result.returncode == 0, result.stdout + result.stderr
    assert "WIZARD-RAN" in result.stdout
    assert clone_log.read_text(encoding="utf-8").strip() == str(
        hermes_home / "hermes-agent"
    )


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to parse the PowerShell installers")
@pytest.mark.parametrize("script", ["install-secondbrain.ps1", "setup-secondbrain.ps1"])
def test_powershell_installers_parse(script, tmp_path):
    """A quoting slip in the Windows path must fail here, not on the user's box."""
    assert PWSH is not None  # guarded by the skipif above
    probe = tmp_path / "parse.ps1"
    probe.write_text(
        "param([string]$Target)\n"
        "$errs = $null\n"
        "$null = [System.Management.Automation.Language.Parser]::ParseFile($Target, [ref]$null, [ref]$errs)\n"
        "if ($errs) { $errs | ForEach-Object { Write-Output $_.Message }; exit 1 }\n",
        encoding="utf-8",
    )
    result = subprocess.run(
        [PWSH, "-NoProfile", "-File", str(probe), "-Target", str(REPO_ROOT / script)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        timeout=120,
        env={**os.environ, "POWERSHELL_TELEMETRY_OPTOUT": "1"},
    )
    assert result.returncode == 0, result.stdout + result.stderr


# ── The PowerShell installer, executed ───────────────────────────────────────
PS1_INSTALLER = REPO_ROOT / "install-secondbrain.ps1"

# A checkout the installer can finish against: the real wizard needs a Windows
# venv, so these stand-ins only record that they were reached.
SKELETON_SETUP = """param(
    [string]$RepoPath = '',
    [string]$HermesHome = '',
    [string]$VaultPath = '',
    [switch]$SkipVenv,
    [switch]$SkipCron
)
Write-Output 'WIZARD-RAN'
exit 0
"""

SKELETON_CORE = """param(
    [string]$HermesHome = '',
    [string]$InstallDir = '',
    [switch]$NonInteractive
)
Write-Output 'CORE-RAN'
exit 0
"""

# git reports routine success on stderr ("Already on 'main'", "Switched to a new
# branch"). Windows PowerShell 5.1 turns each of those lines into a terminating
# error, which aborted the installer after the clone had already succeeded.
GIT_SHIM = """#!/bin/sh
echo "$*" >> "$GIT_LOG"
echo "Already on 'main'" >&2
for a in "$@"; do last="$a"; done
case " $* " in
  *" clone "*)
    mkdir -p "$last/.git"
    cp -R "$SKELETON/." "$last/"
    ;;
esac
exit 0
"""


def _skeleton(tmp_path: Path) -> Path:
    skel = tmp_path / "skeleton"
    (skel / "scripts").mkdir(parents=True)
    (skel / "setup-secondbrain.ps1").write_text(SKELETON_SETUP, encoding="utf-8")
    (skel / "scripts" / "install.ps1").write_text(SKELETON_CORE, encoding="utf-8")
    return skel


def _run_ps1_installer(
    tmp_path: Path, hermes_home: Path, skel: Path, git_body: str = GIT_SHIM
):
    assert PWSH is not None  # guarded by the callers' skipif
    bin_dir = tmp_path / "psbin"
    git_log = tmp_path / "git-calls.log"
    _write_exe(bin_dir / "git", git_body)
    env = {
        "HOME": str(tmp_path / "home"),
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        # The installer's own platform guard reads this; nothing else is faked.
        "OS": "Windows_NT",
        "GIT_LOG": str(git_log),
        "SKELETON": str(skel),
        "POWERSHELL_TELEMETRY_OPTOUT": "1",
    }
    result = subprocess.run(
        [PWSH, "-NoProfile", "-File", str(PS1_INSTALLER), "-HermesHome", str(hermes_home)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        timeout=180,
    )
    return result, git_log


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_refreshes_path_so_the_next_steps_it_prints_actually_run(tmp_path):
    """The wizard must hand back a shell where its own instructions work.

    The core installer runs as a CHILD process: it persists PATH/HERMES_HOME at
    User scope, and Windows never re-broadcasts that into a running shell. So the
    window that just printed "Next steps: hermes doctor" answered
    "hermes: not recognized". Refreshing from the registry fixes it -- but the
    refresh must never blank a live PATH when the registry scopes are empty or
    unreadable (the launcher, and every other tool, would vanish with it).
    """
    assert PWSH is not None  # guarded by the skipif above
    hermes_home = tmp_path / "D Hermes"
    venv_python = hermes_home / "venv-second-brain" / "Scripts" / "python.exe"
    venv_python.parent.mkdir(parents=True)
    _write_exe(venv_python, "#!/bin/sh\nexit 0\n")

    bin_dir = tmp_path / "psbin"
    # Only on the process PATH, never in a registry scope: if the refresh wiped
    # $env:Path instead of merging into it, this command disappears and the
    # wizard prints its "not on PATH" fallback instead of the real steps.
    _write_exe(bin_dir / "hermes", "#!/bin/sh\nexit 0\n")

    env = {
        "HOME": str(tmp_path / "home"),
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        # Unlocks the wizard's own platform guard; nothing else is faked.
        "OS": "Windows_NT",
        "POWERSHELL_TELEMETRY_OPTOUT": "1",
    }
    result = subprocess.run(
        [
            PWSH, "-NoProfile", "-File", str(REPO_ROOT / "setup-secondbrain.ps1"),
            "-RepoPath", str(REPO_ROOT),
            "-HermesHome", str(hermes_home),
            "-VaultPath", str(tmp_path / "vault"),
            "-SkipVenv", "-SkipCron",
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        timeout=180,
    )
    out = result.stdout + result.stderr

    assert result.returncode == 0, out
    assert "Second Brain setup complete" in result.stdout
    assert "hermes doctor" in result.stdout, out
    # The gateway line must name the PERSISTENT command. Bare `hermes gateway`
    # runs in the foreground and dies with the window, so the three cron jobs
    # this wizard just registered would never fire.
    assert "hermes gateway install" in result.stdout, out
    # An absolute path that exists: the old step 4 was repo-relative, so it only
    # worked from the checkout directory. The interpreter must be the resolved
    # Git Bash, never bare `bash` -- on Windows that is the WSL relay.
    sync_script = REPO_ROOT / "scripts" / "second-brain" / "sync-second-brain.sh"
    resolved_bash = shutil.which("bash")
    assert f'& "{resolved_bash}" "{sync_script}"' in result.stdout, out
    assert f'bash "{sync_script}"' not in result.stdout, out


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell installer")
def test_ps1_installer_finishes_when_git_chatters_on_stderr(tmp_path):
    """A fresh clone must reach the wizard even though git talks on stderr."""
    result, git_log = _run_ps1_installer(
        tmp_path, tmp_path / "D Hermes", _skeleton(tmp_path)
    )
    out = result.stdout + result.stderr

    assert result.returncode == 0, out
    assert "WIZARD-RAN" in result.stdout
    assert "Already on" in out, "the shim must really emit stderr chatter"

    calls = git_log.read_text(encoding="utf-8")
    assert "clone" in calls
    # Branch selection belongs in the clone: the old follow-up checkout was the
    # call that printed "Already on 'main'" and killed the run.
    assert "--branch main" in calls


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell installer")
def test_ps1_installer_updates_an_existing_checkout_that_chatters(tmp_path):
    """The resume path (fetch + checkout -B) hits the same stderr chatter."""
    hermes_home = tmp_path / "D Hermes"
    target = hermes_home / "hermes-agent"
    (target / ".git").mkdir(parents=True)
    shutil.copytree(_skeleton(tmp_path), target, dirs_exist_ok=True)

    result, git_log = _run_ps1_installer(tmp_path, hermes_home, tmp_path / "skeleton")
    out = result.stdout + result.stderr

    assert result.returncode == 0, out
    assert "WIZARD-RAN" in result.stdout

    calls = git_log.read_text(encoding="utf-8")
    assert "fetch origin" in calls
    assert "checkout -B main origin/main" in calls


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell installer")
def test_ps1_installer_propagates_git_failure(tmp_path):
    """Relaxing the error preference must not turn a real failure into success."""
    failing = GIT_SHIM.replace("exit 0", "exit 3")

    result, _ = _run_ps1_installer(
        tmp_path, tmp_path / "D Hermes", _skeleton(tmp_path), git_body=failing
    )
    out = result.stdout + result.stderr

    assert result.returncode != 0, out
    assert "WIZARD-RAN" not in result.stdout
    assert "exit code 3" in out


# ── Moving the vault after the first install ─────────────────────────────────
def _run_wizard(tmp_path: Path, hermes_home: Path, *extra: str):
    """Run the real wizard, with the venv and cron steps skipped."""
    assert PWSH is not None  # guarded by the callers' skipif
    (tmp_path / "home").mkdir(exist_ok=True)
    # The wizard refuses to run without a Hermes core; a shim is enough to reach
    # the vault/env stages, which is all these tests are about.
    bin_dir = tmp_path / "wizbin"
    _write_exe(bin_dir / "hermes", "#!/bin/sh\nexit 0\n")
    # -SkipVenv reuses an existing venv instead of building one, but it still
    # verifies the interpreter is there.
    _write_exe(
        hermes_home / "venv-second-brain" / "Scripts" / "python.exe",
        "#!/bin/sh\nexit 0\n",
    )
    env = {
        "HOME": str(tmp_path / "home"),
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        # Unlocks the wizard's own platform guard; nothing else is faked.
        "OS": "Windows_NT",
        "POWERSHELL_TELEMETRY_OPTOUT": "1",
    }
    return subprocess.run(
        [
            PWSH, "-NoProfile", "-File", str(REPO_ROOT / "setup-secondbrain.ps1"),
            "-RepoPath", str(REPO_ROOT),
            "-HermesHome", str(hermes_home),
            "-SkipVenv", "-SkipCron", *extra,
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        cwd=str(tmp_path),
        timeout=180,
    )


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_moves_the_vault_when_vaultpath_overrides_a_stored_path(tmp_path):
    """An explicit -VaultPath must win over a value already stored in .env.

    OBSIDIAN_VAULT_DIR is written once and the wizard used to keep whatever it
    found there, so ``-VaultPath D:\\Brain\\vault`` on an install whose vault sat
    on C: printed "setup complete", built folders on D:, and left .env pointing at
    C:. The nightly sync then kept writing to the old drive while the operator
    believed the vault had moved.

    The stored value here is a non-POSIX form on purpose: that is what a Windows
    .env holds (``C:/Users/...``), and it is the branch that ignored the flag.
    A real Windows absolute path cannot be used off-Windows -- Join-Path rejects
    the unknown drive -- so a relative one stands in for any non-POSIX value.
    """
    home = tmp_path / "D Hermes"
    home.mkdir(parents=True)
    env_file = home / ".env"
    env_file.write_text("OBSIDIAN_VAULT_DIR=vault-stored\n", encoding="utf-8")
    # Notes already in the old vault: they must be counted and reported, never moved.
    old_vault = tmp_path / "vault-stored"
    old_vault.mkdir()
    (old_vault / "note.md").write_text("# keep me\n", encoding="utf-8")

    target = tmp_path / "vault-d"
    result = _run_wizard(tmp_path, home, "-VaultPath", str(target))
    out = result.stdout + result.stderr
    assert result.returncode == 0, out

    written = env_file.read_text(encoding="utf-8")
    assert f"OBSIDIAN_VAULT_DIR={target}" in written, written
    # Recoverable, and the old vault is left where it is, holding its notes.
    assert "vault-stored" in (home / ".env.backup").read_text(encoding="utf-8")
    assert (old_vault / "note.md").is_file()
    assert "nothing was moved" in out, out


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_leaves_env_alone_when_the_vault_did_not_change(tmp_path):
    """Passing the same -VaultPath twice must be a no-op, not a rewrite.

    Re-running the wizard is routine (new cron jobs, reinstalled venv). Rewriting
    .env and dropping a .env.backup every time would churn the file and make a
    real change indistinguishable from noise.
    """
    home = tmp_path / "D Hermes"
    chosen = tmp_path / "vault-fixed"

    assert _run_wizard(tmp_path, home, "-VaultPath", str(chosen)).returncode == 0
    first_text = (home / ".env").read_text(encoding="utf-8")

    second = _run_wizard(tmp_path, home, "-VaultPath", str(chosen))
    assert second.returncode == 0, second.stdout + second.stderr
    assert (home / ".env").read_text(encoding="utf-8") == first_text
    assert not (home / ".env.backup").exists(), "nothing changed, so nothing to back up"


# ── Git Bash vs the WSL launcher ─────────────────────────────────────────────
def _run_wizard_with_env(
    tmp_path: Path, hermes_home: Path, env_overrides: dict[str, str]
) -> subprocess.CompletedProcess:
    """Run the wizard with a caller-supplied PATH, so bash discovery is scripted."""
    assert PWSH is not None  # guarded by the callers' skipif
    (tmp_path / "home").mkdir(exist_ok=True)
    bin_dir = tmp_path / "wizbin"
    _write_exe(bin_dir / "hermes", "#!/bin/sh\nexit 0\n")
    _write_exe(
        hermes_home / "venv-second-brain" / "Scripts" / "python.exe",
        "#!/bin/sh\nexit 0\n",
    )
    env = {
        "HOME": str(tmp_path / "home"),
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        "OS": "Windows_NT",
        "POWERSHELL_TELEMETRY_OPTOUT": "1",
        **env_overrides,
    }
    return subprocess.run(
        [
            PWSH, "-NoProfile", "-File", str(REPO_ROOT / "setup-secondbrain.ps1"),
            "-RepoPath", str(REPO_ROOT),
            "-HermesHome", str(hermes_home),
            "-SkipVenv", "-SkipCron",
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        cwd=str(tmp_path),
        timeout=180,
    )


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_prints_git_bash_not_the_wsl_launcher(tmp_path):
    """The sync step must name Git Bash, not the System32 relay called `bash`.

    On Windows, `C:\\Windows\\System32\\bash.exe` is the WSL launcher and sits on
    PATH ahead of Git. Running the wizard's own printed command there fails with
    "WSL (10 - Relay) ERROR: ... execvpe(/bin/bash) failed" on a machine with no
    distro, so the operator concludes the install is broken while Git Bash is
    installed and working. The wizard must print the path it resolved.
    """
    hermes_home = tmp_path / "D Hermes"
    lad = tmp_path / "lad"
    git_bash = lad / "hermes" / "git" / "bin" / "bash.exe"
    _write_exe(git_bash, "#!/bin/sh\nexit 0\n")
    system32 = tmp_path / "wsl" / "System32"
    wsl_relay = system32 / "bash.exe"
    _write_exe(wsl_relay, "#!/bin/sh\nexit 0\n")

    # The relay is the FIRST candidate, exactly as it is on a Windows PATH: the
    # resolver must skip it rather than hand it to the operator.
    result = _run_wizard_with_env(
        tmp_path,
        hermes_home,
        {
            "HERMES_GIT_BASH_PATH": str(wsl_relay),
            "LOCALAPPDATA": str(lad),
            "PATH": f"{tmp_path / 'wizbin'}:/usr/bin:/bin",
        },
    )
    out = result.stdout + result.stderr
    assert result.returncode == 0, out

    sync_script = REPO_ROOT / "scripts" / "second-brain" / "sync-second-brain.sh"
    assert f'& "{git_bash}" "{sync_script}"' in result.stdout, out
    # The relay must never be what we tell the operator to run.
    assert f'"{wsl_relay}"' not in result.stdout, out
    assert f'bash "{sync_script}"' not in result.stdout, out
    # ... and the trap must be named, not silently routed around.
    assert "WSL launcher" in result.stdout, out


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_omits_the_sync_command_when_git_bash_is_absent(tmp_path):
    """No Git Bash means no sync command -- print the install hint instead.

    A printed command that cannot run is worse than none: the operator pastes it,
    gets "command not found" (or the WSL relay error), and blames the install.
    """
    hermes_home = tmp_path / "D Hermes"
    result = _run_wizard_with_env(
        tmp_path, hermes_home, {"PATH": str(tmp_path / "wizbin")}
    )
    out = result.stdout + result.stderr
    assert result.returncode == 0, out

    sync_script = REPO_ROOT / "scripts" / "second-brain" / "sync-second-brain.sh"
    assert "winget install --id Git.Git" in result.stdout, out
    assert f'bash "{sync_script}"' not in result.stdout, out
    # The script location is still reported, so it can be run once Git is there.
    assert str(sync_script) in result.stdout, out


@pytest.mark.windows_only
@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_wizard_keeps_the_stored_vault_when_vaultpath_is_omitted(tmp_path):
    """Omitting -VaultPath must not reset a vault configured on another drive.

    Re-running the wizard to register cron jobs is routine. It must honour the
    stored OBSIDIAN_VAULT_DIR instead of pulling the vault back to
    %USERPROFILE%\\obsidian\\memo.

    Windows-only: on POSIX the stored value is a POSIX path, which the wizard
    deliberately rewrites, so the keep-branch is only reachable with a real
    Windows path.
    """
    home = tmp_path / "D Hermes"
    chosen = tmp_path / "vault-stored"

    first = _run_wizard(tmp_path, home, "-VaultPath", str(chosen))
    assert first.returncode == 0, first.stdout + first.stderr
    stored = chosen.as_posix()
    assert f"OBSIDIAN_VAULT_DIR={stored}" in (home / ".env").read_text(encoding="utf-8")

    second = _run_wizard(tmp_path, home)
    assert second.returncode == 0, second.stdout + second.stderr
    written = (home / ".env").read_text(encoding="utf-8")
    assert f"OBSIDIAN_VAULT_DIR={stored}" in written, written
    assert not (home / ".env.backup").exists(), "no rewrite means no backup"
    assert (chosen / "04-Wiki").is_dir()


# ── Cron registration and .env without patching core ─────────────────────────
# Core runs `.sh` cron jobs with `bash` resolved from PATH. On a default Windows
# install that is C:\Windows\System32\bash.exe -- the WSL launcher -- so a `.sh`
# wrapper left every Second Brain job dead ("execvpe(/bin/bash) failed"). And
# core's provider resolution probes the EC2 metadata endpoint, which freezes the
# setup summary on networks that drop link-local traffic. Both are fixed from the
# wizard (a .py wrapper, and a switch in .env) so no core file is modified.
HERMES_SHIM = """#!/bin/sh
printf '%s\\n' "$*" >> "$HERMES_LOG"
case " $* " in
  *" cron list "*)
    echo 'aaaa11 [active]'
    echo '  Name:      second-brain-sync'
    echo 'aaaa12 [active]'
    echo '  Name:      skills-sync'
    echo 'aaaa13 [active]'
    echo '  Name:      daily-reflection'
    ;;
esac
exit 0
"""


def _run_wizard_with_cron(tmp_path: Path, hermes_home: Path):
    """Run the real wizard with only the venv step skipped, so step 7 executes."""
    assert PWSH is not None  # guarded by the caller's skipif
    (tmp_path / "home").mkdir(exist_ok=True)
    bin_dir = tmp_path / "cronbin"
    hermes_log = tmp_path / "hermes-calls.log"
    _write_exe(bin_dir / "hermes", HERMES_SHIM)
    # -SkipVenv still verifies the interpreter exists.
    _write_exe(
        hermes_home / "venv-second-brain" / "Scripts" / "python.exe",
        "#!/bin/sh\nexit 0\n",
    )
    env = {
        "HOME": str(tmp_path / "home"),
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        # Unlocks the wizard's own platform guard; nothing else is faked.
        "OS": "Windows_NT",
        "HERMES_LOG": str(hermes_log),
        "POWERSHELL_TELEMETRY_OPTOUT": "1",
    }
    result = subprocess.run(
        [
            PWSH, "-NoProfile", "-File", str(REPO_ROOT / "setup-secondbrain.ps1"),
            "-RepoPath", str(REPO_ROOT), "-HermesHome", str(hermes_home), "-SkipVenv",
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        cwd=str(tmp_path),
        timeout=180,
    )
    return result, hermes_log


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_cron_jobs_are_registered_as_py_wrappers_not_sh(tmp_path):
    """A .sh cron wrapper cannot work on Windows: core resolves `bash` from PATH.

    PATH holds the WSL launcher before Git Bash on a default install, and that
    launcher cannot open a Windows script path. A .py wrapper is launched with
    the interpreter already running the gateway, and it delegates to
    run-pipeline.py, which resolves Git Bash itself.
    """
    hermes_home = tmp_path / "Hermes"
    result, hermes_log = _run_wizard_with_cron(tmp_path, hermes_home)
    out = result.stdout + result.stderr
    assert result.returncode == 0, out

    scripts_dir = hermes_home / "scripts"
    registered = sorted(p.name for p in scripts_dir.iterdir())
    wrapper = scripts_dir / "sync-second-brain.py"
    assert wrapper.is_file(), f"no .py cron wrapper written; got {registered}"
    assert not (scripts_dir / "sync-second-brain.sh").exists(), (
        f"a .sh wrapper would hit the WSL launcher; got {registered}"
    )

    body = wrapper.read_text(encoding="utf-8")
    assert "run-pipeline.py" in body, body
    assert "sync-second-brain.sh" in body, body

    calls = hermes_log.read_text(encoding="utf-8")
    assert "--script sync-second-brain.py" in calls, calls


@pytest.mark.skipif(PWSH is None, reason="pwsh is required to run the PowerShell wizard")
def test_env_disables_the_link_local_aws_probe(tmp_path):
    """core resolves providers through boto3, whose chain probes 169.254.169.254.

    On a host that drops link-local traffic every SYN is held until the retry
    budget runs out, which froze `hermes setup` right after "Previous config
    backed up to:" with no output and no prompt. The switch in .env is loaded by
    the CLI, so the freeze is fixed without patching agent/bedrock_adapter.py.
    """
    hermes_home = tmp_path / "Hermes"
    result = _run_wizard(tmp_path, hermes_home)
    out = result.stdout + result.stderr
    assert result.returncode == 0, out

    env_file = hermes_home / ".env"
    env_text = env_file.read_text(encoding="utf-8")
    assert "AWS_EC2_METADATA_DISABLED=true" in env_text, env_text

    # Re-running the wizard must be a no-op, not a second copy of the switch.
    again = _run_wizard(tmp_path, hermes_home)
    assert again.returncode == 0, again.stdout + again.stderr
    env_text = env_file.read_text(encoding="utf-8")
    assert env_text.count("AWS_EC2_METADATA_DISABLED=true") == 1, env_text
