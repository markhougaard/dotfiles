# Ubuntu: only on real hardware

Applies when `systemd-detect-virt --vm` prints `none`. Apply it after
`ubuntu/AGENTS.md`, and use the same rules and report table.

Nothing is required here yet. Steps that only make sense on physical hardware go
here when a machine needs them: firmware updates (`fwupd`), disk health
(`smartmontools`), power and suspend settings, Wi-Fi. A machine's job still goes
in a role (`ubuntu/roles/`) or that machine's own repo, not here.

In a check, report "nothing required".
