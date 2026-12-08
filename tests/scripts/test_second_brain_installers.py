"""Behaviour tests for the Second Brain one-line installers.

Two rules the bash installer must obey, both learned from a real failure:

* On Windows it refuses *before* cloning. It used to print a warning, sleep
  three seconds and continue, which cloned the repo and only then hit the
  POSIX-only wizard -- leaving a checkout with no venv, which reads as "Windows
  needs WSL".
* On POSIX it clones into ``$HERMES_HOME/hermes-agent``, the same directory the
  PowerShell installer and ``sb_platform.sh`` resolve. A path containing spaces
  must survive (``D:\\Hermes Data``, ``/home/john doe``).

The PowerShell files are only parsed here: executing them needs a Windows host,
and a test that makes the interpreter believe it is on another OS proves
nothing about the real machine.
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
