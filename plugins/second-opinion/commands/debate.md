---
description: Get adversarial perspectives from Codex and Gemini on a technical decision
argument-hint: "topic to debate" [--keep]
allowed-tools: Bash(*), Read, Grep, Glob, Agent, AskUserQuestion
---

Start an adversarial debate between Codex and Gemini on: **$ARGUMENTS**

Use the **context-assembly** skill to guide context assembly decisions.

## Step 0: Parse Arguments and Check Models

- If `$ARGUMENTS` contains `--keep`, note that files should be preserved and strip `--keep` from the topic text.
- Check which CLIs are available (`which codex`, `which gemini`). If neither is available, stop and inform the user. If only one is available, use it for one side and produce your own argument for the other side.

## Step 1: Frame the Debate

Analyze the topic and formulate clear FOR and AGAINST positions. The topic should be framed as a binary decision where possible (e.g., "Should we use Inertia.js or a separate SPA?" becomes FOR=Inertia.js, AGAINST=separate SPA).

If the topic is not naturally binary, pick the two strongest competing approaches.

## Step 2: Assemble Two Context Packages

Create two context files — one for each side of the debate.

**FOR context** (will go to Codex):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/assemble-context.sh \
  --question "THE TOPIC" \
  --task "Current task context if relevant" \
  --conventions "Relevant project constraints" \
  --files "relevant,files,if,any" \
  --instructions "You are arguing STRONGLY IN FAVOR of [FOR position]. Make the strongest possible case. Include: (1) Key advantages and benefits, (2) Evidence and examples from the codebase or industry, (3) Counterarguments to the opposing view, (4) Concrete implementation considerations. Be persuasive but honest — acknowledge real trade-offs while arguing your position is better overall." \
  --level light \
  --output ".claude/second-opinion/context-for.md"
```

**AGAINST context** (will go to Gemini):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/assemble-context.sh \
  --question "THE TOPIC" \
  --task "Current task context if relevant" \
  --conventions "Relevant project constraints" \
  --files "relevant,files,if,any" \
  --instructions "You are arguing STRONGLY AGAINST [FOR position] and IN FAVOR of [AGAINST position]. Make the strongest possible case. Include: (1) Key advantages of the alternative, (2) Weaknesses and risks of the opposing approach, (3) Evidence and examples from the codebase or industry, (4) Concrete implementation considerations. Be persuasive but honest — acknowledge real trade-offs while arguing your position is better overall." \
  --level light \
  --output ".claude/second-opinion/context-against.md"
```

## Step 3: Spawn Both Models in Parallel

Run both as background Bash processes:

**Codex (arguing FOR):**
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model codex \
  --context-file ".claude/second-opinion/context-for.md" \
  --output-file ".claude/second-opinion/debate-for.md" \
  --cwd "$(pwd)"
```

**Gemini (arguing AGAINST):**
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-model.sh \
  --model gemini \
  --context-file ".claude/second-opinion/context-against.md" \
  --output-file ".claude/second-opinion/debate-against.md" \
  --cwd "$(pwd)"
```

## Step 4: Formulate Your Own Position

While both models run, independently consider both sides of the argument. Form a preliminary opinion but stay open to being persuaded by strong arguments from either side.

## Step 5: Read Results and Moderate

Once both complete, read the output files and present the debate.

### The Debate

**FOR [position]** (Codex):
[Summarize the strongest 3-5 arguments made]

**AGAINST [position] / FOR [alternative]** (Gemini):
[Summarize the strongest 3-5 arguments made]

### Argument Analysis

| Argument | Side | Strength | Valid? | Notes |
|----------|------|----------|--------|-------|
| [argument 1] | FOR | Strong | Yes | Well-supported |
| [argument 2] | AGAINST | Medium | Partially | Overstated risk |
| ... | ... | ... | ... | ... |

### Weaknesses Exposed

- **FOR side missed**: [what the FOR argument failed to address]
- **AGAINST side missed**: [what the AGAINST argument failed to address]

### Verdict

Provide a reasoned verdict as the moderator:

1. **Recommendation**: Which approach is better for this specific context and why
2. **Key factor**: What was the single most decisive argument
3. **Caveat**: Under what conditions would the other approach be better
4. **Hybrid option**: Is there a way to combine the best of both approaches

## Step 6: Cleanup

If `--keep` was NOT specified, remove the generated files:

```bash
rm -f .claude/second-opinion/context-for.md .claude/second-opinion/context-against.md \
      .claude/second-opinion/debate-for.md .claude/second-opinion/debate-against.md
```

If `--keep` was specified, tell the user where the files are so they can inspect what context was sent to each side.
