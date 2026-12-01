#!/usr/bin/env bash
# SessionStart hook: inject the project's `tk` queue into session context.
# Fails open — any unexpected condition exits 0 with no output.
set -uo pipefail

# Hooks run non-interactive; /opt/homebrew/bin may not be on PATH.
TK=$(command -v tk 2>/dev/null || true)
for c in /opt/homebrew/bin/tk "$HOME/.local/bin/tk"; do
    [ -n "$TK" ] && break
    [ -x "$c" ] && TK=$c
done
[ -n "$TK" ] || exit 0
[ -x "$TK" ] || exit 0

# The home directory is never a project root.
[ "$PWD" = "$HOME" ] && exit 0

# Exits 1 when no .tickets/ exists in cwd or any parent — not a tracked project.
READY=$("$TK" ready 2>/dev/null) || exit 0

ACTIVE=$("$TK" ls --status=in_progress 2>/dev/null) || ACTIVE=""

# Cap each list so a large backlog can't flood the context window.
READY=$(printf '%s' "$READY" | head -n 20)
ACTIVE=$(printf '%s' "$ACTIVE" | head -n 20)

[ -z "$READY" ] && [ -z "$ACTIVE" ] && exit 0

CONTEXT="This project tracks work with \`tk\` (tickets in .tickets/)."
if [ -n "$ACTIVE" ]; then
    CONTEXT="${CONTEXT}"$'\n\n'"In progress:"$'\n'"${ACTIVE}"
fi
if [ -n "$READY" ]; then
    CONTEXT="${CONTEXT}"$'\n\n'"Ready (deps resolved, lowest priority number first):"$'\n'"${READY}"
fi
CONTEXT="${CONTEXT}"$'\n\n'"When asked what to do next, resume anything in progress; otherwise take the top ready ticket and \`tk start\` it. See the \`tk\` skill for conventions."

# JSON-encode via jq when available, else a minimal escaper.
if command -v jq >/dev/null 2>&1; then
    printf '%s' "$CONTEXT" | jq -Rs \
        '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:.}}'
else
    ESCAPED=$(printf '%s' "$CONTEXT" \
        | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' \
        | awk 'BEGIN{ORS=""} NR>1{print "\\n"} {print}')
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}' "$ESCAPED"
fi

exit 0
