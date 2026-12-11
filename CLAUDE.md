# Dotfiles Repository

Personal dotfiles for shell configuration, git settings, and development environment
setup. Supports macOS workstations and headless Ubuntu servers from one repo.

## Overview

An ordinary git repo cloned to `~/dotfiles`. `link.sh` symlinks files into `$HOME`.
There is no `dot` alias and no bare repo — plain `git` works in `~/dotfiles`.

## Repository Structure

```
home/                   Shared config, linked on every platform
  .zshrc                oh-my-zsh, plugins, NVM, prompt, shared functions
  .zshrc.pre.local      XDG paths: oh-my-zsh, Pure, NVM, npm, history, caches (item 12)
  .gitconfig            identity, aliases, colors, diff-so-fancy
  .gitignore_global     linked to ~/.config/git/ignore (core.excludesfile)
  .tmux.conf            Ctrl+A prefix, mouse on, 50k scrollback, prefix k palette
  .hushlogin
gnupg/
  gpg.conf              Preferences only - linked via the shared links.conf
  mark-hougaard.asc     PUBLIC key. Secret keys are never tracked.
tmux/                   Linked into ~/.config/tmux/ by the shared links.conf
  palette.tsv           Command palette actions: label<TAB>tmux command
  palette.sh            fzf over palette.tsv; prints the chosen command
ghostty/
  config                Terminal config (macOS and Linux); Cmd-K sends prefix k
claude/                 Private repo markhougaard/claude-config, cloned here, gitignored (README, "Claude Code config")
links.conf              Shared links outside the top level of $HOME
macos/
  gnupg/
    gpg-agent.conf      Cache TTLs + pinentry-mac (platform-local path)
  home/
    .zshenv             SHELL_SESSIONS_DISABLE=1 (Apple's /etc/zshrc, before ~/.zshrc)
    .zprofile           Homebrew shellenv
    .zshrc.local        VS Code EDITOR, CLICOLOR/LSCOLORS, notif()
    .gitconfig.local    VS Code as editor/difftool/mergetool; linked to ~/.config/git/config.local
  vscode/
    settings.json       Linked via links.conf, not home/
    keybindings.json
  links.conf            Link targets outside the top level of $HOME
  Brewfile              Homebrew packages, casks, Mac App Store apps
  defaults.sh           ~150 `defaults write` system preferences
  verify.sh             Reads defaults.sh settings back and reports drift; runs check-home.sh
  check-home.sh         Reports anything at the top of ~ not in home-allowed (XDG)
  home-allowed          Allowed top-of-~ entries on the Mac, one reason each
  iterm2-marks.json     iTerm2 dynamic profile
  install.sh
ubuntu/
  home/
    .zshenv             skip_global_compinit (Ubuntu's /etc/zsh/zshrc runs its own)
    .zprofile           pyenv shims (guarded)
    .zshrc.local        vim EDITOR
    .gitconfig.local    vim as editor; linked to ~/.config/git/config.local
  bin/ob                ob wrapper: pins obsidian-headless to apt's node
  systemd/
    obsidian-sync.service  continuous Obsidian Sync of ~/work/vault; copied, not linked
    openssh-agent.service  per-user agent where OpenSSH has no ssh-agent.socket (24.04)
    claude-rc.service      Claude Code Remote Control in tmux (roles/claude-host.md)
  links.conf            ~/.local/bin/ob
  AGENTS.md             The state every Ubuntu machine should be in: check + fix per
                        item. Replaces an install script; read it to set up or audit
  vm.md                 Applied on top when systemd-detect-virt --vm != none
  metal.md              Applied on top on real hardware (placeholder)
  roles/                One file per job a machine can have; applied last
    claude-host.md
    coder-host.md       Self-hosted Coder server + Docker (VM 103)
install.sh              Coder workspaces only: oh-my-zsh, plugins, Pure,
                        diff-so-fancy, then link.sh ubuntu (refuses without $CODER)
link.sh                 Symlinks home/ then <platform>/home/ into $HOME,
                        then applies any links.conf
```

## Key Patterns

