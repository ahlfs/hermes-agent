"""Regression: a refused Windows update must stay a refusal, not an updater crash.

``hermes update`` pauses the gateway, then refuses when a venv-python holder survives the sweep —
the field case is a gateway started from an elevated shell, which a non-elevated updater cannot
kill. That refusal path restarts the paused gateway best-effort and exits 2 with its
``hermes update`` / ``--force-venv`` instructions.

The restart is allowed to fail (gateway liveness verification is inherently racy, #48820). What it
must not do is escape as a RuntimeError: that replaced the exit-2 message with an updater traceback,
and the atexit hook registered by the update command re-raised the same failure as
"Exception ignored in atexit callback" — two crashes for one recoverable refusal.
"""

import argparse

import pytest

from hermes_cli import main, update_cmd_windows


HOLDER = (4176, "python.exe", r"D:\Hermes\hermes-agent\venv\Scripts\python.exe -m hermes_cli.main gateway run")


@pytest.fixture
def resume_raises(monkeypatch):
    """Make the paused-gateway resume fail exactly like an unverified relaunch does.

    Patched on ``main`` because every updater call site resolves it through ``_m()``.
    """

    def _boom(token):
        raise RuntimeError("Windows gateway relaunch after update was not verified alive")

    monkeypatch.setattr(main, "_resume_windows_gateways_after_update", _boom)


def test_atexit_resume_reports_failure_instead_of_raising(resume_raises, capsys):
    """The atexit hook has nowhere to propagate to: it must warn, not raise."""
    update_cmd_windows._resume_windows_gateways_at_exit({"resume_needed": True})

    out = capsys.readouterr().out
    assert "gateway restart after update did not complete" in out
    assert "hermes gateway restart" in out


def test_venv_guard_refusal_exits_2_with_instructions_when_restart_fails(
    resume_raises, monkeypatch, capsys,
):
    """The refusal's contract is exit 2 + actionable next step, whatever the restart did."""
    monkeypatch.setattr(main, "_detect_venv_python_processes", lambda: [HOLDER])
    monkeypatch.setattr(main, "_leftover_pausable_gateway_pids", lambda holders: None)
    monkeypatch.setattr(main, "_ledger_reapable_backend_pids", lambda holders: [])
    monkeypatch.setattr(main, "_orphaned_desktop_backend_pids", lambda holders: [])
    monkeypatch.setattr(main, "_ledger_manual_serve_holders", lambda holders: [])

    with pytest.raises(SystemExit) as excinfo:
        update_cmd_windows._clear_windows_venv_holders_or_exit(
            argparse.Namespace(gateway=False), gateway_mode=False,
            _windows_gateway_resume={"resume_needed": True},
        )

    assert excinfo.value.code == 2
    out = capsys.readouterr().out
    assert "Other Hermes processes are running from this install's venv" in out
    assert "hermes update" in out
    assert "gateway restart after update did not complete" in out


def test_self_lock_deferral_exits_2_when_restart_fails(resume_raises, monkeypatch, capsys):
    """Sibling exit path in the same class: the deferral's exit 2 outlives a failed restart."""
    from hermes_cli import update_cmd_deps

    monkeypatch.setattr(main, "_detect_self_loaded_native_modules", lambda: ["cryptography"])
    monkeypatch.setattr(main, "_defer_update_for_self_lock", lambda loaded: None)

    with pytest.raises(SystemExit) as excinfo:
        update_cmd_deps._abort_dependency_sync_if_self_locked({"resume_needed": True})

    assert excinfo.value.code == 2
    assert "gateway restart after update did not complete" in capsys.readouterr().out
