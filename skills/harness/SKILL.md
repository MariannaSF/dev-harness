---
name: harness
description: |
  Autonomous implementation harness using a Planner → Generator → Evaluator loop with clean
  context resets between phases and file-only handoffs. Pass criteria: tests green + no adversarial
  findings + Codex review clean. Use when the user says "/harness", "build this autonomously",
  or "use the harness".
user-invocable: true
---

# Implementation Harness

Planner → Generator → Evaluator loop.
Each phase runs as an isolated subagent. Handoffs are files only — no shared context.

## Setup

**Arguments:** `$ARGUMENTS` is the problem description. If empty, ask the user before proceeding.

**Working directory:** Must be run from inside a repo (a git worktree is fine).
Determine `REPO_ROOT` by running `git rev-parse --show-toplevel`.

**State directory:** `<REPO_ROOT>/.harness/` — create it now.

**Resume check:** If `.harness/state.json` already exists with `"status": "running"`, ask the user:
> "A previous harness run was interrupted at iteration <N>. Resume from Phase 3, or start over?"
- Resume: pick up at Phase 3 with the existing ITERATION from state.json
- Start over: delete `.harness/` and proceed from Phase 1

**Flags in `$ARGUMENTS`:**
- `--yolo` — skip the plan review pause and ADR review (Phase 2)
- `--cap N` — override iteration cap (default: 5)
- `--base <branch>` — override base branch for diffs and Codex review
- `--no-adr` — skip ADR creation even if the Planner recommends one
- `--eval-only` — skip Phases 1-2, jump directly to Phase 4 (Evaluator re-entry; use after fixing review feedback)

Parse these flags and remove them from the problem description before passing to subagents.

**Read repo config** from `<REPO_ROOT>/.harness-config.json` if it exists:
- `baseBranch` — base branch for diffs and Codex (default: `main`)
- `testCommand` — command to run the test suite (default: auto-detect from repo type)
- `buildCommand` — command to verify compilation without running tests (default: auto-detect)
- `adrDir` — relative path to ADR directory (default: `docs/adr`)
- `e2eRepo` — relative path to e2e test repo (optional)
- `docsRepo` — relative path to docs repo (optional)

`--base` flag overrides `baseBranch` from config. Set `BASE_BRANCH` to the resolved value.
Set `ADR_DIR` to `<REPO_ROOT>/<adrDir>`.

**Auto-detect build/test commands** if not configured:
- Gradle wrapper (`gradlew`): `testCommand = ./gradlew test`, `buildCommand = ./gradlew build -x test`
- Maven (`mvnw` or `pom.xml`): `testCommand = ./mvnw test`, `buildCommand = ./mvnw compile`
- npm/package.json with test script: `testCommand = npm test`, `buildCommand = npm run build`
- Make + Makefile with `test` target: `testCommand = make test`, `buildCommand = make build`
- Go (`go.mod`): `testCommand = go test ./...`, `buildCommand = go build ./...`
- Python (`pyproject.toml` or `setup.py`): `testCommand = pytest`, `buildCommand = pip install -e .`
- Cargo (`Cargo.toml`): `testCommand = cargo test`, `buildCommand = cargo build`

**User identity:** Resolve `git config user.email` for any context that needs it.

**Iteration cap:** default 5, or `--cap` value. Track as `MAX_ITERATIONS`.

**Base commit snapshot:** Before Phase 3 runs for the first time (or before resuming), record the current HEAD:
```bash
git rev-parse HEAD
```
Store this as `BASE_COMMIT` in `.harness/state.json` alongside `iteration` and `status`. The Evaluator diffs against this commit, not `BASE_BRANCH`, so accumulated iterations don't inflate the diff.

---

## Phase 1 — Planner

Spawn a subagent with this prompt (fill in the placeholders):

