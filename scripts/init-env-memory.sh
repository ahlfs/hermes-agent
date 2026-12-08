#!/usr/bin/env bash
# Inject the detected OS environment (tools, elevation, workspace) into the
# agent's MEMORY.md, between the ENVIRONMENT_START/END markers.
#
# Runs on Linux, macOS and Windows (Git Bash). Called by setup-venv.sh and by
# the PowerShell wizard (which does the same replacement natively).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MEMORY_FILE="${1:-$HOME/.hermes/memories/MEMORY.md}"

# shellcheck source=./second-brain/sb_platform.sh
. "$SCRIPT_DIR/second-brain/sb_platform.sh"

if [ ! -f "$MEMORY_FILE" ]; then
    echo "Error: $MEMORY_FILE not found."
    exit 1
fi

echo "Gathering system environment info..."

# ── OS info ───────────────────────────────────────────────────────────────
if sb_is_windows; then
    OS_RAW="$(cmd //c ver 2>/dev/null | tr -d '\r' | sed 's/^[[:space:]]*//' || true)"
    [ -z "$OS_RAW" ] && OS_RAW="Windows ($SB_UNAME)"
    OS_INFO="$OS_RAW ($(uname -m 2>/dev/null || echo unknown))"
elif [ -f "/etc/os-release" ]; then
    PRETTY_NAME="$(grep '^PRETTY_NAME' /etc/os-release | cut -d= -f2 | tr -d '"')"
    OS_INFO="$PRETTY_NAME ($(uname -m))"
else
    OS_INFO="$(uname -a)"
fi

# ── Tool checks ───────────────────────────────────────────────────────────
# `python3` does not exist on Windows; `python` is the name that does.
if sb_is_windows; then
    TOOL_LIST="git node npm pnpm python uv docker ffmpeg tesseract"
else
    TOOL_LIST="docker php composer node npm pnpm python3 uv git"
fi

TOOLS_BLOCK=""
MISSING_TOOLS=""
for tool in $TOOL_LIST; do
    if command -v "$tool" >/dev/null 2>&1; then
        TOOLS_BLOCK+="- $tool is installed"$'\n'
    else
        TOOLS_BLOCK+="- $tool is NOT installed"$'\n'
        MISSING_TOOLS+="$tool "
    fi
done

# ── Elevation status ──────────────────────────────────────────────────────
if sb_is_windows; then
    # `sudo` does not exist on native Windows; elevation is per-shell.
    PRIV_STATUS="Shell privilege model: Windows — commands run as the current user; Administrator rights require an elevated terminal (no sudo)."
else
    if sudo -n true 2>/dev/null; then
        PRIV_STATUS="User has passwordless sudo."
    else
        PRIV_STATUS="User does NOT have passwordless sudo (requires password)."
    fi
fi

# ── Compose the block ─────────────────────────────────────────────────────
BLOCK_FILE="$(mktemp)"
trap 'rm -f "$BLOCK_FILE"' EXIT

{
    printf 'Workspace environment (%s/workspace, %s):\n' "$HOME" "$OS_INFO"
    printf '%s' "$TOOLS_BLOCK"
    printf '%s\n' "$PRIV_STATUS"
    if sb_is_windows; then
        printf '%s\n' '*(Note for agent: Do not assume tools are available if marked as NOT installed. This is a native Windows host: paths use forward slashes (C:/...), package installs use winget (not apt), and .sh pipeline scripts run through Git Bash.)*'
    else
        printf '%s\n' '*(Note for agent: Do not assume tools are available if marked with NOT installed. If sudo requires password, do not run sudo commands directly — ask the user to run them or confirm before attempting.)*'
    fi
} > "$BLOCK_FILE"

# ── Replace content between the markers ───────────────────────────────────
if grep -q "ENVIRONMENT_START" "$MEMORY_FILE"; then
    awk -v block_file="$BLOCK_FILE" '
      /<!-- ENVIRONMENT_START -->/ {
        print
        while ((getline line < block_file) > 0) print line
        close(block_file)
        in_block = 1
        next
      }
      /<!-- ENVIRONMENT_END -->/ { in_block = 0; print; next }
      !in_block { print }
    ' "$MEMORY_FILE" > "${MEMORY_FILE}.tmp" && mv "${MEMORY_FILE}.tmp" "$MEMORY_FILE"
else
    # Older MEMORY.md without markers: append a fresh section instead of
    # silently doing nothing (the previous behaviour left the block unwritten).
    {
        printf '\n## Workspace Environment\n<!-- ENVIRONMENT_START -->\n'
        cat "$BLOCK_FILE"
        printf '<!-- ENVIRONMENT_END -->\n'
    } >> "$MEMORY_FILE"
fi

echo "Memory updated successfully!"
