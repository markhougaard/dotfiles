# Role: Coder host

A machine that runs a self-hosted [Coder](https://coder.com) server, with Docker
for the workspaces it starts. VM 103 `coder` on pve1 is the first one. Apply it
after `ubuntu/AGENTS.md` and `vm.md`/`metal.md`. Run the checks as `mark`.
`sudo` is needed only where a command says so.

- A Coder host runs no ob (`AGENTS.md` item 11). Workspaces don't need the vault.
  `~/.config/dotfiles/skip` lists `~/.local/bin/ob`.
- Docker comes from Docker's own apt repository, not Ubuntu's `docker.io`.

## 1. Docker Engine

| Must be | Check | Fix |
|---|---|---|
| Docker's signing key | `gpg --show-keys --with-colons /etc/apt/keyrings/docker.asc \| awk -F: '/^fpr/{print $10; exit}'` = `9DC858229FC7DD38854AE2D88D81803C0EBFCD88` | `sudo install -m 0755 -d /etc/apt/keyrings && sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc && sudo chmod a+r /etc/apt/keyrings/docker.asc`, then compare the fingerprint **before** adding the repository |
| Docker's repository | `/etc/apt/sources.list.d/docker.sources` has `URIs: https://download.docker.com/linux/ubuntu`, `Suites:` the machine's `VERSION_CODENAME`, `Components: stable`, `Signed-By: /etc/apt/keyrings/docker.asc` | write the file with those four lines plus `Types: deb` (`sudo tee`), then `sudo apt update` |
| packages | `dpkg-query -W -f='${Status}\n' <pkg>` = `install ok installed` for `docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin` | `sudo apt install -y` the missing ones |
| no other Docker | `docker.io`, `podman-docker`, `containerd` and `runc` from Ubuntu aren't installed | report one that is. Removing it is **(ask)** |
| running | `systemctl is-enabled docker containerd` = `enabled` (both), `is-active` = `active` (both) | `sudo systemctl enable --now docker containerd` |
| works | `sudo docker run --rm hello-world` prints `Hello from Docker!` | look at `journalctl -u docker -n 50` |

- Not pinned: Docker updates with the rest of apt. The fingerprint is pinned. If
  Docker ever rotates its key, check the new one on docs.docker.com, then change
  it here first.
- Who may use Docker: the `docker` group gives root on the machine, so only the
  Coder service's user belongs in it, not `mark`, who has `sudo`. Check:
  `getent group docker` lists only that user.
- `/opt/containerd` is containerd's own: it creates the directory at runtime (mode
  `700`, root) for its "opt" plugin, and no package owns it. `AGENTS.md` item 12
  allows it in `/opt` on a Coder host.
- Docker's data (images, containers, volumes) lives in `/var/lib/docker`, and
  containerd's lives in `/var/lib/containerd`. Both are FHS paths.

## 2. Coder server

Coder is pinned at **v2.39.6** (the stable channel on 2026-12-11; mainline was
v2.40.1). It comes from the `.deb` on Coder's GitHub release, not from an apt
repository, so it doesn't update itself. To upgrade, change the version here first.

| Must be | Check | Fix |
|---|---|---|
| installed, pinned | `coder version` starts with `Coder v2.39.6`, and `dpkg -S /usr/bin/coder` names the package `coder` | the install below |
| the `coder` user, in `docker` | `id coder` lists the group `docker` | the package's preinstall script creates the user and adds it to `docker` if Docker is already installed (item 1 first). Otherwise: `sudo usermod -aG docker coder && sudo systemctl restart coder` |
| configured | `grep -v '^#' /etc/coder.d/coder.env \| grep .` shows `CODER_ACCESS_URL=http://<the machine's LAN IP>`, `CODER_HTTP_ADDRESS=0.0.0.0:80`, an empty `CODER_PG_CONNECTION_URL=` and `CODER_TELEMETRY_ENABLE=false` | edit those lines with `sudo sed -i 's\|^NAME=.*\|NAME=value\|'`, then `sudo systemctl restart coder` |
| running | `systemctl is-enabled coder` = `enabled`, `is-active` = `active`, and `systemctl show coder -p NRestarts` stays at `0` | `sudo systemctl enable --now coder`, then read `journalctl -u coder -n 30` |
| reachable | from another machine, `curl -s -o /dev/null -w '%{http_code}' http://<IP>/healthz` = `200` | check `ss -ltn` shows `*:80` |
| has an owner | `curl -s http://<IP>/api/v2/users/first` says `The initial user has already been created!` | the user opens `http://<IP>` and creates the first user. It becomes the owner. Its password lives in the password manager, nowhere else |

**Install** (on the machine). Check the hash against Coder's signed checksum file
first (below):

```bash
cd /tmp
curl -fsSLO https://github.com/coder/coder/releases/download/v2.39.6/coder_2.39.6_linux_amd64.deb
echo "fd24a3c3d7703de2215bbbafb10164cef59d0261bd3e24e88c3218d68c268ac6  coder_2.39.6_linux_amd64.deb" | sha256sum -c -
sudo apt install -y ./coder_2.39.6_linux_amd64.deb && rm coder_2.39.6_linux_amd64.deb
```

**Checking a release's hash.** Each release has `coder_<version>_checksums.txt` and
a signature, `.asc`. The signing key is `release.key` in the coder/coder repo,
fingerprint `21C96B1CB950718874F64DBD6A5A671B5E40A3B9` ("Coder Release Signing
Key"). It isn't on keys.openpgp.org or keyserver.ubuntu.com. In a throwaway
`GNUPGHOME`, import `release.key`, check the fingerprint, run
`gpg --verify coder_<v>_checksums.txt.asc coder_<v>_checksums.txt` (expect
`Good signature`), and take the `linux_amd64.deb` line.

- What the package installs: `/usr/bin/coder`, `/usr/lib/systemd/system/coder.service`
  (service `coder`, runs as `coder`, `ProtectSystem=full`, may bind ports below
  1024), and `/etc/coder.d/coder.env`, which a package upgrade keeps. The unit
  doesn't start while that file is empty.
- `CODER_HTTP_ADDRESS` is an **empty, uncommented** line in the shipped env file,
  and empty turns HTTP off. Set the line itself. With HTTP off and TLS off, Coder
  refuses to start (`TLS is disabled. Enable with --tls-enable or specify a HTTP
  address`) and loops on restart.
- `CODER_ACCESS_URL` is the address browsers and workspace agents use. Coder's
  docs: it "should not be localhost". Plain HTTP on the LAN for now.
- Data: the built-in PostgreSQL (`CODER_PG_CONNECTION_URL` empty) downloads its
  binaries on first start, and keeps everything under
  `/home/coder/.config/coderv2/` (`postgres/`). It listens only on localhost, on a
  random port. The cache is `/var/cache/coder` (`CacheDirectory=` in the unit).
- Telemetry is off on purpose. The cost, which Coder logs as a warning at every
  start: it can't notify you of security issues. Watch the releases instead.
- Expected at every start, not a fault: an `[erro]` line saying `embedded NATS
  pubsub is enabled but this replica has no cluster host ... falling back to
  PostgreSQL pubsub`. One server needs no NATS.
- Coder also logs that it injects a default GitHub external-auth provider (device
  flow). Workspaces can use that for GitHub access.
