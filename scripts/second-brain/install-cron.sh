#!/usr/bin/env bash
# Install scheduled jobs using Hermes cron (not Linux crontab).
# This ensures all jobs are visible in `hermes cron list` and the dashboard.

set -euo pipefail

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

info()    { echo -e "${CYAN}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# Get absolute path to the scripts
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Shared platform helpers (venv layout, hermes launcher, .env parsing).
# shellcheck source=./sb_platform.sh
. "$SCRIPT_DIR/sb_platform.sh"

SYNC_SCRIPT="$SCRIPT_DIR/sync-second-brain.sh"
SKILLS_SCRIPT="$SCRIPT_DIR/sync-skills.sh"
REFLECTION_SCRIPT="$SCRIPT_DIR/daily-reflection.sh"

if sb_is_windows; then
  info "Platform: Windows ($SB_UNAME) via Git Bash"
fi

# Find hermes binary (cron has no shell rc, so fall back to the install paths).
# HERMES_BIN is authoritative when set; sb_hermes_bin adds the Windows install
# locations (venv\Scripts\hermes.exe, %LOCALAPPDATA%\hermes\bin) on top of the
# POSIX ones.
HERMES_BIN="${HERMES_BIN:-$(sb_hermes_bin || true)}"
if [ ! -x "${HERMES_BIN:-}" ]; then
  error "hermes binary not found. Set HERMES_BIN=/path/to/hermes and retry."
  exit 1
fi
export HERMES_BIN
info "Using hermes: $HERMES_BIN"

# .sh jobs are launched by the scheduler through bash (cron/scheduler_script.py).
# On Windows that means Git Bash must be discoverable from the *gateway*
# process, not just from this terminal.
if ! command -v bash >/dev/null 2>&1; then
  if sb_is_windows; then
    error "bash not found. Hermes runs .sh cron jobs through Git Bash."
    error "Install Git for Windows: winget install --id Git.Git"
    exit 1
  fi
  warn "bash not found on PATH — the scheduler may fail to launch these jobs."
fi

info "Setting up Hermes Cron Jobs..."

# Hermes cron requires scripts to be in $HERMES_HOME/scripts/
# Create tiny wrapper scripts that call the real ones (avoids duplicates)
HERMES_SCRIPTS_DIR="$(sb_hermes_home)/scripts"
mkdir -p "$HERMES_SCRIPTS_DIR"

for script in "$SYNC_SCRIPT" "$SKILLS_SCRIPT" "$REFLECTION_SCRIPT"; do
  if [ -f "$script" ]; then
    basename_script="$(basename "$script")"
    rm -f "$HERMES_SCRIPTS_DIR/$basename_script"
    cat > "$HERMES_SCRIPTS_DIR/$basename_script" <<WRAPPER
#!/usr/bin/env bash
exec bash "$script" "\$@"
WRAPPER
    chmod +x "$HERMES_SCRIPTS_DIR/$basename_script"
  fi
done
info "Created wrapper scripts in $HERMES_SCRIPTS_DIR"

# Remove existing hermes cron jobs with matching names (to avoid duplicates).
# Parsing is plain awk: job ids precede `Name:` in the listing, and grep -oP
# (PCRE) is unavailable in Git Bash's grep.
CRON_LIST=$("$HERMES_BIN" cron list 2>/dev/null || true)
for job_name in "second-brain-sync" "skills-sync" "daily-reflection"; do
  # Parse job IDs from the multi-line output format:
  #   <id> [active]
  #     Name:      <name>
  matched_ids=$(printf '%s\n' "$CRON_LIST" | awk -v want="$job_name" '
    {
      if ($0 ~ /^[[:space:]]*Name:/) {
        name = $0
        sub(/^[[:space:]]*Name:[[:space:]]*/, "", name)
        sub(/[[:space:]]+$/, "", name)
        if (name == want) {
          id = prev
          sub(/^[[:space:]]+/, "", id)
          sub(/[[:space:]].*/, "", id)
          if (id ~ /^[0-9a-f]+$/) print id
        }
      }
      prev = $0
    }
  ')
  if [ -n "$matched_ids" ]; then
    for job_id in $matched_ids; do
      if "$HERMES_BIN" cron remove "$job_id" 2>/dev/null; then
        warn "Removed existing job: $job_name ($job_id)"
      fi
    done
  fi
done

echo

# 1. Second Brain Sync — every 12 hours
if [ -f "$SYNC_SCRIPT" ]; then
  info "Creating: Second Brain Sync (every 12 hours)..."
  "$HERMES_BIN" cron create \
    --name "second-brain-sync" \
    --script "sync-second-brain.sh" \
    --no-agent \
    "0 */12 * * *" \
    "Sync Second Brain: transcribe, parse, wiki ingest, and push to GitHub"
  success "Second Brain Sync scheduled every 12 hours!"
else
  warn "sync-second-brain.sh not found — skipping."
fi

echo

# 2. Skills Sync — every day at midnight
if [ -f "$SKILLS_SCRIPT" ]; then
  info "Creating: Skills Sync (daily at midnight)..."
  "$HERMES_BIN" cron create \
    --name "skills-sync" \
    --script "sync-skills.sh" \
    --no-agent \
    "0 0 * * *" \
    "Sync Hermes skills folder with GitHub"
  success "Skills Sync scheduled daily at midnight!"
else
  warn "sync-skills.sh not found — skipping."
fi

echo

# 3. Daily Reflection — every day at 00:05
if [ -f "$REFLECTION_SCRIPT" ]; then
  info "Creating: Daily Reflection (daily at 00:05)..."
  "$HERMES_BIN" cron create \
    --name "daily-reflection" \
    --script "daily-reflection.sh" \
    --no-agent \
    "5 0 * * *" \
    "Generate daily reflection and journal entry"
  success "Daily Reflection scheduled daily at 00:05!"
else
  warn "daily-reflection.sh not found — skipping."
fi

echo
success "All cron jobs installed! View them with: hermes cron list"
if sb_is_windows; then
  info "Jobs run inside the Hermes gateway. Start it with: hermes gateway"
  info "(The Windows installer also registers a Hermes_Gateway Scheduled Task.)"
fi
