---
name: create-adr
description: |
  Create an Architecture Decision Record (ADR) for a significant architectural decision.
  Use when the user says "/create-adr", "write an ADR", "document this decision", or "record this architecture decision".
user-invocable: true
---

# Create ADR

Write an Architecture Decision Record documenting a significant architectural decision.

## Setup

Determine `REPO_ROOT`: `git rev-parse --show-toplevel`

Read `<REPO_ROOT>/.harness-config.json` for `adrDir` (default: `docs/adr`).
Set `ADR_DIR = <REPO_ROOT>/<adrDir>`.

## Step 1 — Gather Context

The decision to document is in `$ARGUMENTS`. If empty, ask the user:
> "What architectural decision do you want to document? Describe the context, what you decided, and why."

Also ask (if not in `$ARGUMENTS`):
- What alternatives were considered?
- What trade-offs are you accepting?

## Step 2 — Find Next ADR Number

```bash
ls <ADR_DIR>/ADR-*.md 2>/dev/null | sort | tail -1
```

Extract the number and increment by 1. If no ADRs exist, start at 001.

## Step 3 — Write the ADR

Create `<ADR_DIR>/ADR-<NNN>-<kebab-case-title>.md`:

```markdown
# ADR-NNN: <Title>

**Status:** Accepted
**Date:** <today YYYY-MM-DD>

## Context

<Background on the problem. What options were evaluated? What constraints apply?>

## Decision

<The chosen approach and why. Be specific.>

## Consequences

**The agent should:**
- <what to do going forward>

**The agent should NOT:**
- <anti-patterns to avoid>

**Trade-offs accepted:**
- <explicit acknowledgment of downsides>
```

## Step 4 — Commit

```bash
mkdir -p <ADR_DIR>
git add <ADR_DIR>/ADR-<NNN>-*.md
git commit -m "docs: add ADR-<NNN> <title>"
```

Tell the user the ADR was written and committed.
