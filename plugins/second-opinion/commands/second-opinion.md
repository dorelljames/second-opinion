---
description: Get a second opinion from Codex and Gemini on any question
argument-hint: "your question here" [--keep]
allowed-tools: Bash(*), Read, Grep, Glob, Agent, AskUserQuestion
---

Get second opinions from Codex and Gemini CLI tools for the question: **$ARGUMENTS**

Use the **context-assembly** skill to guide context assembly decisions.

## Step 0: Parse Arguments

Check if the user wants to keep intermediate files. Strip `--keep` from the question before sending to models:

- If `$ARGUMENTS` contains `--keep`, note that files should be preserved and remove `--keep` from the question text.
- The cleaned question (without `--keep`) is what gets sent to models.

## Step 1: Check Available Models

Before assembling context, check which CLIs are available:

```bash
which codex 2>/dev/null && echo "codex: available" || echo "codex: not found"
which gemini 2>/dev/null && echo "gemini: available" || echo "gemini: not found"
```

If neither is available, inform the user they need at least one CLI installed and stop.
If only one is available, proceed with that model + Claude (two perspectives instead of three).

## Step 2: Assemble Context

Analyze the current conversation and determine the appropriate context level:

- **Light** (default): For self-contained questions that don't need deep file context. Include just the question, relevant file paths, and a brief task summary.
- **Heavy**: For questions about specific code, architecture decisions, or code review. Include file contents (up to 5 most relevant files discussed), project conventions, and decisions already made.

Decide the context level based on the question. Then run the `assemble-context.sh` script via Bash:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/assemble-context.sh \
  --question "THE CLEANED QUESTION (with --keep stripped out)" \
  --task "Brief summary of current task context from conversation" \
  --conventions "Relevant project conventions (from CLAUDE.md or discussion)" \
  --files "comma,separated,file,paths" \
  --instructions "Answer the question thoroughly. Provide specific, actionable advice. Reference file paths and line numbers where relevant." \
  --level light|heavy \
  --output ".claude/second-opinion/context-query.md" \
  [--include-diff]
```

## Step 3: Spawn Available Models in Parallel

Run available models as **background Bash processes** simultaneously:

**Codex** (if available):
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model codex \
  --context-file ".claude/second-opinion/context-query.md" \
  --output-file ".claude/second-opinion/codex-output.md" \
  --cwd "$(pwd)"
```

**Gemini** (if available):
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model gemini \
  --context-file ".claude/second-opinion/context-query.md" \
  --output-file ".claude/second-opinion/gemini-output.md" \
  --cwd "$(pwd)"
```

## Step 4: Do Your Own Analysis

While models run in the background, formulate your own answer to the question independently. Do NOT read the model outputs until you have your own perspective. This prevents bias and ensures genuinely independent viewpoints.

## Step 5: Read Results and Synthesize

Once background processes complete, read the output files. If a model failed or wasn't available, clearly state that and continue with available results.

Present the results in this format:

### Model Responses

**Codex** says: [summarize key points, or "Not available" if CLI not installed]

**Gemini** says: [summarize key points, or "Not available" if CLI not installed]

**Claude** (your own analysis): [your independent perspective]

### Consensus & Differences

| Aspect | Codex | Gemini | Claude | Consensus? |
|--------|-------|--------|--------|------------|
| [key point 1] | ... | ... | ... | Yes/No |
| [key point 2] | ... | ... | ... | Yes/No |

### Synthesis

Provide a final synthesized answer that integrates the strongest points from all perspectives. Note where models disagreed and explain which position is strongest and why.

## Step 6: Cleanup

If `--keep` was NOT specified, remove the generated files:

```bash
rm -f .claude/second-opinion/context-query.md .claude/second-opinion/codex-output.md .claude/second-opinion/gemini-output.md
```

If `--keep` was specified, tell the user where the files are so they can inspect what context was sent.
