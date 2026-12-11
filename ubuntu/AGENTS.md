# Ubuntu: the state a machine should be in

It describes what a headless Ubuntu machine
looks like once these dotfiles are set up, how to check each part, and how to fix
what doesn't match. It covers the user's environment, which is the same on every
machine. These files add to it:

| File | Applies when |
|---|---|
| `ubuntu/vm.md` | the machine is a VM (`systemd-detect-virt --vm` prints anything but `none`) |
| `ubuntu/metal.md` | the machine is real hardware (`systemd-detect-virt --vm` prints `none`) |
| `ubuntu/roles/<role>.md` | the machine has that job, e.g. `claude-host.md` (always-on Claude Code) |

What a machine is *for*, when another repo owns that job (the server, the backup
Pi), is described in that repo, not here.

## How to use this file

- **First, work out which files apply.** Always this file, then exactly one of
  `vm.md` or `metal.md`, then the roles. Which roles is the user's call: use the ones
  the request names, and otherwise ask, listing `ubuntu/roles/`. In a check, a role
  whose unit is already installed counts as applying (`claude-rc.service` in
  `~/.config/systemd/user/` means `claude-host.md`, an enabled system unit
  `coder.service` means `coder-host.md`). Work through them in that
  order: this file, then `vm.md`/`metal.md`, then the roles.
- **Exception: a Proxmox VE host** (Debian, `pveversion` runs). Read
  `ubuntu/roles/proxmox-host.md` first. It applies there whether or not the user
  names it, and it changes which items below apply (no NVM, Claude Code, tk or ob)
  and how (as root, without `sudo`).
- **Then, on a new machine, settle item 11 before item 1:** does it run ob (its own
  copy of the vault), or not? **(ask)**. The answer decides `nodejs`/`npm` in item 1
  and whether `~/.config/dotfiles/skip` needs `~/.local/bin/ob` before item 6.
- **Check** ("does this box match?"): run every check, change nothing, and report.
- **Apply** ("set this box up", "make it match"): run every check, fix the ones that
  fail in the order listed, then run the checks again. Ask before any step marked
  **(ask)**.
- Either way, finish with one table for all the files: file and item, what was
  found, what was done.
- If the machine has something this file doesn't mention, report it and leave it
  alone. It may belong to another repo. If the machine does something better than
  this file says, say so: the fix may be to update this file.

## Rules

- Run as the user being set up, never as `sudo claude`. Under sudo `$HOME` is
  `/root`, so everything would land on root. Use `sudo` for single commands.
- Paths follow the FHS outside `$HOME` and the XDG Base Directory spec inside it
  (item 12, which checks both). User tools go in `~/.local/{bin,share}`, never in
  `/usr/{bin,lib}`. Something that has to be system-wide goes in `/usr/local`. A
  new tool's config, data, state and cache go in `~/.config`, `~/.local/share`,
  `~/.local/state` and `~/.cache`, never at the top of `$HOME`. If the tool has no
  setting for that, add it to item 12's exceptions, with the reason.
- Versions pinned here are on purpose. To change one, edit this file first, then
  the machine.
- systemd user units in `ubuntu/systemd/` are **copied** to
  `~/.config/systemd/user/`, not linked. systemd treats a symlinked unit file as a
  "linked" unit, and `systemctl disable`/`reenable` deletes the link. Check with
  `diff`, and copy with `install -m 644`.
- Use `sudo chsh <user>`, not plain `chsh`. Cloud-init users often have a locked
  password and passwordless sudo, and plain `chsh` asks for the password.
- Never print, copy or commit a credential. Where a check needs one, check that the
  file exists and is mode `600`. That applies to secrets (a token, an
  `auth-header`, a private key). Public files next to them, such as a CA
  certificate (`*.pem`, `*.crt`), only need to exist and aren't reported for their
  mode.

## Where things live

The same on every Ubuntu machine, VM or not:

