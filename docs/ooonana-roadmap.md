# Ooonana OS Roadmap

> This file accompanies the older 0.10.0 source. See [the active version](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/ooonana-roadmap.md) and [current guides](https://github.com/Ooonana/Ooonana-OS/blob/codex/supported-base-0-10/docs/README.md) for Core 0.10.12.8.

Selected next work from the current build pass:

1. Keep minimal scratch OS bootable and separate from full-i3.
2. Keep full-i3 live/install path bootable on BIOS and UEFI.
3. Skip XFCE/GNOME for now. i3 remains the full edition desktop.
4. Keep package manager Ooonana-native; Alpine APKs are import inputs only.
5. Polish live graphical installer layout.
6. Polish first-boot setup for user, password, network, theme, and cloud repo.
7. Improve full-i3 WSL GUI startup.
8. Improve Ooonana AI native app dashboard.
9. Add better browser/Chrome proof for PDF and web-style artifacts.
10. Keep README and help commands understandable for new users.
11. Keep workspace cleanup scripts strict so disk use stays low.
12. Keep package repo automation release-friendly.
13. Add more first-party packages after repo automation is stable.
14. Move PDF OS toward native RISC-V Ooonana kernel/rootfs.
15. Make `docs/ooonana.pdf` a real bootable Ooonana OS PDF.

Status now:

- Items 1, 2, 4, 10, 11, 12, and 15 are working first passes.
- Items 5, 6, 7, 8, 9, and 14 are active improvement targets.
- Item 14 now builds native RISC-V64 Linux 6.18.37 / BusyBox 1.37.0; main PDF passed TinyEMU boot/input/version checks. Package-sync performance and Chromium PDF-viewer verification remain.
- Core 0.9.6 adds Health/Updates apps, matching native icons, third-party titlebar controls, verified password-login handoff and hash-locked OpenVINO runtime inputs. Physical new-image Xorg/hardware validation remains separate.
