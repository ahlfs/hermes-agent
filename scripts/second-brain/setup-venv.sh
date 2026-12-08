#!/usr/bin/env bash
# Setup the isolated Python venv for Second Brain scripts.
# Run once after cloning hermes-agent:
#   bash scripts/second-brain/setup-venv.sh
set -euo pipefail

# ── Colors ───────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info()    { echo -e "${CYAN}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

VENV_DIR=""  # resolved after sb_platform.sh is sourced (HERMES_HOME-aware)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REQ_FILE="$SCRIPT_DIR/requirements-second-brain.txt"

# Shared platform helpers (venv layout, hermes launcher, .env parsing).
# shellcheck source=./sb_platform.sh
. "$SCRIPT_DIR/sb_platform.sh"

VENV_DIR="$(sb_hermes_home)/venv-second-brain"

if sb_is_windows; then
  info "Platform: Windows ($SB_UNAME) via Git Bash — a native PowerShell wizard is also available:"
  info "  powershell -ExecutionPolicy Bypass -File .\\setup-secondbrain.ps1"
fi

# ── Pre-flight checks ───────────────────────────────────────────────────
if [ "$(id -u 2>/dev/null || echo 1000)" -eq 0 ] && ! sb_is_windows; then
  warn "You are executing this setup script as ROOT."
  warn "It is highly recommended to run Hermes Agent and Second Brain under a dedicated non-root user with sudo privileges."
  read -r -p "Do you want to continue running as root anyway? (y/N): " confirm || confirm="N"
  if [[ ! "$confirm" =~ ^[yY]([eE][sS])?$ ]]; then
    error "Setup cancelled. Please re-run under a regular user."
    exit 1
  fi
fi

info "Checking prerequisites..."

# Check and clean up stale update locks if previous install was interrupted.
# pgrep is absent from Git Bash — without the guard below, a missing pgrep
# makes the `!` test succeed and the lock gets deleted under a live update.
for lock_candidate in "$(sb_hermes_home)/.hermes-update-in-progress.lock" "$(sb_hermes_home)/.hermes-update-in-progress"; do
  if [ -f "$lock_candidate" ]; then
    if ! command -v pgrep >/dev/null 2>&1 \
       || ! pgrep -f "source_completion|hermes update" >/dev/null 2>&1; then
      warn "Found stale update lock ($lock_candidate) without active process. Removing it..."
      rm -f "$lock_candidate"
    fi
  fi
done

# Check: git installed
if ! command -v git >/dev/null 2>&1; then
  error "'git' not found. Please install it first:"
  sb_missing_tool_hints git
  exit 1
fi

# Check: uv (preferred) or a base Python for `-m venv`
HAS_UV=false
HAS_PYTHON3=false
UV_CMD=""
BASE_PYTHON=""

if command -v uv >/dev/null 2>&1; then
  HAS_UV=true
  UV_CMD="uv"
elif [ -x "$HOME/.local/bin/uv" ]; then
  HAS_UV=true
  UV_CMD="$HOME/.local/bin/uv"
elif [ -x "$HOME/.hermes/bin/uv" ]; then
  HAS_UV=true
  UV_CMD="$HOME/.hermes/bin/uv"
elif [ -x "$(sb_hermes_home)/bin/uv" ]; then
  HAS_UV=true
  UV_CMD="$(sb_hermes_home)/bin/uv"
elif [ -x "$(sb_hermes_home)/bin/uv.exe" ]; then
  HAS_UV=true
  UV_CMD="$(sb_hermes_home)/bin/uv.exe"
elif [ -x "${LOCALAPPDATA:-$HOME/AppData/Local}/hermes/bin/uv.exe" ]; then
  HAS_UV=true
  UV_CMD="${LOCALAPPDATA:-$HOME/AppData/Local}/hermes/bin/uv.exe"
elif [ -x "$HOME/.cargo/bin/uv" ]; then
  HAS_UV=true
  UV_CMD="$HOME/.cargo/bin/uv"
fi

# Base interpreter for `python -m venv`. Windows ships python.exe (and the
# `py` launcher) but usually has no python3.exe.
for candidate in python3 python; do
  if command -v "$candidate" >/dev/null 2>&1; then
    HAS_PYTHON3=true
    BASE_PYTHON="$candidate"
    break
  fi
done
if [ "$HAS_PYTHON3" = false ] && command -v py >/dev/null 2>&1; then
  HAS_PYTHON3=true
  BASE_PYTHON="py -3"
fi

if [ "$HAS_UV" = false ] && [ "$HAS_PYTHON3" = false ]; then
  error "Neither 'uv' nor a base Python was found. At least one must be installed."
  sb_missing_tool_hints python
  exit 1
