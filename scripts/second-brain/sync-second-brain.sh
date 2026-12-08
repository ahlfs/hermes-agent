#!/usr/bin/env bash
# AI Second Brain — sync automation (Hermes Agent edition).
#
# Passes, in order:
#   1. transcribe audio        -> 03-Notes/Transcripts/
#   2. parse documents         -> 03-Notes/Extracted-Docs/
#   3. consolidate to memory   -> Hermes MEMORY.md/USER.md (read every session)
#   4. build the wiki          -> 04-Wiki/ (interlinked entity/concept pages)
#   4.5 lint the wiki          -> 04-Wiki/lint-report.md
#
# Run this whenever new raw files land in the vault's 01-Audio/ or
# 02-Documents/ (default vault: ~/obsidian/memo).
#
# This script is owned by hermes-agent (the Absolute Owner of Second Brain).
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

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Shared platform helpers (venv layout, hermes launcher, .env parsing).
# shellcheck source=./sb_platform.sh
. "$SCRIPT_DIR/sb_platform.sh"

# ── Pre-flight checks ───────────────────────────────────────────────────
info "Checking prerequisites..."
if sb_is_windows; then
  info "Platform: Windows ($SB_UNAME) — using Git Bash paths"
fi

# Check: git installed
if ! command -v git >/dev/null 2>&1; then
  error "'git' not found. Please install it first:"
  sb_missing_tool_hints git
  exit 1
fi

# Check: ffmpeg installed (needed for audio transcription)
if ! command -v ffmpeg >/dev/null 2>&1; then
  warn "'ffmpeg' not found on PATH. Pass 1 (audio transcription) may still work —"
  warn "faster-whisper pulls PyAV, which bundles its own FFmpeg binaries."
  sb_missing_tool_hints ffmpeg | sed 's/^/  /' >&2
fi

# Check: tesseract installed (needed for OCR)
if ! command -v tesseract >/dev/null 2>&1; then
  warn "'tesseract' not found. Pass 2 (image OCR) may be limited."
  sb_missing_tool_hints tesseract | sed 's/^/  /' >&2
fi

# Load env from $HERMES_HOME/.env if present
HERMES_ENV="$(sb_hermes_home)/.env"
if [ -f "$HERMES_ENV" ]; then
  sb_load_env "$HERMES_ENV" || true
else
  warn "$HERMES_ENV not found. Using default values."
  warn "Create a .env file with OBSIDIAN_VAULT_DIR for best results."
fi

# Harmonize env vars: OBSIDIAN_VAULT_DIR is canonical (from PRD),
# SECOND_BRAIN_VAULT is legacy fallback.
if [ -z "${OBSIDIAN_VAULT_DIR:-}" ]; then
  OBSIDIAN_VAULT_DIR="${SECOND_BRAIN_VAULT:-$(sb_default_vault)}"
  export OBSIDIAN_VAULT_DIR
  warn "OBSIDIAN_VAULT_DIR not set. Using default: $OBSIDIAN_VAULT_DIR"
fi
# Windows .env files may carry backslashes; normalize so bash and native
# Python agree on the same directory.
OBSIDIAN_VAULT_DIR="$(sb_norm_path "$OBSIDIAN_VAULT_DIR")"
export OBSIDIAN_VAULT_DIR
# Also set SECOND_BRAIN_VAULT for backward compat with any external tool
export SECOND_BRAIN_VAULT="$OBSIDIAN_VAULT_DIR"

# Find Python — prefer the second-brain venv (bin/python or Scripts/python.exe),
# fall back to the interpreter on PATH.
if ! VENV_PYTHON="$(sb_venv_python)"; then
  error "Second-brain venv not found. Please run setup first:"
  echo "  cd $(sb_hermes_home)/hermes-agent"
  if sb_is_windows; then
    echo "  powershell -ExecutionPolicy Bypass -File .\\setup-secondbrain.ps1"
    echo "  (or in Git Bash: bash scripts/second-brain/setup-venv.sh)"
  else
    echo "  bash scripts/second-brain/setup-venv.sh"
  fi
  exit 1
fi

# Locate the hermes CLI. Cron and `ssh host 'bash script'` start with a PATH
# that excludes ~/.local/bin, so `command -v hermes` fails there even though the
# install is healthy — which used to skip passes 3 and 4 silently. Resolve the
# binary once, export it as HERMES_BIN, and put its directory on PATH so the
# Python passes use the same install. sb_hermes_bin also covers the Windows
# layout (venv\Scripts\hermes.exe, %LOCALAPPDATA%\hermes\bin).
if [ -z "${HERMES_BIN:-}" ]; then
  HERMES_BIN="$(sb_hermes_bin || true)"
