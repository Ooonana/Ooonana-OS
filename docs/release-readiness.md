# Core 0.10.13.2 candidate

The first-boot repository fix ships in the Core system packages.
[Upgrade in place](backend-update-policy.md#first-boot-setup) on installed
systems and persistent USB. A fresh image includes the corrected Setup
before the first update.

The local 0.10.13.1 full-i3 ISO passed the USB layout check, service smoke
test and both BIOS and UEFI firmware checks on January 2, 2027. The headless
checks used serial console priority. Physical laptop testing remains open.
The local file is 2,690,701,312 bytes with SHA-256
`3c4eb1daa34ee0068653f250ddce1587d3b9b3b219b2f63c12474e8765fe8644`.
The public ISO remains 0.10.12.1 and has its own checksum.

## Core 0.10.13.1 candidate

This package update fixes two problems in automatic startup. A slow audio
helper could use up the 20-second desktop setup timeout. BusyBox also retried
a missing serial port and opened an extra shell when the port was present.
Fresh builds now check root ownership of the console launcher and shell profile.

In an isolated full-i3 filesystem, BusyBox init started the desktop with
a simulated 35-second audio delay. Both D-Bus checks passed and the desktop
ran as `ooonana`. A separate run recovered from a failed first display launch.
The tests used Xvfb and simulated audio. The [hardware checklist](hardware-regression-checklist.md)
covers USB boot, graphics, audio and power actions on a real laptop.
The public ISO remains 0.10.12.1.

## Core 0.10.13.0 candidate

The system packages include the console launcher, init and session fixes,
power controls and Fastfetch. The ISO source also updates GRUB's primary
console and the persistence formatter. An upgrade leaves existing boot
files in place. Back up any saved USB data before flashing new media.

An isolated BusyBox init test reached the guarded shutdown hook from the
desktop launcher, installer and recovery shell. The test intercepted the
hook before storage cleanup. The GTK tests used mock power actions, including
confirmation and cancellation of both force buttons. Physical boot, storage
cleanup, power cycling and stable promotion remain pending.

## Earlier 0.10.12.8 image

**December 31, 2026 · Local ISO verified · Physical testing and stable promotion pending**

The full-i3 build finished on December 27. The local ISO and matching
checksum are in `C:\Ooonana\ooonana-os\release-current`. The
[published USB candidate](https://github.com/Ooonana/Ooonana-OS/releases/tag/candidate-iso-0.10.12.1)
has a different version and checksum.

Core 0.10.12.13 adds adjustable Glass blur and reduces default blur cost
on native desktops. Core 0.10.12.12 improves package refreshes, hidden-window sampling and the
audio indicator. It includes the Clear Glass window motion optimization,
the
[0.10.12.10 recovery fixes](#core-0101210-recovery-candidate) and
the [0.10.12.9 performance improvements](preboot-performance.md).
The image below boots 0.10.12.8 before updates. Use Persistent USB to
retain upgrades. See [version numbers and USB compatibility](backend-update-policy.md#version-numbers-and-usb-compatibility).

## What was checked for the ISO

| Item | Result |
| --- | --- |
| Installed Ooonana WSL | Originally 0.10.12.8. The 0.10.12.9 feed update passed both health checks and nested i3, panel, dock and Task Manager checks. |
| Transferred files | All 1,487 files outside the image and identity pair matched the transfer manifest. The writable container has its own identity check. |
| Builder | The C: launcher passed fresh preflight. The resume preflight passed with both other drives hidden, verified the pending digest and released its loop mount. The signed full-i3 set has 737 packages and 633 dependency nodes. |
| Staging | The 21 GiB sparse ext4 image matched its recorded UUID and byte length. The pending ISO passed its SHA-256 check. |
| Boot layout | With the archive and secondary drives hidden, `verify-rufus-iso.sh` found BIOS and UEFI paths, kernel, initramfs, live system, installer, GRUB choices and volume labels. |
| Automated boot | The build log records `OOONANA_SERVICE_SMOKE_OK`, guest power down, BIOS and UEFI passes and `OOONANA_REBUILD_COMPLETE`. |
| Completed media | The SHA-256 of the local output matches both the checkpoint and the final checksum file. |
| Edition | Standard full-i3 with Chromium and the official OoonanaTailless cursor. Linux 6.18.66 and Intel firmware 20260622-r0. |

## Verified image identity

- Core source [4487876](https://github.com/Ooonana/Ooonana-OS/commit/448787612f28b6bb391fe8631ad84c72a487b16a)
- Storage scripts [347fda1](https://github.com/Ooonana/Ooonana-OS/commit/347fda144383760475913a10ed76bd5a67537144)
- Signed generation `b62bf853f1502ed32c141f1a1af7090d4716410d0e48a8b01de502df11d911cd`
- Portable input digest `58920ea6856499f8975b0ad9613012fa04270722885c8282cd791bb2ae54df0e`
- Final local ISO, 2,685,210,624 bytes, SHA-256 `0d83064e7f0ec0f55d68c9cb27993ff02977e95a2c84aafad06574c5593d609c`

## Core 0.10.12.13 adjustable blur

Upgrade the 0.10.12 desktop and sign out and in once. Select Glass in
Settings → Appearance, then try Off, Low, Balanced and Strong. Check that
the tint remains with blur off, the desktop stays responsive and the
choice survives the next persistent login. See the
[software rendering results](current-work.md) and [USB checklist](hardware-regression-checklist.md).
Locally edited i3 or Picom files may need a manual merge with their
`.ooonana-new` defaults.

## Core 0.10.12.12 performance candidate

Upgrade an installed or persistent 0.10 desktop with `ooonana update && ooonana upgrade`.
Restart the desktop to replace running indicators and the compositor.
The cached refresh appears on the next `ooonana update` after installation.
Check [measurements and limitations](current-work.md) before physical testing.

## Core 0.10.12.11 Clear Glass candidate

Moving or resizing a floating window pauses its background blur. The tint,
opacity and other windows stay in place. See the [paired drag measurements](current-work.md)
and the [physical GPU checklist](hardware-regression-checklist.md).
Use `ooonana update && ooonana upgrade` and restart the desktop so both
Picom and the window controls use the new rules. A customized Picom policy
is preserved. Review any `.ooonana-new` files before merging local changes.

## Core 0.10.12.10 recovery candidate

Core 0.10.12.10 is a separate package build. The physical baseline remains
the 0.10.12.8 image. The published update at the time of testing was 0.10.12.9.
The new recovery logic protects transactions started **after** installation.
The previous package manager handles the upgrade that delivers this patch.

- Reproduced partial backup verification on directory I/O failure, a blocked retry
  after a failed snapshot write, and rollback failing to write a scratch file on
  a full volume. Added regression checks for all three.
- Verified package rollback on a private 8 MiB tmpfs with actual allocation
  failure. The previous files, package record, custom configuration and mode
  survived. A smaller retry completed.
- Exercised the original 0.10.12.8 and 0.10.12.9 CLIs in disposable directory
  roots with Core payloads, current dependency records and a simulated persistent
  session. A deliberately failed runtime health check restored the old CLI and
  records. Retrying with the candidate hooks passed both health checks.
- Tested panel startup, per-display reload, crash recovery and cleanup with
  short paths and runtime paths exceeding the Linux socket address limit.
- Tested interrupted updates, corrupt snapshots, retry after a restore failure,
  truncated downloads, changed backup contents, preserved hardlinks and a
  source change during migration. No physical media or guest boots were used.

## What still needs evidence

1. Record a physical idle sample before opening apps or applying updates.
   Keep the [0.10.12.9 results](preboot-performance.md) separate
   from measurements of the signed 0.10.12.8 package.
2. On disposable media, follow [USB preparation](rufus-usb.md) and the
   [hardware checklist](hardware-regression-checklist.md). Check actual login,
   wake, input, graphics, radio reconnect, silent audio routing and shutdown.
   Validate [persistence recovery](persistent-usb-safety.md) separately.
3. Record new-image screenshots and results separately from earlier fixtures.
   Test interruption and rollback only on disposable targets. Review licensing,
   trust enrollment, release notes and final checksums before any public or
   stable release. Keep the signing key local.

---

## Historical acceptance record

> The following November report applies to 0.10.0. Its paths, holds and
> test receipts describe that earlier build. They do not certify this image.

### Core 0.10.0 acceptance gates

Updated November 12, 2026. Stable has not been promoted. This checklist replaces
the repeated 25-item draft; detailed historical receipts remain in
[current work](current-work.md) and [UI review](ui-whole-os-review.md).

## Revised goal

Finish Ooonana's desktop interfaces and their backend integration, then verify
the exact packaged candidate. Distinguish source/private-session passes from
installed-session, physical-device and final-image acceptance. A private pass
does not certify every driver, viewer or installed configuration.

November3 request authorizes items17–21: bounded final UI review, candidate
freeze/packages, remote push/CI, signed candidate publication, Ooonana WSL sync,
documentation/cleanup and public-asset exclusion checks. Stable promotion, ISO
creation and previously deferred VM checks remain held. Keep the private signing
key local. OpenVINO's overhaul remains deferred. No audible testing. Original
code/artwork licensing remains undecided by explicit user choice.

## Current status — original task numbers

This table supersedes older publication holds and catalog counts below.
Completed private checks remain completed. Installed acceptance is bounded to
the actual cases exercised; physical hardware and final-image claims stay open.
Rows marked passed retain those exact results. They are not requests to redo
completed work. In particular,10.5's completed lockscreen must not be conflated
with13's separate session-provider acceptance. "All11–15 done" is too broad.

| Item | Current result | Still required |
| --- | --- | --- |
| 1 Qt/custom themes | Remaining Qt style variants, controls/dialogs/pickers and compiled portal repair passed privately | Physical/mixed-display acceptance under12/23 |
| 2 GTK chooser diagnosis | Warning diagnosed upstream; investigation completed | Known upstream warning remains; diagnosis is not reopened |
| 3 Launcher/helpers | Terminal fallback, missing-browser/hardware handoff and Breakout/helper cases passed | Newly discovered Nemo integration is tracked only under17 |
| 4 Legacy tray | Modern indicators and legacy XEmbed hosting, overflow, real applets and ownership recovery passed | Physical services/devices under14/23 |
| 5 Native package integration | Compiled i3/locker/Qt/PAM packages, provenance/dependencies and private upgrade compatibility verified; candidate signed/synced | Fresh final-image acceptance under22 |
| 6 Desktop/themes | Packaged wallpaper/theme/cursor/icon checks and installed desktop capture passed | Physical cursor appearance/hotspot and real display inheritance under12/23 |
| 7 Panel/dock/window manager | Packaged grouping/previews/pins/reorder/workspace cases and installed exact restore/fullscreen/close checks passed | Physical service/display/session coverage under12–14/23 |
| 7.5 Control Center | Compact opaque flyout, normal/large text, both themes, device/permission states and volume routing guards passed | Real device actions under14/23 |
| 8 Settings/setup | Saved preferences, storage/link/error guards, layout and harmless real authorization passed | Actual account/storage/persistence mutation under15/24 |
| 9 Notifications | Private passes retained; installed actions/history/panel badge/DND/recovery and frameless flyout/Escape passed | Longer normal-use and final-image acceptance |
| 10 Packages/Health/Updates | Privileged signed fixture install/remove, config preservation, interruption/recovery/health rollback and installed VM fault cases passed | Broader whole-system/kernel upgrades and physical USB acceptance under15/24 |
| 10.5 Lockscreen | Visible password field, fixed mask, Backspace/error/Caps/layout feedback, actual PAM unlock and nine normal/scaled/compact/dual-monitor gates passed; installed native revision verified | Everyday user-session automatic lock/wake coverage under13; no unfinished password-field fix |
| 11 Tasks / AI | Task sampling/termination and native chat fixture checks passed; OpenAI provider/fallback separation, redaction and both-theme control rendering repaired | Physical metrics; live cloud streaming/cancel/recovery blocked by API credit_balance_exhausted |
| 12 Input / displays | Private GTK/Qt/Firefox input and normal/large text passed; installed nested WSLg manual receipt now confirms mouse/keyboard/Backspace/Hangul/paste | Physical mixed DPI, monitors/hotplug |
| 13 Session | Real LightDM greeter and PAM passed password rejection, sign-in, i3 startup and logout back to the greeter in an isolated X session; existing locker and console passes retained | Installed VT/seat registration, console fallback, automatic lock and physical suspend/wake |
| 14 Controls | Private wireless/audio/brightness/media cases passed | Physical credentials/reconnect/pairing/routing/brightness permissions; no audible testing |
| 15 Installer / boot | Private actual checksum installation/reinstallation, BIOS/UEFI/login/sudo/storage and recovery proofs retained | Broader system/kernel upgrade timings, actual physical installation/persistence/power transitions |
| 16 Bootable PDF | Runtime/source tests retained | Actual Chromium viewer boot, keyboard/Backspace/focus and measured command latency |
| 17 Bounded UI acceptance | Earlier exact-package and installed flyout passes retained. Updated WSL has the Nemo defaults, wallpaper action, and GVfs metadata daemon. Installed thumbnail tools produced PNG and AVIF previews | Nemo folder-layout persistence, thumbnail rendering in the Files window including a HEIF sample, wallpaper action end to end, and physical/mixed-display gates |
| 18 Source / CI / packages | Runtime `36dbeb5` passed both CIs. Signed generation `82d298f4ebf5` verified on F: with 737 packages and 656 dependency nodes | Stable promotion under25 |
| 19 Candidate / WSL | Signed generation `82d298f4ebf5` installed. Core `0.10.0`, i3 bundle `0.1.7`, ten package verifications, and seven protected-file checks passed | Interactive Nemo and updated flyout acceptance under17 |
| 20 Documentation / cleanup | README/screenshots, field guide, receipts/list refreshed; disposable index scratch cleaned; latest C:/F:/both-WSL cache scan finds no additional confirmed junk | Final image/release-specific evidence after user build |
| 21 Assets | Published708 archives/75,903 entries checked; personal cursor/private-key exclusion and public cursor/source match passed | Original code/artwork license decision and broader redistribution clearance remain pending |
| 22 Final ISO | Matching signed candidate packages verified | User fresh build and image/checksum/boot/service checks |
| 23 Hardware | Private fixtures retained | Physical radios/GPU/RAM/zram/swap/thermals/fans/displays |
| 24 Disposable USB | Private installed fixture recovery/rollback/ENOSPC proofs retained | Physical reboot/full-storage/power-loss/recovery/interrupted upgrade tests; reverify disposable target identity |
| 25 Stable promotion | Private signing key remains local | Trust enrollment and stable channel/tag approval |

The graphical sign-in candidate uses LightDM and the existing PAM login policy.
New installations select graphical sign-in. Ctrl+Alt+F2 opens a console.
For one boot, append `ooonana.login=console` to the kernel command line.
Set `/etc/ooonana/login-mode` to `console` for subsequent boots.
The isolated test used the candidate greeter configuration and a disposable PAM
account. The correct password started Ooonana i3. The desktop logout command
ended the session successfully and LightDM rendered a fresh greeter. Audio and
first-run setup were disabled for this test. A run with audio startup enabled
and no audio devices did not reach i3 within the 15-second check. Verify native
boot, console fallback, seat registration and sign-in time on the final image.

![Ooonana graphical sign-in after logout in the isolated candidate session](assets/ooonana-sign-in-20261112.png)

[Control Center with volume and mute first](assets/ooonana-controls-20261112.png) ·
[Compact empty Notifications flyout](assets/ooonana-notifications-empty-20261112.png).

November6 [installed UI and storage receipt](installed-ui-acceptance-20261106.md)
records notification acceptance and the earlier F: I/O stalls.
Item13's provider startup is now implemented; its real boot/session acceptance
remains held rather than counted as completed. Remaining work includes16's
viewer acceptance and17's Nemo gaps. Item11's live cloud acceptance needs
available API balance after secure new-key setup; authentication succeeds but
generation returns credit_balance_exhausted. [Provider repair and evidence](ai-openai-provider-20261105.md).
Physical/device checks are grouped under22–24;
licensing/trust/stable decisions remain explicitly held under21/25.

[November4 items1–15 follow-up and exact boundaries](ui-1-15-completion-20261104.md)
records the new source work, completed nested input receipt and November5 signed
publication/installed verification. Earlier signed generations and private
passes remain intact. No physical/held VM acceptance is inferred from WSL.

OpenVINO remains deferred. No ISO built or stable channel promoted by this pass.
[Exact candidate receipt, screenshots and CI links](candidate-17-21-20261103.md).

## Completed source/private work: retain these passes

- Native frame color bridge/state guards; gaps, modes, geometry, fullscreen,
  workspaces and minimized-session preservation; malformed-command refusal.
- Major panel/dock/launcher cases; pin/unpin/reorder, exact restoration,
  preferred and terminal fallback launches, compact Breakout/helper review.
- Graphite/Paper, held-open GTK/browser changes, Firefox themes/scaling/pickers;
  remaining Qt Fusion/Windows-style controls/pickers and compiled portal fix.
- Real private PAM/login/locker flows. Actual installed sign-in/wake remains
  separate from these authentication and rendering proofs.
- Modern indicator and legacy XEmbed hosting, bounded overflow, real applet
  actions, ownership loss/recovery. Legacy support is included, not excluded.
- Settings storage/link preservation and wireless form/file-readiness guards.
- Private null-device audio routing, mute/volume and MPD media; actual Dunst
  privacy/DND/history/actions/recovery and stale-notification identity repair.
- Native i3/locker/Qt/PAM package provenance, dependency closure, private
  upgrades, failed-health rollback and first core adoption/config preservation.

GTK chooser-close warning was diagnosed upstream. Its investigation is done;
the warning is not fixed or suppressed. Retain it as a known limitation.

## Current source addition

Desktop quick surfaces become single-instance, opaque flyouts: launcher,
notifications, quick controls, Wi-Fi, Bluetooth, sound, brightness and power.
They are anchored to the current display, excluded from dock/task entries,
toggle from their triggers and dismiss with Escape/click-away. Full editors,
Settings and Task Manager remain ordinary application windows. Ooonana's
[own style and placement](desktop-style.md) govern composition; references
explain behavior only. Quick controls use linear connection/control rows.

Acceptance includes external command handoff, nested/password dialogs, pending
request lifetime, exact focus/fullscreen preservation, normal/large text,
small screens and both themes. Existing standalone windows remain available
for diagnostic/tests; launcher and notifications accept `--window`.

These new source/private gates now pass, including actual cold/warm CLI
dispatch, separate askpass cancellation, worker process lifetime and installed
payload comparison in a disposable package upgrade. Matching core/native
packages are rebuilt in an unpublished stage; closure is654 packages/612
dependency nodes. Installed panel/session verification remains below.

## Remaining UI/integration work, in order

Latest items10–15 follow-up: [installed integrity repair](installer-integrity-20261102.md)
and [disk-tool repair and WSLg/VM checks](ui-10-15-recheck-20261031.md).
Private live Task Manager, GTK/Qt Korean input and full installer GUI lifecycle
are no longer open source/probe tasks. Installed/physical acceptance remains.
The unpublished catalog now has711 packages/630 nodes; earlier654/612 counts above and
in older receipts describe their own checkpoints.

### Original items6–10.5, including new7.5: October28 status

- **6 desktop/themes:** packaged private live-theme and saved wallpaper/theme
  checks pass. Installed application icons decode at16/32px. Public cursor
  aliases render exact19×19 pixels/hotspot2,2 through real Xcursor/XFixes.
  Physical appearance, personal cursor variant and session-wide inheritance
  remain separate manual gates.
- **7 panel/dock/window manager:** packaged private panel/media, dock and
  workspace probes pass. Grouping, pins/reorder, keyboard menu, exact minimized
  restoration and flyout focus/fullscreen guards retain their passed status.
  Actual user-session service/device integration remains pending.
- **7.5 Control Center:** source upgrade and packaged private checks pass.
  Opaque linear controls, output identity, Refresh, fixed footer and unavailable
  backlight disclosure reviewed with Impeccable4.8.0 at normal Graphite and
  200% text/760×600 Paper. Volume Apply changes only volume, preserving routes.
- **8 Settings/setup:** packaged private storage/reopen/failure and setup-layout
  probes pass. Real Settings authorization refreshes signed metadata, refuses
  index tampering, recovers on retry and installs no package. Account/disk/
  persistence setup mutation remains untested; layout fixtures do not close it.
- **9 notifications:** actual packaged private Dunst actions, opt-in history,
  privacy/storage failures, DND, panel badges and daemon restart/ID reuse pass.
  Stale actions refuse changed messages. Normal/large-text Paper and Graphite
  checks retain their passed status; real user-session integration stays held.
- **10 Packages/Health/Updates:** actual signed private GUI install/remove,
  config-preserving upgrade, failed-health rollback, forced interruption,
  recovery cancellation/restore/retry, Health refresh and live snapshot pass.
  Packages exposes recovery under More, defaults confirmation to Cancel and
  preserves actual authentication. Recovery/metadata confirmations now fit
  760×600 at200% text; Health leaves useful report space. This does not replace
  full installed-system or physical USB upgrade/power-loss acceptance.
- **10.5 lockscreen/sign-in/unlock — source/private checks pass:** compact
  Graphite/Paper, clock/date, persistent password field/fixed mask, separate layout/modifier rows,
  bounded UTF-8 labels and actual packaged Korean glyphs, actual password/error/Caps/
  layout/Backspace, duplicate-launch guard, automatic locking and virtual
  dual-monitor coverage. Real private PAM/custom-policy and three kernel/getty
  expiry/rotation/logout cases pass. New Power Suspend path confirms lock and
  respects login1 authorization; current custom-init image lacks a running
  provider, so actual suspend integration/wake remains open. Sign-in stays
  console getty/PAM; no graphical greeter introduced. [Detailed evidence and
  limits](lock-session-review-20261029.md). Installed/physical acceptance below
  remains pending; active user desktop was never locked during QA.

These are installed-package tests on a disposable X11 candidate, not an update
or acceptance of installed Ooonana WSL. Remaining work below is retained.

### Other outstanding acceptance

1. Broader installed-system/kernel/bootloader upgrades and rollback. Actual
   installed signed-fixture health rollback, preserved configuration, prepared
   checkpoint power loss/recovery and bounded ext4 ENOSPC rollback now pass.
   Keep these with private GUI/engine/native upgrade proofs; arbitrary fault
   timings, an entirely full system root and physical USB remain open.
2. Task Manager: private192-worker sampling, sorting/filtering, process turnover,
   safe termination/cancel and shortcut pass; physical hardware remains.
   Native cloud AI:
   authorized real provider session, long transcript, stream/cancel/recovery.
   New-key local saving was declined; no key created or existing key reused.
   OpenVINO is excluded from this pass.
3. Installed desktop/themes: wallpaper/icons/cursor geometry/hotspot; held-open
   apps; panel services/media/AI/notifications; dock grouping/previews/actions,
   pins/reorder and restoration; workspace/focus/drag/fullscreen behavior.
4. Installed Settings/setup and notifications: saved preferences, privileged
   actions, storage/persistence setup, external-file failures, history/privacy,
   DND/action routing and daemon recovery with actual installed services.
5. WSLg/input/displays: keyboard/mouse, clipboard, Korean IME, keyboard focus,
   text scaling, mixed DPI, multiple displays and hotplug where available.
   Actual private GTK/Qt Hangul, Backspace, clipboard and active-IME unlock now
   pass. Firefox Flatpak composition/Backspace/clipboard now also pass after
   the host module-cache boundary repair. Epoch-zero host font cache repair
   also passes exact-package normal/scaled checks with Korean font coverage.
   A rootless WSLg manual check records mouse/keyboard/Backspace; the user confirms
   Hangul/paste, while its exact-text receipt stays incomplete. Nested desktop,
   scaling and display integration remain separate. [Fresh receipts](ui-10-15-recheck-20261031.md).
6. Complete item10.5's installed sign-in/unlock, expiry/custom authentication,
   automatic locking and logout acceptance. Integrate a real login1/seat
   provider before claiming suspend support, then test physical wake/inhibitors/
   output coverage. Preserve private PAM/idle-lock passes and real authentication.
7. Hardware-control interfaces: Wi-Fi credentials/reconnect, Bluetooth pairing,
   adapter/signal-map changes, brightness permissions, silent audio routing and
   device changes. Real hardware acceptance remains separate below.
8. Installer/boot/power: completed installation/persistence mutation, BIOS/UEFI
   GRUB, framebuffer handoff and shutdown/reboot. Whole GUI preview/auth/log/
   completion passes with an inert device-free backend and real PAM; text
   wizard input/echo/signal tests pass. Actual checksum reinstall, BIOS/UEFI
   boot, UUID-mounted EFI/swap, wrong-password/root-login refusal, nonroot login,
   sudo and clean shutdown now pass in a file-backed native VM. Earlier slow
   copy failures remain historical receipts, not current whole-install blockers.
   Persistence-setup mutation and physical framebuffer/power behavior remain.
9. Bootable PDF: actual Chromium viewer boot, keyboard/Backspace, input focus,
    responsive controls and measured command latency. Source emulator tests
    alone do not close this gate.
10. Final bounded acceptance of bundled native/third-party/helper surfaces in
    both themes, normal/large text and small screens; loading/empty/error/
    permission states, keyboard focus and reduced motion. Repeat a passed gate
    only for changed code, new failures or unresolved evidence gaps.

## Earlier release-gate breakdown

The November4 table above supersedes the earlier source/publication holds in
this historical breakdown. It does not waive physical, final-image, licensing
or stable-promotion gates.

1. Approve source freeze; commit/push the final candidate, pass both remote CIs
   and build the matching signed generation with verified provenance/closure.
2. Approve publication and Ooonana WSL sync when stable-ready; verify the exact
   installed packages and current session. No Ubuntu product migration.
   Review preserved custom `rcS.ooonana-new` before claiming boot-time font-cache
   repair and installed-storage mounting/guard are active in a custom installation.
3. Refresh final README/screenshots, guides/PDFs, release notes and known
   limitations. Clean only confirmed generated junk; keep history, models,
   credentials, keys, source/build provenance and recovery checkpoints.
4. Verify public artifacts exclude private Windows cursor assets. Personal
   builds do not establish redistribution permission.
5. User builds a fresh final ISO; verify closure/checksums, BIOS/UEFI boot and
   service/GUI smoke tests. Do not reuse an image predating the final patches.
6. Manual hardware acceptance: radios, silent audio routing, GPU, idle
   RAM/zram/swap, temperatures/fans and real displays.
7. Disposable USB/install acceptance: reboot persistence, full storage, power
   loss/disconnect, backup/recovery and interrupted updates/rollback. Confirm
   unrelated disks remain untouched; destructive permission remains scoped to
   the previously confirmed disposable device, whose current identity must be
   reverified after reconnect/reboot.
8. Approve client trust enrollment and stable channel/tag promotion. Keep the
   private signing key local. Candidate version alone is not stable acceptance.

Goal stays unfinished while these gates remain open. No completed private work
is reset merely because an integrated or physical check is still pending.
