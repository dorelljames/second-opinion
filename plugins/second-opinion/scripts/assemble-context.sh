#!/usr/bin/env bash
# assemble-context.sh — Writes a structured context markdown file from Claude-provided arguments.
# Claude decides WHAT goes in (it has the conversation context); this script just formats and writes it.
#
# Usage:
#   assemble-context.sh --question "..." [--task "..."] [--conventions "..."] \
#     [--files "file1,file2,..."] [--instructions "..."] [--level light|heavy] \
#     [--max-lines N] [--include-diff] [--diff-base "branch"] [--output "path"]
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
MAX_LINES=500
INCLUDE_DIFF=false
DIFF_BASE="HEAD"
OUTPUT=""

# Derive language hint from file extension for syntax-highlighted code fences
lang_hint() {
  case "${1##*.}" in
    php) echo "php" ;;
    js) echo "javascript" ;;
    ts) echo "typescript" ;;
    tsx) echo "tsx" ;;
    jsx) echo "jsx" ;;
    vue) echo "vue" ;;
    py) echo "python" ;;
    rb) echo "ruby" ;;
    sh|bash) echo "bash" ;;
    json) echo "json" ;;
    yaml|yml) echo "yaml" ;;
    md) echo "markdown" ;;
    css) echo "css" ;;
    scss|sass) echo "scss" ;;
    html) echo "html" ;;
    sql) echo "sql" ;;
    go) echo "go" ;;
    rs) echo "rust" ;;
    java) echo "java" ;;
    kt) echo "kotlin" ;;
    swift) echo "swift" ;;
    xml) echo "xml" ;;
    toml) echo "toml" ;;
    *) echo "" ;;
  esac
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --question)
      [[ $# -ge 2 ]] || { echo "Error: --question requires a value" >&2; exit 2; }
      QUESTION="$2"; shift 2 ;;
    --task)
      [[ $# -ge 2 ]] || { echo "Error: --task requires a value" >&2; exit 2; }
      TASK="$2"; shift 2 ;;
    --conventions)
      [[ $# -ge 2 ]] || { echo "Error: --conventions requires a value" >&2; exit 2; }
      CONVENTIONS="$2"; shift 2 ;;
    --files)
      [[ $# -ge 2 ]] || { echo "Error: --files requires a value" >&2; exit 2; }
      FILES="$2"; shift 2 ;;
    --instructions)
      [[ $# -ge 2 ]] || { echo "Error: --instructions requires a value" >&2; exit 2; }
      INSTRUCTIONS="$2"; shift 2 ;;
    --level)
      [[ $# -ge 2 ]] || { echo "Error: --level requires a value" >&2; exit 2; }
      LEVEL="$2"; shift 2 ;;
    --max-lines)
      [[ $# -ge 2 ]] || { echo "Error: --max-lines requires a value" >&2; exit 2; }
      MAX_LINES="$2"; shift 2 ;;
    --include-diff) INCLUDE_DIFF=true; shift ;;
    --diff-base)
      [[ $# -ge 2 ]] || { echo "Error: --diff-base requires a value" >&2; exit 2; }
      DIFF_BASE="$2"; shift 2 ;;
    --output)
      [[ $# -ge 2 ]] || { echo "Error: --output requires a value" >&2; exit 2; }
      OUTPUT="$2"; shift 2 ;;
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
        total_lines=$(wc -l < "$file")
        lang=$(lang_hint "$file")
        echo "### \`$file\`"
        echo ""
        if [[ "$total_lines" -gt "$MAX_LINES" ]]; then
          echo "(truncated to first $MAX_LINES of $total_lines lines)"
          echo ""
          echo "\`\`\`${lang}"
          head -n "$MAX_LINES" "$file"
          echo "\`\`\`"
        else
          echo "\`\`\`${lang}"
          cat "$file"
          echo "\`\`\`"
        fi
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
