#!/usr/bin/env bash
# PostToolUse hook (matcher: ExitPlanMode): after a plan is approved, require it
# to be decomposed into a dependency-ordered `tk` ticket chain.
# Fails open — any unexpected condition exits 0 with no output.
set -uo pipefail

# Drain stdin so the caller never hits EPIPE.
cat >/dev/null 2>&1 || true

TK=$(command -v tk 2>/dev/null || true)
for c in /opt/homebrew/bin/tk "$HOME/.local/bin/tk"; do
    [ -n "$TK" ] && break
    [ -x "$c" ] && TK=$c
done
[ -n "$TK" ] || exit 0
[ -x "$TK" ] || exit 0

# The home directory is never a project root — don't create a store there.
[ "$PWD" = "$HOME" ] && exit 0

read -r -d '' CONTEXT <<'EOF'
The plan was just approved. Before writing any implementation code, record it in
`tk` so the work is tracked and sequenced:

1. `tk create "<plan title>" -t epic -p 1` — capture the epic ID.
2. One ticket per discrete plan step, each `--parent <epic-id>`, with
   `--acceptance` filled from the plan's verification section.
3. Chain them in execution order: for consecutive steps A then B, `tk dep <B> <A>`.
   Steps that genuinely parallelize depend on their shared predecessor instead of
   on each other.
4. Keep the epic out of the ready queue: `tk dep <epic-id> <last-step-id>` (one
   per leaf if the chain branches), so it becomes ready only once every step is
   closed.
5. `tk start` the first ticket, report the chain to the user as IDs + titles,
   then begin the work.
6. As each step finishes: `tk add-note <id>` with what changed and how it was
   verified, then `tk close <id>` — the next ticket becomes ready automatically.

If `tk` reports no .tickets directory and this is the project root, `tk create`
initializes one here. Run it from the project root — ticket ID prefixes derive
from the directory name. Never create .tickets in $HOME.
EOF

if command -v jq >/dev/null 2>&1; then
    printf '%s' "$CONTEXT" | jq -Rs \
        '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:.}}'
else
    ESCAPED=$(printf '%s' "$CONTEXT" \
        | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' \
        | awk 'BEGIN{ORS=""} NR>1{print "\\n"} {print}')
    printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}' "$ESCAPED"
fi

exit 0
