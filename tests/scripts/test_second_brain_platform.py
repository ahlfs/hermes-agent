"""Behaviour tests for scripts/second-brain/sb_platform.sh.

The Second Brain pipeline runs on Windows through Git Bash, where the venv
interpreter is ``Scripts/python.exe`` instead of ``bin/python`` and the hermes
launcher is ``hermes.exe``. These tests build both layouts in a temp HOME and
assert what the shell actually resolves, so a regression in the helper fails
here instead of silently on a Windows cron run.

They are host-independent on purpose: a layout may exist on a machine of the
"other" OS (mounted drive, moved vault), so the helper must accept both.
"""

import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
HELPER = REPO_ROOT / "scripts" / "second-brain" / "sb_platform.sh"
BASH = shutil.which("bash")

pytestmark = pytest.mark.skipif(
    BASH is None, reason="bash is required to exercise the shell helper"
)


def _bash() -> str:
    assert BASH is not None  # guarded by the module-level skipif
    return BASH


def _make_executable(path: Path) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("#!/bin/sh\n", encoding="utf-8")
    path.chmod(0o755)
    return path


def _run_helper(
    expression: str,
    home: Path,
    path_dirs: list[str] | None = None,
    extra_env: dict[str, str] | None = None,
):
    """Source the helper in a clean env and return the subprocess result."""
    env = {
        "HOME": str(home),
        "PATH": ":".join(path_dirs or ["/usr/bin", "/bin"]),
        "LOCALAPPDATA": str(home / "AppData" / "Local"),
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
    }
    if extra_env:
        env.update(extra_env)
    return subprocess.run(
        [_bash(), "-c", f'. "{HELPER}"; {expression}'],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
        cwd=str(REPO_ROOT),
    )


def test_venv_python_resolves_posix_layout(tmp_path):
    _make_executable(tmp_path / ".hermes" / "venv-second-brain" / "bin" / "python")

    result = _run_helper("sb_venv_python", tmp_path)

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip().endswith("venv-second-brain/bin/python")


def test_venv_python_resolves_windows_scripts_layout(tmp_path):
    _make_executable(
        tmp_path / ".hermes" / "venv-second-brain" / "Scripts" / "python.exe"
    )

    result = _run_helper("sb_venv_python", tmp_path)

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip().endswith("venv-second-brain/Scripts/python.exe")


def test_venv_python_prefers_second_brain_venv_over_lam_cyberlab(tmp_path):
    _make_executable(tmp_path / "lam-cyberlab" / ".venv-second-brain" / "bin" / "python")
    _make_executable(tmp_path / ".hermes" / "venv-second-brain" / "bin" / "python")

    result = _run_helper("sb_venv_python", tmp_path)

    assert result.stdout.strip().endswith(".hermes/venv-second-brain/bin/python")


def test_load_env_keeps_spaces_and_strips_quotes_and_crlf(tmp_path):
    env_file = tmp_path / ".hermes" / ".env"
    env_file.parent.mkdir(parents=True)
    env_file.write_bytes(
        b"# Second Brain\r\n"
        b"OBSIDIAN_VAULT_DIR=C:/Users/John Doe/obsidian/memo\r\n"
        b'QUOTED="two words"\r\n'
        b"\r\n"
        b"GITHUB_USERNAME=octocat\r\n"
    )

    expression = (
        f'sb_load_env "{env_file}"; '
        'printf "%s|%s|%s" "$OBSIDIAN_VAULT_DIR" "$QUOTED" "$GITHUB_USERNAME"'
    )
    result = _run_helper(expression, tmp_path)

    assert result.returncode == 0, result.stderr
    # A path with a space must survive as ONE value, without stray \r or quotes.
    assert result.stdout == "C:/Users/John Doe/obsidian/memo|two words|octocat"


def test_hermes_bin_falls_back_to_windows_venv_launcher(tmp_path):
    _make_executable(
        tmp_path / ".hermes" / "hermes-agent" / "venv" / "Scripts" / "hermes.exe"
    )

    result = _run_helper(
        "sb_hermes_bin", tmp_path, path_dirs=[str(tmp_path / "empty-bin")]
    )

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip().endswith("venv/Scripts/hermes.exe")


def test_hermes_home_honors_hermes_home_env(tmp_path):
    # The Windows installer sets HERMES_HOME (default %LOCALAPPDATA%\hermes,
    # -HermesHome for another drive). Ignoring it sends .env, memories and the
    # venv to ~/.hermes, which the agent never reads on Windows.
    data = tmp_path / "D" / "Hermes"

    result = _run_helper("sb_hermes_home", tmp_path, extra_env={"HERMES_HOME": str(data)})

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == str(data)


def test_venv_python_resolves_under_hermes_home(tmp_path):
    data = tmp_path / "D" / "Hermes"
    _make_executable(data / "venv-second-brain" / "Scripts" / "python.exe")

    result = _run_helper(
        "sb_venv_python", tmp_path, extra_env={"HERMES_HOME": str(data)}
    )

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == str(
        data / "venv-second-brain" / "Scripts" / "python.exe"
    )


def test_relative_bootstraps_and_vaults_stay_inside_hermes_home(tmp_path):
    # Every hardcoded ~/.hermes write must follow HERMES_HOME, otherwise a
    # D:\Hermes install leaves cron wrappers and .env in a dead directory.
    data = tmp_path / "D" / "Hermes"
    result = _run_helper(
        'printf "%s|%s" "$(sb_hermes_home)/.env" "$(sb_hermes_home)/scripts"',
        tmp_path,
        extra_env={"HERMES_HOME": str(data)},
    )

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == f"{data}/.env|{data}/scripts"
