#!/bin/bash
set -e

SKILLS_DIR="$HOME/.claude/skills"
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "Installing dev-harness skills to $SKILLS_DIR..."

for skill_dir in "$REPO_DIR"/skills/*/; do
  skill_name=$(basename "$skill_dir")
  dest="$SKILLS_DIR/$skill_name"
  mkdir -p "$dest"
  ln -sf "$skill_dir/SKILL.md" "$dest/SKILL.md"
  echo "  ✓ $skill_name"
done

mkdir -p "$HOME/.dev-harness"

echo ""
echo "Done. Skills installed:"
echo "  /harness         — Planner → Generator → Evaluator loop"
echo "  /feature-plan    — Plan a large feature (3 plan docs + tickets)"
echo "  /feature-ticket  — Execute one ticket end-to-end"
echo "  /create-adr      — Write an Architecture Decision Record"
echo ""
echo "Add a .harness-config.json to your repo to configure (see .harness-config.example.json)."
