# Role: Claude host

A machine where Claude Code runs all the time, working in `~/work`, and is reached
through Remote Control (claude.ai or the Claude app) instead of over SSH. Apply it
after `ubuntu/AGENTS.md` and `vm.md`/`metal.md`. It depends on items 2 (zsh), 6
(dotfiles linked) and 9 (Claude Code) there.

## 1. Signed in, `~/work` trusted

- Must be: `~/work` exists, Claude Code is signed in, and the workspace-trust
  prompt for `~/work` has been accepted. Without that, the unattended session
  stops at the prompt.
- Check: `jq '.projects["'"$HOME"'/work"].hasTrustDialogAccepted' ~/.claude.json`
  prints `true`.
- Fix: the user runs `cd ~/work && claude` once, signs in, and accepts the prompt
  (interactive).

## 2. Lingering

- Must be: user services run without anyone logged in, and keep running after a
  logout.
- Check: `loginctl show-user "$USER" -p Linger` = `Linger=yes`.
- Fix: `sudo loginctl enable-linger "$USER"`

## 3. The claude-rc unit

`ubuntu/systemd/claude-rc.service` starts `claude remote-control` in a tmux session
on its own socket (`tmux -L claude`), and restarts claude whenever it exits.

| Must be | Check | Fix |
|---|---|---|
| unit installed | `diff ubuntu/systemd/claude-rc.service ~/.config/systemd/user/claude-rc.service` shows nothing | `install -m 644 ubuntu/systemd/claude-rc.service ~/.config/systemd/user/ && systemctl --user daemon-reload` |
| enabled and running | `systemctl --user is-enabled claude-rc` = `enabled`, `is-active` = `active` | `systemctl --user enable --now claude-rc` |
| claude is up | `tmux -L claude capture-pane -pt claude \| tail` shows Remote Control waiting or connected, not a login or trust prompt | item 1 |

- The session is named after the host (`RC_NAME=%H`), so two hosts never look the
  same in the Remote Control list. To give one machine another name, use a
  machine-local drop-in. It isn't tracked, and the `diff` check above ignores it:
  `~/.config/systemd/user/claude-rc.service.d/name.conf` containing
  `[Service]` and `Environment=RC_NAME=<name>`. Report one that exists.
- `SHELL=/usr/bin/zsh` in the unit gives Claude's Bash tool the login `PATH`.
  It needs item 2 of `AGENTS.md`. Before that, zsh starts without the dotfiles.
- **Restarting the unit ends the Remote Control session, including the one applying
  this file if it runs there.** Install or change the unit as the very last step
  of an apply, say so first, and tell the user to reconnect. If you're the session
  running inside it, start the restart detached so it can finish after you're gone:
  `systemd-run --user --on-active=5 systemctl --user restart claude-rc`.
  A Claude started from an SSH login isn't inside the unit (its parent is
  `sshd-session`, not `tmux -L claude`), so a restart doesn't touch it.
- Straight after a restart, the pane may show one
  `This folder is already served by a terminal claude remote-control` /
  `claude exited (69)`. The old process hasn't let go of `~/work` yet, and the
  loop's retry 5 s later succeeds. That's expected. It's a problem only if it
  repeats: then another `claude remote-control` is serving `~/work`
  (`pgrep -ax claude | grep ' remote-control'` lists more than one; `-x` matches
  only processes named `claude`, not the tmux and zsh wrappers whose command line
  contains the same words), so report it.
- To look at the session by hand: `tmux -L claude attach -t claude`, and detach with
  `Ctrl+A d` (the prefix from `.tmux.conf`).

## 4. Repos

None by default (`AGENTS.md`, "Where things live"). Clone others on request into
`~/work/<repo>`.

## 5. Shared Claude config

- Must be: the private repo `markhougaard/claude-config` is cloned to
  `~/dotfiles/claude` and linked, so `~/.claude/CLAUDE.md`, the `tk` and `next`
  skills and the `tk` hooks match every other machine. The hooks are registered
  in `~/.claude/settings.json`.
- Check: `readlink ~/.claude/CLAUDE.md` = `$HOME/dotfiles/claude/CLAUDE.md`, and
  `jq '.hooks | keys' ~/.claude/settings.json` lists `SessionStart` and
  `PostToolUse`.
- Fix: `gh repo clone markhougaard/claude-config ~/dotfiles/claude &&
  ~/dotfiles/link.sh`, then merge `~/dotfiles/claude/settings-hooks.example.json`
  into `~/.claude/settings.json` without dropping its existing keys. Needs `gh`
  signed in with access to the private repo.

## Set up by hand: report only

These exist on some Claude hosts and are deliberately not tracked yet, because
each is specific to one machine and holds a secret. In a check, list what's there
by name, check that secret files are mode `600` (a CA certificate is public and
needn't be), and change nothing. Never print a header or token.

- MCP servers in `~/.claude.json` (`jq '.mcpServers | keys'`), e.g. Home Assistant.
- Permissions in `~/.claude/settings.json`, e.g. the Home Assistant read-only
  allow list and the deny list for its action tools.
- Service credentials in `~/.config/<service>/`, e.g. `homeassistant/auth-header`,
  `proxmox/auth-header` and `proxmox/pve-root-ca.pem`.

When a second host needs one of these, make it a numbered item here: track what
isn't secret (the URL, the allow/deny list), have the user put the token in
`~/.config/<service>/` themselves, and read it from there (for MCP, with a
`headersHelper`).
