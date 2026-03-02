# Second Opinion

A Claude Code plugin that gets **second opinions from Codex and Gemini** with intelligent context sharing. Run multi-model code reviews, Q&A, and adversarial debates — all from within Claude Code.

> Different models have different "attention" patterns. Running all three catches more than any individual review.

## Why Multi-Model?

When Claude reviews your code alone, it has one perspective. With Second Opinion, you get **three independent viewpoints** that complement each other:

| Model | Strength | Example Finding |
|-------|----------|----------------|
| **Codex** (GPT) | Domain logic, code tracing | "Cancel overwrites succeeded status to canceled" |
| **Gemini** | Systems thinking, concurrency | "Race condition in firstOrCreate for concurrent confirms" |
| **Claude** | Security hygiene, API design | "Leaks internal Stripe status string to client" |

Each model finds things the others miss. The plugin runs them **in parallel** (no serial waiting) and presents a **consensus table** showing where they agree and disagree.

## Commands

### `/second-opinion "question"`

Get three independent answers to any question, presented as a comparison with synthesis.

```
/second-opinion "What's the best way to structure a Laravel module?"
/second-opinion "Should this function use early returns or a single return?"
```

**What happens:**
1. Claude assembles a context package (summarizes conversation, picks relevant files)
2. Spawns Codex and Gemini in parallel as background processes
3. Does its own analysis independently
4. Reads all outputs and presents a comparison + synthesized answer

### `/review-models [--uncommitted | --base branch]`

Get code review from all three models simultaneously.

```
/review-models                          # Review uncommitted changes
/review-models --uncommitted            # Same as above
/review-models --base main              # Review branch changes vs main
/review-models --base <commit-sha>^     # Review from a specific commit
```

**Output includes:**
- Individual review summaries from each model
- A consensus table showing which issues each model found
- Severity counts with agreement levels
- Prioritized fix recommendations

### `/debate "topic"`

Get adversarial perspectives — one model argues FOR, the other AGAINST. Claude moderates.

```
/debate "Should we use Inertia.js or a separate SPA for the dashboard?"
/debate "Monorepo vs polyrepo for our microservices"
/debate "Server-side rendering vs client-side rendering for this app"
```

**What happens:**
1. Claude frames the topic as a binary decision
2. Sends Codex the "argue FOR" framing, Gemini gets "argue AGAINST"
3. Both run in parallel
4. Claude moderates: argument analysis, weaknesses exposed, verdict with caveats

## Real-World Example

Here's an actual review of a Stripe Terminal Tap to Pay feature (5 commits, 8 files, ~968 lines):

```
/review-models --base 20b9e5174^
```

### What Each Model Found

**Codex** traced the code execution path and found:
- Cancel endpoint overwrites `succeeded` status to `canceled` unconditionally (critical bug — corrupts payment state)

**Gemini** analyzed concurrency patterns and found:
- Race condition in `firstOrCreate` for concurrent confirm calls (critical)
- Race condition in Terminal location creation (warning)
- Missing test coverage for null branches in `extractGeneratedCardId`
- Redundant re-query in catch block

**Claude** reviewed security and API design:
- Same cancel status bug as Codex (independently confirmed)
- Leaking internal Stripe status string in error messages
- Empty no-op `if` block in SetupIntentService
- Missing tests for TerminalController

### Consensus Table

```
| Issue                               | Severity | Codex | Gemini | Claude |
|-------------------------------------|----------|-------|--------|--------|
| Cancel overwrites succeeded status  | critical | Found | Missed | Found  |
| Race condition in firstOrCreate     | critical | Missed| Found  | Missed |
| Terminal location race condition    | warning  | Missed| Found  | Found  |
| Leaked Stripe status in error msg   | warning  | Missed| Missed | Found  |
| Empty no-op if block                | warning  | Missed| Missed | Found  |
| Redundant Person query in txn       | warning  | Missed| Found  | Missed |
| Redundant re-query in catch block   | nit      | Missed| Found  | Found  |
```