| Path | What |
|---|---|
| `~/dotfiles` | this repo (`link.sh` and the server's notes expect it here) |
| `~/work` | Claude's working directory. Every other repo is cloned to `~/work/<repo>` |
| `~/work/vault` | the Obsidian vault, kept in sync by ob (item 11), on a machine that has it |
| `~/.local/{bin,share,state}`, `~/.config`, `~/.cache` | user tools, config, data, state and cache (XDG, item 12) |
| `~/.config/<service>/` | a service's credentials (`auth-header`, a token, plus any CA file). Secrets mode `600`, nothing tracked |

- No repo besides this one is cloned by default. A role lists the repos it needs,
  and others are cloned when the user asks:
  `gh repo clone markhougaard/<repo> ~/work/<repo>` (works for private repos too).
- Check: `~/work` exists. Each git checkout in `~/work` is at `~/work/<name>`, where
  `<name>` is the repo's name. Report one that isn't, and leave it.
- A machine whose own repo puts things elsewhere (the server: `/opt/multisite`)
  keeps them there.

## Bootstrap (by hand, before this file can be used)

A new VM is first created as described in `ubuntu/vm.md` ("New VM in Proxmox").
A fresh Ubuntu server already has `git` and `curl`.

```bash
curl -fsSL https://claude.ai/install.sh | bash     # Claude Code, to ~/.local/bin
git clone https://github.com/markhougaard/dotfiles.git ~/dotfiles
cd ~/dotfiles && ~/.local/bin/claude "apply ubuntu/AGENTS.md"
```

## 1. apt packages

Must be installed: `zsh git curl wget vim build-essential gpg git-lfs tmux ripgrep
htop jq unzip gh fzf`, plus `nodejs npm` **only where item 11 applies**.

- Check: `dpkg-query -W -f='${Status}\n' <pkg>` prints `install ok installed` for each.
- Fix: `sudo apt update && sudo apt install -y <the missing ones>`
- `nodejs` and `npm` are for ob (item 11), not for development. Use NVM for that.
  Where item 11 is skipped (another repo owns ob, or the machine runs no ob), they
  aren't needed: don't install them, and report a system node that's there anyway
  (it may belong to that repo or to something else; the server has none on
  purpose). Removing one is **(ask)**.
- `fzf` drives the tmux command palette (prefix k, `tmux/palette.sh`).
- `gh` is required: `ubuntu/home/.gitconfig.local` gets GitHub credentials from
  `/usr/bin/gh`. After installing it, the user runs `gh auth login` once (it's
  interactive). Check with `gh auth status`.

## 2. Login shell is zsh

- Check: `getent passwd "$USER" | cut -d: -f7` equals `command -v zsh`. Use passwd,
  not `$SHELL`, which is only the current session's shell.
- Fix: `sudo chsh -s "$(command -v zsh)" "$USER"`

## 3. oh-my-zsh, plugins and prompt

All of it lives under `~/.local/share` (XDG, item 12).
`home/.zshrc.pre.local` points zsh at these paths. The shared `.zshrc` falls
back to `~/.oh-my-zsh` and `~/.zsh/pure` on a machine that hasn't linked it.

| Must exist | Source |
|---|---|
| `~/.local/share/oh-my-zsh/oh-my-zsh.sh` | `ZSH=~/.local/share/oh-my-zsh RUNZSH=no CHSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc` |
| `~/.local/share/oh-my-zsh/custom/plugins/zsh-autosuggestions` | `git clone https://github.com/zsh-users/zsh-autosuggestions` |
| `~/.local/share/oh-my-zsh/custom/plugins/zsh-syntax-highlighting` | `git clone https://github.com/zsh-users/zsh-syntax-highlighting.git` |
| `~/.local/share/oh-my-zsh/custom/plugins/zsh-z` | `git clone https://github.com/agkozak/zsh-z` |
| `~/.local/share/zsh/pure` | `git clone https://github.com/sindresorhus/pure.git` |

- Check: each path exists (plugins and Pure are git checkouts).
- `ZSH=` is how the installer is told where to install. Without it, it uses
  `~/.oh-my-zsh`.
- `--keep-zshrc` only keeps a `~/.zshrc` that already exists. On a fresh machine
  there is none, so the installer writes its own anyway, and item 6 moves it to the
  backup folder when it links the real one. That's expected.
- Found at the old paths (`~/.oh-my-zsh`, `~/.zsh/pure`)? `mv` them to the new
  ones, and `rmdir ~/.zsh`. Item 12 reports them until then.
- None of these are pinned. They update themselves (oh-my-zsh) or by `git pull`.

## 4. NVM

- Must be: NVM **v0.41.0** in `~/.local/share/nvm` (XDG, item 12). `NVM_DIR` comes
  from `home/.zshrc.pre.local`.
- Check: `jq -r .version ~/.local/share/nvm/package.json` prints `0.41.0`, and
  neither `~/.zshrc` nor `~/.bashrc` has an NVM line the installer added.
- Fix:
  ```bash
  mkdir -p ~/.local/share/nvm
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | NVM_DIR=~/.local/share/nvm PROFILE=/dev/null npm_config_cache=~/.cache/npm bash
  ```
  The directory has to exist first: the installer refuses an `NVM_DIR` that doesn't.
  `npm_config_cache` matters when a system node is already on `PATH`: the installer
  then runs npm, which would write its logs to `~/.npm` (item 12 reports that).
  `PROFILE=/dev/null` stops it adding lines to `~/.zshrc` or `~/.bashrc`. The
  shared `home/.zshrc` already loads NVM lazily, and `~/.zshrc` is a link into this
  repo, so a line added there would show up in `git status`. If lines are there
  from an earlier install, remove them.
- Found at the old `~/.nvm`? `mv ~/.nvm ~/.local/share/nvm`, then check that
  `node --version` still works in a new shell. Node versions are self-contained
  under `versions/`, and `npm`'s links are relative.
- No NVM node version is required. If `$NVM_DIR/alias/default` names an installed
  version, `home/.zshrc` puts it first on `PATH`. Otherwise the apt `nodejs` from
  item 11 is used. Switch with `nvm use` as much as you like: `ob` (item 11)
  doesn't use `PATH` to find node, so switching can't break it.

## 5. diff-so-fancy

`home/.gitconfig` uses it as the pager, so git output breaks without it.

- Must be: a checkout in `~/.local/share/diff-so-fancy`, linked from
  `~/.local/bin/diff-so-fancy`.
- Check: `readlink ~/.local/bin/diff-so-fancy` points into
  `~/.local/share/diff-so-fancy`, and `command -v diff-so-fancy` finds it there.
- Fix:
  ```bash
  git clone --depth 1 https://github.com/so-fancy/diff-so-fancy.git ~/.local/share/diff-so-fancy
  mkdir -p ~/.local/bin && ln -sf ~/.local/share/diff-so-fancy/diff-so-fancy ~/.local/bin/
  ```
- Why not npm: it isn't in apt, and `npm install -g` needs root whenever apt's npm
  is first on `PATH`. It's a Perl script, and it finds its `lib/` through the link.
- If another copy is found, for example `/usr/local/bin/diff-so-fancy` from an old
  `sudo npm -g` install, report it. Removing it is **(ask)**.

## 6. Dotfiles are linked

- Check: `zsh ~/dotfiles/link.sh --dry-run ubuntu` prints only `ok` and `skip`
  lines and exits 0.
- A `skip` line comes from `~/.config/dotfiles/skip`: a machine-local list of link
  destinations (one per line, `~` expanded, `#` comments) that `link.sh` leaves
  alone because another repo owns them on that machine. It is not tracked. Don't
  remove an entry to make the check pass; report it.
- Fix: `zsh ~/dotfiles/link.sh ubuntu`. It moves anything in the way to
  `~/.local/state/dotfiles/backup/<timestamp>/` and removes stale links into the
  repo.
- `.gitconfig`, `.gitignore_global`, `.tmux.conf` and `.gitconfig.local` are linked
  into `~/.config/git/` and `~/.config/tmux/` (`ubuntu/links.conf`), not to the top
  of `$HOME`. `link.sh` removes their old top-level links (`moved`). A real file
  in one of those places is reported as `SHADOW`, because git and tmux would read it
  instead. Report it and leave it.
- `.zshenv` is Ubuntu-only: it stops Ubuntu's `/etc/zsh/zshrc` running a second
  `compinit`. `.zshrc.pre.local`, which sets the XDG paths (item 12), is shared
  with the Mac (`home/`), so a re-link moves `~/.zshrc.pre.local` from
  `ubuntu/home/` to `home/`. A machine linked before 2026-12-01 has a dangling
  `~/.zshrc.pre.local` until `link.sh` runs again (it backs up the old link and
  links the new one), and zsh then falls back to `~/.oh-my-zsh`, which isn't there: no Pure
  prompt, no node. Check: `readlink ~/.zshrc.pre.local` ends in
  `dotfiles/home/.zshrc.pre.local`.
- Do this after items 3–5, so the installers there can't overwrite a linked file.

## 7. GnuPG

- Must be: `~/.gnupg` is mode `700`. gpg refuses to trust a group-writable
  homedir. `link.sh` creates the directory with the default umask, so the mode can
  end up wrong.
- Check: `stat -c %a ~/.gnupg` prints `700`.
- Fix: `zsh ~/dotfiles/link.sh ubuntu`. It creates `~/.gnupg` as `700` and fixes the
  mode if something else loosened it (`PRIVATE_DIRS` in `link.sh`).
- Must **not** be: any secret key. The signing key is only on the Mac, and
  `ubuntu/home/.gitconfig.local` turns signing off. Check:
  `gpg --list-secret-keys` prints nothing. If it finds a key, report it and do
  nothing else.
- The public key can be imported (`gpg --import ~/dotfiles/gnupg/mark-hougaard.asc`)
  to verify signed commits, but it isn't required.

## 8. ssh-agent comes from systemd

- Must be: the shell doesn't start its own agent. `SSH_AUTH_SOCK` points at the
  systemd user agent's socket.
- Check: `systemctl --user is-enabled ssh-agent.socket` prints `enabled`. In a
  login shell without a forwarded agent (`ssh -A` sets its own), `echo
  $SSH_AUTH_SOCK` is `/run/user/<uid>/openssh_agent`, and `pgrep -u "$USER" -fx
  'ssh-agent -s'` finds nothing.
- Fix: `systemctl --user enable --now ssh-agent.socket`
- **No `ssh-agent.socket`** (`systemctl --user cat ssh-agent.socket` fails; Ubuntu
  24.04, OpenSSH 9.6, whose `ssh-agent.service` only starts in a graphical
  session): use `ubuntu/systemd/openssh-agent.service` instead, same socket path.
  Check: `diff` against `~/.config/systemd/user/openssh-agent.service` is empty
  and `systemctl --user is-active openssh-agent` = `active`. Fix: `install -m 644`
  it there, `systemctl --user daemon-reload && systemctl --user enable --now
  openssh-agent`. Without either, `home/.zshrc` falls back to `ssh-agent -s` in
  every shell that has `~/.ssh/id_ed25519` to load, and those agents never exit:
  kill the `ssh-agent -s` ones no process uses any more (one whose socket no
  `/proc/*/environ` names). Without a key it starts no agent (a Coder workspace).

## 9. Claude Code

- Must be: `~/.local/bin/claude` exists. The bootstrap installs it. It updates
  itself, so don't pin it.

## 10. tk (ticket)

The `tk` command the repos' `.tickets/` use. It's a single bash script.

- Must be: `~/.local/bin/ticket` exists and is executable, and `~/.local/bin/tk` is a
  link to `ticket`.
- Check: `tk help` runs.
- Fix: download the `ticket` script from github.com/wedow/ticket (the same tool the
  Mac gets from the `wedow/tools` tap) into `~/.local/bin/ticket`, `chmod +x`, then
  `ln -s ticket ~/.local/bin/tk`.

## 11. ob and continuous Obsidian Sync

`~/work/vault` is kept in sync with Obsidian Sync by `ob` (the npm package
`obsidian-headless`), which runs all the time as a systemd user service. It sits
in `~/work` so that Claude, which starts there, can read the vault.

**First: does another repo own this here?** On some machines ob and the sync are
installed by that machine's own repo instead (the server: `/opt/multisite`
bootstrap pins ob under `/opt` and runs a **system** unit, so no code from the
user's home runs in the service). Check: `systemctl cat obsidian-sync.service`
shows a file under `/etc/systemd/system/`. If it does:

- Skip the rest of this item. Report "owned by the system unit" and leave it alone.
- `~/.config/dotfiles/skip` must list `~/.local/bin/ob` (item 6), so the wrapper
  doesn't shadow the system's `ob` with one that points at a prefix this machine
  doesn't have. Add the line if it's missing.
- Never install or enable the user unit there: two `ob sync` processes on one vault
  conflict.

**Then: does this machine run ob at all?** Not every machine needs its own sync.
VM 101 reads the vault from a shared mount that CT 114 keeps in sync, and a
machine that never needs the vault (a Coder host, a Proxmox host) has no vault.
The marker is `~/.local/bin/ob` in `~/.config/dotfiles/skip` with no
`obsidian-sync` system unit. If that's the case:

- Skip the rest of this item. Report "no ob on this machine (skip file)".
- No `nodejs`/`npm` for ob (item 1), and no user unit or linger for it.
- `~/work/vault` either doesn't exist or is a mount kept in sync elsewhere. Never
  run `ob` against it.

On a new machine, whether it runs ob is **(ask)**. Only machines that need their
own copy of the vault do. Every one is another Obsidian Sync device. To skip,
create `~/.config/dotfiles/skip` with a comment saying why and the line
`~/.local/bin/ob`, before item 6 links anything.

**Node for ob.** ob uses `better-sqlite3`, a native addon compiled for one node
ABI, so ob breaks on any other node major version. ob therefore always runs on
apt's node and never on NVM's:

- apt packages `nodejs` and `npm` (Ubuntu 26.04: node 22; ob needs >= 22).
- ob is installed into its own prefix with apt's npm, **with only apt's node on
  `PATH`**:
  `env PATH=/usr/bin:/bin /usr/bin/npm install -g --prefix ~/.local/share/obsidian-headless obsidian-headless@0.0.14`
  `/usr/bin/npm` starts with `#!/usr/bin/env node`, so without the `env PATH=` it
  runs on whatever node is first on `PATH`, usually NVM's. The addon is then built
  for that node, and ob fails under the unit with `ERR_DLOPEN_FAILED` /
  `NODE_MODULE_VERSION`.
- Check that the addon matches:
  `/usr/bin/node -e 'new (require(process.env.HOME+"/.local/share/obsidian-headless/lib/node_modules/obsidian-headless/node_modules/better-sqlite3"))(":memory:")'`
  exits 0. (`require` alone isn't enough: the native binding only loads when a
  database is opened.)
- `~/.local/bin/ob` links to `ubuntu/bin/ob` (via `ubuntu/links.conf`, item 6). That
  wrapper runs `/usr/bin/node .../cli.js`, so `nvm use` can't change which node ob
  gets.
- If a release upgrade moves apt's node to a new major version, or the check above
  fails, run
  `env PATH=/usr/bin:/bin /usr/bin/npm rebuild -g --prefix ~/.local/share/obsidian-headless`,
  then restart the service.
- Never `sudo npm install -g` it into `/usr/local`. An old copy there is found on
  `PATH` after `~/.local/bin` and gets out of date. Report it; removing it with
  `sudo npm rm -g obsidian-headless` is **(ask)**.
- Any other ob setup found (a node tarball under `~/.local/opt`, an `ob` alias in
  `~/.bashrc`, a unit that runs neither `~/.local/bin/ob` nor this repo's unit file):
  report it. Replacing it is **(ask)**. Stop the old unit before starting the new
  one, because two `ob sync` processes on one vault conflict. Then check
  `Fully synced` before removing the old install.
- A vault somewhere other than `~/work/vault` (older machines: `~/marks-vault`):
  report it. Moving it is **(ask)**: stop the service, `mv` the folder, point ob at
  the new path, install the unit (the table below) and start it. Then check
  `Fully synced` in the journal.
- To point ob at the new path, change `vaultPath` in
  `~/.config/obsidian-headless/sync/<vault id>/config.json`. That's the only place
  ob stores the path, so `ob sync-list-local` shows the new one straight away.
  The file holds the vault's encryption key: edit it with `jq`, never print it,
  keep it mode `600`, and don't leave a copy behind:
  ```bash
  f=~/.config/obsidian-headless/sync/<vault id>/config.json
  jq --arg p ~/work/vault '.vaultPath = $p' "$f" > "$f.new" && chmod 600 "$f.new" && mv "$f.new" "$f"
  ```
  This keeps the sync settings and the sync state (`state.db`, next to it), and
  needs no password. Running `ob sync-setup --path ~/work/vault` again also works,
  but it asks for the encryption password (interactive: the user runs it).

**The service:**

| Must be | Check | Fix |
|---|---|---|
| ob pinned at 0.0.14 | `ob --version` | the npm install above |
| `command -v ob` is `~/.local/bin/ob` | same | item 6 |
| signed in, vault configured | `ob sync-list-local` lists `~/work/vault` | `ob login`, then `ob sync-setup --path ~/work/vault` against the remote vault **marks** (both interactive: the user runs them) |
| sync settings | `ob sync-status --path ~/work/vault`: bidirectional, conflict strategy merge, device name = hostname, file types image/audio/pdf/video, config syncing off | `ob sync-config --path ~/work/vault ...` |
| unit installed | `diff ubuntu/systemd/obsidian-sync.service ~/.config/systemd/user/obsidian-sync.service` shows nothing | `install -m 644 ubuntu/systemd/obsidian-sync.service ~/.config/systemd/user/ && systemctl --user daemon-reload` |
| enabled and running | `systemctl --user is-enabled obsidian-sync` = `enabled`, `is-active` = `active` | `systemctl --user enable --now obsidian-sync` |
| runs without a login | `loginctl show-user "$USER" -p Linger` = `Linger=yes` | `sudo loginctl enable-linger "$USER"` |
| in sync | `journalctl --user -u obsidian-sync -n 20` shows `Fully synced` and no repeated errors | `systemctl --user restart obsidian-sync` |

The unit restarts ob 30 s after a crash. More than 5 starts in 10 minutes stops
it: `systemctl --user reset-failed obsidian-sync` clears that once the cause is fixed.

## 12. Filesystem layout: FHS outside `$HOME`, XDG inside it

Everything goes where the standards say, so every machine looks the same and
nothing collects in places no one checks. Outside `$HOME` that's the
[FHS 3.0](https://refspecs.linuxfoundation.org/FHS_3.0/fhs/index.html). Inside it,
it's the [XDG Base Directory spec](https://specifications.freedesktop.org/basedir-spec/latest/)
with `file-hierarchy(7)`. Run every check after items 1–11. Fixes that move or
delete anything not covered by items 3–6 are **(ask)**.

**System (FHS).**

| Must be | Check |
|---|---|
| everything in `/usr` comes from a package | the command below prints nothing |
| `/usr/local` has only the empty directories Ubuntu creates, or what a repo documents | `find /usr/local -mindepth 1 -not -type d -not -path /usr/local/man` prints nothing (or only documented files). `/usr/local/man -> share/man` is Ubuntu's, and the FHS allows it |
| `/opt` has one directory per add-on package, each one documented by a repo | `ls -A /opt` is empty here, except what a role or a repo documents: `/opt/containerd` on a Coder host (`roles/coder-host.md`), the server's `/opt/multisite` (its repo) |
| `/` has only FHS directories | `ls -A /` lists nothing beyond `bin boot dev etc home lib lib64 lost+found media mnt opt proc root run sbin srv sys tmp usr var`. Allowed extras: `snap` (snapd creates it at first boot, before `vm.md` item 2 masks it; with no snaps it holds only snapd's read-only `README`, which no package owns), `swap.img` (the installer's swap file), `cdrom` |

```bash
comm -23 \
  <(find /usr/bin /usr/sbin /usr/lib /usr/lib64 /usr/libexec /usr/include /usr/share -mindepth 1 -maxdepth 1 2>/dev/null | sort) \
  <( { cat /var/lib/dpkg/info/*.list
       dpkg-divert --list | sed -nE 's/^(local )?diversion of .* to ([^ ]+)( by .*)?$/\2/p'
     } | sed -E 's#^/(bin|sbin|lib|lib64)/#/usr/\1/#' | sort -u) |
while read -r f; do [[ "$(readlink "$f")" == /etc/alternatives/* ]] || echo "$f"; done
```

The `sed` maps the old `/bin`, `/lib` paths in dpkg's lists onto `/usr` (Ubuntu's
`/bin` is a link to `/usr/bin`). `/etc/alternatives` links come from
`update-alternatives`, not from a package's file list. A **diversion** is a file
a package moved out of the way to put its own in its place (Proxmox:
`/usr/sbin/grub-install` → `grub-install.real`, by `proxmox-kernel-helper`).
The moved original isn't in any file list under its new name, so the
`dpkg-divert --list` line adds those names. For anything found: report
it, and what installed it if that can be found. Reinstalling it into `/usr/local`
(system-wide) or `~/.local` (one user) is **(ask)**.

**Home (XDG).**

| Kind | Where | `home/.zshrc.pre.local` points these here |
|---|---|---|
| config | `~/.config` | git, tmux (through `ubuntu/links.conf`), npm's userconfig |
| data, programs | `~/.local/share`, `~/.local/bin` | oh-my-zsh, Pure, NVM, diff-so-fancy, ob |
| state | `~/.local/state` | zsh history and `z`, less, node and python history, wget's HSTS file, `link.sh` backups; vim's viminfo comes from `VIMINIT` in `ubuntu/home/.zshrc.local` |
| cache | `~/.cache` | the completion dump, oh-my-zsh's cache, npm's cache |

- Check: the top of `$HOME` holds only the entries below. Anything else is
  reported:
  `comm -23 <(ls -A ~ | sort) <(printf '%s\n' <the names below> | sort)`.

| Allowed at the top of `$HOME` | Why it can't move |
|---|---|
| `.config` `.local` `.cache` | the XDG directories themselves |
| `dotfiles` `work` | content ("Where things live") |
| `.zshenv` `.zshrc` `.zprofile` `.zshrc.local` `.zshrc.pre.local` | zsh reads startup files only from `$ZDOTDIR`, and setting that takes a `~/.zshenv` anyway |
| `.bashrc` `.bash_logout` `.profile` `.bash_history` | from `/etc/skel`, and bash has no XDG support. bash isn't the login shell, so they're left alone |
| `.hushlogin` | `login` only looks in `$HOME` |
| `.ssh` | OpenSSH reads only `~/.ssh` |
| `.gnupg` | gpg's default home. Moving it with `GNUPGHOME` changes where the agent socket is, for every tool that talks to it |
| `.claude` `.claude.json` | Claude Code's own config, credentials and session state |
| `.sudo_as_admin_successful` | written by `sudo` |

- Check: `~/.local` holds only `bin`, `share`, `state` and `lib`
  (`file-hierarchy(7)`). There's no `~/.local/opt`, for example: an old ob setup put
  a node tarball there (item 11).
- Check: `ls -A ~/.local/share/zsh ~/.local/state/zsh ~/.cache/zsh` works, and the
  old paths `~/.oh-my-zsh`, `~/.zsh`, `~/.nvm`, `~/.npm`, `~/.zcompdump*`,
  `~/.zsh_history`, `~/.z` and `~/.dotfiles-backup` don't exist.
- Fix, for a machine set up before this item **(ask)**: items 3 and 4 move
  oh-my-zsh, Pure and NVM. Then:
  ```bash
  mkdir -p ~/.local/state/zsh ~/.local/state/dotfiles ~/.cache
  [ -f ~/.zsh_history ] && mv ~/.zsh_history ~/.local/state/zsh/history
  [ -f ~/.z ] && mv ~/.z ~/.local/state/zsh/z
  [ -d ~/.npm ] && mv ~/.npm ~/.cache/npm
  [ -d ~/.dotfiles-backup ] && mv ~/.dotfiles-backup ~/.local/state/dotfiles/backup
  rm -f ~/.zcompdump ~/.zcompdump-*          # a cache; rebuilt on the next shell
  zsh ~/dotfiles/link.sh ubuntu               # git/tmux configs move to ~/.config
  ```
  Then open a new login shell and check: the prompt is Pure, `node --version` works,
  `git config --show-origin user.name` names `~/.config/git/config`, and nothing new
  has appeared at the top of `$HOME`.
- A new entry at the top of `$HOME` usually means a tool wrote its default path.
  Look for its XDG setting, which is usually an environment variable, and add it to
  `home/.zshrc.pre.local`. If it has none, add it to the table above, with
  the reason.
- `.zshrc.pre.local` is only read by interactive zsh. A cron job or a `zsh -c` gets
  the tools' defaults and could recreate an old path. If that happens, report it.

## Then: `vm.md` or `metal.md`, and the roles

See "How to use this file" at the top.

## Optional: only for the machines that need it

Install these only when the machine has the job they're for. In a check, report
whether they're there and leave it at that. Their configuration lives in the repo
for that job, not here.

- **restic**: the backup Pi (`pi4`) pulls the server's backups into a restic
  repository. Package: apt `restic` (Ubuntu main). The rest (units, keys, the
  encrypted drive) is set up by `pi/setup.sh` and `pi/disk.sh` in the multisite
  repo. Follow `pi/AGENTS.md` there, not this file.
- **tailscale**: for machines that have to be reachable on the tailnet. Package:
  apt `tailscale` from Tailscale's own repo, `https://pkgs.tailscale.com/stable/ubuntu`
  (their install script `https://tailscale.com/install.sh` adds the repo and the
  key). Then `sudo tailscale up` (interactive: the user signs in). Check:
  `tailscale status`.

## Optional: a dev user (ask, and only when asked)

On a new server set up as root, create a non-root user to work as:

1. `adduser --disabled-password --gecos "" <user>`, then add them to `sudo`, and to
   `docker` if that group exists.
2. Copy `/root/.ssh/authorized_keys` to `~<user>/.ssh/` (dir `700`, file `600`,
   owned by the user).
3. Give them their own clone of the dotfiles in `~<user>/dotfiles`. Don't share
   root's: a shared repo has to be readable by everyone, and pruning stale links
   assumes one owner.
4. Apply items 2–12 as that user (`sudo -iu <user>`), then `vm.md`/`metal.md` and
   the roles. They run `claude` and `gh auth login` once themselves.
