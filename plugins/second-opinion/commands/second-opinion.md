---
description: Get a second opinion from Codex and Gemini on any question
argument-hint: "your question here"
allowed-tools: Bash(*), Read, Grep, Glob, Agent
---

Get second opinions from Codex and Gemini CLI tools for the question: **$ARGUMENTS**

Use the **context-assembly** skill to guide context assembly decisions.

## Step 1: Assemble Context

Analyze the current conversation and determine the appropriate context level:

- **Light** (default): For self-contained questions that don't need deep file context. Include just the question, relevant file paths, and a brief task summary.
- **Heavy**: For questions about specific code, architecture decisions, or code review. Include file contents (up to 5 most relevant files discussed), project conventions, and decisions already made.

Decide the context level based on the question. Then run the `assemble-context.sh` script via Bash:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/assemble-context.sh \
  --question "THE QUESTION (include $ARGUMENTS verbatim)" \
  --task "Brief summary of current task context from conversation" \
  --conventions "Relevant project conventions (from CLAUDE.md or discussion)" \
  --files "comma,separated,file,paths" \
  --instructions "Answer the question thoroughly. Provide specific, actionable advice. Reference file paths and line numbers where relevant." \
  --level light|heavy \
  [--include-diff]
```

The script prints the context file path to stdout. Capture it.

## Step 2: Spawn Both Models in Parallel

Run **both** models as **background Bash processes** simultaneously. Create output files first:

```bash
mkdir -p .claude/second-opinion
```

Then spawn two background Bash commands:

**Codex:**
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model codex \
  --context-file "CONTEXT_FILE_PATH" \
  --output-file ".claude/second-opinion/codex-output.md" \
  --cwd "$(pwd)"
```

**Gemini:**
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model gemini \
  --context-file "CONTEXT_FILE_PATH" \
  --output-file ".claude/second-opinion/gemini-output.md" \
  --cwd "$(pwd)"
```

## Step 3: Do Your Own Analysis

While both models run in the background, formulate your own answer to the question independently. Do NOT read the model outputs until you have your own perspective. This prevents bias and ensures three genuinely independent viewpoints.

## Step 4: Read Results and Synthesize

Once both background processes complete, read the output files:

- `.claude/second-opinion/codex-output.md`
- `.claude/second-opinion/gemini-output.md`

If a model failed (file contains an error message), note it but continue with available results.

Present the results in this format:

### Model Responses

**Codex** says: [summarize key points]

**Gemini** says: [summarize key points]

**Claude** (your own analysis): [your independent perspective]

### Consensus & Differences

| Aspect | Codex | Gemini | Claude | Consensus? |
|--------|-------|--------|--------|------------|
| [key point 1] | ... | ... | ... | Yes/No |
| [key point 2] | ... | ... | ... | Yes/No |

### Synthesis

Provide a final synthesized answer that integrates the strongest points from all three perspectives. Note where models disagreed and explain which position is strongest and why.

## Step 5: Cleanup

Unless the user passed `--keep` in their arguments, remove the generated context and output files:

```bash
rm -f .claude/second-opinion/context-*.md .claude/second-opinion/codex-output.md .claude/second-opinion/gemini-output.md
```

If `--keep` was specified, tell the user where the files are so they can inspect what context was sent.
