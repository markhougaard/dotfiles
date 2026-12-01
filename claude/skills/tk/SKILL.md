---
name: tk
description: Track and sequence work with the `tk` ticket system. Use when decomposing an approved plan into tickets, when the user asks "what's next" / "do this next" / "what should I work on", when they mention tickets, backlog, blocked work, or dependencies between tasks, and any time `tk` itself comes up. Also use before starting multi-step implementation work so the steps are tracked rather than held in memory.
---

# `tk` — sequential work tracking

`tk` is a minimal ticket system (`wedow/ticket` 0.3.2: Homebrew on the Mac, `~/.local/bin/tk` on Linux).
Tickets are markdown files with YAML frontmatter in a per-project `.tickets/`.
Its value here is the dependency graph: chain tickets in execution order and
`tk ready` becomes a self-advancing queue of exactly what to do next.

## Command reference

```
tk create "<title>" [opts]     Create ticket, prints the new ID
    -d, --description <text>
    --design <text>            Design notes
    --acceptance <text>        Acceptance criteria
    -t, --type <t>             bug|feature|task|epic|chore   [default: task]
    -p, --priority <0-4>       0 = highest                   [default: 2]
    -a, --assignee <name>
    --parent <id>
    --tags a,b,c
    --external-ref <ref>       e.g. gh-123, JIRA-456

tk dep <id> <dep-id>           <id> depends on <dep-id>
tk dep tree [--full] <id>      Show the dependency tree
tk dep cycle                   Find cycles among open tickets
tk undep <id> <dep-id>
tk link <id> <id>...           Symmetric, non-blocking association
tk unlink <id> <target-id>

tk ready [-a X] [-T X]         Open/in-progress tickets with all deps resolved
tk blocked [-a X] [-T X]       Open/in-progress tickets with unresolved deps
tk ls [--status=X] [-a X] [-T X]
tk closed [--limit=N]          Recently closed (default 20, by mtime)

tk start <id>                  → in_progress
tk close <id>                  → closed
tk reopen <id>                 → open
tk status <id> <open|in_progress|closed>

tk show <id>                   Display a ticket
tk add-note <id> [text]        Append timestamped note (or pipe via stdin)
tk edit <id>                   Open in $EDITOR — interactive, avoid in agent work
tk query [jq-filter]           All tickets as JSON
```

Partial ID matching works everywhere an `<id>` is taken: `tk show 5c4` resolves
`ntv-5c46`. Use it to keep commands short, but prefer full IDs when reporting to
the user.

`tk edit` opens an interactive editor — never call it. To change a ticket's body,
use `tk add-note`; to change its state, use the status commands.

## Decomposing a plan into tickets

Do this for **every** approved plan, before writing any implementation code.

1. **Epic first.** `tk create "<plan title>" -t epic -p 1` — capture the ID.
2. **One ticket per discrete plan step**, each with `--parent <epic-id>`. Fill
   `--acceptance` from the plan's verification section so "done" is checkable,
   not a judgment call. Put the step's substance in `-d`.
3. **Chain in execution order.** For consecutive steps A then B: `tk dep <B> <A>`.
   This is what makes `tk ready` show one item at a time and advance itself as
   tickets close.
4. **Parallel steps share a predecessor.** Steps that genuinely don't depend on
   each other get no dep between them — both depend on the last step that must
   precede them. Don't serialize work that isn't serial.
5. **Keep the epic out of the queue.** An epic with no deps is itself always
   "ready" and pollutes the queue. Make it depend on the chain's terminal
   step(s): `tk dep <epic-id> <last-step-id>` (one dep per leaf if the chain
   branches). The epic then becomes ready exactly when every step is closed —
   close it as the capstone.
6. **Priority:** `-p 0` blocking or urgent · `-p 1` core plan steps · `-p 2`
   default · `-p 3+` nice-to-have.
7. **Start the first ticket** (`tk start <id>`) and report the chain back to the
   user as IDs + titles, then begin the work.

Run `tk dep cycle` after building a non-linear chain to confirm you haven't
created a cycle.

## Choosing what to do next

When the user says "do this next", "what's next", or runs `/next`:

- If something is already `in_progress` (`tk ls --status=in_progress`), resume
  that rather than starting new work.
- Otherwise `tk ready` → **lowest priority number wins**; break ties by
  dependency depth (deeper in the chain first, since it unblocks more), then by
  creation order.
- `tk start <id>`, then do the work.
- If `tk ready` is empty but `tk blocked` is not, report what's blocking and on
  what — do not invent work to fill the gap.
- Keep one ticket `in_progress` at a time unless the user says otherwise.

## Finishing work

Always `tk add-note` **before** `tk close`. The note is the durable record — it
should say what changed, which files, and how it was verified:

```
tk add-note ntv-0w8l "scene/labels.ts: DOM-overlay labels projected onto node
positions each frame; distance-based LOD with closest-N caps. Verified via
Playwright on the 601-node graph: 0 labels at overview → 44 when zoomed, 0
errors. Tunables: MAX_*_LABELS, D_NEAR/D_FAR."
tk close ntv-0w8l
```

For long notes, pipe via stdin: `tk add-note <id> < notes.txt`.

If work is abandoned rather than completed, add a note saying why, then
`tk close` it — don't leave dead tickets open in the queue.

## Bootstrapping and guardrails

- `tk create` auto-creates `.tickets/` in the cwd when no parent directory has
  one. Every other command errors instead.
- **Ticket IDs derive from `basename $PWD`** (first letter of each hyphen- or
  underscore-separated segment + a 4-char hash), so **always run `tk create`
  from the project root**. Running it from `src/` creates a second `.tickets/`
  in the wrong place with wrong-prefixed IDs.
- `tk` walks *up* parent directories looking for `.tickets`. A stray
  `~/.tickets` would therefore swallow every project under the home directory —
  **never create one.** Per-project stores only.
- No `.tickets` found is exit 1 with
  `Error: no .tickets directory found (searched parent directories)`. That means
  "this isn't a tracked project" — report it, don't silently initialize a store
  somewhere arbitrary. Initialize only at a genuine project root, and say so.
- `TICKETS_DIR` overrides discovery entirely if a store must live off-path.
