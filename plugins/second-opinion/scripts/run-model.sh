#!/usr/bin/env bash
# run-model.sh — Unified dispatcher for running models.
#
# Usage:
#   run-model.sh --model codex|gemini --context-file "path" --output-file "path" [--cwd "path"]
#
# Extensible: add a new model by creating run-newmodel.sh + a case block here.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODEL=""
CONTEXT_FILE=""
OUTPUT_FILE=""
CWD="${PWD}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --model)
      [[ $# -ge 2 ]] || { echo "Error: --model requires a value" >&2; exit 2; }
      MODEL="$2"; shift 2 ;;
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

if [[ -z "$MODEL" || -z "$CONTEXT_FILE" || -z "$OUTPUT_FILE" ]]; then
  echo "Error: --model, --context-file, and --output-file are required" >&2
  exit 1
fi

case "$MODEL" in
  codex)
    bash "$SCRIPT_DIR/run-codex.sh" \
      --context-file "$CONTEXT_FILE" \
      --output-file "$OUTPUT_FILE" \
      --cwd "$CWD"
    ;;
  gemini)
    bash "$SCRIPT_DIR/run-gemini.sh" \
      --context-file "$CONTEXT_FILE" \
      --output-file "$OUTPUT_FILE" \
      --cwd "$CWD"
    ;;
  *)
    echo "Error: Unknown model '$MODEL'. Supported: codex, gemini" >&2
    exit 1
    ;;
esac
