# dev-harness

Claude Code skills for autonomous feature development using a Planner → Generator → Evaluator loop.

## Skills

| Skill | Description |
|-------|-------------|
| `/harness` | Core loop: Planner writes a spec, Generator implements it, Evaluator runs tests + adversarial review. Iterates until all criteria pass, then runs Codex for external review. |
| `/feature-plan` | Plan a large feature: generate 3 plan documents (coding agent / engineering team / review agent), create issue tickets, write a state file for `/feature-ticket`. |
| `/feature-ticket` | Execute one ticket end-to-end: create worktree → implement via `/harness` → create PR → iterate on review → mark done. |
| `/create-adr` | Write an Architecture Decision Record and commit it. |

## Install

```bash
./install.sh
```

This symlinks each skill's `SKILL.md` into `~/.claude/skills/<name>/`. Skills update automatically when you pull.

## Configure a repo

Add `.harness-config.json` to any repo root (copy from `.harness-config.example.json`):

```json
{
  "baseBranch": "main",
  "testCommand": "./gradlew test",
  "buildCommand": "./gradlew build -x test",
  "adrDir": "docs/adr",
  "e2eRepo": "../e2e-tests",
  "docsRepo": "../docs"
}
```

All fields are optional — `/harness` auto-detects build/test commands from repo structure if omitted.

## How it works

### `/harness` design

Each phase runs as an isolated subagent with no shared context — only files:

```
.harness/
  spec.md         ← Planner output
  adr-draft.md    ← optional, written by Planner
  state.json      ← iteration count, status, baseCommit
  eval-1.md       ← Evaluator output per iteration
  eval-2.md
  ...
```

The Evaluator diffs against `baseCommit` (the HEAD snapshot taken before iteration 1), not against the base branch. This means accumulated iteration commits don't inflate the diff.

If a harness run is interrupted, restarting detects `state.json` with `"status": "running"` and offers to resume.

### Flags

```
/harness <problem> [--yolo] [--cap N] [--base <branch>] [--no-adr] [--eval-only]
```

- `--yolo` — skip spec review pause
- `--cap N` — max iterations (default 5)
- `--base <branch>` — override base branch
- `--no-adr` — suppress ADR creation
- `--eval-only` — re-enter at Evaluator (useful after manual PR review fixes)

### Planner → Generator → Evaluator

```
Phase 1: Planner   — reads source, writes spec.md (and optionally adr-draft.md)
Phase 2: Review    — shows spec to user, iterates on feedback (skipped with --yolo)
Phase 2b: ADR      — commits the ADR draft if present
Phase 3: Generator — implements the spec, runs build, commits
Phase 4: Evaluator — runs tests, adversarial review, grades each criterion
Phase 5: Loop      — if FAIL and under cap, go back to Phase 3
Phase 6: Codex     — external review via codex CLI (skipped if not on PATH)
Phase 7: Done      — report
```

## Requirements

- Claude Code CLI
- Git
- Optional: [OpenAI Codex CLI](https://github.com/openai/codex) for Phase 6 external review

## See also

- [ARCHITECTURE.md](ARCHITECTURE.md) — design decisions and patterns