fi
if [ -n "${HERMES_BIN:-}" ] && [ -x "${HERMES_BIN:-}" ]; then
  export HERMES_BIN
  export PATH="$(dirname "$HERMES_BIN"):$PATH"
else
  HERMES_BIN=""
fi

success "All prerequisites met."
info "Vault: $OBSIDIAN_VAULT_DIR"
info "Python: $VENV_PYTHON"
if [ -n "$HERMES_BIN" ]; then
  info "Hermes CLI: $HERMES_BIN"
else
  warn "Hermes CLI not found (PATH, ~/.local/bin, repo venv). Passes 3 and 4 will be skipped."
  warn "Fix: set HERMES_BIN=/path/to/hermes, or run the setup script to restore the symlink."
fi

# Passes 3 and 4 shell out to `hermes -z`, which needs an inference provider.
# Without one every call exits 1 and the passes look broken instead of unconfigured.
if [ -n "$HERMES_BIN" ]; then
  HAS_API_KEY=false
  if [ -f "$HERMES_ENV" ] && grep -qE '^[A-Z0-9_]*API_KEY=.+' "$HERMES_ENV" 2>/dev/null; then
    HAS_API_KEY=true
  fi
  if [ ! -f "$(sb_hermes_home)/config.yaml" ] && [ "$HAS_API_KEY" = false ]; then
    warn "No inference provider configured: $HERMES_ENV and config.yaml are both missing an API key."
    warn "Passes 3 and 4 will fail until you run: hermes model"
  fi
fi
echo

# Auto-initialize Second Brain folder structure
mkdir -p "$OBSIDIAN_VAULT_DIR/01-Audio"
mkdir -p "$OBSIDIAN_VAULT_DIR/02-Documents"
mkdir -p "$OBSIDIAN_VAULT_DIR/03-Notes/Transcripts"
mkdir -p "$OBSIDIAN_VAULT_DIR/03-Notes/Extracted-Docs"
mkdir -p "$OBSIDIAN_VAULT_DIR/04-Wiki"
mkdir -p "$OBSIDIAN_VAULT_DIR/05-Projects"
mkdir -p "$OBSIDIAN_VAULT_DIR/06-Tasks"
mkdir -p "$OBSIDIAN_VAULT_DIR/07-Daily"

SCHEMA_FILE="$OBSIDIAN_VAULT_DIR/WIKI_SCHEMA.md"
if [ ! -f "$SCHEMA_FILE" ]; then
  info "Copying default WIKI_SCHEMA.md to vault..."
  if [ -f "$SCRIPT_DIR/templates/WIKI_SCHEMA.md" ]; then
    cp "$SCRIPT_DIR/templates/WIKI_SCHEMA.md" "$SCHEMA_FILE"
  fi
fi

echo
info "== Pass 0: git auto-pull =="
cd "$OBSIDIAN_VAULT_DIR"
GH_USER="${GITHUB_USERNAME:-}"
GH_REPO="${GITHUB_REPO_SECONDBRAIN:-second-brain}"

