#!/usr/bin/env bash
# Import existing skills into the canonical .agents/skills/ folder.
#
# Sources, in order:
#   1. $1 if given: a folder containing <skill>/SKILL.md subfolders,
#      or a ".claude" folder (uses its skills/ subfolder)
#   2. ./.claude/skills in this repo
#   3. ~/.claude/skills on this machine
#
# Examples:
#   bash scripts/import-claude-skills.sh                       # from Claude config
#   bash scripts/import-claude-skills.sh ~/team-old-repo/.claude
#   bash scripts/import-claude-skills.sh ~/shared-skills --force
#
# afterwards: python3 scripts/sync-adapters.py && bash scripts/check-template.sh
set -euo pipefail
cd "$(dirname "$0")/.."

SRC=""
FORCE=0
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    *) SRC="$arg" ;;
  esac
done

resolve_src() {
  local cand="$1"
  if [ -d "$cand/skills" ] && [ -d "$cand/agents" ]; then echo "$cand/skills"; return; fi
  if [ -d "$cand/.claude/skills" ]; then echo "$cand/.claude/skills"; return; fi
  echo "$cand"
}

if [ -n "$SRC" ]; then
  SRC="$(resolve_src "$SRC")"
elif [ -d ".claude/skills" ]; then
  SRC=".claude/skills"
elif [ -d "$HOME/.claude/skills" ]; then
  SRC="$HOME/.claude/skills"
else
  echo "No skills source found. Pass one, e.g.:" >&2
  echo "  bash scripts/import-claude-skills.sh ~/path/to/.claude" >&2
  echo "  bash scripts/import-claude-skills.sh ~/path/to/skills-root" >&2
  exit 1
fi

[ -d "$SRC" ] || { echo "Source not found: $SRC" >&2; exit 1; }
echo "Importing skills from: $SRC"

imported=0; skipped=0
for skill in "$SRC"/*/; do
  [ -f "$skill/SKILL.md" ] || continue
  name="$(basename "$skill")"
  dest=".agents/skills/$name"
  if [ -e "$dest" ] && [ "$FORCE" != "1" ]; then
    echo "SKIP $name (already exists; use --force to overwrite)"
    skipped=$((skipped+1)); continue
  fi
  mkdir -p "$dest"
  cp -R "$skill". "$dest"/
  echo "IMPORTED $name"
  imported=$((imported+1))
done

echo "Imported: $imported, skipped: $skipped"
if [ "$imported" -gt 0 ]; then
  echo "Next: python3 scripts/sync-adapters.py && bash scripts/check-template.sh"
fi