- **Plain repo + symlinks**: `link.sh [macos|ubuntu]` links `home/` first, then the
  platform directory on top. Existing files are moved to a backup folder
  (`~/.local/state/dotfiles/backup/<timestamp>/`, both platforms), keeping their
  path under `$HOME` so two files
  with the same basename can't collide. Idempotent; supports `--dry-run`.
- **Relocated home/ files**: a `home/` file that the platform's `links.conf` also
  lists is linked only there, and its old top-level link is removed. Both platforms
  use this to put `.gitconfig`, `.gitignore_global`, `.tmux.conf` and
  `.gitconfig.local` in `~/.config/{git,tmux}/`. A real file at the old top-level path is reported as `SHADOW` and left
  alone.
- **Two link mechanisms**: the `home/` convention covers dotfiles at the top level of
  `$HOME`. Anything deeper (VS Code's `Library/Application Support/...`) goes in a
  `links.conf` as `<source> <destination>` — first field is the source, the rest of
  the line is the destination, so paths with spaces need no quoting. A missing source
  or malformed line is reported and `link.sh` exits non-zero, rather than aborting
  half-linked.
- **Machine-local skips**: `link.sh` leaves alone any destination listed in
  `~/.config/dotfiles/skip` (untracked; one path per line, `~`/`$HOME` expanded, `#`
  comments) and prints `skip` for it. Use it when another repo owns that path on one
  machine, e.g. the server, where `/opt/multisite` installs `ob` and runs Obsidian
  Sync as a system unit, so `~/.local/bin/ob` is skipped. A platform-wide exception
  belongs in the platform's files instead.
- **Private dirs**: `PRIVATE_DIRS` in `link.sh` (today just `~/.gnupg`) are created
  `700` and set back to `700` on every run. gpg warns about a group-writable homedir,
  and `mkdir -p` would create it with the default umask.
- **systemd units are copied, never linked**: systemd treats a symlinked unit as
  "linked", and `systemctl disable`/`reenable` deletes the link and its
  `.wants/` entry. `ubuntu/AGENTS.md` copies them with `install` and checks with `diff`.
- **Stale-link pruning**: `link.sh` deletes top-level `$HOME` symlinks that point
  into this repo at a source that no longer exists, so removing a file from `home/`
  cleans up after itself. It deliberately ignores links pointing elsewhere, broken
  or not — those aren't ours to remove.
- **Shared base, platform fragments**: two files with the same name can't both be
  linked, so the shared files load platform ones by name — `home/.zshrc` sources
  `~/.zshrc.pre.local` (top, before oh-my-zsh: the shared XDG paths) and
  `~/.zshrc.local` (bottom); `home/.gitconfig` ends with an `[include]` of
  `~/.config/git/config.local`, which each platform links to its own file. A
  missing include is ignored. Put anything cross-platform in `home/`
  and only the divergence in the platform fragment.
- **tmux command palette**: prefix k (Cmd-K in Ghostty) opens `palette.sh` in a
  `display-popup`. The script is a filter: it prints the chosen command, and the
  binding `source-file`s it after the popup closes. Running it inside the popup
  breaks any action that opens a popup or prompt of its own (a popup command run
  inside a popup modifies that popup). tmux does not expand `#{}` in a popup's
  shell command, so the popup finds the socket path through `$TMUX`. Actions are
  plain tmux syntax, as typed at `prefix :`; add one by adding a line.
- **Oh-My-Zsh** with plugins: git, zsh-autosuggestions, zsh-syntax-highlighting, zsh-z.
- **XDG on every platform, one file**: the XDG paths live in the shared
  `home/.zshrc.pre.local`, so the Mac and Ubuntu can't drift apart. Everything in it
  must be harmless on both. Never add a `<platform>/home/.zshrc.pre.local`: link.sh
  links the platform directory second, so it would replace the shared file. Platform
  extras go in `.zshenv` or `.zshrc.local`. The shared `.zshrc` still uses
  `${ZSH:-~/.oh-my-zsh}`, `${NVM_DIR:-~/.nvm}` and `${PURE_DIR:-~/.zsh/pure}`, so a
  machine that hasn't linked `.zshrc.pre.local` keeps working on the old paths.
  Keep that pattern: the XDG path in `.zshrc.pre.local`, today's path as the
  fallback. On a machine whose data still sits at the old paths, move the data
  before linking `.zshrc.pre.local` (or list it in `~/.config/dotfiles/skip`
  until then): linking it first points zsh at directories that don't exist yet.
  The Mac's data is already at the XDG paths.
- **Pure prompt** in `~/.local/share/zsh/pure`.
- **NVM**: the default node version goes straight on `PATH`; `nvm.sh` only loads on
  first actual `nvm` call (~300ms saved per shell). `.nvmrc` auto-switching walks up
  the tree in pure zsh, so a `cd` into a directory without `.nvmrc` costs nothing.
  `nvm.sh` is located by probing `$NVM_DIR`, then the Homebrew paths.
- **Conditional sourcing**: integrations use `[[ -f ... ]] && source ...` guards, so
  the shared files stay no-ops where a tool isn't installed.
- **GPG**: config is tracked (`gnupg/gpg.conf` shared, `macos/gnupg/gpg-agent.conf`
  platform-specific for `pinentry-program`), key material never is. The signing key
  is primary-[C] plus [S]/[E] subkeys; `user.signingkey` names the primary
  fingerprint so gpg resolves the subkey itself. Never add a `.rev`, a secret key,
  or anything matching the key patterns in `.gitignore`.
- **Verifiable state**: `macos/verify.sh` parses `defaults.sh` and reads each key
  back off the system, exiting non-zero on drift. Prefer extending it over
  hand-checking settings; anything it cannot compare it reports rather than
  skipping silently. It also runs `macos/check-home.sh`, the Mac's version of
  Ubuntu's item 12: the top of `~` may hold only what `macos/home-allowed` lists.
  For a new entry, look for the tool's XDG variable first (into
  `home/.zshrc.pre.local`); add it to `home-allowed` only with a reason.

