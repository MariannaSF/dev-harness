---
name: feature-ticket
description: |
  Execute the next ticket in the current feature cycle: create worktree, implement via /harness,
  PR, notify user, iterate on review, approve, write memories, compact.
  Use when the user says "/feature-ticket", "start next ticket", "work on next issue", or "continue feature".
user-invocable: true
---

# Feature Ticket Execution Workflow

## Step 0 — Load State

Read `~/.dev-harness/feature-state.json`. If missing, run `/feature-plan` first.

Extract: `reposRoot`, `planDir`, `tickets`.

Identify the ticket to work on:
- If `$ARGUMENTS` contains a ticket ID, use that.
- Otherwise, first ticket with `status: "todo"`.

If none are `todo` and all are `done`, the feature is complete.

Load `<planDir>/plan-coding.md` as your primary context. Activate any relevant stack context skill.

## Step 1 — Read Repo Config

Read `<reposRoot>/<repo>/.harness-config.json` if it exists. Extract:
- `baseBranch` (default: `main`)
- `e2eRepo` — relative path to e2e test repo
- `docsRepo` — relative path to docs repo

Resolve absolute paths:
- `E2E_REPO=$(realpath <reposRoot>/<repo>/<e2eRepo>)` (if set)
- `DOCS_REPO=$(realpath <reposRoot>/<repo>/<docsRepo>)` (if set)

## Step 2 — Create Worktree

Use `EnterWorktree` to create a git worktree at `<reposRoot>/<repo>`.
Branch: `<ticket-id>-<short-slug>`.

Update state: set `status: "in-progress"`, `worktreePath`, `branch`.

## Step 3 — Update Ticket to In Progress

Move the ticket to "In Progress" in your issue tracker.

## Step 4 — Implement via Harness

Invoke the `harness` skill from the worktree directory:

> "<ticket title>. <ticket description and acceptance criteria from plan-coding.md>"

Pass `--base <baseBranch>`.

If `needsE2e: true`: after harness completes, also run harness from `E2E_REPO`:
> "Add or update e2e tests covering: <acceptance criteria>. Service changes are in <repo> branch <branch>."

## Step 5 — Documentation (if needed)

If `needsDocs: true`, update docs in `DOCS_REPO`. Read its CLAUDE.md or AGENTS.md for conventions.

## Step 6 — Create Pull Request

Create the PR via `gh pr create` or your team's PR workflow:
- Title: `[<ticket-id>] <ticket title>`
- Body: ticket link, summary of changes, `.harness/spec.md` contents, deploy notes
- Base: `<baseBranch>`

Update state: set `prUrl`.

## Step 7 — Notify User

Send a push notification if available, then tell the user in chat:
> "PR is up at <prUrl>. Review it and let me know, or share feedback and I'll iterate."

**Wait here.** Do not proceed until the user responds.

## Step 8 — PR Review Iteration

On user feedback: make changes, re-run harness evaluator (tests + adversarial review), push, notify again.

Repeat until the user explicitly approves.

## Step 9 — Post-Approval

1. **Write memories** to the auto-memory system: surprises, gotchas, patterns learned.
2. **Update state**: `status: "done"`, increment `completedCount`, advance `currentIndex`.
3. **Close ticket** as done.
4. **Report**: what completed, how many remain, next ticket title.
5. **Compact**: run `/compact`. Suggest `/feature-ticket` to continue.

## Parallelization

If `plan-coding.md` identifies independent tickets, the user can open multiple Claude Code sessions and run `/feature-ticket <id>` in each simultaneously.
