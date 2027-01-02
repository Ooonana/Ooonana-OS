# Ooonana OS

```
Ooonana OS
      __________________
     |    __      __    |
     |   /  \    /  \   |
   / |                  |\
  /  |     \______/     | \
     |__________________|
          |        |
```

Ooonana OS is a lightweight x86-64 Linux system with its own boot process,
installer and package manager. The full desktop combines i3, a panel and dock,
Files, Settings, a terminal and Chromium. The [interactive PDF](docs/ooonana-pdf-os.md)
lets you try a small RISC-V system without writing to a drive.

[Documentation](docs/README.md) · [USB guide](docs/rufus-usb.md) ·
[Field guide (PDF)](docs/ooonana-guide.pdf) · [Build and recovery](docs/build-storage.md) ·
[Release checks](docs/release-readiness.md)

## Which version should I use?

| Where | Version | What to do |
| --- | --- | --- |
| [Public USB download](https://github.com/Ooonana/Ooonana-OS/releases/tag/candidate-iso-0.10.12.1) | 0.10.12.1 candidate | Download both parts and the checksum. [Join and verify them](docs/rufus-usb.md#download-and-verify) before flashing. |
| Existing 0.10 installation, WSL or persistent USB | Depends on the enabled sources | Run `ooonana version` and review available updates below. |
| [Active source](https://github.com/Ooonana/Ooonana-OS/tree/codex/supported-base-0-10) | Core 0.10.13.2 candidate | First-boot Setup keeps your package repository. [Check image and package versions](docs/release-readiness.md). |

Stable promotion is pending. An installed Core version can be newer than the
USB boot files. Package updates leave the live kernel, GRUB and initramfs alone.
In `0.10.13.0`, the third number identifies the new image series.
The fourth counts compatible patches. [Version policy](docs/backend-update-policy.md#version-numbers-and-usb-compatibility)

![Earlier Ooonana desktop capture with panel, music and a flat application dock](docs/assets/ooonana-desktop-20261103.png)

*Nested desktop from the November 3 review. See the [sign-in preview](docs/assets/ooonana-sign-in-20261112.png)
and [desktop guide](docs/desktop-style.md) for appearance and controls.*

## Try it or install it

- **Live** starts a temporary session. It uses RAM or a separate scratch area on
  existing, verified USB storage. Save work elsewhere before rebooting.
- **Persistent USB** saves changes on the verified boot USB. On a suitable
  writable ISO-mode stick, choose a file size and type `CREATE` only after
  checking the preview. [Read the backup and recovery guide](docs/persistent-usb-safety.md)
  before replacing an image.
- **Install** writes to the disk selected in the installer. Check the device path,
  model, capacity, partitions and swap settings before confirming. Create your
  own account. The live profile uses `ooonana` as both username and password.
- **WSL** uses the Windows kernel interface and WSLg. For an existing full
  Ooonana distro, run these commands in PowerShell.

```powershell
wsl.exe -d Ooonana --exec ooonana version
wsl.exe -d Ooonana --exec /usr/local/bin/start-ooonana-i3 --nested
```

If startup stops, check the display, session bus and i3 milestones, then use
**Retry desktop**. [Workspace and WSL notes](docs/workspace-layout.md)

## Update a running system

In an Ooonana terminal, refresh metadata and inspect the planned changes.

```sh
ooonana update
ooonana upgrade --dry-run
```

After reviewing the plan, run `ooonana upgrade` and confirm at `Continue? [y/N]`.
Use `ooonana upgrade ooonana-core` for a targeted Core update. Check
`ooonana update-status` for any restart requirement. The same workflow is
available in **Settings → System → Open Updates**. Normal Live loses upgrades
when you reboot. [Update policy and recovery](docs/backend-update-policy.md)

Core **0.10.13.2** keeps the repository you chose in the installer or Setup.
An unchanged repository keeps its verification key. Existing installations and
persistent USB sessions can upgrade without rebuilding. Close any open Setup
window before upgrading. [Using the 0.10.13.1 ISO](docs/backend-update-policy.md#first-boot-setup)

Core 0.10.13.1 starts audio detection in the background so a slow or
missing sound card cannot hold up the [live desktop](docs/rufus-usb.md#how-the-live-desktop-starts).
The live serial shell opens once only when the boot options explicitly select
ttyS0 as the primary console. After a package upgrade, reboot to pick up the changes.

BusyBox init handles power requests while the desktop
or recovery shell is open. Run `fastfetch` for a system report with the
Ooonana logo and installed package count. Use `bunana --restart` or
`bunana --shutdown` for normal power actions. [Force options](docs/persistent-usb-safety.md#orderly-shutdown)
skip clean unmounts and can cause data loss. The new boot console order and
early persistence changes require a USB built from the 0.10.13.x series.

Core 0.10.12.13 brings lighter blur to USB and installed desktops. After
upgrading, restart the desktop once. With Glass active, open **Settings →
Appearance → Background blur**. Changes apply immediately. **Balanced** is
the default, **Low** saves more work, **Off** keeps transparency, and
**Strong** restores the original depth. [Rendering checks](docs/current-work.md)

Core 0.10.12.12 reuses verified package metadata on repeat refreshes, skips
hidden Task Manager scans, and trims audio indicator memory. The nested WSL
desktop uses a lighter blur. [Performance checks](docs/current-work.md)

Core 0.10.12.11 reduces CPU use during Clear Glass window moves and resizes.
The moving window keeps its tint and transparency. Background blur returns
when the window settles. [Software-rendering measurements](docs/current-work.md)

Core 0.10.12.10 improves rollback on full storage, catches unreadable folders
during backup and supports long panel socket paths. Check `ooonana update` for
the version offered on your channel. Core 0.10.12.9 speeds up Task Manager and corrects
memory and removable disk readings. [See the measurements](docs/preboot-performance.md).
Upgrading from 0.10.12.5 or earlier? Refresh again after the
upgrade to repair older package record permissions. Restart the desktop for
panel and compositor changes. [Patch history](docs/current-work.md)

## Build on Windows

Use the `codex/supported-base-0-10` branch and a prepared, signed repository.
Keep the checkout separate from the build storage. Ubuntu WSL supplies the Linux
tools. The default storage root is `C:\Ooonana\ooonana-os` on local NTFS.
The launcher needs no archive drive.

```powershell
# From the source checkout, validate the inputs without building.
& '.\scripts\Build-ISO.ps1' --preflight-only
```

With a completed ISO checkpoint, follow [the resume instructions](docs/build-storage.md#choose-the-command).
With an empty stage and all inputs in place, run the launcher without arguments.
Only a verified result in `release-current` is ready for the checksum check.
Keep the checkpoint and its matching identity while verification is pending.

## Package Factory

The target uses Ooonana packages. Try `ooonana search nano` and `ooonana get nano`.
On a build host, `scripts/build-package-repo.sh` uses `scripts/import-apk-package.sh`
for selected upstream payloads. `scripts/build-kernel-package.sh` builds
`ooonana-kernel`. The combined profile is `configs/packages/both.list`. Smaller
profiles include `configs/packages/ooonana-cloud.list` and `configs/packages/ooonana-repo.list`.

[Package build and publication notes](docs/package-factory.md) cover GitLab Pages,
GitHub Pages, the `ooonana-package-repo.tar.gz` backup and optional Cloudflare R2
publishing via `scripts/publish-r2-repo.sh`. Keep credentials such as
`R2_ACCESS_KEY_ID` and signing keys out of source control.

## More resources

- [AI configuration](docs/ooonana-ai.md) and [local runtime checks](docs/openvino-runtime-safety.md)
- [Hardware checklist](docs/hardware-regression-checklist.md) and [roadmap](docs/ooonana-roadmap.md)
- [Previous technical reference and development log](https://github.com/Ooonana/Ooonana-OS/blob/347fda144383760475913a10ed76bd5a67537144/README.md) for older images, experiments and archived paths
