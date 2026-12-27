# Windows workspace and WSL

The workstation uses one Git checkout and one directory for build data.
The desktop and the build environment are separate WSL distributions.

| Purpose | Location |
| --- | --- |
| Source, scripts and documentation | Existing Ooonana OS checkout on C: |
| Generated files and the local launcher | `C:\Ooonana\ooonana-os` |
| Same data in Ubuntu WSL | `/mnt/c/Ooonana/ooonana-os` |
| Temporary ext4 mount during the build | `/var/tmp/ooonana-build-storage/release-stage` |
| Verified output | `C:\Ooonana\ooonana-os\release-current` |
| Local instructions and transfer checksums | `WORKSPACE.md` and `logs` under the build directory |

Keep project files, model stores, WSL distributions, SDKs and caches on C:.
The secondary SSD holds personal files. The microSD holds archives. Neither
drive is required for this build. Leave factory and driver partitions alone.
A legacy archive-side `source` junction points back to the checkout. Editing
or deleting files through it changes the original. Work from C: directly.

## Open the installed desktop

From PowerShell, check the distro names and open a nested i3 window with WSLg.

```powershell
wsl.exe --list --verbose
wsl.exe -d Ooonana --exec ooonana version
wsl.exe -d Ooonana --exec /usr/local/bin/start-ooonana-i3 --nested
```

The installed Ooonana distro reported **0.10.12.8** at the December 27 check.
The nested launcher reports display, session bus and i3 readiness. If one
fails, read the message before choosing **Retry desktop**. If the display
cannot open, check the WSLg session from the terminal. WSL uses the Microsoft
kernel. It cannot validate the USB kernel, GRUB, suspend or physical shutdown.

Use `wsl.exe -d Ooonana` for an Ooonana shell and follow the
[package update guide](backend-update-policy.md). Do not overlay raw files
onto a running distro. The maintainer repair tool
`scripts/update-installed-wsl.sh` is for same-version package repairs with
matching Core/runtime packages and health hooks. Preview repairs with
`--dry-run`. Version changes use the package manager.

## Build or resume

Ubuntu provides the build tools. Run the [PowerShell launcher](../scripts/Build-ISO.ps1)
from the checkout or the forwarding launcher in the prepared C: workspace.
Follow [storage and recovery](build-storage.md) for the two preflights, staged
image and checksum commands. A checkout alone contains no signed generation,
kernel cache or staged ISO.

## What to keep

Preserve the original sparse image with its identity, signed generations,
history, model stores, local keys, old releases, experimental worktrees and
recovery files. A file's apparent length can exceed its allocated storage.
Counting a hardlink twice overstates reclaimable space. Do not delete the
archive copy on the strength of preflight alone.

The September 21 legacy source and Gemini snapshots are recorded in the
`codex/recovery-legacy-source-20260921` and `codex/recovery-gemini-20260921`
branches. Earlier storage maps and recovery instructions are preserved in
[the original record](https://github.com/Ooonana/Ooonana-OS/blob/347fda144383760475913a10ed76bd5a67537144/docs/workspace-layout.md).
Use the paths above for new work.
