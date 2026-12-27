# Local workspace layout

> This file accompanies the older 0.10.0 source. See [the active version](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/workspace-layout.md) and [current guides](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/README.md) for Core 0.10.12.8.

Active source remains `C:\Users\7ryan\OneDrive\문서\Ooonana OS`.
`F:\Ooonana\ooonana-os\source` is a Windows junction to the same checkout.
Use one branch history for active work; this alias is not an independent copy.

Build caches and local package repository remain under
`F:\Ooonana\ooonana-os\build`; promoted ISOs remain in `release-current`.
The full local map and manual build launcher are
`F:\Ooonana\ooonana-os\WORKSPACE.md` and `Build-ISO.ps1`.

On 2026-09-21, the previous F: source and Gemini edition were snapshot into
`codex/recovery-legacy-source-20260921` and `codex/recovery-gemini-20260921`.
Verified complete Git bundles and original working directories are retained in
`F:\Ooonana\ooonana-os\archive\2026-09-21`. Their unique changes were not merged.
Original dirty indexes/worktrees were preserved; ignored files remain with them.
The old Gemini location is a junction to its archived directory.

Old Ooonana build artifacts directly under Ubuntu `/` were moved intact to
`/var/tmp/ooonana-os/archive/2026-09-21-root-artifacts`.
Active native release staging remains `/var/tmp/ooonana-release-stage`.
Other project families and installed model/runtime stores were left in place.

Ooonana WSL was updated through the local core package to `0.9.1` on 2026-09-25,
with backups under `/var/backups/ooonana`. Its saved Notes wallpaper remains;
fresh 0.9.1 installs restore Notes as default, while the graphite wallpaper
remains selectable. WSL uses the host kernel, so its swap status does not test
the new ISO zram kernel. A BusyBox
empty-archive incompatibility found during deployment was corrected;
metadata-only package upgrades now have regression
coverage. The stale D-Bus launch-helper group was repaired to `0:81:4750`.

Installed WSL core/runtime and OpenVINO application payloads were synchronized
from current source on 2026-10-08. Current core is `0.9.9`; OpenVINO package is
`0.2.1`. Custom configuration, user/model stores and native package rollback
checkpoints remain. WSL still uses its host kernel, not the ISO kernel.

The legacy raw-overlay updater is retired: it missed current helpers and
overwrote custom configuration. Use
`sh scripts/update-installed-wsl.sh --repo /path/to/built/repo --dry-run`, then
the same command without `--dry-run`, inside Ooonana WSL as root. Supply complete
same-version core/runtime packages with their executable `hooks/*.healthcheck`
files, and OpenVINO when installed. Missing core health hooks are refused before
any reinstall. Published `CURRENT` generations are pinned during preflight so
concurrent publication cannot change the selected snapshot. This delegates
to native package transactions; it does not unregister the distro or copy raw
configs. Version changes go through `ooonana upgrade`, with `--allow-major`
only when intentionally approving a major jump.