```
You are an implementation planner.

Repo root: <REPO_ROOT>
ADR directory: <ADR_DIR>
Problem: <problem description from $ARGUMENTS>
Test command: <testCommand>
Build command: <buildCommand>

Your job: read the relevant source files and write a precise implementation spec.
Also determine if this change warrants an Architecture Decision Record (ADR).

Steps:
1. If the repo has a CLAUDE.md or AGENTS.md, read it for conventions.
2. If a context skill exists for this stack (e.g. java-context, js-context), activate it.
3. Read all source files relevant to this problem. Be thorough.
4. If <ADR_DIR> exists, read the most recent 3 ADR files to understand numbering and format in use.

5. Write <REPO_ROOT>/.harness/spec.md with:

   ## Problem
   One paragraph restatement of what needs to be done and why.

   ## Approach
   Concrete implementation plan. Name specific files, classes, functions.

   ## Files to touch
   Bulleted list of every file to create or modify, with one line explaining why.

   ## Pass criteria
   Numbered list of explicit, testable criteria verifiable by running tests or reading the diff.
   No vague criteria. Examples:
   - Test suite exits 0
   - `UserServiceTest.testBulkCreate` passes
   - `schema.graphql` contains a `batchSize` field on `CreateInput`
   - No new suppression annotations introduced

   ## Out of scope
   Anything the problem description might imply but should NOT be done in this change.

6. Decide if this change warrants an ADR. An ADR is warranted when:
   - A non-obvious architectural choice was made where alternatives existed
   - Future developers could reasonably question or reverse the decision
   - A pattern is being established for the first time in this repo
   - A significant trade-off with lasting consequences is being accepted

   Simple bug fixes, routine additions following existing patterns, and obvious refactors
   do NOT warrant ADRs.

   If warranted, write <REPO_ROOT>/.harness/adr-draft.md:

   # ADR-NNN: <Title>
   (NNN = next sequential number after the highest existing ADR in <ADR_DIR>, or 001 if none)

   **Status:** Proposed
   **Date:** <today YYYY-MM-DD>

   ## Context
   <Background, options considered, constraints>

   ## Decision
   <Chosen approach and why>

   ## Consequences

   **The agent should:**
   - <what to do going forward>

   **The agent should NOT:**
   - <anti-patterns to avoid>

   **Trade-offs accepted:**
   - <explicit downsides acknowledged>

   If no ADR is warranted, do NOT create adr-draft.md.

Write spec.md (and optionally adr-draft.md). Do not write any code.
```

Wait for the subagent to complete. Verify `.harness/spec.md` was written.

---

## Phase 2 — Plan Review (skip if `--yolo`)

Show the user the contents of `.harness/spec.md` and say:
> "Planner is done. Review the spec above — reply 'looks good' to proceed, or give feedback to revise."

If `.harness/adr-draft.md` exists, also show it and say:
> "The Planner also drafted an ADR (above). It will be committed to <ADR_DIR> after approval. Reply 'skip adr' to drop it, or include ADR feedback in your response."

If the user gives feedback, spawn a new Planner subagent with the previous spec/ADR and user feedback. Repeat until approved.

If `--yolo`, skip. If `--no-adr`, delete `.harness/adr-draft.md` if present.

---

## Phase 2b — Write ADR (if applicable)

If `.harness/adr-draft.md` exists:
1. `mkdir -p <ADR_DIR>`
2. Read the draft to get NNN and title slug.
3. Write to `<ADR_DIR>/ADR-<NNN>-<kebab-case-title>.md` (status: "Accepted")
4. `git add <ADR_DIR>/ADR-<NNN>-*.md && git commit -m "docs: add ADR-<NNN> <title>"`

---

## Phase 3 — Generator

Initialize: `ITERATION=1`. Write `{"iteration": 1, "status": "running", "baseCommit": "<BASE_COMMIT>"}` to `.harness/state.json`.

Spawn a Generator subagent:

```
You are an implementation engineer.

Repo root: <REPO_ROOT>
Working directory: cd to <REPO_ROOT> before running any commands.
Spec: <contents of .harness/spec.md>
Build command: <buildCommand>
<IF ITERATION > 1:>
Previous evaluation: <contents of .harness/iteration-<ITERATION-1>/feedback.md>
Fix every blocker listed there. Do not break criteria that passed.
</IF>

Steps:
1. cd <REPO_ROOT>
2. If the repo has a CLAUDE.md or AGENTS.md, read it for conventions.
3. If a context skill exists for this stack (e.g. java-context, js-context), activate it.
4. Read every file listed in the spec's "Files to touch" before writing anything.
5. Implement the spec following repo conventions.
6. Write the tests described in the spec's pass criteria.
7. Run <buildCommand> from <REPO_ROOT> to confirm compilation.
8. Commit: "harness: iteration <ITERATION> - <one line summary>"

Do not run the full test suite. Do not create a PR. Stop after committing.
```

