# Architecture

## Core pattern: dumb orchestrator, smart subagents

The orchestrator (the skill itself) does only control flow: spawn subagent, read file, branch on verdict, loop. All intelligence lives in the subagents.

Each subagent gets a fresh context window with only what it needs:
- Planner gets: problem + repo context
- Generator gets: spec + previous eval (if iterating)
- Evaluator gets: spec + test command + base commit

No subagent sees another's intermediate reasoning — only their output files. This prevents context rot (accumulated reasoning that causes the model to rationalize rather than re-evaluate).

## File-only handoffs

```
.harness/spec.md        — Planner → Generator, Evaluator
.harness/adr-draft.md   — Planner → orchestrator (Phase 2b)
.harness/state.json     — orchestrator state across phases
.harness/eval-N.md      — Evaluator → orchestrator (loop decision)
```

The `.harness/` directory is left in place after a run — it's a useful implementation record and feeds directly into PR descriptions.

## Diff scope: baseCommit, not BASE_BRANCH

Before the first Generator run, the orchestrator snapshots `git rev-parse HEAD` as `baseCommit`. The Evaluator always diffs `baseCommit...HEAD`.

Why not `BASE_BRANCH...HEAD`? If the branch has 10 commits and the harness runs for 3 iterations, `BASE_BRANCH...HEAD` shows all 10 commits' worth of diff — confusing the adversarial review into flagging pre-existing code. `baseCommit...HEAD` shows only what this harness invocation wrote.

## ADR integration

The Planner decides whether an ADR is warranted (non-obvious choice, alternatives existed, lasting consequences). It writes a draft to `.harness/adr-draft.md`. The user reviews it in Phase 2 alongside the spec. The orchestrator commits it to `<adrDir>/ADR-NNN-slug.md` in Phase 2b — before any code is written — so the ADR is part of the git history that explains the implementation.

## State recovery

If `.harness/state.json` has `"status": "running"`, a previous run was interrupted. The orchestrator offers to resume at the last iteration or start over. This prevents silent re-implementation from scratch.

## Feature-level orchestration

`/feature-plan` and `/feature-ticket` sit above `/harness`:

```
/feature-plan   — generates plan docs + creates issues + writes feature-state.json
/feature-ticket — per-ticket: worktree → /harness → PR → review loop → done
```

State is in `~/.dev-harness/feature-state.json` (not in any repo). This survives context compaction and lets multiple sessions work on different tickets in parallel.

## What this is NOT

- Not a code review tool (use Codex CLI or a human for that)
- Not a deployment system
- Not a test generator (tests must be specified in the Planner's pass criteria)
