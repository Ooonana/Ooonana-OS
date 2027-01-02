# Ooonana ISO storage and recovery

Keep one Git checkout and a separate directory for generated files. The
Windows builder uses Ubuntu WSL, with no need to relocate a distribution,
create a junction or connect an archive drive. This is a host build change.
It does not change the installed Ooonana desktop or publish packages.

## Prepared workstation

The December 27 full-i3 build completed. Core 0.10.12.8 passed automated
service, BIOS and UEFI checks. The ISO and checksum are in
`C:\Ooonana\ooonana-os\release-current`. **Skip resume for that image.**
Check the checksum and proceed to [USB testing](hardware-regression-checklist.md).

### If another build stops with a completed ISO checkpoint

Run these commands only when verification is still pending and the inputs
match that checkpoint.

```powershell
& 'C:\Ooonana\ooonana-os\Build-ISO.ps1' --resume-after-iso --preflight-only
if ($LASTEXITCODE -ne 0) { throw 'Checkpoint preflight failed. Keep the stage.' }
& 'C:\Ooonana\ooonana-os\Build-ISO.ps1' --resume-after-iso
if ($LASTEXITCODE -ne 0) { throw 'Verification stopped. Inspect the output before retrying.' }
```

The default disk verification needs a 1,536 MiB guest plus 2 GiB of memory
reserve. Aim for at least 4 GiB available before starting. It also needs room
for a temporary ISO copy plus 2 GiB on C:. The guard checks current Windows and
Linux memory at verification time. A successful preflight does not reserve RAM.
If verification stops for memory, close unused apps and retry the resume
command. You can leave the stage intact.

The second command runs the remaining checks and promotes the image locally.
It does not upload an ISO. After success the script removes its completed
stage. Do not repeat a resume command after promotion. Check the output using
[the PowerShell checksum instructions](rufus-usb.md#download-and-verify).
For the signed generation and verified media digest see the
[verification record](release-readiness.md).

## Prepare the SSD

Use a local NTFS directory outside a synced folder. The default is
`C:\Ooonana\ooonana-os`, visible in WSL as `/mnt/c/Ooonana/ooonana-os`.
For a different existing directory on C:, set `$env:OOONANA_STORAGE_ROOT`
in PowerShell before invoking the script. In Ubuntu use its equivalent
Linux path in `OOONANA_STORAGE_ROOT`. The Windows entry point rejects
junctions in the workspace path.

| Directory | Contents |
| --- | --- |
| `build/full-i3-repo-<core-version>-signed` | Signed repository with `CURRENT` and the referenced generation |
| `build/ooonana-kernel-<version>` | Kernel, resolved config and `kernel.env` |
| `build/linux-<version>.tar.xz` | Cached source for a future kernel rebuild |
| `build/firmware-cache` | Pinned Intel firmware archive |
| `build-storage` | Sparse `release-stage.ext4` and its matching `release-stage.identity` |
| `qa/qa-i3-controls-*` | Compiler filesystem and pinned bootstrap and i3 archives |
| `qa/qa-i3lock-*` | Separate owned lockscreen build directories |
| `cache` | Reusable source archives, including i3lock |
| `release-current` | Verified ISO and its SHA-256 file after promotion |

The launcher checks the repository matching the source Core version first.
Use `--repo <WSL-path>` to select a different signed set. The generic
`build/full-i3-repo` is a fallback if no versioned directory exists.
The release gate verifies the signature, dependency graph, architecture,
native provenance and metadata. A fresh preflight also checks archive bytes.
The existing Qt portal build has a narrowly pinned compatibility check for
the storage migration. The archive digest and both builder digests must match.
New Qt builds still need the exact current source inputs.

## Choose the command

Run these from the source checkout in PowerShell. On the prepared workstation
`C:\Ooonana\ooonana-os\Build-ISO.ps1` forwards to the same tracked launcher.

In an interactive PowerShell 7 terminal, the launcher shows the current
stage, total and stage time, free Windows RAM and the latest activity.
The seven segments track stages of different lengths. During ISO writing,
the percentage and estimated finish time come from xorriso. A completed
write still needs verification before the release file changes.

The live display saves the full output in `logs\iso-*.log` under the build
storage directory. Use `--plain` to print each line instead, including when
redirecting to your own log. The launcher also uses plain output for pipes,
small terminals, Windows PowerShell 5.1 and sessions with `NO_COLOR` set.

```powershell
# Validate inputs for a new build. This does not construct an ISO.
& '.\scripts\Build-ISO.ps1' --preflight-only

# Validate an existing checkpoint, with no VM startup or promotion.
& '.\scripts\Build-ISO.ps1' --resume-after-iso --preflight-only
```

Choose **one** action after a successful preflight.

| Goal | Arguments to `Build-ISO.ps1` |
| --- | --- |
| Verify and finish a completed pending ISO | `--resume-after-iso` |
| Restart after an interrupted rootfs export | `--resume-after-rootfs` |
| Build from scratch with no pending media | No arguments |
| Intentionally discard a pending stage and rebuild | `--replace-checkpoint` |

Keep the same edition and cursor selection on resume. Chromium and the
official cursor are defaults. Use `--without-chromium` for the slim edition.
The full and slim builds share the workspace, so replacing a checkpoint
can discard pending media from either edition. Before replacing anything,
keep any needed recovery copy outside the active stage.

The finishing command uses temporary C: media and checks the ISO structure,
service startup and BIOS/UEFI boot by default. It verifies the output copy
before moving the ISO into place. After `OOONANA_REBUILD_COMPLETE`, verify
the result in Ubuntu.

```bash
cd /mnt/c/Ooonana/ooonana-os/release-current
sha256sum -c ooonana-full-i3.iso.sha256
```

## Storage and recovery rules

- First use needs 21 GiB of workspace capacity, 8 GiB of output reserve
  and 1 GiB of host reserve. On reuse, the check credits allocated image
  blocks and reserves space for all remaining sparse growth. Verification
  also checks available Windows and Linux RAM and temporary disk space.
- The launcher checks the ext4 label, UUID and exact byte count, holds
  the existing exclusive build lock and mounts under
  `/var/tmp/ooonana-build-storage`. The mount belongs to the command.
  A busy or foreign mount blocks cleanup. Never force-detach it.
- Keep the image and identity together when moving storage. Stop writers
  and verify that no loop device or mounted filesystem owns the image.
  Preserve sparse extents and hardlinks, and verify copies by hash.
  Raw Linux rootfs trees stay inside ext4 for ownership, links and permissions.
- A stale `.creating` file, missing identity or UUID mismatch requires
  inspection. Do not format a recovered image or delete a WSL VHD.
- New input fingerprints use relative paths for source files and fixed
  ordering for kernel, configuration and repository checksums. Existing
  location-bound fingerprints can still be validated in their original
  locations. Never edit a fingerprint simply to bypass a mismatch.
- A completed stage has `.ooonana-rootfs-complete` and `.release-inputs.sha256`.
  When present, `.release-iso.sha256` also checks the pending media on
  resume. A passed preflight alone does not establish bootability.
- Historical build logs describe older storage layouts. Keep their drive
  references as records. Use this guide for current builds.
