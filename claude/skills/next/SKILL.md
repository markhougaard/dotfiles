---
name: next
description: Pull the next piece of work off the `tk` queue and start it. Use when the user says "do this next", "what's next", "next ticket", "what should I work on", or otherwise asks to continue sequential tracked work.
---

# `/next` — take the next ticket

1. **Resume before starting.** Run `tk ls --status=in_progress`. If anything is
   already in progress, resume that ticket rather than starting a new one — say
   which one you're picking up, then continue the work.
2. **Otherwise pull from the ready queue.** Run `tk ready`. Pick the **lowest
   priority number**; break ties by dependency depth (deeper in the chain first,
   since finishing it unblocks more), then creation order.
3. `tk show <id>` to load the full description and acceptance criteria, then
   `tk start <id>`, then do the work.
4. **Empty queue.** If `tk ready` is empty, run `tk blocked`. Report what's
   blocked and on what. Do not invent work to fill the gap.
5. **Not a tracked project.** If `tk` exits with
   `no .tickets directory found`, say so and offer to create the first ticket —
   but only at a genuine project root, never in `$HOME`.

On completion, `tk add-note <id>` with what changed and how it was verified, then
`tk close <id>`. Full conventions: the `tk` skill.
