#!/usr/bin/env bash
# Shared platform helpers for the Second Brain shell scripts.
#
# Sourced, never executed:  . "$SCRIPT_DIR/sb_platform.sh"
#
# Why this file exists: the Second Brain pipeline runs on Linux, macOS and
# Windows (Git Bash / MSYS). The pieces that are NOT portable are the venv
# layout (bin/python vs Scripts/python.exe), the hermes launcher name
# (hermes vs hermes.exe) and the shape of keys in ~/.hermes/.env (Windows
# paths contain backslashes and often spaces). Everything that resolves those
# lives here, once, so the pipeline scripts stay OS-agnostic.

# ── Platform detection ────────────────────────────────────────────────────
SB_UNAME="$(uname -s 2>/dev/null || echo unknown)"
SB_IS_WINDOWS=false
case "$SB_UNAME" in
  MINGW*|MSYS*|CYGWIN*) SB_IS_WINDOWS=true ;;
esac

# sb_is_windows — 0 when running under Git Bash / MSYS / Cygwin.
sb_is_windows() {
  [ "$SB_IS_WINDOWS" = true ]
}

# sb_hermes_home — print the Hermes data dir (config.yaml, .env, memories/,
# scripts/, venv-second-brain).
#
# HERMES_HOME wins. The official Windows installer sets it to
# %LOCALAPPDATA%\hermes by default and to whatever the user passed as
# -HermesHome otherwise (e.g. D:\Hermes), so hardcoding $HOME/.hermes silently
# writes .env, memories and the vault path somewhere the agent never reads.
sb_hermes_home() {
  if [ -n "${HERMES_HOME:-}" ]; then
    sb_norm_path "$HERMES_HOME"
    return 0
  fi
  if sb_is_windows; then
    if [ -n "${LOCALAPPDATA:-}" ]; then
      sb_norm_path "$LOCALAPPDATA/hermes"
    else
      sb_norm_path "$HOME/AppData/Local/hermes"
    fi
    return 0
  fi
  printf '%s\n' "$HOME/.hermes"
}

# sb_venv_python — print the Second Brain venv interpreter, or fail.
# Accepts both layouts: POSIX (bin/python) and Windows (Scripts/python.exe).
# The OS-preferred layout is tried first, the other one is still accepted so a
# venv created on one platform and mounted on another keeps working.
sb_venv_python() {
  local dir cand home_dir
  home_dir="$(sb_hermes_home)"
  for dir in \
    "$home_dir/venv-second-brain" \
    "$HOME/.hermes/venv-second-brain" \
    "$HOME/lam-cyberlab/.venv-second-brain"; do
    [ -d "$dir" ] || continue
    if sb_is_windows; then
      for cand in "$dir/Scripts/python.exe" "$dir/bin/python" "$dir/bin/python3"; do
        if [ -x "$cand" ]; then printf '%s\n' "$cand"; return 0; fi
      done
    else
      for cand in "$dir/bin/python" "$dir/bin/python3" "$dir/Scripts/python.exe"; do
        if [ -x "$cand" ]; then printf '%s\n' "$cand"; return 0; fi
      done
    fi
  done
  return 1
}

# sb_python_cmd — venv interpreter if present, else the best interpreter on
# PATH (python3 on POSIX, python on Windows where python3 may not exist).
sb_python_cmd() {
  local p c
  if p="$(sb_venv_python)"; then printf '%s\n' "$p"; return 0; fi
  if sb_is_windows; then
    for c in python python3 py; do
      if command -v "$c" >/dev/null 2>&1; then printf '%s\n' "$c"; return 0; fi
    done
  else
    for c in python3 python; do
      if command -v "$c" >/dev/null 2>&1; then printf '%s\n' "$c"; return 0; fi
    done
  fi
  return 1
}