fi

# Check: requirements file exists
if [ ! -f "$REQ_FILE" ]; then
  error "Requirements file not found: $REQ_FILE"
  error "Make sure you are running this script from the hermes-agent directory."
  exit 1
fi

success "All prerequisites met."
echo

# ── Create venv ──────────────────────────────────────────────────────────
info "Creating virtual environment at $VENV_DIR..."

if [ "$HAS_UV" = true ]; then
  info "Using 'uv' (faster)..."
  "$UV_CMD" venv "$VENV_DIR"
  "$UV_CMD" pip install -r "$REQ_FILE" --python "$VENV_DIR"
else
  info "Using '$BASE_PYTHON -m venv'..."
  # shellcheck disable=SC2086  # BASE_PYTHON may be "py -3"
  if ! $BASE_PYTHON -m venv "$VENV_DIR" 2>/dev/null; then
    error "Failed to create venv using $BASE_PYTHON."
    if sb_is_windows; then
      error "Install Python 3.10+ (winget install --id Python.Python.3.12) or uv, then re-run."
    else
      error "You are likely missing the python3-venv package: sudo apt install python3-venv"
    fi
    rm -rf "$VENV_DIR"
    exit 1
  fi

  # Venv layout: Scripts/ on Windows, bin/ everywhere else.
  VENV_PIP=""
  for pip_candidate in "$VENV_DIR/Scripts/pip.exe" "$VENV_DIR/bin/pip" "$VENV_DIR/Scripts/pip3.exe" "$VENV_DIR/bin/pip3"; do
    if [ -x "$pip_candidate" ]; then VENV_PIP="$pip_candidate"; break; fi
  done
  if [ -z "$VENV_PIP" ]; then
    error "pip is not available inside the venv. Try installing python3-venv or using uv."
    rm -rf "$VENV_DIR"
    exit 1
  fi
  "$VENV_PIP" install --upgrade pip -q
  "$VENV_PIP" install -r "$REQ_FILE"
fi

echo "[OK] Dependencies installed successfully."

echo
echo "[INFO] Initializing Second Brain templates..."
TEMPLATES_DIR="$SCRIPT_DIR/templates"
HERMES_MEMORIES_DIR="$(sb_hermes_home)/memories"

if [ -d "$TEMPLATES_DIR" ]; then
  mkdir -p "$HERMES_MEMORIES_DIR"

  if [ -f "$HERMES_MEMORIES_DIR/MEMORY.md" ]; then
    echo "[INFO] Backing up existing MEMORY.md..."
    mv "$HERMES_MEMORIES_DIR/MEMORY.md" "$HERMES_MEMORIES_DIR/MEMORY.md.backup"
  fi
  echo "[INFO] Overwriting $HERMES_MEMORIES_DIR/MEMORY.md with template..."
  cp "$TEMPLATES_DIR/MEMORY.md" "$HERMES_MEMORIES_DIR/MEMORY.md"

  if [ -f "$HERMES_MEMORIES_DIR/USER.md" ]; then
    echo "[INFO] Backing up existing USER.md..."
    mv "$HERMES_MEMORIES_DIR/USER.md" "$HERMES_MEMORIES_DIR/USER.md.backup"
  fi
  echo "[INFO] Overwriting $HERMES_MEMORIES_DIR/USER.md with template..."
  cp "$TEMPLATES_DIR/USER.md" "$HERMES_MEMORIES_DIR/USER.md"

  HERMES_ROOT_DIR="$(sb_hermes_home)"
  if [ -f "$TEMPLATES_DIR/SOUL.md" ]; then
    if [ -f "$HERMES_ROOT_DIR/SOUL.md" ]; then
      echo "[INFO] Backing up existing SOUL.md..."
      mv "$HERMES_ROOT_DIR/SOUL.md" "$HERMES_ROOT_DIR/SOUL.md.backup"
    fi
    echo "[INFO] Overwriting $HERMES_ROOT_DIR/SOUL.md with template..."
    cp "$TEMPLATES_DIR/SOUL.md" "$HERMES_ROOT_DIR/SOUL.md"
  fi

  # Inject dynamic OS environment into the fresh MEMORY.md
  if [ -f "$SCRIPT_DIR/../init-env-memory.sh" ]; then
    chmod +x "$SCRIPT_DIR/../init-env-memory.sh"
    echo "[INFO] Initializing dynamic OS environment in MEMORY.md..."
    "$SCRIPT_DIR/../init-env-memory.sh" > /dev/null
  fi
fi

# ── Auto-configure Vault & Directory Structure ───────────────────────────
HERMES_ENV="$(sb_hermes_home)/.env"
DEFAULT_VAULT="$(sb_default_vault)"
mkdir -p "$(sb_hermes_home)"