## Editing Conventions

- Files in `$HOME` are symlinks into this repo — editing `~/.zshrc` edits
  `home/.zshrc`. Commit from `~/dotfiles`.
- Adding a dotfile means dropping it in `home/` or `<platform>/home/` and re-running
  `./link.sh`. No script changes needed; `link.sh` globs the directory. For a target
  outside the top level of `$HOME`, add a line to the platform's `links.conf`
  instead.
- Keep `macos/defaults.sh` content alone unless asked — it is hand-tuned, and it
  stays out of the automatic install path because it needs `sudo` and a logout.
- Prefer guarding a path over hardcoding one. Don't write absolute user paths
  (`/Users/<name>`, `/home/<name>`); use `$HOME` or `~`.

## Development Notes

- `link.sh` and `macos/install.sh` are zsh. Check with `zsh -n` after editing.
- Ubuntu setup is `ubuntu/AGENTS.md`, not a script. When you change what a machine
  needs (a new package, a tool a dotfile depends on), add it there along with its
  check, and give the reason. Something only a VM needs goes in `ubuntu/vm.md`;
  something only real hardware needs goes in `ubuntu/metal.md`; a machine's job (and
  the repos and units it needs) goes in `ubuntu/roles/<role>.md`.
- Ubuntu layout is fixed: `~/dotfiles`, other repos in `~/work/<repo>`, the vault in
  `~/work/vault`, credentials in `~/.config/<service>/` (secrets mode 600, never tracked).
- `link.sh` globs `.[!.]*` so it skips `.` and `..`, with the `(N)` qualifier so an
  empty directory doesn't error under `set -u`. Non-dot files in `home/` are ignored
  by design.
- `link.sh` uses `PROBLEMS=$(( PROBLEMS + 1 ))` rather than `(( PROBLEMS++ ))`: the
  post-increment form evaluates to the *old* value, so the first increment returns 0
  and `set -e` kills the script.
- The iTerm2 profile is copied, not symlinked — iTerm2's DynamicProfiles watcher is
  unreliable with symlinks. VS Code's JSON files *are* symlinked; it writes through
  the link. If an update ever replaces one with a plain file, `./link.sh --dry-run`
  shows it as needing re-linking.
- `z` comes only from the `zsh-z` plugin, on both platforms; don't add the rupa/z
  formula (it reads the same data file, so it would only duplicate the plugin). The
  data file is `~/.local/state/zsh/z` (`ZSHZ_DATA`).
