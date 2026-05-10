---
name: feature-plan
description: |
  Plan a large feature: generate 3 plan document versions (coding agent, engineering team, review agent),
  create issue tickets, and write a state file to drive the feature-ticket workflow.
  Use when the user says "plan a feature", "feature plan", "/feature-plan", or wants to start a large feature.
user-invocable: true
---

# Feature Planning Workflow

## Step 0 — Resolve Environment

**Repos root** — the parent directory where your repos live. Check in order:
1. `$REPOS_ROOT` environment variable
2. Ask the user: "Where do your repos live? (e.g. ~/Projects)"

**User identity:** `git config user.email` and `git config user.name`

## Step 1 — Understand the Feature

Feature description is in `$ARGUMENTS`. If empty, ask the user.

If a context skill exists for this stack, activate it. Read the CLAUDE.md or AGENTS.md of any affected repos. Ask the user which repos are in scope if unclear.

## Step 2 — Create the Plan Directory

`<REPOS_ROOT>/_features/<feature-slug>/` — kebab-case slug from the feature description.

## Step 3 — Generate the Three Plan Documents

### plan-coding.md — For coding agents
Full context:
- Feature summary (2-3 sentences)
- Affected repos and why
- Current architecture relevant to this feature
- Constraints and gotchas
- Ordered list of tickets with: title, description, acceptance criteria, affected repo(s), whether e2e tests are needed, whether docs are needed
- Testing strategy per ticket
- Deploy order and dependencies

### plan-team.md — For engineering team review
Design doc format:
- Problem statement
- Proposed solution and key design decisions
- Alternatives considered and why rejected
- API contracts (new/changed interfaces, schemas, endpoints)
- Data model changes
- Cross-service impact and migration strategy
- Risks and open questions
- Rollout plan

Omit: implementation details, class names, method signatures.

### plan-review.md — For adversarial/review agent
Condensed:
- What is changing (1-2 sentences each)
- Why
- Key risks and edge cases to focus on
- Ticket list with titles only

## Step 4 — Create Issue Tickets

Use your issue tracker to create a ticket for each item in plan-coding.md.

**If using GitHub Issues:** use `gh issue create`
**If using Jira:** use the jira-plugin:jira skill if available, otherwise the Jira CLI or API
**If using Linear:** use the Linear CLI or API

For each ticket:
- Title: from plan-coding.md
- Description: the description + acceptance criteria
- Assignee: `git config user.email`

Record each ticket ID in execution order.

## Step 5 — Write the State File

Write `~/.dev-harness/feature-state.json`:

```json
{
  "feature": "<feature description>",
  "featureSlug": "<kebab-case-slug>",
  "reposRoot": "<REPOS_ROOT>",
  "planDir": "<REPOS_ROOT>/_features/<feature-slug>",
  "tickets": [
    {
      "id": "<ticket-id>",
      "title": "<title>",
      "repo": "<repo name>",
      "status": "todo",
      "needsE2e": false,
      "needsDocs": false,
      "prUrl": null,
      "worktreePath": null,
      "branch": null
    }
  ],
  "currentIndex": 0,
  "completedCount": 0
}
```

Create `~/.dev-harness/` if it doesn't exist.

## Step 6 — Summary

Tell the user:
- Plan docs location: `<REPOS_ROOT>/_features/<slug>/`
- Share `plan-team.md` with your team
- Ticket IDs in order
- How to start: `/feature-ticket`
- Which tickets can be parallelized
