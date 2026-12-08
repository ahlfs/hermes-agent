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
    6. Windows: venv\Scripts\hermes.exe and %LOCALAPPDATA%\hermes\bin\hermes.exe
       (the Windows installer creates the .exe launcher, never venv/bin)
"""
import os
import shutil
from pathlib import Path

NOT_FOUND_MSG = (
    "hermes CLI not found. Set HERMES_BIN=/path/to/hermes, "
    "or add $HOME/.local/bin to PATH."
)

IS_WINDOWS = os.name == "nt"


def _executable(path: Path) -> bool:
    return path.is_file() and os.access(path, os.X_OK)


def _hermes_home() -> Path:
    """Hermes data dir: HERMES_HOME, else the platform default.

    Mirrors hermes_constants.get_hermes_home so a Windows install at
    %LOCALAPPDATA%\\hermes (or D:\\Hermes via -HermesHome) resolves to the
    checkout that actually exists.
    """
    explicit = (os.environ.get("HERMES_HOME") or "").strip()
    if explicit:
        return Path(explicit)
    if IS_WINDOWS:
        local = (os.environ.get("LOCALAPPDATA") or "").strip()
        base = Path(local) if local else Path.home() / "AppData" / "Local"
        return base / "hermes"
    return Path.home() / ".hermes"


def _candidates() -> "list[Path]":
    """Install locations to probe after PATH, OS-preferred layout first."""
    home = Path.home()
    data = _hermes_home()
    venv = data / "hermes-agent" / "venv"
    dot_venv = data / "hermes-agent" / ".venv"
    posix = [
        data / "bin" / "hermes",
        home / ".local" / "bin" / "hermes",
        venv / "bin" / "hermes",
        dot_venv / "bin" / "hermes",
    ]
    # The Windows installer writes hermes.exe into venv\\Scripts and may also
    # provision a launcher under <HermesHome>\\bin.
    windows = [
        data / "bin" / "hermes.exe",
        venv / "Scripts" / "hermes.exe",
        dot_venv / "Scripts" / "hermes.exe",
    ]
    local_appdata = os.environ.get("LOCALAPPDATA", "").strip()
    if local_appdata:
        windows.insert(0, Path(local_appdata) / "hermes" / "bin" / "hermes.exe")
    return windows + posix if IS_WINDOWS else posix + windows


def resolve_hermes() -> "str | None":
    """Return the path to an executable hermes CLI, or None if none is found."""
    explicit = os.environ.get("HERMES_BIN", "").strip()
    if explicit:
        candidate = Path(explicit).expanduser()
        return str(candidate) if _executable(candidate) else None

    found = shutil.which("hermes")
    if found:
        return found

    for candidate in _candidates():
        if _executable(candidate):
            return str(candidate)
    return None
