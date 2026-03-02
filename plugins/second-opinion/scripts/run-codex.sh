#!/usr/bin/env bash
# run-codex.sh — Codex CLI wrapper. Pipes context via stdin, captures output to file.
#
# Usage:
#   run-codex.sh --context-file "path" --output-file "path" [--cwd "path"]
#
# Requires: codex CLI installed and on PATH (or at a known location)
# Override binary location with CODEX_PATH environment variable.

set -euo pipefail

CONTEXT_FILE=""
OUTPUT_FILE=""
CWD="${PWD}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --context-file)
      [[ $# -ge 2 ]] || { echo "Error: --context-file requires a value" >&2; exit 2; }
      CONTEXT_FILE="$2"; shift 2 ;;
    --output-file)
      [[ $# -ge 2 ]] || { echo "Error: --output-file requires a value" >&2; exit 2; }
      OUTPUT_FILE="$2"; shift 2 ;;
    --cwd)
      [[ $# -ge 2 ]] || { echo "Error: --cwd requires a value" >&2; exit 2; }
      CWD="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$CONTEXT_FILE" || -z "$OUTPUT_FILE" ]]; then
  echo "Error: --context-file and --output-file are required" >&2
  exit 1
fi

if [[ ! -f "$CONTEXT_FILE" ]]; then
  echo "Error: Context file not found: $CONTEXT_FILE" >&2
  exit 1
fi

mkdir -p "$(dirname "$OUTPUT_FILE")"

# Find codex binary (CODEX_PATH env var > PATH > known locations)
CODEX_BIN=""
if [[ -n "${CODEX_PATH:-}" && -x "$CODEX_PATH" ]]; then
  CODEX_BIN="$CODEX_PATH"
elif command -v codex &>/dev/null; then
  CODEX_BIN="codex"
elif [[ -x "$HOME/.local/bin/codex" ]]; then
  CODEX_BIN="$HOME/.local/bin/codex"
elif [[ -x "/usr/local/bin/codex" ]]; then
  CODEX_BIN="/usr/local/bin/codex"
else
  echo "Error: codex CLI not found. Install it or set CODEX_PATH." > "$OUTPUT_FILE"
  exit 1
fi

# Run codex in exec mode with read-only sandbox, piping context via stdin.
# -C sets the working directory, --skip-git-repo-check allows running outside git repos,
# and "-" reads prompt from stdin.
if ! "$CODEX_BIN" exec \
  --sandbox read-only \
  -C "$CWD" \
  --skip-git-repo-check \
  - < "$CONTEXT_FILE" > "$OUTPUT_FILE" 2>&1; then
  status=$?
  printf "\n(codex exited with code %d)\n" "$status" >> "$OUTPUT_FILE"
fi
