"""Locate the `hermes` CLI for scripts that run with a minimal PATH.

Cron, systemd timers, and `ssh host 'bash script'` start with a PATH that
usually excludes ~/.local/bin, where the installer puts the hermes symlink.
Resolving the binary here means every pass finds the CLI without depending
on an interactive shell having sourced ~/.bashrc.

Resolution order:
    1. $HERMES_BIN          explicit override (authoritative: if set but not
                            executable, resolution fails instead of quietly
                            falling back to a different install)
    2. `hermes` on PATH
    3. ~/.local/bin/hermes
    4. ~/.hermes/hermes-agent/venv/bin/hermes
    5. ~/.hermes/hermes-agent/.venv/bin/hermes
"""
import os
import shutil
from pathlib import Path

NOT_FOUND_MSG = (
    "hermes CLI not found. Set HERMES_BIN=/path/to/hermes, "
    "or add $HOME/.local/bin to PATH."
)


def _executable(path: Path) -> bool:
    return path.is_file() and os.access(path, os.X_OK)


def resolve_hermes() -> "str | None":
    """Return the path to an executable hermes CLI, or None if none is found."""
    explicit = os.environ.get("HERMES_BIN", "").strip()
    if explicit:
        candidate = Path(explicit).expanduser()
        return str(candidate) if _executable(candidate) else None

    found = shutil.which("hermes")
    if found:
        return found

    home = Path.home()
    for candidate in (
        home / ".local" / "bin" / "hermes",
        home / ".hermes" / "hermes-agent" / "venv" / "bin" / "hermes",
        home / ".hermes" / "hermes-agent" / ".venv" / "bin" / "hermes",
    ):
        if _executable(candidate):
            return str(candidate)
    return None
