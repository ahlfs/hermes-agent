"""Shared vault-path resolution for all Second Brain scripts.

Reads OBSIDIAN_VAULT_DIR first (canonical, set in ~/.hermes/.env),
falls back to SECOND_BRAIN_VAULT for backward compatibility with
scripts that were originally in lam-cyberlab.

State files (.second-brain-state.json, .wiki-state.json) also live here,
and their keys are vault-relative on purpose: an absolute key such as
/home/alice/obsidian/memo/03-Notes/x.md stops matching as soon as the vault
is synced to a machine with a different home directory, so every note looks
new and gets reprocessed (and re-billed) there.
"""
import os
from pathlib import Path


def resolve_vault() -> Path:
    """Return the resolved, absolute Path to the Obsidian vault."""
    raw = (
        os.environ.get("OBSIDIAN_VAULT_DIR")
        or os.environ.get("SECOND_BRAIN_VAULT")
        or "~/obsidian/memo"
    )
    return Path(raw).expanduser().resolve()


def state_key(path) -> str:
    """Return the vault-relative state key for a file (absolute if outside)."""
    p = Path(path)
    vault = resolve_vault()
    try:
        return str(p.resolve().relative_to(vault))
    except (ValueError, OSError):
        return str(p)


def normalize_state_keys(state: dict) -> dict:
    """Rewrite legacy absolute state keys to vault-relative ones.

    Older versions keyed state by absolute path. Migrating on load keeps an
    existing sync history intact instead of reprocessing every note once.
    """
    vault = resolve_vault()
    normalized = {}
    for key, value in state.items():
        if Path(key).is_absolute():
            try:
                key = str(Path(key).resolve().relative_to(vault))
            except (ValueError, OSError):
                pass
        normalized[key] = value
    return normalized
