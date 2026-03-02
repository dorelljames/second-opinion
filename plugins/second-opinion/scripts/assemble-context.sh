#!/usr/bin/env bash
# assemble-context.sh — Writes a structured context markdown file from Claude-provided arguments.
# Claude decides WHAT goes in (it has the conversation context); this script just formats and writes it.
#
# Usage:
#   assemble-context.sh --question "..." [--task "..."] [--conventions "..."] \
#     [--files "file1,file2,..."] [--instructions "..."] [--level light|heavy] \
#     [--include-diff] [--diff-base "branch"] [--output "path"]
#
# Output: Writes a structured markdown context file and prints its path to stdout.

set -euo pipefail

# Defaults
QUESTION=""
TASK=""
CONVENTIONS=""
FILES=""
INSTRUCTIONS=""
LEVEL="light"
INCLUDE_DIFF=false
DIFF_BASE="HEAD"
OUTPUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --question)    QUESTION="$2"; shift 2 ;;
    --task)        TASK="$2"; shift 2 ;;
    --conventions) CONVENTIONS="$2"; shift 2 ;;
    --files)       FILES="$2"; shift 2 ;;
    --instructions) INSTRUCTIONS="$2"; shift 2 ;;
    --level)       LEVEL="$2"; shift 2 ;;
    --include-diff) INCLUDE_DIFF=true; shift ;;
    --diff-base)   DIFF_BASE="$2"; shift 2 ;;
    --output)      OUTPUT="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$QUESTION" ]]; then
  echo "Error: --question is required" >&2
  exit 1
fi

# Create output directory and determine output path
CONTEXT_DIR=".claude/second-opinion"
mkdir -p "$CONTEXT_DIR"

if [[ -z "$OUTPUT" ]]; then
  TIMESTAMP=$(date +%Y%m%d-%H%M%S)
  OUTPUT="${CONTEXT_DIR}/context-${TIMESTAMP}.md"
fi

# Start writing the context file
{
  echo "# Context Package"
  echo ""
  echo "## Question"
  echo ""
  echo "$QUESTION"
  echo ""

  if [[ -n "$TASK" ]]; then
    echo "## Current Task"
    echo ""
    echo "$TASK"
    echo ""
  fi

  if [[ -n "$CONVENTIONS" ]]; then
    echo "## Project Conventions"
    echo ""
    echo "$CONVENTIONS"
    echo ""
  fi

  if [[ -n "$INSTRUCTIONS" ]]; then
    echo "## Instructions"
    echo ""
    echo "$INSTRUCTIONS"
    echo ""
  fi

  # Include file contents for heavy context
  if [[ "$LEVEL" == "heavy" && -n "$FILES" ]]; then
    echo "## Relevant Files"
    echo ""
    IFS=',' read -ra FILE_LIST <<< "$FILES"
    for file in "${FILE_LIST[@]}"; do
      file=$(echo "$file" | xargs) # trim whitespace
      if [[ -f "$file" ]]; then
        echo "### \`$file\`"
        echo ""
        echo '```'
        cat "$file"
        echo '```'
        echo ""
      else
        echo "### \`$file\` (not found)"
        echo ""
      fi
    done
  elif [[ -n "$FILES" ]]; then
    # Light context: just list file paths
    echo "## Relevant Files (paths only)"
    echo ""
    IFS=',' read -ra FILE_LIST <<< "$FILES"
    for file in "${FILE_LIST[@]}"; do
      file=$(echo "$file" | xargs)
      echo "- \`$file\`"
    done
    echo ""
  fi

  # Include git diff if requested
  if [[ "$INCLUDE_DIFF" == true ]]; then
    echo "## Recent Changes (git diff)"
    echo ""
    echo '```diff'
    if git rev-parse --is-inside-work-tree &>/dev/null; then
      git diff "$DIFF_BASE" 2>/dev/null || git diff 2>/dev/null || echo "(no diff available)"
    else
      echo "(not a git repository)"
    fi
    echo '```'
    echo ""
  fi

} > "$OUTPUT"

# Print the output path so the caller can use it
echo "$OUTPUT"