if [ -f "$HERMES_ENV" ]; then
  if ! grep -q "OBSIDIAN_VAULT_DIR" "$HERMES_ENV"; then
    echo "" >> "$HERMES_ENV"
    echo "# Second Brain Vault Directory" >> "$HERMES_ENV"
    echo "OBSIDIAN_VAULT_DIR=$DEFAULT_VAULT" >> "$HERMES_ENV"
    info "Configured OBSIDIAN_VAULT_DIR in $HERMES_ENV"
  fi
else
  cat > "$HERMES_ENV" <<EOF
# Second Brain Vault Directory
OBSIDIAN_VAULT_DIR=$DEFAULT_VAULT
EOF
  chmod 600 "$HERMES_ENV"
  info "Created $HERMES_ENV with default OBSIDIAN_VAULT_DIR"
fi

TARGET_VAULT_DIR="$(grep -m1 "^OBSIDIAN_VAULT_DIR=" "$HERMES_ENV" 2>/dev/null | cut -d'=' -f2- || true)"
TARGET_VAULT_DIR="${TARGET_VAULT_DIR%$'\r'}"
TARGET_VAULT_DIR="${TARGET_VAULT_DIR#\"}"; TARGET_VAULT_DIR="${TARGET_VAULT_DIR%\"}"
TARGET_VAULT_DIR="${TARGET_VAULT_DIR#\'}"; TARGET_VAULT_DIR="${TARGET_VAULT_DIR%\'}"
[ -z "$TARGET_VAULT_DIR" ] && TARGET_VAULT_DIR="$DEFAULT_VAULT"

# Git Bash writes /c/Users/... for $HOME, which native Windows Python cannot
# open. Rewrite the .env value once, in place, to C:/Users/... form.
if sb_is_windows && command -v cygpath >/dev/null 2>&1; then
  case "$TARGET_VAULT_DIR" in
    /*)
      CONVERTED_VAULT="$(cygpath -m "$TARGET_VAULT_DIR" 2>/dev/null || true)"
      if [ -n "$CONVERTED_VAULT" ]; then
        TMP_ENV="$(mktemp)"
        if awk -v new="$CONVERTED_VAULT" '
             /^OBSIDIAN_VAULT_DIR=/ && !done { print "OBSIDIAN_VAULT_DIR=" new; done=1; next }
             { print }
           ' "$HERMES_ENV" > "$TMP_ENV"; then
          mv "$TMP_ENV" "$HERMES_ENV"
          info "Rewrote OBSIDIAN_VAULT_DIR to native Windows form: $CONVERTED_VAULT"
          TARGET_VAULT_DIR="$CONVERTED_VAULT"
        else
          rm -f "$TMP_ENV"
        fi
      fi
      ;;
  esac
fi
TARGET_VAULT_DIR="$(sb_norm_path "$TARGET_VAULT_DIR")"
export OBSIDIAN_VAULT_DIR="$TARGET_VAULT_DIR"

info "Initializing Second Brain folder structure in $TARGET_VAULT_DIR..."
mkdir -p "$TARGET_VAULT_DIR/01-Audio"
mkdir -p "$TARGET_VAULT_DIR/02-Documents"
mkdir -p "$TARGET_VAULT_DIR/03-Notes/Transcripts"
mkdir -p "$TARGET_VAULT_DIR/03-Notes/Extracted-Docs"
mkdir -p "$TARGET_VAULT_DIR/04-Wiki"
mkdir -p "$TARGET_VAULT_DIR/05-Projects"
mkdir -p "$TARGET_VAULT_DIR/06-Tasks"
mkdir -p "$TARGET_VAULT_DIR/07-Daily"

if [ ! -f "$TARGET_VAULT_DIR/WIKI_SCHEMA.md" ] && [ -f "$TEMPLATES_DIR/WIKI_SCHEMA.md" ]; then
  cp "$TEMPLATES_DIR/WIKI_SCHEMA.md" "$TARGET_VAULT_DIR/WIKI_SCHEMA.md"
  info "Copied WIKI_SCHEMA.md to $TARGET_VAULT_DIR"
fi

echo
echo "[OK] Second Brain environment setup is complete!"
success "Venv successfully created at: $VENV_DIR"
VENV_PY_HINT="$(sb_venv_python 2>/dev/null || printf 'python')"
info "Test with: \"$VENV_PY_HINT\" -c 'import faster_whisper; print(\"OK\")'"
if sb_is_windows; then
  info "Scheduled jobs will use Git Bash for the .sh pipeline — verify: bash --version"
fi