# sb_hermes_bin — print the hermes CLI launcher, or fail.
# Windows installs create venv\Scripts\hermes.exe rather than venv/bin/hermes.
sb_hermes_bin() {
  local c home_dir
  home_dir="$(sb_hermes_home)"
  for c in hermes hermes.exe; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return 0; fi
  done
  for c in \
    "$home_dir/hermes-agent/venv/Scripts/hermes.exe" \
    "$home_dir/hermes-agent/venv/bin/hermes" \
    "$home_dir/hermes-agent/.venv/Scripts/hermes.exe" \
    "$home_dir/hermes-agent/.venv/bin/hermes" \
    "$home_dir/bin/hermes.exe" \
    "$home_dir/bin/hermes" \
    "$HOME/.hermes/hermes-agent/venv/Scripts/hermes.exe" \
    "$HOME/.hermes/hermes-agent/venv/bin/hermes" \
    "$HOME/.hermes/hermes-agent/.venv/Scripts/hermes.exe" \
    "$HOME/.hermes/hermes-agent/.venv/bin/hermes" \
    "$HOME/.local/bin/hermes" \
    "${LOCALAPPDATA:-$HOME/AppData/Local}/hermes/bin/hermes.exe" \
    "$HOME/AppData/Local/hermes/bin/hermes.exe"; do
    if [ -x "$c" ]; then printf '%s\n' "$c"; return 0; fi
  done
  return 1
}

# sb_norm_path <path> — collapse Windows backslashes so both bash (mkdir/cd)
# and native Windows Python accept the same string. UNC paths keep their
# leading double slash.
sb_norm_path() {
  local p="${1:-}"
  if sb_is_windows; then
    p="${p//\\//}"
  fi
  printf '%s\n' "$p"
}

# sb_default_vault — default vault directory, expressed in the form native
# Windows Python can open (C:/Users/<name>/obsidian/memo, not /c/Users/...).
sb_default_vault() {
  local d="$HOME/obsidian/memo"
  if sb_is_windows && command -v cygpath >/dev/null 2>&1; then
    d="$(cygpath -m "$d" 2>/dev/null || printf '%s' "$d")"
  fi
  printf '%s\n' "$d"
}

# sb_load_env <file> — parse KEY=VALUE lines without the `export $(cat ...)`
# word-splitting trap, which shreds any value containing a space (extremely
# common on Windows: C:/Users/John Doe/...). Quotes around values are stripped,
# CRLF line endings and comments are handled.
sb_load_env() {
  local file="${1:-}" line key val
  [ -n "$file" ] && [ -f "$file" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in
      ''|\#*) continue ;;
      *=*) ;;
      *) continue ;;
    esac
    key="${line%%=*}"
    val="${line#*=}"
    key="$(printf '%s' "$key" | tr -d '[:space:]')"
    case "$key" in
      ''|*[!A-Za-z0-9_]*) continue ;;
    esac
    case "$val" in
      \"*\") val="${val#\"}"; val="${val%\"}" ;;
      \'*\') val="${val#\'}"; val="${val%\'}" ;;
    esac
    export "$key=$val"
  done < "$file"
  return 0
}

# sb_missing_tool_hints <tool...> — print platform-correct install commands for
# missing tools. On Windows there is no apt; PyAV ships its own FFmpeg inside
# the faster-whisper wheel, so FFmpeg is a convenience there, not a hard
# requirement.
sb_missing_tool_hints() {
  local tool
  for tool in "$@"; do
    case "$tool" in
      ffmpeg)
        if sb_is_windows; then
          echo "  Windows: winget install --id Gyan.FFmpeg   (optional — PyAV bundles FFmpeg)"
        else
          echo "  Ubuntu/Debian: sudo apt install ffmpeg"
          echo "  macOS:         brew install ffmpeg"
        fi
        ;;
      tesseract)
        if sb_is_windows; then
          echo "  Windows: winget install --id UB-Mannheim.TesseractOCR"
        else
          echo "  Ubuntu/Debian: sudo apt install tesseract-ocr"
          echo "  macOS:         brew install tesseract"
        fi
        ;;
      git)
        if sb_is_windows; then
          echo "  Windows: winget install --id Git.Git"
        else
          echo "  Ubuntu/Debian: sudo apt install git"
          echo "  macOS:         brew install git"
        fi
        ;;
      python)
        if sb_is_windows; then
          echo "  Windows: winget install --id Python.Python.3.12   (or: winget install --id astral-sh.uv)"
        else
          echo "  Ubuntu/Debian: sudo apt install python3 python3-venv"
          echo "  macOS:         brew install python3"
        fi
        ;;
    esac
  done
}
