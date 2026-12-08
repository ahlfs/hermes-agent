"""The completion summary must print commands that work on the host it is printed on.

``nano`` ships with Git Bash but is not on a Windows PATH, and a bare ``hermes gateway``
runs in the foreground and dies with the window — on Windows the ``install`` verb is what
registers the Scheduled Task that keeps cron firing.
"""

from hermes_cli import setup_summary


def test_windows_summary_points_at_notepad_and_gateway_install():
    commands = [cmd for cmd, _ in setup_summary._ready_rows(is_windows=True)]

    assert "hermes gateway install" in commands
    assert "hermes gateway" not in commands
    assert setup_summary._editor_command(is_windows=True) == "notepad"


def test_posix_summary_keeps_its_short_forms():
    commands = [cmd for cmd, _ in setup_summary._ready_rows(is_windows=False)]

    assert "hermes gateway" in commands
    assert setup_summary._editor_command(is_windows=False) == "nano"
