# Dotfiles

Personal dotfiles for macOS workstations and headless Ubuntu servers.

## Quick start

**macOS:**

```zsh
git clone https://github.com/markhougaard/dotfiles.git ~/dotfiles
~/dotfiles/macos/install.sh
```

**Ubuntu (VM or real machine):**

A new Proxmox VM is created first as described in `ubuntu/vm.md` ("New VM in Proxmox").

```bash
curl -fsSL https://claude.ai/install.sh | bash
git clone https://github.com/markhougaard/dotfiles.git ~/dotfiles
cd ~/dotfiles && ~/.local/bin/claude "apply ubuntu/AGENTS.md with roles/claude-host.md"
```

Name the roles the machine should have, or leave them out and Claude will ask.

An Ubuntu machine has no install script. `ubuntu/AGENTS.md` describes the state every machine
should be in, with a check and a fix for each part, and Claude brings the machine
into line. On top of it go `ubuntu/vm.md` or `ubuntu/metal.md`, picked with
`systemd-detect-virt`, and a file in `ubuntu/roles/` for each job the machine has.
To look for drift later, ask Claude to check the machine against
`ubuntu/AGENTS.md`.

A **Coder workspace** needs no step: the workspace template
([markhougaard/coder-templates](https://github.com/markhougaard/coder-templates))
runs `coder dotfiles` with this repo on every start. Coder clones it to
`~/.config/coderv2/dotfiles` and runs `install.sh`, which installs oh-my-zsh, its
plugins, Pure and diff-so-fancy, and runs `link.sh ubuntu`, without prompts or sudo.
The apt tools and zsh as the login shell come from the workspace image. `install.sh`
refuses to run outside a Coder workspace.

Every Ubuntu machine has the same layout: this repo in `~/dotfiles`, every other
repo in `~/work/<repo>`, and the Obsidian vault in `~/work/vault`. Nothing else is
cloned unless a role or you ask for it.
Outside `$HOME` everything follows the FHS, and inside it the XDG Base Directory
spec (`~/.config`, `~/.local/share`, `~/.local/state`, `~/.cache`). Item 12 of
`ubuntu/AGENTS.md` checks both and lists the few files that have to stay at the
top of `$HOME`, with the reason for each.

This is an ordinary git repo. Use plain `git` in `~/dotfiles` — there is no alias
and nothing special about your home directory.

## Layout

```
home/                   Shared config, linked on every platform
  .zshrc                  sources ~/.zshrc.pre.local and ~/.zshrc.local
  .zshrc.pre.local        XDG paths for oh-my-zsh, Pure, NVM, npm, history and caches
  .gitconfig              includes ~/.config/git/config.local
  .gitignore_global
  .tmux.conf
  .hushlogin
tmux/                   Linked into ~/.config/tmux/ on every platform
  palette.tsv             Command palette actions (prefix k): label<TAB>tmux command
  palette.sh              fzf over palette.tsv, prints the chosen command
ghostty/config          Ghostty terminal config; Cmd-K opens the tmux palette
claude/                 Private repo markhougaard/claude-config, cloned here (gitignored)
macos/
  home/                   Linked on top of home/ on macOS
    .zshenv               SHELL_SESSIONS_DISABLE=1 (no ~/.zsh_sessions)
    .zprofile             Homebrew shellenv
    .zshrc.local          VS Code as EDITOR, BSD ls colors, notif()
    .gitconfig.local      VS Code as editor/difftool/mergetool (linked to ~/.config/git/config.local)
  vscode/
    settings.json         Editor settings, linked via links.conf
    keybindings.json      Custom key bindings
  links.conf              Targets that aren't at the top level of $HOME
  Brewfile
  defaults.sh             ~150 macOS system preferences
  verify.sh               Checks defaults.sh against the running system, then check-home.sh
  check-home.sh           Reports anything at the top of ~ not in home-allowed
  home-allowed            What may sit at the top of ~ on the Mac, with the reason for each
  iterm2-marks.json       iTerm2 dynamic profile (Ghostty is the terminal since 2026-12-01)
  install.sh
ubuntu/
  home/                   Linked on top of home/ on Ubuntu
    .zshenv               Stops Ubuntu's global compinit (one compinit, no ~/.zcompdump)
    .zprofile
    .zshrc.local          vim as EDITOR
    .gitconfig.local      vim as editor (linked to ~/.config/git/config.local)
  bin/ob                  Runs ob (Obsidian Sync) on apt's node, whatever NVM is set to
  systemd/                User units, copied to ~/.config/systemd/user/
  links.conf              ~/.local/bin/ob, and git/tmux config into ~/.config
  AGENTS.md               The state every Ubuntu machine should be in, and how to check it
  vm.md                   Only on a VM: Proxmox settings, guest agent, unused services
  metal.md                Only on real hardware (nothing yet)
  roles/
    claude-host.md        Always-on Claude Code through Remote Control (claude-rc unit)
link.sh                 Symlinks home/ then <platform>/home/ into $HOME
```

## How linking works

`link.sh` symlinks every dotfile in `home/` into `$HOME`, then does the same for
`<platform>/home/`, so platform files land alongside the shared ones. Anything
already at a destination is moved to a backup folder first:
`~/.local/state/dotfiles/backup/<timestamp>/`, on both platforms.

A `home/` file that the platform's `links.conf` also lists is linked only to that
destination. Both platforms keep git's and tmux's config in `~/.config` this way.

```zsh
./link.sh              # detect platform from uname
./link.sh macos        # force a platform
./link.sh --dry-run    # show what would change
```

It is idempotent — re-running only reports `ok` for links already in place. It
also removes links pointing into this repo whose source has since been deleted,
so dropping a file from `home/` doesn't leave a broken symlink behind. Links
pointing anywhere else are never touched, broken or not.

### Adding a dotfile

Drop it in `home/` (shared) or `<platform>/home/` (platform-specific) and re-run
`./link.sh`. Because the files in `$HOME` are symlinks into this repo, editing
`~/.zshrc` edits `home/.zshrc` directly; commit from `~/dotfiles` as usual.

### Files that don't live at the top level of $HOME

The `home/` convention can only produce `~/.something`. For anything deeper — VS
Code keeps its config under `~/Library/Application Support/` — add a line to the
platform's `links.conf`:

```
vscode/settings.json      ~/Library/Application Support/Code/User/settings.json
```

The first field is the source, relative to the `links.conf`; everything after it
is the destination, so paths containing spaces need no quoting. `~` and `$HOME`
are expanded, and missing directories are created. A source that doesn't exist,
or a line with no destination, is reported and makes `link.sh` exit non-zero
instead of silently doing nothing.

VS Code writes through the symlink, so changing a setting in the UI updates the
repo. If an update ever replaces the link with a plain file, `./link.sh --dry-run`
will show it as needing to be re-linked.

### Skipping a link on one machine

When another repo owns a path on a particular machine, list it in
`~/.config/dotfiles/skip` there (not tracked; one destination per line, `#`
comments). `link.sh` then leaves that path alone and prints `skip`. The server uses
this for `~/.local/bin/ob`, because `/opt/multisite` installs ob and runs Obsidian
Sync as a system service.

### Shared vs platform-specific

Files with the same name can't both be linked, so the shared files load the
platform ones by name rather than being overwritten:

- `home/.zshrc` sources `~/.zshrc.local` at the bottom, and `~/.zshrc.pre.local`
  at the top for anything that has to load before oh-my-zsh. Both are guarded, so
  a machine without them costs nothing. `.zshrc.pre.local` is itself shared
  (`home/`): it puts oh-my-zsh, Pure, NVM, npm, history and caches in XDG
  locations on every platform. The shared `.zshrc` falls back to the old paths on a
  machine that hasn't linked it yet. Don't add a `<platform>/home/.zshrc.pre.local`:
  it would replace the shared one.
- `home/.gitconfig` ends with an `[include]` of `~/.config/git/config.local`, which
  each platform links to its own `.gitconfig.local`. A missing include is ignored,
  and git applies later values last, so the platform file wins.

Anything genuinely shared — the `ghf`/`mk`/`decode` functions, the NVM lazy-loader
and `.nvmrc` auto-switching, Pure prompt, plugin list — lives once in `home/`.

## What the install scripts do

**`macos/install.sh`** — Xcode CLT check, Homebrew, `brew bundle` from
`macos/Brewfile`, oh-my-zsh, Pure prompt, zsh plugins, `link.sh macos`, iTerm2
profile, then offers to run `macos/defaults.sh`. Every step is guarded, so it is
safe to re-run.

**Ubuntu** machines have no install script (the root `install.sh` is only for Coder
workspaces, above). `ubuntu/AGENTS.md` covers apt packages
(including `gh`), zsh as the login shell, oh-my-zsh, its plugins and Pure, NVM,
diff-so-fancy, `link.sh ubuntu`, GnuPG permissions, the systemd ssh-agent, Claude
Code, `tk`, and `ob` with continuous Obsidian Sync of `~/work/vault`. `vm.md`
covers the Proxmox side and the guest agent, and `roles/claude-host.md` covers an
always-on Claude Code with Remote Control. Optional
sections cover restic and tailscale for the machines that need them, and setting up
a dev user. Run Claude as the user being set up,
never under `sudo`.

`macos/defaults.sh` is kept out of the automatic path: it uses `sudo`, clears the
Dock, and needs a logout to fully apply.

### The Brewfile

`macos/Brewfile` lists exactly what is installed on the Mac — CLI formulae, cask
apps, App Store apps (`mas`) and VS Code extensions — so a new machine needs no
manual installing. Only top-level packages are listed; Homebrew resolves
dependencies itself.

The Brewfile covers VS Code *extensions*; the editor's own `settings.json` and
`keybindings.json` are symlinked separately through `macos/links.conf`, so a new
machine gets the configuration as well as the plugins.

```zsh
brew bundle       --file=macos/Brewfile          # install everything
brew bundle check --file=macos/Brewfile          # what's missing?
brew bundle dump --force --file=macos/Brewfile   # regenerate from current state
```

One step can't be automated: **you must be signed into the App Store** before the
`mas` entries will install. Apple removed programmatic sign-in and mas 7 can't
report sign-in status, so `install.sh` pauses and asks you to sign in.

`brew bundle cleanup` reports superseded keg versions alongside genuinely unused
packages — seeing `python@3.12/3.12.9` listed while `3.12.14` is installed is
normal. Still read its output before `--force`: it also removes orphaned
dependencies, and an older installed build can link against one that the current
formula no longer declares.

### Verifying macOS settings

`macos/defaults.sh` is write-only: running it sets ~150 preferences but tells you
nothing about what the machine currently looks like. `macos/verify.sh` closes that
loop by reading every setting back and comparing.

```zsh
./macos/verify.sh          # report drift only
./macos/verify.sh --all    # also list settings that match
./macos/verify.sh --quiet  # no output, just the exit status
```

Exit status is 0 when nothing has drifted and 1 otherwise, so it works in a
pre-commit hook or CI step. It handles `-currentHost`, expands `${HOME}`, and
where a key is written more than once compares only the last write, since that
is the one that survives.

Four categories come out:

- **drift** — the system value differs from what the script would set
- **not set** — the script sets it but the system has no value, usually because
  that app has never been launched
- **check by hand** — `-dict-add` and `-array` entries, which build structures
  rather than set a single value
- **not covered** — the `pmset` and `chflags` lines, listed explicitly so they
  are not silently assumed correct

### The Mac's home folder (XDG)

The Mac follows the same rule as Ubuntu (`ubuntu/AGENTS.md`, item 12): tool data
goes in `~/.config`, `~/.local/share`, `~/.local/state` and `~/.cache`, and the
top of `~` holds only what can't move. The shared `home/.zshrc.pre.local` sets the
XDG variables on both platforms. `macos/home-allowed` lists what may stay at the
top of `~`, each entry with its reason. `macos/check-home.sh` (run by `verify.sh`)
reports everything else, and for a known old path says where it goes now.

```zsh
./macos/check-home.sh          # report
./macos/check-home.sh --quiet  # exit status only
```

When it reports something new, find what wrote it. If the tool has an XDG
setting, set it in `home/.zshrc.pre.local`. If it has none, add it to
`macos/home-allowed` with the reason. Env vars there reach only interactive zsh:
apps started from the Dock or by launchd (VS Code, Obsidian, OrbStack) don't see
them, so a tool they run can recreate its old path. The check exists to catch
that.

## Claude Code config

The Claude Code setup (global `CLAUDE.md`, the `tk` skills and hooks) lives in
the private repo `markhougaard/claude-config`, because it names hosts and
addresses. Clone it into this repo's `claude/` folder, which is gitignored, and
`link.sh` links it into `~/.claude/` through `claude/links.conf`:

```sh
gh repo clone markhougaard/claude-config ~/dotfiles/claude
~/dotfiles/link.sh
```

Without the clone, `link.sh` links everything else and skips Claude. Per-machine
setup (`settings.json` hooks) is in that repo's README.

## GPG signing

Commits and tags are signed by default (`commit.gpgsign`, `tag.gpgSign`).

```
ed25519/0x55EDECAE6DC1CEEB  [C]  primary, certify only   expires 2028-08-15
ed25519/0xBDB61A13CC8FE3A0  [S]  signing                 expires 2028-08-15
cv25519/0xE572ADE16C1A9E42  [E]  encryption              expires 2028-08-15

fingerprint  A641 51B0 236B D041 5645  0AA0 55ED ECAE 6DC1 CEEB
```

The primary key can only certify. Signing and encryption are separate subkeys,
so a compromised machine costs a subkey rotation instead of the whole identity.
`user.signingkey` names the *primary* fingerprint and lets gpg pick the current
signing subkey, so rotating a subkey needs no config change.

`gnupg/mark-hougaard.asc` is the public key. `gnupg/gpg.conf` and
`macos/gnupg/gpg-agent.conf` are linked into `~/.gnupg/`. **No secret key
material is in this repo**, and `.gitignore` refuses it by pattern.

### On a new machine

```zsh
gpg --import ~/dotfiles/gnupg/mark-hougaard.asc      # public half from here
gpg --import /path/to/backup/secret-key.asc          # secret half from backup
gpg --edit-key A64151B0236BD04156450AA055EDECAE6DC1CEEB trust   # set to 5 = ultimate
```

Without the last step gpg knows the key but doesn't believe it is yours, and
`git log --show-signature` reports the signature as untrusted.

### Backups

Three things need to exist somewhere that is not this Mac:

1. **The secret key** — `gpg --export-secret-keys --armor <fpr>`. Encrypted, and
   not in this repo.
2. **The revocation certificate** — generated automatically at
   `~/.gnupg/openpgp-revocs.d/<fpr>.rev`. Anyone holding it can permanently
   revoke the key *without the passphrase*, so it needs the same protection as
   the key itself, stored separately.
3. **The passphrase** — in a password manager, not alongside either of the above.

Losing the secret key means starting over, as happened to the key this one
replaced. Losing the revocation certificate means being unable to disown the key
if it leaks.

### Renewing before expiry

Expiry is a dead-man's switch, not a security boundary — extend it while the key
is still valid rather than letting it lapse:

```zsh
gpg --quick-set-expire A64151B0236BD04156450AA055EDECAE6DC1CEEB 2y
gpg --quick-set-expire A64151B0236BD04156450AA055EDECAE6DC1CEEB 2y '*'   # subkeys too
gpg --armor --export A64151B0236BD04156450AA055EDECAE6DC1CEEB > gnupg/mark-hougaard.asc
gpg --send-keys A64151B0236BD04156450AA055EDECAE6DC1CEEB
```

Then re-upload to GitHub, and commit the refreshed `.asc`.

## Notes

### Keyboard combinations

You can set keyboard combinations with the Terminal. The meta-keys are set as @ for
Command, $ for Shift, ~ for Alt and ^ for Ctrl. For system-wide shortcuts, you can
use -g instead of the app identifier, e.g.
`defaults write -g NSUserKeyEquivalents -dict-add "Menu Item" -string "@$~^k"`.
Find all current keyboard shortcuts with `defaults find NSUserKeyEquivalents`.
More info at <https://apple.stackexchange.com/questions/123382/is-there-a-way-to-save-your-custom-keyboard-shortcuts-in-a-config-file>
and <http://hints.macworld.com/article.php?story=20131123074223584>
and <https://ryanmo.co/2017/01/05/setting-keyboard-shortcuts-from-terminal-in-macos/>

### Removing the underline from zsh-syntax-highlighting

- <https://github.com/zsh-users/zsh-syntax-highlighting/issues/573>
