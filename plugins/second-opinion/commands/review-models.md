---
description: Get code review from Codex, Gemini, and Claude simultaneously
argument-hint: [--uncommitted | --base branch-name] [--keep]
allowed-tools: Bash(*), Read, Grep, Glob, Agent, AskUserQuestion
---

Get code reviews from three models (Codex, Gemini, and Claude) for the current changes.

Use the **context-assembly** skill to guide context assembly decisions.

## Step 0: Parse Arguments and Check Environment

**Parse --keep flag:** If `$ARGUMENTS` contains `--keep`, note that files should be preserved and strip `--keep` from the arguments before further parsing.

**Verify git repository:** Check if the current directory is a git repository:

```bash
git rev-parse --is-inside-work-tree
```

If NOT a git repo, check for subdirectories that are git repos. If found, ask the user which repository to review using AskUserQuestion. Then `cd` into that repo for all subsequent steps.

**Check available models:**

```bash
which codex 2>/dev/null && echo "codex: available" || echo "codex: not found"
which gemini 2>/dev/null && echo "gemini: available" || echo "gemini: not found"
```

If neither is available, inform the user they need at least one CLI installed and stop.
If only one is available, proceed with that model + Claude (two reviews instead of three).

## Step 1: Determine Review Scope

Parse the cleaned arguments (with `--keep` stripped) from: **$ARGUMENTS**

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

## Step 3: Spawn Available Reviews in Parallel

Run available models as **background Bash processes** simultaneously:

**Codex** (if available) has a built-in review command — use it directly:

```bash
# If --uncommitted:
codex review --uncommitted > .claude/second-opinion/codex-review.md 2>&1

# If --base <branch>:
codex review --base <branch> > .claude/second-opinion/codex-review.md 2>&1
```

**Gemini** (if available) uses the assembled context:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model gemini \
  --context-file ".claude/second-opinion/context-review.md" \
  --output-file ".claude/second-opinion/gemini-review.md" \
  --cwd "$(pwd)"
```

Run available models as background Bash processes. Skip any model that is not installed.

**Claude** (you): Perform your own independent code review of the diff while the other models run. Do NOT read their outputs until you finish your own review.

## Step 4: Read Results and Present

Once background processes complete, read the output files and present results. If a model failed or wasn't available, clearly state that and continue with available results.

### Individual Reviews

**Codex Review:**
[Summarize findings — bugs, issues, suggestions, or "Not available" if CLI not installed]

**Gemini Review:**
[Summarize findings — bugs, issues, suggestions, or "Not available" if CLI not installed]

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

If `--keep` was NOT specified, remove the generated files:

```bash
rm -f .claude/second-opinion/context-review.md .claude/second-opinion/codex-review.md .claude/second-opinion/gemini-review.md
```

If `--keep` was specified, tell the user where the files are so they can inspect the context and individual reviews.
