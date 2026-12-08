#!/usr/bin/env bash
# ============================================================================
# Hermes Agent — Second Brain Edition (One-Line Web Installer)
# ============================================================================
# Usage:
#   Linux / macOS / WSL:
#     curl -fsSL https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.sh | bash
#   Windows (PowerShell, no WSL):
#     irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex
#   Windows on another drive:
#     powershell -ExecutionPolicy Bypass -File .\install-secondbrain.ps1 -HermesHome 'D:\Hermes'
# ============================================================================

set -e

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# POSIX data dir. On Linux/macOS/WSL this is byte-identical to
# sb_platform.sh's sb_hermes_home(); the Windows branch of that helper
# (%LOCALAPPDATA%\hermes) is unreachable here on purpose -- the MINGW/MSYS
# guard below refuses to run before anything is cloned, so there is no second
# resolution order to drift out of sync with the PowerShell installer.
TARGET_DIR="${HERMES_HOME:-$HOME/.hermes}/hermes-agent"
REPO_URL="https://github.com/ahlfs/hermes-agent.git"

echo ""
echo -e "${CYAN}╔═════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║     🧠 Hermes Agent — Second Brain Edition Quick Setup          ║${NC}"
echo -e "${CYAN}╚═════════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Windows: refuse before cloning, not halfway through. The bash wizard runs
# setup-hermes.sh (POSIX-only), so continuing here leaves a half-installed
# checkout and no venv -- the exact state that makes people conclude Windows
# needs WSL. PowerShell is the supported path and the only one that can
# provision Git Bash itself.
case "$(uname -s 2>/dev/null || echo unknown)" in
    MINGW*|MSYS*|CYGWIN*)
        echo -e "${YELLOW}✗${NC} Skrip ini untuk Linux/macOS/WSL — Windows punya installer sendiri."
        echo ""
        echo "   Jalankan di PowerShell (tidak perlu WSL):"
        echo ""
        echo "     irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex"
        echo ""
        echo "   Mau data & kode di drive lain (mis. D:)? Unduh dulu, lalu:"
        echo ""
        echo "     powershell -ExecutionPolicy Bypass -File .\\install-secondbrain.ps1 -HermesHome 'D:\\Hermes'"
        echo ""
        exit 1
        ;;
esac

# Ensure git is available
if ! command -v git >/dev/null 2>&1; then
    echo -e "${YELLOW}→${NC} git tidak ditemukan. Mencoba memasang git..."
    if command -v brew >/dev/null 2>&1; then
        brew install git curl
    elif [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1; then
        SUDO_CMD=""
        [ "$(id -u)" -ne 0 ] && SUDO_CMD="sudo"
        if command -v apt-get >/dev/null 2>&1; then
            $SUDO_CMD apt-get update && $SUDO_CMD apt-get install -y git curl
        elif command -v dnf >/dev/null 2>&1; then
            $SUDO_CMD dnf install -y git curl
        elif command -v pacman >/dev/null 2>&1; then
            $SUDO_CMD pacman -S --noconfirm git curl
        fi
    else
        echo -e "${RED}✗${NC} Silakan pasang 'git' dan 'curl' terlebih dahulu di sistem Anda."
        exit 1
    fi
fi

# Clone or update repo
mkdir -p "${HERMES_HOME:-$HOME/.hermes}"
if [ -d "$TARGET_DIR/.git" ]; then
    echo -e "${CYAN}→${NC} Folder repositori sudah ada di $TARGET_DIR. Memperbarui..."
    cd "$TARGET_DIR"
    git remote set-url origin "$REPO_URL" 2>/dev/null || true
    git fetch origin
    git checkout -B main origin/main
else
    echo -e "${CYAN}→${NC} Mengunduh Hermes Second Brain Edition ke $TARGET_DIR..."
    git clone "$REPO_URL" "$TARGET_DIR"
    cd "$TARGET_DIR"
fi

# Execute all-in-one setup wizard
chmod +x ./setup-secondbrain.sh ./setup-hermes.sh 2>/dev/null || true
exec ./setup-secondbrain.sh "$@"
