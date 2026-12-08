"""The .sh cron path must resolve bash through the shared resolver.

On Windows Git Bash is often installed but not on PATH — the installer records
it in HERMES_GIT_BASH_PATH — so the scheduler has to ask the same resolver the
terminal backend uses instead of calling ``shutil.which("bash")`` directly.
These tests pin the wiring: whatever ``_resolve_bash()`` decides is what the
scheduler invokes, and a missing bash reports the Git-for-Windows hint.
"""

from pathlib import Path

from cron import scheduler_script


def test_sh_script_uses_shared_bash_resolver(monkeypatch):
    monkeypatch.setattr(scheduler_script, "_resolve_bash", lambda: "/opt/git/bin/bash")

    argv, env_overlay, err = scheduler_script._script_argv(Path("/tmp/job.sh"))

    assert err is None
    assert env_overlay == {}
    assert argv == ["/opt/git/bin/bash", "/tmp/job.sh"]


def test_missing_bash_reports_git_for_windows_hint(monkeypatch):
    monkeypatch.setattr(scheduler_script, "_resolve_bash", lambda: None)

    argv, _, err = scheduler_script._script_argv(Path("/tmp/job.sh"))

    assert argv is None
    assert err is not None
    assert "Git for Windows" in err
