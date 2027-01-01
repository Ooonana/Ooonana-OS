# Ooonana OS documentation

The guides below point to the active `codex/supported-base-0-10` branch.
The files in this `main` checkout accompany the older 0.10.0 source.

[Project overview](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/README.md) · [Field guide PDF](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-guide.pdf) ·
[Interactive PDF](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana.pdf) · [Legacy lite PDF](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-lite.pdf)

**Core 0.10.13.1 candidate.** [System updates](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/backend-update-policy.md)
keep audio detection from delaying the [live desktop](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/rufus-usb.md#how-the-live-desktop-starts)
and avoid repeated serial console errors. They include [Bunana power controls](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/persistent-usb-safety.md#orderly-shutdown)
and Fastfetch 2.74.0. [See which changes require a new USB](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/release-readiness.md).
The local 0.10.12.8 ISO passed automated boot checks. To use a
published USB image, start with [download and verification](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/rufus-usb.md#download-and-verify).
The desktop, the bootable USB and the PDF guest can each have a different version.

## Workstation, build and USB

- [Windows workspace and WSL](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/workspace-layout.md)
- [Ooonana ISO storage and recovery](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/build-storage.md)
- [Prepare a USB drive](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/rufus-usb.md)
- [Persistent live USB safety](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/persistent-usb-safety.md)

## Desktop, packages and AI

- [Desktop appearance and controls](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/desktop-style.md)
- [Updating Core 0.10](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/backend-update-policy.md)
- [Package Factory](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/package-factory.md)
- [Ooonana AI CLI](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-ai.md)
- [OpenVINO runtime safety](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/openvino-runtime-safety.md)
- [Interactive PDF and RISC-V boot guide](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-pdf-os.md)

## Release and testing

- [Core 0.10.12.8 release checks](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/release-readiness.md)
- [Current work and Core patch notes](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/current-work.md)
- [Hardware regression gate](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/hardware-regression-checklist.md)
- [Ooonana OS roadmap](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-roadmap.md)
- [Whole-OS UI review](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-whole-os-review.md)
- [Native AI UI verification](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ai-ui-verification.md)

## Bundled components

These documents describe individual payloads. The OS guide takes precedence
for workstation paths and release commands.

- [Qt portal](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/packages/qt-portal/README.md)
- [BunanaChat for Linux](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/packages/bunanachat-linux/source/README.md)
- [Ooonana Chat for Windows](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/packages/ooonana-chat-windows/source/README.md)
- [OpenVINO Chat](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/packages/openvino-chat/source/README.md)
- [Upstream Neofetch license](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/packages/neofetch/upstream/LICENSE.md)
- [AI configuration example](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-ai.env.example)

## Historical records

The following records document earlier versions and fixtures. Do not reuse
old disk paths, cleanup commands or target identifiers. Follow the current
workspace guide above. The [previous long-form reference](https://github.com/Ooonana/Ooonana-OS/blob/347fda144383760475913a10ed76bd5a67537144/README.md)
retains the earlier command inventory, development log and build recipes.

### Storage and recovery records

- [Confirmed generated junk — October 30, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/cleanup-20261030.md)
- [Generated QA cache cleanup — November 1, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/cleanup-20261101.md)
- [Generated-junk scan — November 2, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/cleanup-20261102.md)
- [Computer junk and RAM review - 2026-10-14](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/computer-junk-review-20261014.md)
- [WSL /var/tmp cleanup — November 3, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/vartmp-cleanup-20261103.md)
- [Both-distro cleanup and disk optimization — November 2, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/wsl-cleanup-optimization-20261102.md)
- [WSL model storage - 2026-10-14](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/wsl-model-storage-20261014.md)
- [Ooonana WSL replacement - 2026-10-14](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/wsl-replacement-20261014.md)

### Build, package and release records

- [Backend fixes in core 0.8.26](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/backend-fixes-0.8.26.md)
- [Backend recheck - 2026-10-07](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/backend-recheck-20261007.md)
- [Boot UI refinement — October 15](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/boot-ui-polish-20261015.md)
- [Build verification and cleanup - 2026-10-14](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/build-verification-recheck-20261014.md)
- [Candidate items 17–21 — November 3–4, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/candidate-17-21-20261103.md)
- [GitLab smoke repair - 2026-10-15](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ci-smoke-repair-20261015.md)
- [Deep software recheck - 2026-10-12](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/deep-recheck-20261012.md)
- [Installed candidate integrity — November 2, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/installer-integrity-20261102.md)
- [Package archive publication — November 3, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/package-archive-atomicity-20261103.md)
- [Physical USB and remaining GUI gates - 2026-10-15](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/physical-usb-qa-20261015.md)
- [Remaining-work closure - 2026-10-08](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/remaining-closure-20261008.md)
- [Core 0.10.0 supported-base candidate - 2026-10-08](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/supported-base-20261008.md)
- [Ooonana OS 0.1.8](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/v0.1.8-release.md)

### Earlier desktop reviews

- [OpenAI provider follow-up — November 5, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ai-openai-provider-20261105.md)
- [October 15 native application polish](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/app-polish-20261015.md)
- [Dock alignment and native app details - October 13](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/frontend-detail-pass-20261013.md)
- [Frontend micro-polish - 2026-10-13](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/frontend-polish-20261013.md)
- [Frontend recheck - 2026-10-07](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/frontend-recheck-20261007.md)
- [Installed UI acceptance checkpoint — 2026-11-05](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/installed-ui-acceptance-20261105.md)
- [Installed UI and candidate checkpoint — November 6, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/installed-ui-acceptance-20261106.md)
- [Item 10.5: lock, sign-in and session review](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/lock-session-review-20261029.md)
- [Items 1–15 follow-up — November 4, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-1-15-completion-20261104.md)
- [Items 10–15 recheck — October 30, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-10-15-recheck-20261030.md)
- [Items 10–15 follow-up — October 31–November 1, 2026](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-10-15-recheck-20261031.md)
- [Items 10–15 packaged candidate review](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-10-15-review-20261029.md)
- [UI and optional catalog refresh — October 8](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-catalog-20261008.md)
- [October 15 broader UI recheck](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-missed-recheck-20261015.md)
- [Startup, Power and Settings recheck - October 14](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ui-structure-recheck-20261014.md)

### Design notes and original plans

- [Jarvis-AGI Research Notes](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/jarvis-agi-research.md)
- [Rootfs QEMU Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-05-21-rootfs-qemu.md)
- [APK Import And Remote Repo Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-06-01-apk-import-and-remote-repo.md)
- [Rootfs Tarball And Logo Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-06-01-rootfs-tarball-logo.md)
- [Full I3 First Pass Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-06-02-full-i3-first-pass.md)
- [Ooonana GUI Installer, Settings, And AI App Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-06-11-installer-gui-settings-ai.md)
- [Ooonana UI Cloud Repo Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-06-16-ui-cloud-repo.md)
- [Ooonana Settings And AI App Polish Implementation Plan](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/plans/2026-07-06-settings-ai-polish.md)
- [Rootfs QEMU Design](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/specs/2026-05-21-rootfs-qemu-design.md)
- [Full I3 GUI Design](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/specs/2026-06-01-full-i3-gui-design.md)
- [Ooonana Settings And AI App Polish Design](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/superpowers/specs/2026-07-06-settings-ai-polish-design.md)
