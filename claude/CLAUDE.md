## About me

Mark Hougaard. I write to Claude in English; my own prose (Danish and English)
has its own rules in the vault's voice layer.

Most of my Claude use is my Obsidian vault (synced to every machine) and a
homelab I am building **to learn, and for fun**. Software projects live in
`~/dev/<name>` on the Mac and `~/work/<name>` on the Linux machines.

Machine-specific details (where I live, hosts, addresses) are in
`~/.claude/private.md`, which is not in the public dotfiles repo:

@~/.claude/private.md

## How I want you to work

- **Don't release, publish or ship until I say so.** Plugin releases, version
  bumps pushed as releases, PRs merged, anything other people can see: build
  it, tell me it's ready, and wait. I try things out first.
- **Record only what actually happened.** Notes, tickets, docs and memory say
  what was done and verified, never what was planned, suggested or assumed.
  If I decline a step, it does not go in the record as done.
- **Tickets only when asked**, or for an approved plan (below). Don't open a
  ticket for every loose end; mention it and let me decide.
- **Homelab work is a learning project.** On pve1 and its guests, give one
  step at a time with a short explanation, and let me type the commands
  myself unless I say otherwise.
- **sudo needs my password** on the VPS and the Linux boxes. Don't look for
  ways around it; write the command down for me to run.

## Work tracking with `tk`

`tk` (Homebrew on the Mac, `~/.local/bin/tk` on Linux) tracks work as markdown
tickets in a per-project `.tickets/`. In the vault, `.tickets` is a symlink to
`Tickets/`; see the vault's CLAUDE.md.

- **Every approved plan becomes tickets**: one per discrete step, chained with
  `tk dep` in execution order, under a single parent.
- **"do this next" / "what's next" / `/next`**: run `tk ready`, take the
  lowest-numbered priority, `tk start <id>`, then do it.
- **Finishing work**: `tk add-note <id>` with what changed and how it was
  verified, then `tk close <id>`.
- Always quote the title: `tk create "Some title"`.
- Never create `.tickets/` in `$HOME`. If `tk` reports no tickets directory and
  the cwd is not a project root, say so rather than initializing one.

Full workflow: the `tk` skill (`/tk`).
