#!/usr/bin/env bash
# run-gemini.sh — Gemini CLI wrapper. Pipes context via stdin, captures output to file.
#
# Usage:
#   run-gemini.sh --context-file "path" --output-file "path" [--cwd "path"]
#
# Requires: gemini CLI installed and on PATH (or at a known location)
# Override binary location with GEMINI_PATH environment variable.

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

# Find gemini binary (GEMINI_PATH env var > PATH > known locations)
GEMINI_BIN=""
if [[ -n "${GEMINI_PATH:-}" && -x "$GEMINI_PATH" ]]; then
  GEMINI_BIN="$GEMINI_PATH"
elif command -v gemini &>/dev/null; then
  GEMINI_BIN="gemini"
elif [[ -x "$HOME/.local/bin/gemini" ]]; then
  GEMINI_BIN="$HOME/.local/bin/gemini"
elif [[ -x "/usr/local/bin/gemini" ]]; then
  GEMINI_BIN="/usr/local/bin/gemini"
else
  echo "Error: gemini CLI not found. Install it or set GEMINI_PATH." > "$OUTPUT_FILE"
  exit 1
fi

# Run gemini in one-shot mode with sandbox, piping context via stdin.
# NOTE: Positional prompt conflicts with stdin piping in gemini CLI.
# The context file is self-contained (has question + instructions), so no extra prompt needed.
# --sandbox enables filesystem sandboxing, --yolo auto-approves tool calls.
cd "$CWD"
if ! cat "$CONTEXT_FILE" | "$GEMINI_BIN" \
  --sandbox \
  --yolo \
  -o text \
  > "$OUTPUT_FILE" 2>&1; then
  status=$?
  printf "\n(gemini exited with code %d)\n" "$status" >> "$OUTPUT_FILE"
fi
