# Ubuntu: only on a VM

Applies when `systemd-detect-virt --vm` prints anything but `none` (`kvm` on
Proxmox). Apply it after `ubuntu/AGENTS.md`, and use the same rules and report
table.

## New VM in Proxmox (by hand, before the bootstrap)

The settings a new VM needs so it boots ready for the bootstrap in `AGENTS.md`.
Done in the Proxmox UI by the user, so there's nothing here to check from inside
the VM except item 1.

- Image: the Ubuntu **26.04** LTS cloud image (`resolute-server-cloudimg-amd64.img`
  from cloud-images.ubuntu.com, checked against its `SHA256SUMS`), with a
  cloud-init drive. These files are written for 26.04: 24.04 has node 18 (ob needs
  22, `AGENTS.md` item 11) and no `ssh-agent.socket` (item 8).
- Cloud-init: user `mark`, your SSH public key, IP by DHCP (or a static address if
  the machine needs one), and upgrade packages on.
- Hardware: 2 cores and 4 GB RAM is enough for a Claude host. Resize the disk to
  30 GB or more, because the cloud image's disk is about 3.5 GB.
- Options: **QEMU Guest Agent: enabled** (item 1 needs it). Start at boot: on, if the
  machine has a job.
- After the first boot: `cloud-init status --wait` prints `done`, then the bootstrap.

## 1. qemu-guest-agent

Lets Proxmox show the VM's IP address, and shut it down or snapshot it cleanly.

- Must be: apt package `qemu-guest-agent` installed and running. The cloud image
  doesn't include it.
- Check: `systemctl is-active qemu-guest-agent` = `active`.
- Fix: `sudo apt install -y qemu-guest-agent && sudo systemctl start qemu-guest-agent`.
  The unit is static: udev starts it when the agent's virtio port appears, so there's
  nothing to `enable`. If it won't start, the Proxmox option is off. The user turns
  it on, and the VM needs a full stop and start, not a reboot from inside.

## 2. Services a VM has no use for (ask)

| Service | Why it's not needed |
|---|---|
| `snapd` (`.service`, `.socket`, `.seeded.service`) | nothing here comes from a snap |
| `ModemManager` | no modem |
| `multipathd` (`.service`, `.socket`) | one virtual disk, no multipath storage |
| `udisks2` | no removable disks, no desktop |
| `snapd.session-agent.socket` (**user** unit, enabled for every user from `/etc/systemd/user`) | talks only to snapd |

- Check: `systemctl is-enabled <unit>` prints `masked` for each system unit, and
  `systemctl --global is-enabled snapd.session-agent.socket` prints `masked`.
  Report any that don't, and whether they're running (`is-active`, with `--user`
  for the session agent).
- Only while `snapd.socket` isn't masked: `snap list` prints no snaps. Once snapd
  is masked, don't run `snap list`. It waits on a socket nothing serves, then
  fails with `connection refused`.
- Fix **(ask)**: `sudo systemctl disable --now <units> && sudo systemctl mask <units>`.
  For the session agent: `systemctl --user stop snapd.session-agent.socket`, then
  `sudo systemctl --global disable snapd.session-agent.socket && sudo systemctl
  --global mask snapd.session-agent.socket`. `--global` covers every user, as the
  system-wide snapd mask does. Other users who are logged in still have it
  running until their next login.
  Mask rather than purge: `ubuntu-server` depends on some of these packages, and a
  mask is easy to undo (`unmask`). If `snap list` shows any snaps, leave snapd alone
  and report it.
- The point is RAM and fewer things running on a small VM. Nothing breaks if this
  item is skipped.
