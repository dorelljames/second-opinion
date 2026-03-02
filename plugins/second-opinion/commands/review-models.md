---
description: Get code review from Codex, Gemini, and Claude simultaneously
argument-hint: [--uncommitted | --base branch-name]
allowed-tools: Bash(*), Read, Grep, Glob, Agent
---

Get code reviews from three models (Codex, Gemini, and Claude) for the current changes.

Use the **context-assembly** skill to guide context assembly decisions.

## Step 0: Verify Git Repository

Before anything else, check if the current directory is a git repository:

```bash
git rev-parse --is-inside-work-tree
```

If NOT a git repo, check for subdirectories that are git repos. If found, ask the user which repository to review using AskUserQuestion. Then `cd` into that repo for all subsequent steps.

## Step 1: Determine Review Scope

Parse the arguments from: **$ARGUMENTS**

- `--uncommitted` (default if no args): Review uncommitted changes (staged + unstaged)
- `--base <branch>`: Review changes relative to a base branch (e.g., `--base main`)

Determine the diff to review:

```bash
# For --uncommitted (default):
git diff HEAD

# For --base <branch>:
git diff <branch>...HEAD
```

If the diff is empty, inform the user there are no changes to review and stop.

## Step 2: Assemble Review Context

Gather review-specific context:

1. Get the diff output
2. Identify changed files from the diff
3. Read project code standards from CLAUDE.md if it exists
4. Summarize what the changes appear to do

Then assemble context for Gemini using the script:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/assemble-context.sh \
  --question "Review the following code changes for bugs, logic errors, security vulnerabilities, code quality issues, and adherence to project conventions. Be specific with file paths and line numbers." \
  --task "Code review of recent changes" \
  --conventions "RELEVANT CODE STANDARDS FROM CLAUDE.md" \
  --files "CHANGED_FILE_1,CHANGED_FILE_2,..." \
  --instructions "You are a senior engineer doing a thorough code review. Focus on: (1) Bugs and logic errors, (2) Security vulnerabilities, (3) Performance issues, (4) Code style and conventions, (5) Missing edge cases. For each issue, specify the file, line, severity (critical/warning/nit), and a suggested fix." \
  --level heavy \
  --include-diff \
  --output ".claude/second-opinion/context-review.md"
```

## Step 3: Spawn All Three Reviews in Parallel

**Codex** has a built-in review command — use it directly:

```bash
# If --uncommitted:
codex review --uncommitted

# If --base <branch>:
codex review --base <branch>
```

Redirect Codex review output to `.claude/second-opinion/codex-review.md`.

**Gemini** uses the assembled context:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model gemini \
  --context-file ".claude/second-opinion/context-review.md" \
  --output-file ".claude/second-opinion/gemini-review.md" \
  --cwd "$(pwd)"
```

Run both as background Bash processes.

**Claude** (you): Perform your own independent code review of the diff while the other models run. Do NOT read their outputs until you finish your own review.

## Step 4: Read Results and Present

Once all three reviews complete, read the output files and present results.

### Individual Reviews

**Codex Review:**
[Summarize findings — bugs, issues, suggestions]

**Gemini Review:**
[Summarize findings — bugs, issues, suggestions]

**Claude Review:**
[Your own independent findings]

### Consensus Table

| File | Issue | Severity | Codex | Gemini | Claude | Action |
|------|-------|----------|-------|--------|--------|--------|
| path/to/file.ts:42 | Missing null check | warning | Found | Found | Found | Fix |
| path/to/file.ts:88 | SQL injection risk | critical | Found | Missed | Found | Fix |
| ... | ... | ... | ... | ... | ... | ... |

**Legend:** Found = model identified this issue, Missed = model did not flag it

### Summary

- **Critical issues**: [count] (agreed by [n] models)
- **Warnings**: [count]
- **Nits**: [count]
- **Overall assessment**: [pass / needs changes / needs major rework]

Highlight issues found by multiple models as highest priority.

## Step 5: Cleanup

Remove generated files unless `--keep` was passed in arguments:

```bash
rm -f .claude/second-opinion/context-*.md .claude/second-opinion/codex-review.md .claude/second-opinion/gemini-review.md
```
