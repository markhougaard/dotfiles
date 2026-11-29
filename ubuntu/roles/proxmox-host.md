# Role: Proxmox host

A Proxmox VE node (`pve1`, Proxmox VE 9 on Debian 13). It only runs guests. Work
happens inside them, so the host gets the shell from `ubuntu/AGENTS.md` and nothing
for development. Fewer extras on the host means less that can break when Proxmox
updates. A machine is one if `pveversion` runs.

**Read this before applying `AGENTS.md`**: it changes which items there apply,
and how. `metal.md` applies as usual (nothing required).

## Changes to how AGENTS.md is applied

- **The user is `root`.** Proxmox is run as root (`pct`, `qm`, the web UI as
  `root@pam`). `$HOME` is `/root`. There's no `sudo` on a Proxmox host and none is
  installed: run the commands that `AGENTS.md` gives with `sudo` without it, as
  root. So `chsh -s "$(command -v zsh)" root` for item 2.
- **Debian, not Ubuntu.** Every package in item 1 is in Debian 13. Ubuntu's
  `/etc/zsh/zshrc` behaviour that `ubuntu/home/.zshenv` works around doesn't
  matter here, and the file is harmless.
- **apt on Proxmox:**
  - Only the Debian and Proxmox repositories, never an Ubuntu one or a PPA.
  - Upgrade with `apt full-upgrade`, never `apt upgrade`. The plain form holds back
    the package changes Proxmox updates need.
  - If apt ever wants to remove `proxmox-ve`, stop and answer no. Removing it
    removes Proxmox.
- **No `gh auth login`.** `gh` is installed (item 1), because
  `ubuntu/home/.gitconfig.local` names it, but a GitHub token doesn't belong on the
  hypervisor. The dotfiles repo is public and clones over https without it.
- **Leave `/root/.ssh` alone.** Proxmox links `authorized_keys` to
  `/etc/pve/priv/authorized_keys` (shared by the cluster) and keeps its own
  `id_rsa` there. `link.sh` doesn't touch `~/.ssh`. Don't add anything there either.

## Which AGENTS.md items apply

| Item | Here | Why |
|---|---|---|
| Where things live | `~/dotfiles` only. No `~/work` | Nothing is worked on on the host |
| 1. apt packages | Yes, without `build-essential`, `nodejs`, `npm` | No compiling or node on the host |
| 2. zsh login shell | Yes, for root | bash stays installed. Proxmox's scripts don't use root's login shell |
| 3. oh-my-zsh, plugins, Pure | Yes | The point of this role: the same prompt and colours as everywhere else |
| 4. NVM | **Skip** | No node on the host |
| 5. diff-so-fancy | Yes | `home/.gitconfig` uses it as the pager |
| 6. dotfiles linked | Yes, with `~/.local/bin/ob` in `~/.config/dotfiles/skip` | No ob here (item 11), so its wrapper isn't linked |
| 7. GnuPG | Yes | No secret key, as everywhere |
| 8. ssh-agent from systemd | Yes | Without it `home/.zshrc` starts an `ssh-agent` in every root shell (web console included) that never exits |
| 9. Claude Code | **Skip** | Claude runs in a guest (an Ubuntu VM with the `claude-host` role), not as root on the hypervisor |
| 10. tk | **Skip** | No repos with tickets on the host |
| 11. ob | **Skip** | The vault isn't synced to the host |
| 12. FHS and XDG | Yes, with the exceptions below | |

In a check, report the skipped items as "skipped: Proxmox host", not as failures.

**Tickets for the host are tracked somewhere else.** They live in the vault's
`Tickets/` (`machine: pve1`), and the host has no vault, no `tk` and no Claude
(items 9–11). Don't install any of them to work on a ticket here: the user runs
the commands on the host as root, then pastes the output into a session on a
machine that has the vault (a guest, the Pi, the Mac). Notes and `tk close` are
done from there.

## Item 12 exceptions on a Proxmox host

Found on `pve1` (Proxmox VE 9.3) in the first check, 2026-11-29. Report
anything else as usual.

| Allowed | What it is | Never |
|---|---|---|
| `/rpool`, `/<pool>` at the top of `/` | ZFS pool mountpoints (`zfs list -H -o mountpoint`). Report one only if no pool matches | |
| `/usr/local/lib/systemd/network/50-pmx-<nic>.link` | Proxmox 9's network interface pinning: gives each NIC a fixed name (`nic0`, `nic1`) that the bridges in `/etc/network/interfaces` use | delete or rename them. The NICs would get their kernel names back and `vmbr0` would lose its port |
| `/root/.forward` | `\|/usr/libexec/proxmox-mail-forward`: hands root's mail (backup, update and ZFS alerts) to Proxmox's notification system | edit or remove it, or the alerts stop |

`/root/.bashrc` and `/root/.profile` are the usual `/etc/skel` files, already
allowed by `AGENTS.md`. `/usr/sbin/grub-install.real` is a diversion by
`proxmox-kernel-helper`, which item 12's `/usr` check already allows.

**Not allowed, but expected once:** the installer leaves
`/usr/sbin/fake-start-stop-daemon`, a 61-byte `#!/bin/sh` that prints "fake
start-stop-daemon called" and does nothing. It's swapped in during install so
services don't start in the half-built system, and it isn't a diversion
(`dpkg-divert --list` doesn't name it). Report it. Removing it is **(ask)**:
check first that nothing refers to it
(`grep -rl fake-start-stop-daemon /etc /usr/lib/systemd /usr/share/perl5`).

Nothing is required in this file beyond `AGENTS.md`. Add an item here when a
Proxmox host needs something the other machines don't.
