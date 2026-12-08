"""Behaviour tests for scripts/second-brain/run-pipeline.py.

This runner is what a Windows cron job executes. Core launches ``.sh`` jobs with
``bash`` from PATH, and on a default Windows install that is the WSL launcher
(``C:\\Windows\\System32\\bash.exe``), which cannot open a Windows script path and
fails with ``execvpe(/bin/bash) failed``. Registering the job as a ``.py`` wrapper
instead makes the scheduler use the interpreter it already runs under, and this
runner has to pick Git Bash the way the Hermes installer records it.

The assertions below run the real script through a real interpreter and a real
shell. Nothing is mocked: on POSIX the runner resolves ``/bin/bash`` exactly as
it would in production, and the child's stdout and exit code are what the gateway
would record for a no-agent cron job.
"""

import importlib.util
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
RUNNER = REPO_ROOT / "scripts" / "second-brain" / "run-pipeline.py"


def _load_runner():
    spec = importlib.util.spec_from_file_location("sb_run_pipeline", RUNNER)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _write_pipeline(path: Path, body: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("#!/usr/bin/env bash\n" + body, encoding="utf-8")
    path.chmod(0o755)
    return path


def _run(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, str(RUNNER), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        timeout=120,
    )


def test_runner_executes_the_pipeline_and_reports_success(tmp_path):
    """The wrapper must actually run the pipeline, not just locate bash."""
    pipeline = _write_pipeline(tmp_path / "sync.sh", 'echo "PIPELINE-RAN"\n')

    result = _run(str(pipeline))

    assert result.returncode == 0, result.stderr
    assert "PIPELINE-RAN" in result.stdout


def test_runner_forwards_a_failing_exit_code(tmp_path):
    """A failing sync must fail the cron job; swallowing the code hides a broken vault."""
    pipeline = _write_pipeline(tmp_path / "sync.sh", "exit 7\n")

    result = _run(str(pipeline))

    assert result.returncode == 7, result.stderr


def test_runner_forwards_arguments_to_the_pipeline(tmp_path):
    pipeline = _write_pipeline(tmp_path / "sync.sh", 'echo "ARG=$1"\n')

    result = _run(str(pipeline), "hello")

    assert result.returncode == 0, result.stderr
    assert "ARG=hello" in result.stdout


def test_runner_handles_a_pipeline_path_containing_spaces(tmp_path):
    """Windows vault and checkout paths routinely contain spaces."""
    pipeline = _write_pipeline(tmp_path / "my pipeline dir" / "sync brain.sh", 'echo "SPACE-OK"\n')

    result = _run(str(pipeline))

    assert result.returncode == 0, result.stderr
    assert "SPACE-OK" in result.stdout


def test_runner_reports_a_missing_pipeline(tmp_path):
    missing = tmp_path / "nope.sh"

    result = _run(str(missing))

    assert result.returncode == 2
    assert "not found" in result.stderr


def test_runner_requires_a_target():
    result = _run()

    assert result.returncode == 2
    assert "usage" in result.stderr


@pytest.mark.skipif(sys.platform == "win32", reason="POSIX fallback is the arm under test")
def test_find_bash_returns_an_existing_interpreter_off_windows():
    runner = _load_runner()

    found = runner.find_bash()

    assert found is not None
    assert Path(found).exists()


@pytest.mark.windows_only
def test_find_bash_never_returns_the_wsl_launcher():
    """The WSL stub is on PATH on every Windows box and cannot run a Windows path."""
    runner = _load_runner()

    found = runner.find_bash()

    assert found is not None, "Git Bash must be installed to run the pipeline"
    assert runner._is_wsl_launcher(found) is False
