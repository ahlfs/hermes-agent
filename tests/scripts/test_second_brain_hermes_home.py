"""Behaviour tests for the Python-side Hermes-home resolution.

``sb_platform.sh`` resolves the data dir in shell; the Python helpers that shell
out to ``hermes`` (and read ``state.db``) resolve it again. Both must follow
``HERMES_HOME``, because the Windows installer defaults it to
``%LOCALAPPDATA%\\hermes`` and honours ``-HermesHome D:\\Hermes``. A hardcoded
``~/.hermes`` reads a directory the agent never writes there, and the failure is
silent: the pipeline runs and ingests nothing.
"""

import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
SB_DIR = REPO_ROOT / "scripts" / "second-brain"

if str(SB_DIR) not in sys.path:
    sys.path.insert(0, str(SB_DIR))

import _hermes_cli  # noqa: E402
import sb_utils  # noqa: E402


@pytest.fixture
def isolated_path(tmp_path, monkeypatch):
    """Empty PATH so a real `hermes` on the host cannot satisfy the lookup."""
    empty = tmp_path / "empty-bin"
    empty.mkdir()
    monkeypatch.setenv("PATH", str(empty))
    monkeypatch.delenv("HERMES_BIN", raising=False)
    return empty


def test_python_helpers_honor_hermes_home(tmp_path, monkeypatch):
    data = tmp_path / "D" / "Hermes"
    monkeypatch.setenv("HERMES_HOME", str(data))

    assert _hermes_cli._hermes_home() == data
    assert sb_utils.hermes_home() == data


def test_resolve_hermes_finds_launcher_inside_hermes_home(tmp_path, monkeypatch, isolated_path):
    data = tmp_path / "D" / "Hermes"
    monkeypatch.setenv("HERMES_HOME", str(data))
    # Keep the host's own install out of the probe list: Path.home() is where
    # the ~/.local/bin/hermes candidate comes from.
    monkeypatch.setattr(Path, "home", lambda: tmp_path / "home")
    launcher = data / "bin" / "hermes"
    launcher.parent.mkdir(parents=True)
    launcher.write_text("#!/bin/sh\n", encoding="utf-8")
    launcher.chmod(0o755)

    found = _hermes_cli.resolve_hermes()

    assert found is not None
    assert Path(found).resolve().is_relative_to(data.resolve())