if [ -n "$GH_USER" ]; then
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    REMOTE_URL="git@github.com:${GH_USER}/${GH_REPO}.git"
    info "Vault is not a git repo. Attempting to clone from GitHub..."
    
    TEMP_CLONE="/tmp/hermes-vault-clone-$$"
    if git clone "$REMOTE_URL" "$TEMP_CLONE" 2>&1; then
      mv "$TEMP_CLONE/.git" "$OBSIDIAN_VAULT_DIR/.git"
      rm -rf "$TEMP_CLONE"
      git checkout main -- . 2>/dev/null || true
      success "Cloned existing repo from GitHub (history preserved)."
    else
      rm -rf "$TEMP_CLONE"
      info "Remote repo not found. Initializing fresh Git repository..."
      git init
      git branch -M main
      if ! git remote get-url origin >/dev/null 2>&1; then
        git remote add origin "$REMOTE_URL"
      fi
    fi
  else
    if ! git remote get-url origin >/dev/null 2>&1; then
      REMOTE_URL="git@github.com:${GH_USER}/${GH_REPO}.git"
      info "Adding remote origin: $REMOTE_URL"
      git remote add origin "$REMOTE_URL"
    fi
  fi

  # ── Robust git helpers ───────────────────────────────────────────────
  safe_git_pull() {
    # Clean up stale rebase state that blocks future pulls
    if [ -d ".git/rebase-merge" ] || [ -d ".git/rebase-apply" ]; then
      warn "Found stale rebase state. Cleaning up..."
      git rebase --abort 2>/dev/null || true
      rm -rf .git/rebase-merge .git/rebase-apply 2>/dev/null || true
    fi

    info "Pulling latest changes from GitHub..."
    if git pull origin main --rebase --autostash 2>&1; then
      return 0
    else
      warn "Pull with rebase failed. Trying merge strategy (accept remote on conflict)..."
      git rebase --abort 2>/dev/null || true
      rm -rf .git/rebase-merge .git/rebase-apply 2>/dev/null || true
      if git pull origin main --no-rebase -X theirs 2>&1; then
        return 0
      else
        warn "Pull failed completely. Will attempt push anyway."
        return 1
      fi
    fi
  }

  safe_git_push() {
    info "Pushing to GitHub..."
    local push_output
    if push_output=$(git push origin main 2>&1); then
      return 0
    else
      if echo "$push_output" | grep -q "non-fast-forward\\|rejected"; then
        warn "Push rejected (non-fast-forward). Pulling and retrying..."
        safe_git_pull
        if git push origin main 2>&1; then
          return 0
        fi
      fi
      warn "Push failed: $push_output"
      return 1
    fi
  }

  # Ensure we have the latest cloud data BEFORE we generate local schemas or run passes
  safe_git_pull || warn "Pull failed (maybe empty repo or conflict). Continuing anyway."
else
  info "GITHUB_USERNAME not set in .env — skipping cloud sync."
fi

echo
info "== Pass 1: audio transcription =="
"$VENV_PYTHON" "$SCRIPT_DIR/ingest_audio.py" || warn "Pass 1 failed. Check if 'ffmpeg' is installed."

echo
info "== Pass 2: document parsing =="
"$VENV_PYTHON" "$SCRIPT_DIR/ingest_docs.py" || warn "Pass 2 failed. Check if 'tesseract' is installed."

echo
info "== Pass 3: memory consolidation =="
if [ -n "$HERMES_BIN" ]; then
  "$VENV_PYTHON" "$SCRIPT_DIR/consolidate_memory.py" || warn "Pass 3 failed."
else
  warn "hermes CLI not found — skipping memory consolidation (set HERMES_BIN=/path/to/hermes)."
fi

echo
info "== Pass 4: wiki ingest =="
if [ -n "$HERMES_BIN" ]; then
  "$VENV_PYTHON" "$SCRIPT_DIR/wiki_ingest.py" || warn "Pass 4 failed."
else
  warn "hermes CLI not found — skipping wiki ingest (set HERMES_BIN=/path/to/hermes)."
fi

echo
info "== Pass 4.5: wiki lint =="
"$VENV_PYTHON" "$SCRIPT_DIR/wiki_lint.py" --no-llm --save-report || true

echo
info "== Pass 4.6: wiki digest =="
"$VENV_PYTHON" "$SCRIPT_DIR/generate_wiki_digest.py" || true

# cleanup moved to after git push (Pass 7) to ensure backup exists

echo
info "== Pass 6: git push =="
cd "$OBSIDIAN_VAULT_DIR"

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # Ensure git author identity is set so commits don't fail
  if ! git config user.name >/dev/null; then
    git config user.name "Hermes Agent"
    git config user.email "hermes@secondbrain.local"
  fi

  git add -A
  if git diff --cached --quiet; then
    info "No local changes to commit."
    HAS_CHANGES=false
  else
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M')
    git commit -m "knowledge-sync: $TIMESTAMP"
    HAS_CHANGES=true
  fi

  if [ -n "${GITHUB_USERNAME:-}" ]; then
    if [ "$HAS_CHANGES" = true ] || [ $(git rev-list HEAD...origin/main --count 2>/dev/null || echo 0) -gt 0 ]; then
      if safe_git_push; then
        success "Knowledge successfully synced with GitHub!"
      else
        warn "Push failed. Possible causes:"
        warn "  1. SSH key not configured (run: ssh-keygen -t ed25519)"
        warn "  2. Repository '${GITHUB_REPO_SECONDBRAIN:-second-brain}' does not exist on GitHub"
        warn "  3. No internet connection"
      fi
    else
      info "Vault is already up to date with remote."
    fi
  fi
fi

echo
success "Second brain sync complete."

echo
info "== Pass 7: cleanup source notes and raw files =="
info "(runs after git push to ensure cloud backup exists)"
"$VENV_PYTHON" "$SCRIPT_DIR/cleanup_sources.py" || true

echo
success "All passes complete!"