**Result:** 2 critical bugs, 5 warnings, 2 nits — no single model found all of them.

## How It Works

```
Claude (full context) → assembles context package → pipes to CLI via stdin
                                                  → both run in parallel
                                                  → reads outputs
                                                  → synthesizes comparison
```

The core challenge: Claude has full conversation context (files discussed, decisions made, project conventions), but CLI tools start cold. The plugin bridges this gap with **context packages** — structured markdown files that Claude assembles from its conversation state.

**Context levels:**
- **Light**: Question + file paths + task summary (for quick, self-contained questions)
- **Heavy**: Full package with file contents, git diff, project conventions (for code review, architecture)

Both external models run in **sandbox mode** for safety:
- **Codex**: `--sandbox read-only` — cannot write to your filesystem
- **Gemini**: `--sandbox` with `--yolo` (auto-approve reads) — sandboxed but auto-approves tool calls for non-interactive use

## Security & Privacy

**Context is sent to external services.** When you use this plugin:
- Context packages (question, file contents, git diffs, conventions) are sent to **OpenAI** (via Codex CLI) and **Google** (via Gemini CLI)
- Each service processes your data according to their respective terms of service and privacy policies
- The plugin does not send data anywhere else — it only pipes context to locally-installed CLI tools

**Recommendations:**
- Do not use on codebases with secrets, credentials, or sensitive data in file contents
- Use `--keep` to inspect exactly what context was assembled before sending
- Review `.claude/second-opinion/context-*.md` files to understand what each model received
- Both CLIs run in sandboxed modes and cannot write to your filesystem

## Prerequisites

Install both CLI tools:

- **[Codex CLI](https://github.com/openai/codex)** — OpenAI's coding agent
- **[Gemini CLI](https://github.com/google-gemini/gemini-cli)** — Google's Gemini agent

Both must be on your `PATH` and authenticated.

## Installation

### From Marketplace (Recommended)

```bash
# Add the marketplace
/plugin marketplace add dorelljames/second-opinion

# Install the plugin
/plugin install second-opinion@second-opinion
```

### Test Locally (Session Only)

```bash
claude --plugin-dir /path/to/second-opinion/plugins/second-opinion/
```

### Git Clone

```bash
git clone https://github.com/dorelljames/second-opinion.git
claude --plugin-dir ./second-opinion/plugins/second-opinion/
```

## Options

All commands support:

| Flag | Description |
|------|-------------|
| `--keep` | Preserve generated context and output files for inspection |

When `--keep` is used, files are saved in `.claude/second-opinion/` so you can inspect exactly what context was sent to each model.

## Extending with New Models

Adding a new model requires two changes:

1. **Create a runner script** at `scripts/run-newmodel.sh`:
   - Same interface: `--context-file`, `--output-file`, `--cwd`
   - Pipe context via stdin or file argument
   - Capture output to the specified file

2. **Add a case block** to `scripts/run-model.sh`:
   ```bash
   newmodel)
     bash "$SCRIPT_DIR/run-newmodel.sh" \
       --context-file "$CONTEXT_FILE" \
       --output-file "$OUTPUT_FILE" \
       --cwd "$CWD"
     ;;
   ```

Then update the command files to spawn the new model alongside the existing ones.

## Plugin Structure

```
plugins/second-opinion/
├── .claude-plugin/
│   └── plugin.json              # Plugin manifest
├── commands/
│   ├── second-opinion.md        # /second-opinion command
│   ├── review-models.md         # /review-models command
│   └── debate.md                # /debate command
├── skills/
│   └── context-assembly/
│       └── SKILL.md             # Context packaging guidance
└── scripts/
    ├── assemble-context.sh      # Writes structured context files
    ├── run-codex.sh             # Codex CLI wrapper
    ├── run-gemini.sh            # Gemini CLI wrapper
    └── run-model.sh             # Unified model dispatcher
```

## License

MIT
