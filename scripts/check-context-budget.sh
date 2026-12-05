#!/bin/sh
# Every session loads home/AGENTS.md and every skill's description, so both
# are charged to all work, needed or not. Fail when either outgrows its
# budget. Raising a budget is allowed, but as a visible change in this file.

set -e

AGENTS_MAX=9000
DESCRIPTIONS_MAX=6000

root=$(git rev-parse --show-toplevel)
cd "$root"

agents=$(wc -c < home/AGENTS.md | tr -d ' ')

descriptions=0
for f in home/.claude/skills/*/SKILL.md; do
  n=$(sed -n 's/^description: //p' "$f" | head -n 1 | tr -d '\n' | wc -c | tr -d ' ')
  descriptions=$((descriptions + n))
done

status=0
if [ "$agents" -gt "$AGENTS_MAX" ]; then
  echo "home/AGENTS.md is $agents bytes, over its budget of $AGENTS_MAX. Cut it, or raise AGENTS_MAX in $0." >&2
  status=1
fi
if [ "$descriptions" -gt "$DESCRIPTIONS_MAX" ]; then
  echo "Skill descriptions total $descriptions bytes, over their budget of $DESCRIPTIONS_MAX. Cut them, or raise DESCRIPTIONS_MAX in $0." >&2
  status=1
fi
exit $status