---

## Phase 4 — Evaluator

Spawn an Evaluator subagent:

```
You are a code evaluator. Check whether the implementation passes every criterion in the spec.
Be skeptical. A criterion either passes or fails — no partial credit.

Repo root: <REPO_ROOT>
Working directory: cd to <REPO_ROOT> before running any commands.
Base commit: <BASE_COMMIT>
Spec: <contents of .harness/spec.md>
Iteration: <ITERATION>
Test command: <testCommand>
Output directory: <REPO_ROOT>/.harness/iteration-<ITERATION>/

Hard rules — non-negotiable:
- Do NOT modify any source files.
- Do NOT write outside .harness/iteration-<ITERATION>/.
- Do NOT pass if any criterion is unverified. When uncertain, fail.

Steps:

1. mkdir -p <REPO_ROOT>/.harness/iteration-<ITERATION>/

2. cd <REPO_ROOT>

3. TESTS: Run <testCommand>. Record exit code, pass/fail counts, full stack traces.

4. ADVERSARIAL REVIEW: Read git diff <BASE_COMMIT>...HEAD skeptically.
   Flag: bugs, race conditions, security issues, missing error handling, data loss,
   convention violations from CLAUDE.md/AGENTS.md. Every finding is a blocker.

5. CRITERIA CHECK: For each criterion in spec.md "Pass criteria", verify it against
   test output and the diff. Mark pass or fail with a one-sentence reason.

6. Write .harness/iteration-<ITERATION>/feedback.md:

   ## Iteration <ITERATION> Evaluation

   ### Test Results
   - Exit code: <0 or 1>
   - Passed: <N> / Failed: <N>
   - Failures: <stack traces or "none">

   ### Adversarial Review Findings
   <bulleted list or "none">

   ### Criteria
   - [pass/fail] <criterion> — <reason>

7. Write .harness/iteration-<ITERATION>/verdict.json:

   If ALL criteria pass AND no adversarial findings:
   {"result": "pass", "blockers": [], "iteration": <ITERATION>}

   Otherwise:
   {"result": "fail", "blockers": ["<blocker 1>", "<blocker 2>"], "iteration": <ITERATION>}

   The result field must be exactly the string "pass" or "fail". Nothing else.
```

Wait for the Evaluator to complete.

---

## Phase 5 — Loop or Proceed

Parse the verdict — treat ANY deviation as a fail:
```bash
VERDICT=$(jq -r .result <REPO_ROOT>/.harness/iteration-<ITERATION>/verdict.json 2>/dev/null)
```
If `jq` fails, if the file is missing, or if `VERDICT` is anything other than exactly `"pass"`: treat as `"fail"`.

**Hard rule:** Do not read `feedback.md` to make a judgment call. The verdict is `VERDICT` and nothing else.

**If `"pass"`:** proceed to Phase 6.

**If `"fail"`:**
- If `ITERATION >= MAX_ITERATIONS`: stop. Tell the user:
  > "Hit iteration cap (<MAX_ITERATIONS>). Last eval: `.harness/iteration-<ITERATION>/feedback.md`. Review what's blocking and either increase the cap with `--cap N` or adjust the spec."
- Otherwise: increment `ITERATION`, update `.harness/state.json`, go back to Phase 3.

---

## Phase 6 — Codex Review

First, check if Codex is available:
```bash
command -v codex >/dev/null 2>&1
```
If not found, print a warning — "codex not found on PATH, skipping external review" — and proceed to Phase 7.

If available, run from `REPO_ROOT`:
```bash
codex review --base <BASE_BRANCH> "$(cat .harness/spec.md)"
```

Fix any issues Codex raises, re-run tests, commit `"harness: codex fixes"`, re-run Codex once to confirm clean. If Codex flags something intentional, note it for the PR — don't change the code.

---

## Phase 7 — Done

Update `.harness/state.json` to `{"iteration": <ITERATION>, "status": "done", "baseCommit": "<BASE_COMMIT>"}`.

Report: iterations taken, what was implemented, ADR written (if any), suggested next step (PR or review).

Leave `.harness/` — it's the implementation record. The spec and per-iteration feedback are useful PR description material.
