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

Ooonana OS is a custom Linux distribution built from scratch around its own boot flow, init path, installer, desktop integration, package manager, and package repository. It targets lightweight operation, low overhead, responsive desktop performance, and AI-first local or cloud-assisted work.

Ooonana is not a Debian, Ubuntu, Alpine, or Arch derivative. It uses upstream Linux, BusyBox, GRUB, i3, and other open-source components. Ooonana package factory currently imports selected Alpine package payloads into Ooonana `.pkg` repositories while native packages replace them over time.

**Core 0.10.12.8 source candidate.** Settings and Packages can check, review,
and install routine releases in place. Run `ooonana version` to see the
installed version and `ooonana update` to see what your repositories offer.
Source changes reach existing installations after package publication.
[Current checks and release gates](docs/release-readiness.md).

Graphical sign-in after logout in an isolated candidate session.

![Ooonana sign-in screen with username and password fields over the Ooonana wallpaper](docs/assets/ooonana-sign-in-20261112.png)

Installed Ooonana nested desktop, November3:
![Ooonana installed desktop: compact panel, left-side music and flat application dock](docs/assets/ooonana-desktop-20261103.png)

November5: signed candidate catalog **718 packages /637 dependency nodes** on F:
now includes an independent OpenAI provider, safe quota/rate error handling
and full key redaction. [Provider repair and current boundary](docs/ai-openai-provider-20261105.md).
On November 5, signed generation `81a73840` matched installed Ooonana WSL after disk
reserve was restored. Core/runtime/i3 and installed Graphite/Paper checks pass;
65 protected authentication/configuration files remain unchanged.
Custom-init login1/Polkit startup is already installed;
WSL safely skips physical power services. Installed nested mouse/keyboard,
Hangul, Backspace and clipboard acceptance passes. Earlier session-package
verification remains valid. Existing desktop
visual passes remain valid; the later AI change adds one provider choice.
Public asset exclusion
passes; licensing, physical/held VM checks and stable promotion remain pending.
[Items1–15 follow-up](docs/ui-1-15-completion-20261104.md).
[Current11–25 checklist](docs/release-readiness.md).

Package archive writers now replace completed files atomically and preserve
saved hardlinks/old archives after failed rebuilds or fetches. Combined catalog
includes the existing Korean-input packages. Confirmed Linux cache/duplicate
cleanup reclaimed about1.70GiB while preserving history/models/keys.
[Archive repair](docs/package-archive-atomicity-20261103.md) ·
[cleanup evidence](docs/vartmp-cleanup-20261103.md).

November2–3 repairs retained-install filesystem identities, missing root-lock
records and incomplete copies hidden by reproducible timestamps. Actual private
BIOS/UEFI login, sudo, EFI/swap and clean shutdown now pass. The console mascot
also renders correctly through real getty at80/40 columns.
[Evidence and remaining integration gates](docs/installer-integrity-20261102.md).

November1 repairs missing installer disk tools and preflights them before writes.
Installed boot mounts configured storage and blocks login on mount failure.
Manual WSLg input observations and
file-backed VM limits are [recorded separately](docs/ui-10-15-recheck-20261031.md).
Installed WSL/publication/ISO remain held.

October30 recheck passes14 normal/scaled10–15 cases and two native lock
input-edge cases. Firefox1.0.2 repairs Flatpak Korean composition; boot/build
font cache repair restores Korean glyphs. [Latest status and cleanup commands](docs/ui-10-15-recheck-20261030.md).

October29 candidate follow-up adds a visible native lockscreen password field
and default Fcitx5 Hangul input for GTK/Qt (Ctrl+Space). Existing input profiles
and alternate providers are preserved. Real private process/PAM/installer-GUI
checks extend items10–15; physical hardware, installed WSLg, cloud AI and final
release acceptance remain separate. [Results and exact limits](docs/ui-10-15-review-20261029.md).
Installed Ooonana WSL, remote publication and ISO creation remain held.

October26 source checkpoint: legacy XEmbed tray hosting, missing-app launcher
recovery and compact Breakout resize handling pass private checks. Qt Fusion
and Windows-style dialogs/pickers pass normal/scaled cases. Compiled native
packages are staged separately; installed WSL and signed release remain older.
Checks6–8 now cover launcher handoffs, actual private Settings theme/wallpaper
persistence and harmless real PAM authorization. Settings preserves managed
theme links; Wi-Fi rejects missing/unreadable certificate selections before
activation. Physical radios and installed keyboard/IME remain unverified.
October27 recheck passes6–8. Checks9–10 add real private null-device audio
routing/media and notification privacy, badges, DND and recovery checks.
Notification Remove now rechecks message identity and targets the same daemon,
preventing a stale click from deleting a newly reused ID after restart.
No audible playback, installed WSL update, signing/publication or ISO build.
[Current evidence and release gates](docs/current-work.md).
[Reconciled remaining acceptance checklist](docs/release-readiness.md) preserves
completed private work and separates installed/manual release gates.

October27 source addition: launcher, notifications and quick controls now open
as anchored opaque desktop flyouts, with no dock task entry. Escape/click-away,
trigger toggling, nested password dialogs and background request lifetime pass
private checks. Default text size stays unchanged. Matching packages remain
unpublished; installed Ooonana WSL and the signed release have not been synced.
[Ooonana's own style and placement](docs/desktop-style.md) guide these surfaces;
reference screenshots describe behavior, not copied composition.

October28: Control Center adds visible output identity, Refresh, a fixed
keyboard-reachable footer and collapsed diagnostics when backlight is absent.
Quick volume Apply now preserves externally changed default input/output routes.
Packaged private desktop checks pass, including real signed-metadata Settings
authorization, tamper refusal and retry. Installed Ooonana WSL remains held.

October28 follow-up: packaged private notification history/actions/DND and
restart checks pass. Packages More now exposes guarded interrupted-update
recovery. Real signed GUI install/upgrade, failed-health rollback, interruption/
recovery and Health checks pass in a disposable target. Confirmation wrapping
and Health spacing were corrected for actual200% text at760×600. Full installed
system/hardware acceptance and stable promotion remain pending.

October29: lock/session checks add configurable inactivity locking (default
Off), Super+Ctrl+L, guarded duplicate launches and compact scaled unlock hints.
Native lock now has a persistent focused password field, fixed hidden-input
mask, separate errors/layout/Caps warnings and bounded CJK labels using the
already packaged Korean font. [Password field preview](docs/assets/ooonana-lock-password-field-20261029.png).
Actual private PAM, password editing, expiry/rotation and idle locking pass.
Power requests suspend only after confirmed locking and login1 authorization;
the current custom-init image lacks that service, so physical suspend remains
pending. [Item10.5 evidence and limits](docs/lock-session-review-20261029.md).
Installed WSL, remote publication and ISO remain held.

![Graphite Control Center with volume and mute above connection controls](docs/assets/ooonana-controls-20261112.png)

This November 12 preview uses a silent test output. The
[empty Notifications flyout](docs/assets/ooonana-notifications-empty-20261112.png)
shows the shorter layout. Full desktop capture below records an earlier session.
November3 exact-package sweep passes18 normal/scaled desktop cases. The matching
[Paper200% capture](docs/assets/ooonana-controls-paper-scaled-20261103.png) shows
the fixed footer and scrollable body on a760×600 display. Current Ooonana WSL
packages are synchronized and the user confirms the nested desktop is visible.
Live review also found the missing AT-SPI activation daemon; the full desktop
profile now includes it explicitly, with an upgradeable i3 bundle revision.

![Candidate desktop with flat centered dock, Task View, left music and centered AI](docs/assets/ooonana-flat-pinned-dock-20261019.png)

October 19 core 0.10.0 candidate captured at normal100% with real GTK/i3/Polybar on a private, network-isolated X11 display. Panel status uses sample data, including deliberately long CJK labels; wallpaper/dock are source assets. Flat dock groups windows by app: pinned apps left, running unpinned apps right. Right-click Pin/Unpin; hold-drag to reorder within either section, or use Move left/right. Pins/order survive restart; unpinning never closes windows. Apps launcher stays fixed at far left. All window entries/actions live in dock, not top panel. Task View (`Mod+Ctrl+Tab`) still switches windows/desktops. [Behavior, compact-screen checks and limits](docs/ui-whole-os-review.md#batch-30-flat-dock-app-groups-and-persistent-pins). No audio-device playback. Physical USB visuals require a fresh image. Earlier captures remain in `docs/assets/`.

Signed local candidate and Ooonana WSL now include flat dock/pin changes;
both CIs, signed repository, installed files and health checks pass. Close old
nested desktop manually when ready, then relaunch. No ISO built.
[Publication receipt, GUI/build and manual cleanup commands](docs/ui-whole-os-review.md#published-checkpoint-after-batch-30).

October20 follow-up fixes Spotlight's delayed selection reset and ranks exact
app names before description-only matches. Newly opened Geany/Files windows
fit small-screen panel/dock clearance without changing already-fitting defaults
or later user resizing. Signed candidate/Ooonana WSL include these fixes.
Real themed-wrapper checks pass both appearances;
[checks and current publication state](docs/ui-whole-os-review.md#batch-31-preferred-launchers-search-selection-and-default-app-fit).

October22 signed candidate compacts native titlebars:32px title-only/42px with
subtitle at normal text, retaining24px controls and unchanged font sizes.
Useful subtitles and larger accessibility text still get content-driven room.
Third-party controls now have a pinned native i3 candidate with matching left
placement/diameter. [Review and publication status](docs/ui-whole-os-review.md#batch-32-native-and-third-party-control-parity).
GitHub/GitLab checks pass; signed local generation and Ooonana WSL now include
both changes. Existing apps/desktop need manual relaunch; no ISO built.

Power follow-up now uses compact40px actions, safe initial Cancel/Enter and
Escape handling, and visibly mapped native confirmation chrome. Actual private
i3 dark/light100/200% checks pass; signed candidate/Ooonana WSL include it.
[Power screenshots, checks and remaining UI work](docs/ui-whole-os-review.md#batch-34-compact-power-and-safe-keyboard-defaults).

Desktop sessions now enter the user's Home before launching apps/services,
instead of inheriting a build folder, Windows mount or filesystem root. Missing
Home stops startup with a clear error. Explicit app workdirs remain unchanged.
[Qt scaling/picker and Home-default checks](docs/ui-whole-os-review.md#batch-29-scaled-qt-pickers-and-session-home-defaults)
cover normal defaults plus isolated200% Qt stress; no global scale increase.
Signed candidate and native Ooonana WSL now include this fix; package/file/health
checks and installed UID1000 Home startup pass. No GUI restart or ISO build.
[Home-default publication receipt](docs/ui-whole-os-review.md#published-checkpoint-after-batch-29).

October 18 notification follow-up preserves keyboard reading position when new
messages arrive and keeps saved history visible during storage failures, with
persistent error/retry feedback. Actual private Dunst checks pass both themes
and compact/desktop sizes. Signed candidate and native Ooonana WSL are updated;
relaunch apps for changed code. [Checks and remaining limits](docs/ui-whole-os-review.md#published-checkpoint-after-batch-23).
No release ISO built; an old ISO/resume cannot acquire these runtime changes.

October 18 administration/recovery follow-up labels the password field and
keeps error dialogs inside small displays at enlarged text sizes. Real private
sudo cancellation/retry and Settings save/reopen/read-only recovery pass;
successful privileged package transactions still need separate verification.
Signed candidate and Ooonana WSL refreshed; typography/default scale unchanged.
[Normal-size capture, tests and limits](docs/ui-whole-os-review.md#batch-24-administration-and-settings-storage).

October 19 dock follow-up removes fullscreen-content overlap and restores dock
visibility without focus theft when switching workspace or leaving fullscreen.
Real edge tooltips/menus and multi-session keyboard actions pass; normal dock
height, icons, framing and default text scale stay unchanged. Signed candidate
and Ooonana WSL refreshed; relaunch GUI for new dock code. No ISO built.
[Preview, fullscreen checks and remaining display limits](docs/ui-whole-os-review.md#published-checkpoint-after-batch-25).

October 19 device-scale follow-up keeps third-party window controls inside their
native i3 titlebar at actual 1×/2× device scaling and fixes offset-monitor
fullscreen hit testing. Four real dark/light cases pass, including actual
Minimize/Close X11 clicks. Default text size and normal control proportions stay
unchanged. Signed candidate and native Ooonana WSL refreshed; relaunch desktop
for changed code. No ISO built.
[Checks and physical-display limits](docs/ui-whole-os-review.md#published-checkpoint-after-batch-26).

October 19 Spotlight follow-up removes i3's forced760px size, which clipped
window controls on640px screens. Display-aware GTK sizing now survives actual
window-manager mapping; normal app defaults remain unchanged. Real keyboard
launch/discovery/focus handoff to terminal and native Settings pass four
dark/light compact/desktop cases. Signed candidate and native WSL refreshed;
relaunch desktop for changed rules. No ISO built.
[Normal-size capture and exact limits](docs/ui-whole-os-review.md#published-checkpoint-after-batch-27).

Stable core 0.9.9 desktop refresh adds unboxed dock hover feedback, slimmer panel, open Appearance groups, blue globe browser icon and canonical wallpaper fitting. Component previews use isolated test windows, not physical USB boot.

Latest October 14: installed **Ooonana WSL is now 0.10.0** after user-authorized
fresh replacement of experimental data, without old backup. Actual cold user,
signed local package source/install, GTK/WSLg and nested i3/dock/panel readiness
passed. Ubuntu remains on C:, Ooonana remains at its existing F: location; stable
package channel remains 0.9.9. No AI weights downloaded, audio muted or ISO
remade. [Replacement, manual QA cleanup and GUI launch](docs/wsl-replacement-20261014.md).
Older dated installed-WSL snapshots below are historical.

October 15 application polish: compact first-run Geany toolbar and readable
Graphite/Paper palettes; preserved existing editor preferences. Shared GTK
pressed-button states and dim subtitles repaired; AI now distinguishes request
Idle from a loaded model. Ten native app layouts fit 1280×800 and 1024×768;
actual WSLg mouse/physical-key/Backspace and GTK picker checks passed.
Windows clipboard/Unicode, Korean IME and manual PDF metrics remain open.
These runtime changes require a new user-built ISO after repository refresh.
[Screenshots, checks and limits](docs/app-polish-20261015.md).

Broader UI recheck: 25 native pages/dialogs checked in both appearances;
repaired light-mode native/chat contrast, quieter application launch actions and
form accessibility. Dock, native window controls, Settings/Power recovery and
small-screen GRUB rechecked. [Coverage, screenshots and remaining gates](docs/ui-missed-recheck-20261015.md).

Whole-OS UI review remains active. New compact-layout fixes cover Packages,
Health/Updates and signal maps; native plots now follow both appearances.
Busy/error/retry feedback and keyboard action rows have isolated GTK checks.
Follow-up repairs bound long app/music/device names, add empty-search guidance,
keep installer fields scrollable and protect in-flight Setup. WSL compositor
adaptation now preserves full redraw/redirection without changing physical defaults.
Wireless pages keep list space and name priority on compact screens; secondary
tools stay under keyboard-accessible More. Notification refresh retains focus,
long messages expand on demand and action/preference failures stay visible.
Batches 1–3 are now in the signed local candidate repository and installed
Ooonana WSL; both core/runtime verification checks pass. Relaunch GUI to use
new app code. Existing ISO is unchanged; broader review remains active.
This is not a claim that every installer, app, display or session path is done.
October 18 Qt follow-up: selected dark/light appearance now reaches the Settings
portal and Qt dialogs. Fresh QTerminal profiles get opaque Graphite/Paper,
smaller type/margins and no oversized lone tab; existing Qt preferences remain.
Actual isolated Qt6 controls and exit confirmation pass both appearances.
F: returned; this Qt follow-up is now signed/published locally and verified in
Ooonana WSL. Relaunch GUI for changed code; no GUI restart or ISO build performed.
Firefox's isolated first-run/picker/window flow now passes. Local WSL canonical
document runtime correction is installed and passes guards/selection checks;
actual installed browser/WSLg integration stays open. Qt Preferences' clipped
small-screen titlebar now has a one-time initial bounds correction, without
resizing native controls or fighting later user movement. Six settings pages,
Cancel and window actions pass 640×600/1024×768 in both appearances. This newest
placement patch is signed/published locally and verified in Ooonana WSL;
relaunch desktop/apps for changed code. Broader review stays active.
[Qt evidence, screenshots and remaining review](docs/ui-whole-os-review.md#batch-19-qt-appearance-and-first-run-proportions).
Follow-up adds default-Cancel package change previews and readable Health
snapshots with exact raw/copy access and honest service/memory warnings. Compact
dock overflow now tracks visible pins; `Super+Ctrl+D` opens keyboard dock actions.
Batch 4/5 are now signed/published locally and verified in Ooonana WSL; relaunch
GUI for current app code/shortcut. Older ISO stays unchanged.
October 16 source follow-up corrects oversized desktop controls: normal buttons/
entries 32px, dropdowns 33px, existing font sizes retained and actions content-fit.
Settings gains compact page navigation, visible keyboard focus, bounded native
picker/log dialogs and stronger failure/duplicate handling. This batch is now in
the signed local candidate and Ooonana WSL; close older desktop/apps and relaunch
for current code/theme. Existing ISO is unchanged; broader UI review continues.
Latest source: native chat gains proportional controls, compact navigation,
bounded captions/attachment picker, empty search and safe status callbacks.
OpenVINO work is deferred by user until its unfinished major update is ready;
no OpenVINO runtime changes or model downloads. Native chat checks use fixtures.
Typography follow-up: native body matches desktop 10pt, headings/search are
quieter, and wide AI windows no longer auto-enlarge text. User scaling retained;
large stress-test screenshots are not default size.
Typography/native-chat refresh is now signed/published and verified in Ooonana
WSL; both remotes contain source. Relaunch apps for new text size. No ISO built.
Latest source follow-up improves Task Manager compact views, copyable diagnostics,
stable selection/scroll and safe End task confirmation. Real window interaction
checks caught/fixed missing workspace keys and broken modifier drag/resize;
private native/XTerm tests pass both themes. This refresh is signed/published and
verified in Ooonana WSL; relaunch desktop/apps. Existing ISO remains unchanged.
Latest refinement further reduces page/hero/search text to 14/18/12pt,
keeping body 10pt and user scaling. Dark/light 100/200% checks pass; this small
follow-up is included in October 17 signed candidate/WSL refresh.
Wireless follow-up hardens busy/closed states, advanced form validation, bounded
certificate pickers and safe Reset/Remove; scaled CSD placement now stays onscreen.
Source verified in private GTK/i3, both remotes/CI and signed candidate/Ooonana
WSL. Relaunch apps for changes; ISO unchanged. No forced restart.
Sound/brightness/music follow-up adds verified-readiness gates, selected-device
audio commands, inline permission/retry feedback and preserved volume drafts.
Actions cannot overlap or re-enable from stale polling; small/scaled layouts
remain scrollable and keyboard accessible. Silent private GTK fixtures pass both
themes at 100/200% text, plus all 25 native catalog pages at compact size.
Controls batch is signed/published locally and pushed to both remotes; both CI
checks pass. Installed Ooonana WSL refresh, module hashes, user GTK imports and
default package cache verified after a successful startup retry; no forced restart.
Confirmed redundant staging/transfers and bytecode
cleaned, with history/models/keys/ISO checkpoints retained. No sound played.
Setup follow-up now bounds scaled forms/review, focuses invalid fields and shows
network/repository choices without exposing passwords. Review cannot dispatch
after parent close; failed setup retains drafts and warns about partial changes.
Private keyboard/form/lifecycle checks pass dark/light through 200% text.
Setup refresh is now signed/published and verified in Ooonana WSL; both remotes
and source CI are updated. Relaunch apps for changes; no forced restart or ISO
build. Whole-OS review remains active.
Installer follow-up fits small/scaled forms and review, keeps disk details
scrollable, preserves password delimiters and defaults final approval to Cancel.
Theme changes retain saved font/DPI and respect reduced motion. **Default UI
stays 100% with 10pt body; 200% is QA only.** Signed package publication and
installed WSL refresh for this follow-up are verified; both source CIs pass.
Terminal installer follow-up preserves exact passwords/TTY state, avoids reboot
on EOF/typos and uses orderly restart only. Waiting text no longer pretends every
installation phase already ran. Private shell/PTY checks pass; no real power or
installation operation was performed.
Minimal GRUB follow-up fixes nearly invisible menu entries with explicit readable
roles and clearer key hints; actual 640×480/1280×800 EFI checks pass. Installed
menu remains readable text fallback, not a newly branded graphical menu. No ISO
was built; broader UI/session/device gates remain open.
Installed GRUB now shares live branding and preserves custom boot fonts, with
readable fallback if assets are missing. Console status redraw keeps warning
lines visible; normal desktop/serial ordering and reduced motion are checked.
Private EFI/PTY and source regressions pass; signed repo/installed WSL refresh
verified, with exact source hashes and health checks. Both source CIs pass;
adapter refreshed without restart. Default sizes unchanged. No physical boot/
shutdown is certified; broader UI review remains active.
[Full scope, current evidence and remaining UI work](docs/ui-whole-os-review.md).

October 15 CI follow-up: Alpine smoke environment lacked `findmnt`, required by
verification fixtures. Added its dependency and explicit Node/C-compiler tooling;
WSL fixture now mocks every Windows tool even for dry runs and checks piped-input
retention. Refreshed/render-checked field guide. Previous WSL QA disk/images are
now absent; logs/history remain. These CI/test/docs-only edits do not require an
ISO remake. [Current checks and remaining gates](docs/ci-smoke-repair-20261015.md).

This branch stages **core 0.10.0**, a coherent Alpine v3.24 imported-userland candidate. Installed Ooonana WSL is 0.10.0; stable package channel remains 0.9.9. Chromium's optional shader disk cache triggered a syscall-sandbox crash; disabling that cache fixes isolated window tests without disabling sandbox or normal GPU selection. Kernel-reported renderer/GPU seccomp and privilege-lock checks passed. User's October 14 F-backed ISO build passed full-rootfs audit (174 scripts / 524 ELF files). Assistant resumed that existing ISO: disk-backed static/Rufus, service, BIOS/UEFI and final checksum/promotion passed. Independent Windows SHA256 matched the published `F:\Ooonana\ooonana-os\release-current\ooonana-full-i3.iso`. Legacy virtual-NIC Tx-hang warnings prompted a host-only `e1000e` harness repair; actual published-image service/fault/shutdown retest passed without those errors. No fresh ISO construction or packaged-input change. Experimental WSL was subsequently replaced with explicit backup waiver. Physical hardware gates remain untested. See [build recheck](docs/build-verification-recheck-20261014.md) and [remaining gates](docs/remaining-closure-20261008.md).

October 14 storage update: sparse ext4 scratch on F: works without moving any WSL distro disk. Full accessible C:/F: metadata scan covered 1,660,467 files; protected/reparse paths skipped. Both native WSL roots reviewed: Ubuntu retains a testing-only SmolLM2-360M store (~214 MiB); no weights found in inspected Ooonana native paths, not a blanket emptiness guarantee. Windows model stores/history/keys preserved. Latest ~652 MiB confirmed QA junk removal was policy-blocked; no bypass. Existing ISO is published, but future fresh full-workspace launches still need guarded F: capacity. [Computer scan and RAM accounting](docs/computer-junk-review-20261014.md); [earlier inventory and policy](docs/wsl-model-storage-20261014.md).

October 9 follow-up: GTK file pickers no longer open above the display. Actual Geany cancel/open and window controls passed on isolated 1280x800 and 1024x768 displays; ordinary alerts retain their size. OpenVINO low-memory failures now return typed JSON/SSE errors, including CPU-fallback and generation allocation failures; OOM never triggers grammar retry. Real pinned Linux runtime/tokenizer, strict RAM refusal and API crash/restart passed without loading heavyweight model weights; inference remains pending. [Evidence and limits](docs/remaining-closure-20261008.md#october-9-follow-up).

October 11: fresh nonroot OpenVINO setup passed verified Ubuntu root image, dated APT packages, hash-locked pip installation and runtime generation promotion. Real small-model CPU loading/inference, SSE, low-memory errors and loaded-engine crash/restart passed through packaged bubblewrap. Fixed cancellation hang caused by GenAI swallowing broken-pipe callback errors; both chat/completion cancel and same-engine reuse passed. Saved models unchanged; heavyweight/GPU checks remain separate. Firefox/full-i3 include GTK desktop portals plus i3/D-Bus environment handoff. Hardware checks skipped by user. [Evidence and remaining gates](docs/remaining-closure-20261008.md#october-11-follow-up).

October 12: fixed missing Documents portal and sticky `/var/tmp`, including nonroot extraction under restrictive umask. Real nonroot Firefox installation/update, Documents/FUSE, renderer sandbox state and window controls passed; first-run Terms acceptance/picker deferred. New-base QTerminal composited controls/dialogs passed; optional package catalog includes it. Native AI now streams live text; actual GTK/CLI/CPU streaming, Stop, low-memory refusal and engine recovery passed. All thirteen main GUI gates plus separate real Firefox frame gate passed. Installed WSL/stable remain unchanged; no ISO built. [Latest evidence and limits](docs/remaining-closure-20261008.md#october-12-follow-up).

Deep recheck: repaired long-uptime/unsigned-UID Task Manager overflow, Linux task/API PID-reuse races, old quick-kill safeguards, state-write/IPC recovery and generation flush ordering. Current GUI/CPU AI gates passed again; duplicate test scratch removed, history retained. No ISO or installed WSL migration. [Evidence and remaining assistant work](docs/deep-recheck-20261012.md).

October 13 actual build follow-up: full-i3 now explicitly includes the split `rofi-x11-wayland` executable. Hardware firmware audit recognizes compressed blobs only when the resolved target kernel supports that format. Repaired staging rootfs passes 174 script / 524 ELF checks, zero errors. Those packaged changes required the fresh build completed by the user on October 14; older unrepaired images cannot resume into them. [Build repair details](docs/current-work.md#october-13-iso-build-blockers).

![Native Ooonana AI with real CPU response and request cancellation](docs/assets/ooonana-ai-real-cpu-20261012.png)

Real GTK screenshot from isolated Xvfb. Low-memory caption reflects deliberate 1280 MiB test cap, not normal physical desktop RAM. Saved models/history untouched.

Packaged OpenVINO bubblewrap launcher also passed nonroot API lifecycle, strict memory JSON/SSE refusal, cross-invocation daemon survival, owned crash/restart and bridge FIFO cleanup. Models/runtime were read-only in private namespaces. Offline installation of current app 0.2.1 in a small copy-on-write fixture passed without source override, including pinned dependencies and bundled GUI asset hashes. Existing Qt terminal window actions and all eleven isolated candidate GUI gates passed too; physical/new-base Qt sessions remain separate.

OpenVINO setup now stages replacement instead of modifying/deleting the working
runtime. Validated generations stay for recovery; legacy-directory promotion has
an interrupted-update journal and launch guard. Filesystem/lock/rename/SIGKILL
fixtures, full pinned APT/pip setup and real generation-pointer transport passed.
[Runtime safety and limits](docs/openvino-runtime-safety.md).

![Candidate Geany file picker contained within 1024x768 display](docs/assets/ooonana-geany-file-picker-20261009.png)

![Current native Appearance settings](docs/assets/ooonana-appearance-details-20261013.png)

[Startup, Power and Settings detail checks](docs/ui-structure-recheck-20261014.md)
cover small-screen GRUB layout, default-Cancel power review, visible action
failures and completion-aware appearance changes. Test actions are isolated or
mocked; physical boot/lock/logout are not certified by these captures.

See [October 8 verification and remaining gates](docs/ui-catalog-20261008.md).

### Optional common packages

Repository builds include `neofetch`, `fastfetch`, `nano`, `git`, `jq`, `zip`, `unzip`, `ripgrep`, `tmux`, `btop`, `tree`, `ncdu`, `less`, `lsof`, `strace`, and `openssh-client-default`. These are not added to default full-i3 install closure; availability does not mean installed in an existing ISO/WSL session.

```bash
ooonana update
ooonana get neofetch fastfetch git jq ripgrep tmux
ooonana get firefox
# Desktop user, not root; explicit network/runtime download:
ooonana-firefox setup
firefox
```

`firefox` package supplies launchers, not bundled Mozilla binaries. Browser/runtime download through the [Mozilla-documented Flatpak route](https://support.mozilla.org/en-US/kb/install-firefox-linux). Check persistent disk space first. Setup/update refuse RAM-only or temporary USB storage; unreadable/unknown live-mode metadata also refuses before Flatpak mutation. Explicit `OOONANA_FIREFOX_ALLOW_VOLATILE=1` permits known volatile modes with a warning, not a space guarantee. `ooonana-firefox update` updates that user-owned browser; OS package updates do not update its Flatpak runtime automatically.

Stable 0.9.9 imported base targets Alpine 3.20, whose normal support ended April 1, 2026 ([upstream lifecycle](https://alpinelinux.org/releases/)). Candidate 0.10.0 uses one v3.24 branch and rejects mixed provenance. Never mix its libraries into live 0.9.9 systems. Optional `neofetch` shows Ooonana’s logo with the active Graphite or Paper palette.

![Core 0.9.6 native app icon family](docs/assets/ooonana-native-icons.png)

![Current Chromium rounded frame with opaque circular window controls](docs/assets/ooonana-third-party-rounded.png)

October 7 frame repair removes rectangular control-popup backing and clipped orange perimeter outlines. Orange focused title text remains; controls stay opaque. Current screenshot uses private Chromium profile, nested i3 and packaged xrender rounding policy with software browser rendering, not physical GPU validation. Geany/Nemo/Chromium window actions passed; remaining desktop checks are listed in [frontend coverage](docs/frontend-recheck-20261007.md).

Latest candidate captures: [Nemo](docs/assets/ooonana-candidate-nemo-20261008.png), [Chromium](docs/assets/ooonana-candidate-chromium-20261008.png). Reproduced black controls repaired through correct popup visual/redraw; compositor/window actions and browser child sandbox-state checks passed. These private Xvfb captures are not physical-session proof.

![Native dock tooltip and bounded window preview](docs/assets/ooonana-dock-preview.png)

![AI loading phase, low-RAM and low-storage indicators using fixture data](docs/assets/ooonana-ai-memory.png)

Dock previews stay in RAM and never restore or focus hidden windows. Compact panel controls remain accessible through windows, dock menus and Control Center. AI shows elapsed time, not invented progress percentages; available RAM respects cgroup limits and excludes swap.

Latest source recheck hardens Music session matching and fixes panel reload isolation, display-scoped window-control locks, duplicate native dialog titlebars, bounded/sanitized Wi-Fi names and Unicode-safe music titles. Isolated GTK/i3 and bundled Polybar checks passed. User's October 6 ISO build passed service/desktop smoke and BIOS/UEFI VM gates; physical USB validation remains manual. Details: [current work](docs/current-work.md#user-build-cleanup-and-installed-wsl-sync).

October 7 follow-up fixes misleading page titles stealing dock groups, recognizes current OpenVINO desktop titles, and adds bounded panel/dock crash recovery. WSL source sync now uses guarded same-version package transactions; fix/reinstall cannot bypass major-upgrade approval. Current WSL is synchronized and focused GUI/backend regressions passed. October 6 ISO does not contain these later functional repairs; build a fresh image. Details: [follow-up checks](docs/current-work.md#guibackend-follow-up).

Latest GUI polish previews, rendered from real GTK widgets in an isolated virtual display with sample data:

![Native window controls and motion preferences](docs/assets/ooonana-gui-polish-appearance.png)

![Grouped notification center with optional private local history](docs/assets/ooonana-gui-polish-notifications.png)

![Ooonana AI native chat interface, isolated sample conversation](docs/assets/ooonana-ai-chat.png)

AI preview uses fixture messages, not an inference result. Native chat adds searchable private conversations, message bubbles, code copying, text attachments, Enter/Shift+Enter controls, and cancellable requests. Stopping a request does not stop the shared local API. History retains at most 60 chats / 120 messages per chat using private atomic writes, targeting 8 MiB by dropping the oldest whole chats; a single chat can exceed that target. Unreadable old history stays untouched. Failed saves preserve the last committed record and can retry on a later save.

## Quick Links

- [Download / Release Files](#download--release-files)
- [What Ooonana Is](#what-ooonana-is)
- [Current Status](#current-status)
- [Install And Test](#install-and-test)
- [Ooonana Command](#ooonana-command)
- [Package Factory](#package-factory)
- [Full I3 Edition](#full-i3-edition)
- [Rufus USB](#rufus-usb)
- [Ooonana AI](#ooonana-ai)
- [Build From Source](#build-from-source)
- [Project Files](#project-files)

## Download / Release Files

Latest GitHub release:

```text
https://github.com/Ooonana/Ooonana-OS/releases/tag/v0.1.8-ui-hardware
```

Current release artifacts on this machine live in:

```text
F:\Ooonana\ooonana-os\release-current
/mnt/winf/Ooonana/ooonana-os/release-current
```

For direct WSL access to F:, mount it at `/mnt/winf`:

```bash
sudo mkdir -p /mnt/winf
sudo mount -t drvfs F: /mnt/winf
```

Main full-i3 live/install ISO:

```text
F:\Ooonana\ooonana-os\release-current\ooonana-full-i3.iso
/mnt/winf/Ooonana/ooonana-os/release-current/ooonana-full-i3.iso
```

GitHub release download is split because GitHub rejects single release assets over 2 GiB:

```text
ooonana-full-i3.iso.part01
ooonana-full-i3.iso.part02
ooonana-full-i3.iso.part03
ooonana-full-i3.iso.part04
ooonana-full-i3.iso.part05
REASSEMBLE.txt
SHA256SUMS.full-i3
```

Reassemble on Windows:

```powershell
copy /b ooonana-full-i3.iso.part01+ooonana-full-i3.iso.part02+ooonana-full-i3.iso.part03+ooonana-full-i3.iso.part04+ooonana-full-i3.iso.part05 ooonana-full-i3.iso
Get-FileHash -Algorithm SHA256 .\ooonana-full-i3.iso
```

Last built full-i3 ISO SHA256 (September 25, 2026; predates current desktop source):

```text
1e9f6aeceb6be45f9b2625688275b2b2aa8a24aaaacb4983797344d0ff65eef3
```

Minimal scratch installer ISO:

```text
/var/tmp/ooonana-os/release/ooonana-scratch.iso
```

Live environment status:

```text
ooonana-full-i3.iso    live desktop by default, persistent live second, installer third
ooonana-scratch.iso    minimal shell plus installer menu
full-i3 live desktop   i3, rounded top panel and app dock, rofi, Notes wallpaper
full-i3 install menu   live GUI installer session, VGA-first fallback, safe graphics fallback
rufus usb              ISO mode, BIOS/UEFI, Secure Boot off
rufus persistence      second GRUB entry; first-boot storage-file setup, or OOONANA_PERSIST partition
full-i3 VM RAM         2048 MB boot smoke only; local AI needs more physical RAM
live kernel build      Linux 6.18.66 LTS with Ooonana responsiveness and Galaxy Book support
```

Release files:

```text
ooonana-scratch.iso                minimal installer-only GRUB ISO
ooonana-scratch-disk.raw           minimal installed raw disk image
ooonana-rootfs.tar.gz              minimal chroot/container rootfs tarball
ooonana-wsl-rootfs.tar.gz          minimal WSL import rootfs
ooonana-full-i3-rootfs.tar.gz      full-i3 package-installed rootfs tarball
ooonana-full-i3-disk.raw           full-i3 installed raw disk image
ooonana-full-i3.iso                full-i3 live/install ISO, embeds compressed install disk
ooonana-full-i3-wsl-rootfs.tar.gz  full-i3 WSL import rootfs
vmlinuz-ooonana                    Ooonana Linux kernel
SHA256SUMS                         checksums for release artifacts
SHA256SUMS.full-i3                 checksums for full-i3 artifacts
qemu-rootfs-boot.log               direct rootfs QEMU boot proof
qemu-scratch-ext4-boot.log         minimal ext4 disk QEMU boot proof
qemu-installer.log                 installer ISO QEMU proof
qemu-iso-fallback-shell.log        installer failure shell proof
qemu-installed-boot.log            installed disk QEMU proof
qemu-full-i3-gui-smoke.log         full-i3 Xorg/i3 serial proof
qemu-full-i3-live.log              full-i3 live ISO boot proof
qemu-full-i3-live-iso.log          full-i3 live ISO boot proof
qemu-full-i3-uefi-installer.log    full-i3 UEFI installer proof
qemu-full-i3-installer-vmware.log  full-i3 VMware-style installer proof
qemu-full-i3-installed-sata.log    full-i3 VMware-style installed boot proof
qemu-full-i3-vnc.log               full-i3 VNC boot proof
qemu-full-i3-vnc.png               full-i3 VNC screenshot proof
```

Verify files:

```bash
cd /mnt/winf/Ooonana/ooonana-os/release-current
sha256sum -c SHA256SUMS
sha256sum -c SHA256SUMS.full-i3
```

## What Ooonana Is

Ooonana OS is a scratch-built Linux distribution. Target system has Ooonana identity, init, tools, package database, repositories, desktop policy, installer, and release pipeline. Debian/Ubuntu remain host build environments only. Selected Alpine binaries enter through Ooonana package conversion, dependency indexing, checksums, and repository metadata rather than Alpine package management.

Design targets:

- Lightweight base with minimal background work
- Performance-focused kernel and responsive i3 desktop
- AI-ready Python, provider routing, task tools, and native AI workspace
- Own `ooonana` package lifecycle and cloud repository
- BIOS, UEFI, Rufus ISO-mode, QEMU, VMware, WSL, and real-hardware paths
- Explicit install boundaries: live mode does not modify internal disks

Core pieces:

- Linux kernel
- BusyBox-style minimal userspace
- Custom `ooonana` package manager
- GRUB boot disk and installer ISO
- WSL rootfs export
- QEMU verification flow
- Optional AI CLI with provider routing

## Current Status

Source core 0.9.9 includes nested WSL i3, native hover-preview dock, responsive panel, AI phase/RAM/storage indicators, native and third-party window controls, tailless pointer enlarged 10% from previous defaults, matching app icons, left music, centered AI access and notification center. Third-party buttons have larger targets and exclude hidden tabs, fullscreen-covered and overlapping windows. Alt+F4 closes; Alt+F10 toggles fullscreen. User's October 6 ISO build includes current repairs, passed service/desktop smoke and BIOS/UEFI VM gates, and has a verified local checksum. Installed Ooonana WSL core/runtime and OpenVINO app payloads are synchronized; a CRLF login-environment failure is fixed. Physical USB RAM/OpenVINO and fan-sensor checks remain pending.

Core 0.9.8 fixes BusyBox builds that advertise version sorting but cannot perform it. Package-index selection and upgrades now have portable natural-version comparison, preserving first-source ties. ISO preflight rejects a missing signature when a trust key is supplied and checks that required desktop packages are actually reachable from the install profile. The core meta-package health hook preserves the empty legacy ownership manifest after migration, so runtime file checks remain valid.

The bootable `docs/ooonana.pdf` has graphite terminal and keyboard cards and a blank command input with Run / Enter. Native and virtual Backspace edit the draft and forward the deletion to the guest. The package manager and built-in repository run inside a disposable RISC-V session. Dirty terminal rows repaint at most 20 Hz.

Boot progress stays visible through early kernel and session setup. The native PDF boots from one RAM archive containing the BusyBox shell and built-in repository. Keep the PDF tab visible and wait for `ooonana#`. Package commands run inside the emulated guest. [Current PDF measurements](docs/ooonana-pdf-os.md).

Latest October 8 Node VM pass: package list about 130 -> 45 seconds, sync about 86 -> 57 seconds, bare command 2.4 seconds. Cold builtin listing verifies one metadata snapshot rather than repeatedly resolving package versions; checksum/signature/version refusal remains tested. Private cache hardening exposed missing emulator `time` CSR support; reads now use the same clock as CLINT, with privilege gates intact. Final shipped boot/stable-input/native-and-virtual-Backspace/middle-edit/version/package-sync suite passed in 87 seconds. Benchmarks are host Node timings, not browser promises; package operations remain comparatively slow. All 116 canonical widgets/actions and final rendering were checked; Chromium PDF interaction remains manual. Docs-only guide now reflects October 9 evidence and explicit pending gates; bootable PDF unchanged by this guide refresh.

Backend pass adds verified repository generations, signed metadata, preserved custom `/etc` files, post-upgrade health checks with automatic payload rollback, retained core/kernel checkpoints, explicit major-update approval, security-update markings, and reboot status. Native **Health** and **Updates** apps provide on-demand diagnostics and upgrade review. Diskless login VM passed password rejection/authentication and UID-1000 desktop handoff; physical Xorg/hardware and model inference remain separate gates. OpenVINO Chat 0.2.1 uses complete hash-locked Linux wheels plus a pinned Ubuntu image/APT snapshot. Private signing key stays local by choice. This pass does not build an ISO.

Latest source repair handles corrupt/bounded recovery and session records, cleans failed-save temporary files, retries pending drafts without reviving superseded input, and keeps combined major/security update labels. AI preflight and status share validated cache estimates; malformed dimensions cannot produce negative cache use, and a context is not suggested unless it fits the estimate. Current-source regression and packaging checks passed; these repairs are in the user-built October 6 image. See [current work](docs/current-work.md) for test scope and remaining hardware gates.

Final backend review also protects corrupt AI knowledge/benchmark records from silent replacement, validates chunk/metric fields, refuses unknown or unreadable checkpoints, and keeps the prior index/cache when saving or refreshing documents fails. Live-storage Health now treats unreadable mode metadata as critical instead of reporting installed storage. Disposable fault tests, broad regressions and fresh ISO VM gates passed; physical hardware verification remains separate.

October 7 crash-safety follow-up adds package writer locking, synced/checksummed interrupted-update journals and explicit `ooonana recover`, with old custom configs retained. Truncated remote downloads cannot poison final caches; retries remain bounded. File-backed FAT persistence refuses dirty outer storage before writable mounting and requires backed-up offline recovery. See [update boundaries](docs/backend-update-policy.md), [persistent USB safety](docs/persistent-usb-safety.md) and [physical hardware checklist](docs/hardware-regression-checklist.md). These source changes require a fresh user-built ISO; VM faults do not certify physical USB power loss or radios/audio/GPU/fans.

Working now:

- Scratch rootfs boots in QEMU
- GRUB raw disk boots in QEMU
- Installer ISO writes Ooonana to blank disk
- Installer ISO opens a fallback shell on install failure or cancel
- Installer has a serial-safe xterm UI with logo, disk picker, user/password, hostname, theme, cloud repo picker, progress, logs, fail shell, and reboot prompt
- Live/install ISO keeps interactive prompts on the VGA console for VMware while smoke tests log through serial
- GRUB uses an opaque graphite panel, orange selection and a continuous-stroke Ooonana mascot image, with a compact seconds countdown, BIOS/UEFI hybrid support, live/install/safe graphics menus, and a persistent USB boot entry. Text-only boot/shutdown uses a compact wordmark and real stage names, not broken-looking ASCII art or invented progress percentages. A lightweight console pulse uses existing media-retry and shutdown/reboot grace waits only; no background worker or extra cosmetic delay. Serial/small consoles and `ooonana.motion=off` use plain stage messages. Persistent USB setup still has text size/CREATE prompts, with explicit cancellation/error messages and no splash redraw over input. Full-i3 preserves the firmware framebuffer rather than forcing a fixed `gfxmode`. [Boot UI evidence and limits](docs/boot-ui-polish-20261015.md).
- Kernel config is tuned for desktop responsiveness: performance compiler mode, full preemption, dynamic preemption, high-resolution timers, 1000 Hz scheduler tick, scheduler autogroup, zram, and CPU/NVMe temperature sensors.
- Rufus support has an ISO-mode note inside the ISO, USB-friendly volume labels, and `scripts/verify-rufus-iso.sh`
- Full-i3 starts eudev before Xorg. Compatible touchpads support two-finger scrolling and right-click, three-finger middle-click, and horizontal three-finger workspace swipes when the app leaves the gesture to i3.
- Full-i3 live boot never formats internal disks. GRUB boot UUID and same-parent checks restrict writable overlays to the boot USB. Normal live uses a cleared temporary overlay there, with RAM fallback when no matching storage exists. Persistent live keeps its separate saved overlay; failed/missing storage stops in recovery instead of silently discarding changes. Only the confirmed installer target can be partitioned or formatted.
- Full-i3 runs the desktop as the unprivileged `ooonana` user (UID 1000). Administrative commands use a validated wheel-only `doas` policy.
- Full-i3 mounts `/run` and `/dev/shm` before desktop services, maps `/var/run` to `/run`, starts system D-Bus first, then starts NetworkManager and BlueZ. This runtime order supports Chromium, Wi-Fi, Bluetooth, and desktop applets from live USB and installed systems.
- Full-i3 ships an Ooonana i3 desktop: solid rounded top panel with music status, RAM gauge and compact Task View; centered flat opaque app dock with persistent left-side pins, right-side running apps, drag ordering, running dots and direct window actions; Spotlight-style launcher; opaque rounded GTK windows; dunst notifications; Chromium, Nemo, and editor/media shortcuts. Window actions belong in dock/titlebars, not top panel. Focus changes on click, not cursor hover. Notes is the default wallpaper again; the graphite wallpaper remains selectable. Fit mode preserves aspect ratio rather than stretching.
- OoonanaTailless is the official default cursor for Ooonana builds. Its 19px pointer and hotspot are shared by GTK and Xsettings.
- Setup, Settings, Wi-Fi, Bluetooth, Packages, AI, Task Manager, controls, and application launcher are native GTK3 apps with shared graphite/orange design and short slide transitions. Picom keeps windows opaque; shadows and fades are disabled. Panel status scripts degrade cleanly when a VM has no battery, radio, audio, or backlight hardware.
- Wi-Fi groups repeated school/campus access points by exact SSID, shows real security instead of treating missing metadata as open, retries secured BSSIDs during roaming, and supports WPA/WPA2/WPA3 Personal, OWE, WEP, and 802.1X enterprise identity/password/CA/client-certificate profiles. Wi-Fi and Bluetooth include an RSSI proximity map. Optional `3D mode` launches RuView when its CSI point-cloud runtime is installed; normal laptop adapters remain RSSI-only.
- Installed disk boots in QEMU
- `ooonana-install` can partition a raw/whole disk with optional disk swap, install to an existing root partition, mount optional same-disk home/swap/EFI partitions, format or keep selected filesystems, copy rootfs, install kernel, write GRUB, and persist user, hostname, and theme
- Generic `ooonana-rootfs.tar.gz` can be unpacked for chroot/container-style use
- Minimal and full-i3 WSL distro exports can be imported
- `ooonana` package manager has repo add/remove/doctor, repo index, checksums, install/add, remove/uninstall, purge, upgrade, fix, check, files, verify
- Minimal and full rootfs include Ooonana shell helpers: `bunana`, `clear`, installer-based `oonana` brickout game, and Ooonana neofetch logo fallback
- `ooonana update` can sync local repos, HTTP repos, and GitHub Release repo tarballs into cache
- Cloud builds include `ooonana-core`; `ooonana update && ooonana upgrade` updates CLI, native apps, services, defaults, and the `oonana` game without downloading every application archive
- Alpine `.apk` packages can be imported into Ooonana `.pkg` repos
- Full-i3 branding assets, package profiles, input drivers, package-installed rootfs, boot disk, live/install ISO, GUI installer wizard, AI desktop launcher, and real QEMU boot proof exist as a separate edition path
- First-boot setup can create the everyday account, set a password, choose DHCP/static networking or Wi-Fi, set zram and installed disk-swap policy, select theme defaults, and add the GitLab cloud package repo. Repository signing is supported when CI signing keys are configured; current public repo publishes checksums but is not yet signed.
- GitLab Pages repo is default source: `https://ooonana.gitlab.io/ooonana-repo`. Normal maintenance is `ooonana update && ooonana upgrade`; package archives download only when install or upgrade needs them.
- `ooonana-ai` supports NVIDIA NIM, Google Gemini, tools, tasks, audit, shell fallback for scratch WSL, and a full-i3 GUI app with home/actions/ask/chat/provider-model/log panels

Next work:

- Better graphical installer layout inside live desktop
- Physical USB RAM/model-load and fan-sensor validation
- Full ISO export/install polish for VMware and other hypervisors
- More first-party packages
- Newly built installed-image Xorg/login and service hardening checks
- Native RISC-V PDF Chromium viewer verification (native boot/input/version/package-sync checks passed)

Detailed numbered roadmap:

```text
docs/ooonana-roadmap.md
```

## Install And Test

Run QEMU installer from repo root:

```bash
truncate -s 512M /var/tmp/ooonana-os/install-target.raw
bash scripts/run-qemu.sh \
  --install \
  --iso /var/tmp/ooonana-os/release/ooonana-scratch.iso \
  --disk /var/tmp/ooonana-os/install-target.raw \
  --smoke
bash scripts/run-qemu.sh \
  --disk-boot \
  --image /var/tmp/ooonana-os/install-target.raw \
  --smoke
```

Boot release disk directly:

```bash
bash scripts/run-qemu.sh \
  --disk-boot \
  --image /var/tmp/ooonana-os/release/ooonana-scratch-disk.raw \
  --smoke
```

Use the generic rootfs tarball:

```bash
mkdir -p /tmp/ooonana-rootfs
sudo tar -xzf /var/tmp/ooonana-os/release/ooonana-rootfs.tar.gz -C /tmp/ooonana-rootfs
sudo mount -t proc proc /tmp/ooonana-rootfs/proc
sudo mount --rbind /sys /tmp/ooonana-rootfs/sys
sudo mount --rbind /dev /tmp/ooonana-rootfs/dev
sudo chroot /tmp/ooonana-rootfs /bin/sh
```

Import minimal WSL rootfs, optional:

```bash
bash scripts/install-wsl-distro.sh --distro OoonanaMinimal --force \
  --tarball /var/tmp/ooonana-os/release/ooonana-wsl-rootfs.tar.gz
wsl.exe -d OoonanaMinimal -- /usr/bin/ooonana me
wsl.exe -d OoonanaMinimal -- /usr/bin/ooonana ai tools
```

Import full-i3 WSL rootfs as `Ooonana`, recommended:

```bash
bash scripts/install-wsl-distro.sh --distro Ooonana --force \
  --tarball /var/tmp/ooonana-os/release/ooonana-full-i3-wsl-rootfs.tar.gz
wsl.exe -d Ooonana -- /usr/bin/ooonana me
wsl.exe -d Ooonana -- /usr/bin/start-ooonana-i3 --nested
```

WSLg shows the full i3 desktop inside a Xephyr window. `--nested` needs `xorg-server-xephyr` and uses a private X socket namespace because WSLg mounts its socket directory read-only. Normal launch starts Ooonana audio services; `OOONANA_NO_AUDIO=1` is only a test override. Close i3 with Super+Shift+E or its window close button.

Desktop startup reports display, session bus, and i3 readiness. If startup stops, use **Retry desktop** in the recovery window. A failed inherited session bus is replaced with a private bus on retry. If X11 cannot open, check the terminal message, restore the display, and run `start-ooonana-i3` again.

Desktop workspace/window shortcuts:

- `Super+1…9/0`: select workspace 1…9/10; add `Shift` to move selected window.
- `Super+Ctrl+Left/Right`: previous/next workspace.
- `Super+left-drag/right-drag`: move/resize floating window using native i3 handling.
- `Super+Shift+Space`: floating/tiling; `Super+W/S/E`: tabbed/stacked/split.
- `Alt+F10` or `Super+F` toggles fullscreen. `Alt+Space` or `Alt+right-click` opens window actions, including in fullscreen.
- Move the pointer to the top edge of a fullscreen third-party window to reveal its titlebar. Use the buttons to close, minimize, or restore. Drag the title to restore and move the window.
- `Super+R` restores from fullscreen and opens keyboard resize mode. `Escape` exits resize mode.
- `Alt+F9` or `Super+M` minimizes, including from fullscreen. Dock actions restore the selected session. `Alt+F4` closes.

Current local WSL installation uses an independently installed adapter for cold
F: reads (60-second bounded Xephyr wait, nested X11/XCB). Existing privileged
socket setup prepares private `/run/user/UID` for document-portal file access;
unsafe paths/owners are refused. Changing from the old home runtime drops only
the inherited session-bus address so the desktop starts its matching bus.
Packaged launcher, boot configuration and physical ISO are unchanged.
Normal audio-enabled PowerShell launch:

```powershell
wsl -d Ooonana --exec /usr/local/bin/start-ooonana-i3 --nested
```

Regenerate adapter after compatible WSL package updates as root with
`sh scripts/install-wsl-desktop-adapter.sh`; unknown future launcher layout
refuses rather than overwriting the working override. Current WSL candidate
packages use a signed native snapshot under `/var/lib/ooonana/`,
not the still-0.9.9 stable cloud channel. No removable-drive mount is needed.

## Ooonana Command

Interactive installs, upgrades, removals and purges show the package plan and ask `Continue? [y/N]`. Use `-y` or `--yes` after the command to accept it automatically. `ooonana update` refreshes metadata and lists candidates. Terminal output uses orange highlights, transfer speeds and a bottom progress bar during package changes.

```bash
ooonana me
ooonana setup
ooonana setup --first-boot --gui
ooonana setup --user ryan --password --network dhcp --cloud-repo https://ooonana.gitlab.io/ooonana-repo --done
ooonana version
ooonana wsl status
ooonana update
ooonana sources
ooonana list
ooonana list --installed
ooonana list --upgradeable
ooonana search gui
ooonana info ai
ooonana depends gui
ooonana get gui --dry-run
ooonana install ai
ooonana files ai
ooonana verify ai
ooonana check ai
ooonana upgrade --dry-run
ooonana remove ai
ooonana uninstall ai
ooonana purge ai
ooonana fix ai --reinstall
ooonana repo add gitlab https://ooonana.gitlab.io/ooonana-repo
ooonana repo doctor
ooonana repo remove gitlab
ooonana clean --dry-run
ooonana clean
ooonana repo index /usr/lib/ooonana/repo
```

Small terminal commands:

```bash
bunana                 # exit login shell function
bunana --shutdown      # power off
bunana --restart       # reboot
clear                  # clear terminal
oonana                 # Ooonana brickout game, two-o command
neofetch               # Ooonana logo fallback
```

`oonana` starts the terminal brickout game from the installer game engine. Bricks spell `OOONANA OS`, the ball is a compact Ooonana logo sprite, and ANSI row-diff rendering repaints only changed lines for smoother play. Repeated hits build combo scoring. Controls are `a/d` or arrows to move, `p` pause, `r` restart, `1/2/3` speed, and `q` quit.

Fresh systems track the native `ooonana-core` package. Repo updates remain metadata-only; package archives download only when a package is installed or has a newer version.

Install package flow:

```bash
ooonana update                 # sync builtin and cloud repo indexes
ooonana search nano            # find package
ooonana show nano              # inspect metadata, deps, archive
ooonana get nano --dry-run     # preview install
ooonana get nano               # install package and deps
ooonana files nano             # list owned files
ooonana verify nano            # check owned files still exist
ooonana check nano             # verify one package
ooonana check                  # verify every installed package
ooonana upgrade nano           # upgrade one package
ooonana upgrade                # upgrade all installed packages
ooonana remove nano            # remove files and installed marker
ooonana uninstall nano         # remove alias
ooonana purge nano             # remove files, marker, and Ooonana config dirs
ooonana fix nano --reinstall   # resync repo and reinstall package
ooonana repo add cloud URL     # add repo source
ooonana repo doctor            # check configured repos
ooonana repo remove cloud      # remove repo source
ooonana clean                  # remove cached repo indexes and tarball extracts
```

Help is split by task so new users do not have to read one huge page:

```bash
ooonana help
ooonana usage
ooonana help packages
ooonana help get
ooonana help upgrade
ooonana help remove
ooonana help repo
ooonana help ai
ooonana help ui
```

`ooonana help` and `ooonana usage` use an apt-style command list with short command descriptions. Detailed workflows stay under the topic pages above.

`ooonana get` installs from Ooonana repos only. To bring an Alpine package into Ooonana, build or publish an Ooonana repo first with `ooonana repo build` or `scripts/build-package-repo.sh`.

Package metadata lives inside Ooonana:

```text
/usr/lib/ooonana/repo/*.pkg
/usr/lib/ooonana/repo/index.tsv
/usr/lib/ooonana/repo/SHA256SUMS
/etc/ooonana/sources.d/*.repo
/var/lib/ooonana/packages/installed
/var/cache/ooonana/index.tsv
/var/cache/ooonana/repos/NAME
```

GitLab Pages direct repo source example:

```sh
cat >/etc/ooonana/sources.d/gitlab.repo <<'EOF'
OOONANA_REPO_NAME="gitlab"
OOONANA_REPO_URI="https://ooonana.gitlab.io/ooonana-repo"
EOF

ooonana update
ooonana get nano
```

Release tarball repo source example:

```sh
cat >/etc/ooonana/sources.d/cloud.repo <<'EOF'
OOONANA_REPO_NAME="cloud"
OOONANA_REPO_URI="https://github.com/Ooonana/Ooonana-OS/releases/download/packages-latest/ooonana-package-repo.tar.gz"
EOF

ooonana update
ooonana get nano
```

Private GitHub release repos need a token while the repo stays private:

```bash
OOONANA_REPO_TOKEN="$(gh auth token)" ooonana update
```

Direct HTTP directory repos also work when the URL contains `index.tsv`,
`SHA256SUMS`, `*.pkg`, and `archives/` as normal files.

Cloudflare R2 direct repo source example:

```sh
cat >/etc/ooonana/sources.d/r2.repo <<'EOF'
OOONANA_REPO_NAME="r2"
OOONANA_REPO_URI="https://packages.example.test/packages-latest"
EOF

ooonana update
ooonana get nano
```

## Package Factory

Build an Ooonana repo from Alpine packages:

```bash
bash scripts/build-package-repo.sh \
  --out-dir /tmp/ooonana-repo \
  --package-profile configs/packages/both.list \
  --cloud-url https://github.com/YOUR/YOUR_REPO/releases/download/packages-latest/ooonana-package-repo.tar.gz \
  --kernel /path/to/vmlinuz-ooonana \
  --kernel-version 6.18.37 \
  --full-i3 \
  --clean
```

Combined default cloud package profile:

```text
configs/packages/both.list
```

Minimal seed profile:

```text
configs/packages/ooonana-cloud.list
```

The combined seed includes `python3`, `bubblewrap`, and `xz`. Repo builds also add the native `openvino-chat` package for local Intel GPU/CPU AI.

This creates:

```text
/tmp/ooonana-repo/nano.pkg
/tmp/ooonana-repo/ooonana-kernel.pkg
/tmp/ooonana-repo/openvino-chat.pkg
/tmp/ooonana-repo/archives/*.tar.gz
/tmp/ooonana-repo/index.tsv
/tmp/ooonana-repo/SHA256SUMS
/tmp/ooonana-repo/SHA256SUMS.sig
/tmp/ooonana-repo/cloud.repo
```

`scripts/import-apk-package.sh` is the low-level APK importer. `scripts/build-kernel-package.sh` wraps a built Ooonana kernel as `ooonana-kernel`. `scripts/build-openvino-chat-package.sh` packages offline Intel AI. `scripts/build-package-repo.sh` assembles all native and imported packages, indexes, checksums, kernel package, and cloud hints. `ooonana update` and remote installs use `curl`, `wget`, or Python 3 as HTTPS download fallbacks.

Publish the generated repo to Cloudflare R2:

```bash
bash scripts/publish-r2-repo.sh \
  --repo-dir /tmp/ooonana-repo \
  --bucket ooonana-packages \
  --prefix packages-latest \
  --public-url https://packages.example.test/packages-latest
```

Current full-i3 package repo backup is about 947 MiB, so it is below a 10 GB storage budget. That is not a hard cap: importing more desktop stacks or firmware can grow it. R2 direct publishing keeps the repo as normal HTTP files instead of forcing every client to download the whole release tarball.

Signed repos:

```bash
bash scripts/build-package-repo.sh \
  --out-dir /tmp/ooonana-repo \
  --package-profile configs/packages/ooonana-cloud.list \
  --sign-key /root/ooonana-repo.key \
  --public-key /root/ooonana-repo.pub \
  --clean

ooonana repo add cloud https://example.test/ooonana-repo /etc/ooonana/trusted-keys/cloud.pem
OOONANA_REQUIRE_SIGNED_REPOS=1 ooonana update
```

CLI dry run:

```bash
OOONANA_SOURCE_ROOT="$PWD" ooonana repo build --dry-run nano
```

The GitHub Actions workflow `Build Ooonana Packages` can run the same importer in cloud from a package profile, upload the generated repo as artifacts, publish `ooonana-package-repo.tar.gz` to GitHub Releases, optionally deploy the repo to GitHub Pages, and optionally sync the direct repo to Cloudflare R2. The GitLab CI file `.gitlab-ci.yml` publishes the direct repo to GitLab Pages. Release tarball repos are the default backup path. Pages and R2 work as direct HTTP repos when enabled.
The generated repo includes `cloud.repo` and `README.txt` so the repo source can be copied straight into `/etc/ooonana/sources.d/cloud.repo`.

Cloud build defaults are both minimal seed and full-i3 packages, not nano-only:

```text
package_profile=configs/packages/both.list
packages="" for optional extras
```

GitLab Pages variables:

```text
PACKAGE_SET=both
PACKAGE_PROFILE=          # optional override
OOONANA_REPO_NAME=gitlab
OOONANA_PAGES_REPO_URL=https://ooonana.gitlab.io/ooonana-repo
OOONANA_KERNEL_VERSION=6.18.37-3
OOONANA_KERNEL_PACKAGE_URL=https://github.com/Ooonana/Ooonana-OS/releases/download/packages-latest/vmlinuz-ooonana-6.18.37-3
OOONANA_KERNEL_PACKAGE_SHA256=bc30e38e0ff539ac3b573a03a15c763ee49c072224e2d4620ba2e2be910065a3
```

GitLab Pages uses the generated `public/` directory. GitLab.com Pages currently has a 1 GB maximum site size, so the full package repo is close to the limit. The CI fails before publishing if `public/` grows past `OOONANA_PAGES_MAX_BYTES`; the default uses 1 GiB in bytes.

R2 workflow inputs:

```text
publish_r2=true
r2_bucket=ooonana-packages
r2_prefix=packages-latest
r2_public_url=https://packages.example.test/packages-latest
```

R2 workflow secrets:

```text
CLOUDFLARE_ACCOUNT_ID
R2_ACCESS_KEY_ID
R2_SECRET_ACCESS_KEY
```

Use `packages` for quick extras or change `package_profile` to another `.list` file. The builder imports requested packages plus dependencies; it does not mirror all Alpine packages. `ooonana get PACKAGE` installs from configured Ooonana repos. It does not live-fetch Alpine APKs on the target OS.

Older seed profile:

```text
configs/packages/ooonana-repo.list
```

## Full I3 Edition

Minimal and full are separate.

```text
minimal   ooonana-scratch.iso, ooonana-rootfs.tar.gz, ooonana-wsl-rootfs.tar.gz
full-i3   ooonana-full-i3.iso, ooonana-full-i3-disk.raw, ooonana-full-i3-rootfs.tar.gz, ooonana-full-i3-wsl-rootfs.tar.gz
```

The full-i3 path adds branding, i3 config, X input drivers, package automation, live desktop, GUI installer tools, Ooonana AI app launcher, and a package-installed rootfs. It does not replace the minimal release.
The full-i3 ISO boots live i3 by default. The GRUB menu includes normal live, persistent live, installer, and safe graphics installer entries. From the live desktop, launch `ooonana-gui-installer` to install through the graphical wizard.
The full-i3 ISO stages the installed raw disk as `images/ooonana-full-i3-disk.raw.gz` and streams it through `gzip -dc` during install. This keeps Rufus ISO-mode USB behavior while avoiding a second uncompressed 6GB image inside the ISO. Each copied payload file is kept below the FAT32 4GiB limit.

Default full-i3 apps and tools:

```text
chromium, nemo, python3, py3-pip, alacritty
polybar, rofi, yad, font-awesome-free, picom, dunst, feh
networkmanager, network-manager-applet, blueman
bluez, wpa_supplicant, wireless-regdb, targeted hardware firmware
linux-firmware-i915, linux-firmware-amdgpu, linux-firmware-brcm
linux-firmware-rtlwifi, sof-firmware, mesa-dri-gallium
mesa-va-gallium, mesa-vulkan-intel, alsa-utils
geany, maim, mpd, mpc, ncmpcpp, ranger, htop
arandr, xrandr, pavucontrol, brightnessctl
parted, e2fsprogs, dosfstools, util-linux
```

Starting with the 0.1.8 desktop bundle, Vim and Node.js are available
separately through `ooonana install vim nodejs`. DeviceChat pulls in Node.js
when installed. Existing installations keep their tools. The editor falls
back to BusyBox vi when neither Geany nor Vim is available.

Ooonana also ships `hsetroot` and `xsettingsd` fallback commands because Alpine v3.20 does not publish those packages in the enabled main/community repos.

Build full-i3 package repo locally:

```bash
bash scripts/import-i3-package-set.sh \
  --out-dir /var/tmp/ooonana-os/build/full-i3-repo
```

Build full-i3 rootfs:

```bash
bash scripts/build-scratch-rootfs.sh --force
bash scripts/build-full-i3-rootfs.sh \
  --repo /var/tmp/ooonana-os/build/full-i3-repo \
  --force
```

Output:

```text
/var/tmp/ooonana-os/build/full-i3-rootfs
/var/tmp/ooonana-os/build/ooonana-full-i3-rootfs.tar.gz
```

Build full-i3 disk and live/install ISO:

```bash
bash scripts/build-full-i3-disk.sh \
  --rootfs /var/tmp/ooonana-os/build/full-i3-rootfs \
  --disk-image /var/tmp/ooonana-os/build/ooonana-full-i3-disk.raw \
  --size 6144M \
  --force
bash scripts/build-full-i3-live-initramfs.sh \
  --rootfs /var/tmp/ooonana-os/build/full-i3-rootfs \
  --initramfs /var/tmp/ooonana-os/build/ooonana-full-i3-live-initramfs.cpio.gz \
  --force
bash scripts/build-full-i3-iso.sh \
  --disk-image /var/tmp/ooonana-os/build/ooonana-full-i3-disk.raw \
  --live-initramfs /var/tmp/ooonana-os/build/ooonana-full-i3-live-initramfs.cpio.gz \
  --iso /var/tmp/ooonana-os/build/ooonana-full-i3.iso \
  --force
```

UEFI support:

```bash
bash scripts/install-wsl-deps.sh
bash scripts/build-full-i3-iso.sh --uefi --force
bash scripts/verify-vmware-uefi-input.sh
bash scripts/verify-rufus-iso.sh
```

`grub-mkrescue` builds BIOS boot support always. When `grub-efi-amd64-bin` provides `/usr/lib/grub/x86_64-efi` and `mtools` provides `mformat`, the ISO becomes hybrid BIOS/UEFI. `ovmf` is only needed for local UEFI QEMU proof.

Headless GUI-capable QEMU smoke path:

```bash
bash scripts/build-full-i3-disk.sh --smoke --gui-smoke --force
bash scripts/build-full-i3-live-initramfs.sh --force
bash scripts/build-full-i3-iso.sh --smoke --live-smoke \
  --iso /var/tmp/ooonana-os/build/ooonana-full-i3-live-smoke.iso \
  --force
bash scripts/run-qemu.sh \
  --disk-boot \
  --image /var/tmp/ooonana-os/build/ooonana-full-i3-disk.raw \
  --smoke \
  --vnc :7
bash scripts/run-qemu.sh \
  --iso /var/tmp/ooonana-os/build/ooonana-full-i3-live-smoke.iso \
  --smoke
```

Current full-i3 release proof files:

```text
/var/tmp/ooonana-os/release/SHA256SUMS.full-i3
/var/tmp/ooonana-os/release/qemu-full-i3-live.log
/var/tmp/ooonana-os/release/qemu-full-i3-live-iso.log
/var/tmp/ooonana-os/release/qemu-full-i3-persistent-smoke.log
/var/tmp/ooonana-os/release/qemu-full-i3-uefi-installer.log
/var/tmp/ooonana-os/release/qemu-full-i3-installer-vmware.log
/var/tmp/ooonana-os/release/qemu-full-i3-installed-sata.log
/var/tmp/ooonana-os/release/qemu-full-i3-gui-smoke.log
/var/tmp/ooonana-os/release/qemu-full-i3-installer.log
/var/tmp/ooonana-os/release/qemu-full-i3-installed-boot.log
/var/tmp/ooonana-os/release/qemu-full-i3-vnc.log
/var/tmp/ooonana-os/release/qemu-full-i3-vnc.png
```

Inside full-i3, the GUI installer launcher is:

```bash
ooonana-installer-gui
ooonana-gui-installer
ooonana-install-wizard
```

`ooonana-installer-gui` opens the native desktop wizard. The GRUB install entry opens the same wizard full-screen. Choose a destination, create an account, set system preferences, then review the plan. Custom partition mode offers root, optional `/home` and swap, and EFI with format/keep choices. Erase-disk mode offers optional disk swap in MiB (`0` keeps zram only). Installation requires a successful `ooonana-install --dry-run` preview and rechecks the target identity before writing. The wizard starts with no disk selected. The YAD form remains available through `ooonana-installer-gui --legacy`.

Inside full-i3, the GUI package manager launcher is:

```bash
ooonana-packages-app
```

`ooonana-packages-app` uses `yad` for update, search, install, remove, upgrade, source listing, and repo doctor. It falls back to terminal package help when GUI pieces are missing.

The terminal wizard still exists as fallback. It opens in a themed xterm under i3, requires an exact typed target path, asks optional disk swap size, then walks user/password, hostname, theme, cloud repo picker, source root, confirmation, install progress, and reboot prompt steps. It logs to `/var/log/ooonana-install-wizard.log` and blocks installing over the current root or live-boot disk. If install fails, it prints `OOONANA_INSTALL_WIZARD_FAIL` and drops to a fallback shell. Custom root, home, swap, and EFI partitions must belong to the same selected disk.

New installations require a nonempty account password before formatting. Installed boot uses console login, then starts desktop; live media keeps automatic desktop startup. Passwordless live sudo/doas rules do not carry into installation. This new installed-login path still requires boot testing on a newly built image.

Normal live boot may probe removable media read-only to find the Ooonana ISO. It writes no unrelated SSD/USB/SD disk automatically. Persistent mode writes only verified boot-USB storage: `OOONANA_PERSIST` partition or `ooonana-persistence.ext4` file. First-use file creation needs size and exact confirmation; no automatic device partitioning/formatting. Installation writes the explicitly confirmed target disk; verify its path before confirmation.

Custom partition backend example:

```bash
sudo ooonana-install \
  --target /dev/sda2 \
  --home-part /dev/sda3 \
  --swap-part /dev/sda4 \
  --efi-part /dev/sda1 \
  --keep-root \
  --keep-home \
  --keep-efi \
  --bootloader none \
  --source / \
  --user ryan \
  --hostname ooonana-lab \
  --theme dark \
  --yes
```

Default full-i3 UI uses solid dark graphite, light text, and orange accents. Music sits on the left beside Task View; AI access sits in the center. Left-click AI opens Ooonana AI; right-click opens OpenVINO Chat. Right-side indicators cover RAM, audio, battery, Wi-Fi, unread notifications, compact hardware controls, clock, and power. Unavailable audio/battery placeholders are hidden; Bluetooth and brightness remain accessible through hardware controls. The notification center groups messages by app, supports individual removal, Clear all, and Do Not Disturb; right-click the bell toggles Do Not Disturb. Dunst retains up to80 notifications during its session. Optional private local history defaults off; disabling it deletes saved history. Messages received while the center is closed are collected on reopening.

Centered flat bottom dock groups windows by app, with running counts and hollow minimized indicators. Pinned apps sit left, unpinned running apps right. Right-click Pin/Unpin; hold-drag reorders within either section, with Move left/right keyboard alternative. Pins/order save per user; unpinning never closes windows. Left-click raises one exact session, not every minimized sibling. Right-click offers direct grouped window actions; Shift+F10 on a window row targets that window. More apps retains overflow running windows and idle pins. Top panel does not duplicate window lists/actions. OpenVINO retains its icon when installed; runtime work remains deferred. Hover alone never changes focus. Notes wallpaper is default; graphite remains selectable in Settings. `Mod+d` opens native Spotlight; `Mod+Shift+d` opens rofi. Light mode remains available:

Native GTK window controls now sit on the left as red/yellow/green circles with visible symbols and accessible names. Appearance offers reduced motion; default page slides last 180ms without window transparency. The offline AI dialog separates app, runtime, model files, and API status without claiming that an active API proves successful model loading. Setup presents a review before applying settings; installer text clarifies erase/custom modes, target partitions, and disk swap. Formatter logic is unchanged. Third-party controls attach to visible i3 decorations and target their own window; hidden tabs, occluded and fullscreen-covered controls are excluded. Native dialog headers do not receive a second i3 titlebar. Dock/titlebar action menus provide restore/minimize/fullscreen/close.

OoonanaTailless is the official default cursor. The tailless pointer uses a
19px frame with a consistent hotspot across GTK and Xsettings. Choose
`--personal-cursor` when building for personal use with the local Windows
cursor conversion. The wrapper reads that variant's `cursor-size` file.

```bash
ooonana help ui
ooonana-theme-env toggle
OOONANA_THEME=light ooonana-gui-installer
OOONANA_THEME=light ooonana setup --first-boot --gui
```

New desktops use Glass. In **Settings → Appearance → Color theme**, choose
Glass, Graphite, or Paper. Picom blurs the backdrop under app windows, the panel,
dock, launcher, and flyouts. Windows use a lighter effect for legibility,
with solid fullscreen rendering and an opaque fallback without compositing.

The installer saves the chosen theme in `/etc/ooonana/theme`. i3 reads it through
`ooonana-theme-env` on boot. Inside i3, `Mod+Shift+T` cycles themes, `Mod+Shift+A`
opens Ooonana AI, `Mod+Shift+S` opens Settings, `Mod+Shift+O` opens Packages,
and `Mod+Shift+I` opens the installer.
Saved user appearance (`$XDG_CONFIG_HOME/ooonana/theme`, normally `~/.config/ooonana/theme`) takes priority over automatic session exports. Newly opened native apps and preferred browser/files/editor wrappers refresh their theme; custom GTK themes, caller PATH and existing editor color choices remain untouched. `OOONANA_THEME=light command` still overrides a different inherited value. Use `OOONANA_THEME_OVERRIDE=light command` to force a value even when it matches an inherited session value. Sessions started before this provenance fix need a normal manual desktop relaunch; installing this patch does not restart i3 or promise to recolor every already-open app. Paper-mode third-party outer frames remain under review.
Extra i3 keys:

```text
Mod+Shift+F  Nemo file manager
Mod+Shift+W  Chromium browser
Mod+N        Network settings
Mod+B        Bluetooth settings
Mod+Shift+S  Display/audio settings
Mod+Shift+O  Package manager app
Mod+Shift+P  Wallpaper changer
Print        Screenshot
Mod+Shift+G  Geany/Vim editor
Mod+Shift+M  Ooonana Music player
Mod+Shift+C  Notification center
Mod+Shift+X  Ooonana Task Manager
Ctrl+Shift+Esc Ooonana Task Manager
Mod+Shift+U  ranger file manager
```

`ooonana-settings` opens native Ooonana Control Center. Overview shows session, network, Bluetooth, package source, and available RAM/swap. Appearance controls theme and wallpaper; other pages expose hardware, apps, and system tools. Wallpaper choices are fit, fill/crop, center, stretch, and tile. It can open display/audio/Wi-Fi/Bluetooth tools, package manager, AI, Chromium, Nemo, terminal, screenshots, and system logs. Terminal help remains fallback when GTK is missing.

Ooonana Task Manager shows searchable/sortable processes and CPU, GPU, RAM, disk, network, storage, temperature, and fan readings. GPU and fan counters say unavailable when drivers or hardware do not expose them. End Task requires confirmation and can terminate only your own process. Native GTK apps have close, minimize-to-scratchpad, and fullscreen buttons; titlebar controls and dock window actions cover third-party windows.

Task Manager samples the visible tab off the UI thread and pauses while minimized. Run `ooonana-health --sample 5 --json` for CPU usage, memory pressure, zram use and disk writes. On full-i3, the sample includes boot milestones and durations for completed service steps. Wi-Fi adapter preparation and radio diagnostics can finish after login handoff.

On native Linux, preview supported CPU settings with `python3 /usr/lib/ooonana/power_profile.py --dry-run balanced`. Apply and save with `sudo python3 /usr/lib/ooonana/power_profile.py balanced`. Available profiles are `battery-saver`, `balanced` and `performance`.

Persistent live USB:

```text
GRUB entry: Persistent USB
Kernel arg: ooonana.persistence=1
Persistence label: OOONANA_PERSIST
```

For a writable Rufus ISO-mode USB (FAT32 or ext4, label `OOONANAUSB`), select persistent mode after flashing. If storage is missing, first boot asks for size in MiB and exact `CREATE` confirmation, then creates `ooonana-persistence.ext4` on that verified boot USB. Later persistent boots reuse it without prompting. This is static file-backed persistence: user files, settings, Wi-Fi, Bluetooth pairings, installed packages and system changes write directly to USB, not a RAM snapshot saved only at shutdown. No partitioning or existing-file formatting occurs.

FAT32 limits this file to 4095 MiB; setup reserves 256 MiB outside it and fully allocates the file. Larger AI runtimes/models need an ext4 boot filesystem with a larger requested file, an extra ext4 partition labeled `OOONANA_PERSIST`, or disk installation. DD-flashed ISO9660 media cannot hold a writable file: create the separate ext4 persistence partition in verified unused space. Setup never silently repartitions a DD USB.

GRUB also passes `ooonana.live.boot_uuid` automatically. Persistent boot requires that verified identity and exactly one eligible storage backend: same-parent `OOONANA_PERSIST` partition or boot-filesystem storage file. Having both stops boot rather than guessing which saved session to use. Duplicate boot UUIDs across attached drives, duplicate persistence partitions, missing/unmountable storage, rejected/cancelled setup, unsafe symlink/hardlink paths, less than 16 MiB free, or failed mount handoff stop boot in recovery. Saved overlays are never automatically cleared or repaired; there is no silent RAM fallback. Direct-kernel boots without the UUID use RAM only, and cannot enable persistence. See [persistent USB safety and verification](docs/persistent-usb-safety.md).

ISO9660 boot identity includes a bounded, read-only GRUB-compatible timestamp probe because BusyBox `blkid` reports ISO labels/types without UUIDs. FAT/ext4 continue using native UUIDs; malformed/missing ISO identity still refuses. October 5 ISO builds made before this fix need a fresh normal build, not `--resume-after-iso`; the old staged initramfs cannot discover its ISO by GRUB UUID.

Back up persistent files before reflashing. Saved overlays record the root-image filesystem UUID. A different/legacy base stops persistent startup before overlay activation; no automatic reset. Explicit offline `ooonana-persistence backup` and data-only `migrate` verify metadata and preserve the old overlay through atomic directory exchange. Migration keeps home files, not old accounts/packages/system configuration; recreate accounts with matching UIDs and reinstall packages. See [maintenance commands and limits](docs/persistent-usb-safety.md). Physical boot/power-loss behavior remains a manual hardware gate.

`bunana --shutdown`/`--restart` request normal BusyBox init shutdown, not forced power-off. Fresh images stop writers before sync, swapoff and unmount/remount read-only. Upgrade migrates only the single known legacy shutdown action, preserving installed getty/login entries; custom shutdown actions stay untouched and need manual review of `.ooonana-new`. Silent session warnings and Settings/AI storage indicators report low space, exhausted inodes and read-only storage; no automatic cleanup occurs.

`ooonana-memory status` reports available RAM, swap, and live storage mode. Ooonana starts compressed zram swap at boot (half physical RAM, capped at 8 GiB); it does not silently create a USB swapfile. Zram helps memory pressure but cannot replace physical RAM for a large model. OpenVINO setup on live USB needs the persistent GRUB entry plus sufficiently large persistent storage; RAM-only and temporary overlays cannot safely hold its runtime and model files.

Memory reporting now separates zram logical capacity, compressed bytes and physical consumption; Task Manager shows swap usage rather than capacity alone. OpenVINO preflight estimates weights/cache against available memory, including cgroup limits, and offers context/cache/model reductions. Current pinned Linux runtime passed fresh setup and small-model CPU inference; heavyweight/GPU validation remains separate. Use **Refresh runtime** in Offline setup when moving between tested dependency sets. See [backend update policy](docs/backend-update-policy.md) and [AI UI verification](docs/ai-ui-verification.md) for signing, enrollment, update/rollback boundaries and remaining checks.

First-boot Setup writes `/etc/ooonana/memory.conf`: choose zram at 0, 25, 50, 75, or 100 percent of RAM, plus enable/disable configured disk swap. Settings apply next boot. Setup does not create partitions; installer offers optional disk swap during erase-disk installation.

WSL uses its host kernel, not the ISO kernel. `ooonana-memory status` may show zero swap in WSL even though the rebuilt ISO is configured to activate zram. To diagnose physical USB RAM use, run `free -h` and compare `available` RAM with `used`; file cache is often reclaimable. For model-load failures, record `ooonana-memory status`, `df -h /`, and the final OpenVINO error. Ooonana OpenVINO Chat 0.2.1 defaults to a 4096-token context; larger models may still need more physical RAM.

## Rufus USB

Use the full-i3 ISO:

```text
F:\Ooonana\ooonana-os\release-current\ooonana-full-i3.iso
/mnt/winf/Ooonana/ooonana-os/release-current/ooonana-full-i3.iso
```

Compatibility:

```text
BIOS: yes
UEFI: yes
Secure Boot: no, disable it for now
Rufus mode: ISO Image mode
```

Rufus settings for normal USB boot:

```text
Device: your USB drive
Boot selection: ooonana-full-i3.iso
Partition scheme: GPT for UEFI or MBR for BIOS/CSM; the ISO carries hybrid BIOS/UEFI boot files
Target system: BIOS or UEFI
File system: Rufus default is fine
Image mode prompt: Write in ISO Image mode (Recommended)
Secure Boot: off in firmware/BIOS setup
```

If Rufus shows `ISOHybrid image detected`, choose `Write in ISO Image mode (Recommended)`.
Use DD Image mode only as fallback if ISO mode fails on a specific machine.
The ISO includes `RUFUS.md` at the USB root with the same notes.

Persistent live mode:

```text
GRUB entry: Persistent USB
Kernel arg: ooonana.persistence=1
Storage: ooonana-persistence.ext4 on writable boot USB, OR OOONANA_PERSIST partition
Inner filesystem: ext4
Persisted data: full writable live-root overlay; temporary /run, /tmp, and /dev/shm stay in RAM
```

Rufus ISO mode creates writable boot media. Select persistent mode, choose storage size and type `CREATE` on first boot; Ooonana creates the ext4 storage file itself. No manual ext4 partition is needed for this path. Keep USB label `OOONANAUSB`. FAT32 storage-file limit is 4095 MiB, not extra RAM.

For DD mode or larger partition-backed storage, use one extra Linux ext4 partition in verified unused USB space. Rufus does not create Ooonana's separately labeled ext4 partition automatically. Do not keep both a persistence file and partition on one boot USB.

Create persistence from Linux after flashing, replacing `/dev/sdX` with the USB device:

```bash
sudo parted /dev/sdX unit MiB print free
sudo parted /dev/sdX mkpart OOONANA_PERSIST ext4 4500MiB 100%
```

Use the actual free-space start shown by `print free`; `4500MiB` is only an example, not the current ISO size or a safe universal offset. ISO sizes/layouts change. If no free-space range exists, do not create a partition. With a verified range, use `gparted` to create an ext4 partition in unused USB space. Then label only that explicitly confirmed new partition:

```bash
sudo mkfs.ext4 -L OOONANA_PERSIST /dev/sdX3
```

Use the second GRUB entry:

```text
Persistent USB
```

Installed-system boot matrix helper:

```bash
bash scripts/verify-installed-boot-matrix.sh --disk /path/to/ooonana-installed.raw --iso /path/to/ooonana-full-i3.iso --dry-run
```

Secure Boot is optional and requires user-owned MOK keys. Prepare signed assets with:

```bash
bash scripts/build-secure-boot-assets.sh \
  --efi-dir /boot/efi \
  --kernel /boot/vmlinuz \
  --key /root/MOK.key \
  --cert /root/MOK.crt \
  --out-dir /tmp/ooonana-secure-boot \
  --dry-run
```

Verify before uploading or flashing:

```bash
bash scripts/verify-rufus-iso.sh \
  --iso /mnt/winf/Ooonana/ooonana-os/release-current/ooonana-full-i3.iso
```

Expected marker:

```text
OOONANA_RUFUS_ISO_OK
```

More:

```text
docs/rufus-usb.md
```

VMware note:

```text
No EFI environment detected
```

This line is harmless only for legacy BIOS boot. Hybrid BIOS/UEFI ISO support needs `grub-efi-amd64-bin` before `grub-mkrescue`. Current full-i3 GRUB uses an orange-on-black graphical menu with console and serial fallbacks, avoids a fixed `gfxmode`, and keeps the firmware framebuffer for the boot splash. Full-i3 live uses a small initramfs plus `/images/ooonana-full-i3-live-rootfs.ext4`, so the desktop rootfs is not unpacked into RAM. The release image boots through BIOS and UEFI to Xorg/i3 in QEMU, and the kernel fragment enables EFI/simple framebuffer plus USB HID/storage for native/Rufus boot.

If you see `Initramfs unpacking failed: write error`, `libxcb.so.1`, `mkdir: not found`, or a root desktop, you are booting an old ISO. The current rootfs restores init-critical BusyBox links, starts eudev before Xorg, runs i3 as UID 1000, and provides an active `/etc/doas.conf`. The full-i3 installer detects `/dev/vd*`, `/dev/sd*`, `/dev/xvd*`, and `/dev/nvme*` targets, then boots the installed system by `PARTUUID`. Live mode does not write internal disks unless installation is explicitly started. Installer failure or cancellation opens a BusyBox recovery shell. Release GRUB must not contain `ooonana.smoke=1`; smoke arguments are only for automated test images.

Non-interactive installed-disk proof path:

```bash
truncate -s 900M /var/tmp/ooonana-os/build/ooonana-installer-created.raw
sudo packages/ooonana/usr/sbin/ooonana-install \
  --target /var/tmp/ooonana-os/build/ooonana-installer-created.raw \
  --source /var/tmp/ooonana-os/build/full-i3-rootfs \
  --kernel /var/tmp/ooonana-os/release/vmlinuz-ooonana \
  --hostname ooonana-lab \
  --user ryan \
  --theme light \
  --smoke \
  --gui-smoke \
  --yes
bash scripts/run-qemu.sh \
  --disk-boot \
  --image /var/tmp/ooonana-os/build/ooonana-installer-created.raw \
  --smoke \
  --vnc :8
```

First-boot setup launches from the full-i3 session through xterm when possible:

```bash
ooonana setup --first-boot --gui
```

It can create a user, prompt for a password, set zram/disk-swap policy, write `/etc/network/interfaces`, write `/etc/ooonana/theme`, and add `/etc/ooonana/sources.d/cloud.repo` so `ooonana update` can use a published cloud package repo. The GitLab Pages cloud repo is added by default, and `--cloud-repo URI` overrides it. In full-i3 it opens a native GTK setup form first, then falls back to themed xterm when GUI pieces are missing.

Cloud package build:

```text
GitHub Actions -> Build Ooonana Packages -> package_profile=configs/packages/both.list
GitLab CI/CD -> pages
```

The package workflows now default to the combined profile, publish `ooonana-package-repo.tar.gz` to the `packages-latest` GitHub Release as backup, and write repo hints for:

```text
https://ooonana.gitlab.io/ooonana-repo
https://github.com/Ooonana/Ooonana-OS/releases/download/packages-latest/ooonana-package-repo.tar.gz
```

Inside Ooonana OS:

```sh
ooonana update && ooonana upgrade --dry-run
ooonana upgrade
```

Interactive commands show square progress and measured transfer speed
while refreshing repositories and downloading packages.
`ooonana update` lists available versions.
`ooonana upgrade PACKAGE` shows selected candidates before applying them.

Installed systems and Persistent Live USB keep package changes across reboot.
Fresh Live, WSL, and Bootable PDF builds use the local `ooonana` profile
with password `ooonana`. Disk installation requires a chosen username and password.
Normal Live has writable RAM-backed storage for files and packages. Its
changes disappear on reboot. `ooonana-persistence status` shows the active mode.

Live boots the kernel and shutdown initramfs from the flashed image. Use a
fresh ISO for changes to those files or GRUB. Windows manages the WSL kernel.

On installed Ooonana systems, versioned packages keep the factory kernel as a
GRUB recovery choice. After the signed repo carries your chosen version, run:

```sh
ooonana update && ooonana get ooonana-kernel-6.18.66
ooonana kernel list
ooonana kernel select 6.18.66
```

Choose **Start Ooonana** in GRUB to boot the factory kernel. Use
`ooonana kernel select factory` to restore it as the default.

Core 0.10 candidates use a dedicated signed update feed. New 0.10 images
include it. Add the feed once on an older 0.10 image using its installed
Ooonana repository public key:

```sh
ooonana repo add candidate-0.10 https://gitlab.com/Ooonana/ooonana-repo/-/raw/codex/ooonana-updates-0.10 /etc/ooonana/trusted-keys/repository-20261002.pub
ooonana update && ooonana upgrade
```

Open **Settings → System → Open Updates** for the same workflow on the
desktop. A major Core upgrade on Live requires a fresh ISO.

Core 0.10.12.8 checks cached repository generations with shell built-ins so
regular-user previews also work on systems without a separate `cmp` command.
Core 0.10.12.7 fixes regular-user upgrade previews. Run `ooonana update`,
then `ooonana upgrade --dry-run` to check the plan without installing it.
If you upgraded from 0.10.12.5 or earlier, refresh once more after upgrading
to repair permissions on older Core package records.

Core 0.10.12.6 fits desktop windows around the panel and dock, adjusts the
Control Center for small screens, and updates Paper icons and Clear Glass
contrast. The notification badge follows Dunst events and the startup
window releases GTK after i3 responds. The WSL compositor uses its own
sync policy. Hardware GLX keeps vsync and partial redraws enabled.
After upgrading, restart your desktop. On persistent USB, reboot with the
same persistence store. A regular Live session loses changes on reboot.
If you customized panel or compositor files, review their `.ooonana-new`
counterparts before merging new defaults.

Core 0.10.12.5 speeds up package checks and file verification, keeps the
Core and runtime records in sync, and reports incomplete refreshes in
Updates, Packages, and Health. It also improves Wi-Fi forms, signal maps,
and recovery dialogs on small screens. Run `ooonana update && ooonana upgrade`
and restart the desktop session. No fresh ISO is needed for this patch.

Core 0.10.12.4 restores the panel volume label on newer GLib versions and
uses WSLg's audio server during nested desktop startup. Run
`ooonana update && ooonana upgrade`, then restart the desktop session.

Core 0.10.12.3 adds desktop startup diagnostics and **Retry desktop**. Run
`ooonana update && ooonana upgrade ooonana-core`, then start a fresh desktop
session to load the new launcher.

Core 0.10.12.1 shows package-check progress at the start of `ooonana upgrade`.

Core 0.10.12 adds the native desktop installer, full-screen install wizard,
and orange package progress with interactive confirmation. Use
`ooonana update && ooonana upgrade ooonana-core` for the package update.
Use a fresh ISO for the new GRUB menu and installer boot entry.

Core 0.10.11 extends Clear Glass to regular app windows and dialogs.
Restart the i3 desktop after upgrading to load the new compositor policy.
Choose **Glass** under **Settings → Appearance**. Fresh desktops start in Glass.

Core 0.10.9 adds selectable Wi-Fi and Bluetooth signal maps and preserves saved
Wi-Fi profiles until a replacement connects. Confirm Bluetooth pairing in
Blueman. The live shutdown retry for busy mounts is part of the initramfs and
requires building and flashing a fresh ISO.

Core 0.10.8 includes fullscreen titlebar controls. i3lock 2.16-r0.ooonana11
adds a larger clock and unlock prompt with one masking dot per character.
Set an independent lock-screen wallpaper through Nemo.
Run the update commands above and start a fresh desktop session to load both.

Core 0.10.6 adds the signed `extras1` source on install or upgrade. Run
`ooonana update` again after upgrading Core to load the extras index.

The combined cloud build uses:

```text
configs/packages/both.list
```

The combined profile includes minimal CLI seed packages plus full-i3 desktop basics and common hardware support: NetworkManager, Bluetooth, Wi-Fi regulatory data, selected Linux firmware families, SOF audio firmware, Mesa DRI/VA, Intel Vulkan, and ALSA tools.

After the generated repo tarball is published to GitHub Releases and added to `/etc/ooonana/sources.d/cloud.repo`, this path is intended to work:

```bash
ooonana update
ooonana get full-i3
start-ooonana-i3
```

## Ooonana AI

Ooonana AI is CLI-first. It can run as `ooonana ai ...` or direct `ooonana-ai ...`.

```bash
ooonana-ai-app
ooonana ai setup
ooonana ai doctor
ooonana ai status
ooonana ai provider
ooonana ai provider set gemini
ooonana ai provider set openvino
ooonana ai models
ooonana ai model
ooonana ai agents
ooonana ai tools
ooonana ai tool processes
ooonana ai tool desktop
ooonana ai task add "inspect system"
ooonana ai tasks
ooonana ai audit
ooonana ai ask "what system am I in?"
ooonana-ai --model code "write a shell script"
ooonana-ai chat
```

Offline Intel GPU/CPU flow:

```bash
ooonana update
ooonana get openvino-chat
openvino setup
openvino download qwen3.5
openvino --model-dir /root/.openvino/models/qwen3.5-9b-int4-ov api start --device GPU
ooonana ai provider set openvino
ooonana ai model set qwen3.5-9b-int4-ov
ooonana-ai chat
```

Default full-i3 builds preinstall the native `openvino-chat` app package and launcher. The isolated OpenVINO runtime and model weights are not bundled; run `openvino setup` and download a model once on an installed system or persistent live USB. Older installations can still use `ooonana get openvino-chat`.

Use `--device CPU` when Intel GPU acceleration is unavailable. Runtime and model download once; inference then stays local. Native Ooonana AI app has package install, runtime setup, model download, GPU/CPU start, stop, and provider controls.

`Ooonana Offline AI` launcher now starts `openvino chat --gui`: OpenVINO's authenticated loopback GUI opens in desktop Chromium while terminal session stays alive. `/tui` returns to terminal. Linux does not expose Windows-only computer-control tools; local shell/file tools remain available with their permissions. Linux setup honors `OPENVINO_MODEL_ROOT` and `OPENVINO_CHAT_CONFIG`. After upgrading `openvino-chat`, run `openvino setup` to refresh isolated runtime; models in `~/.openvino` remain separate.

Full-i3 includes an Ooonana AI app launcher:

```text
/usr/bin/ooonana-ai-app
/usr/bin/ooonana-ai-launch
/usr/share/applications/ooonana-ai.desktop
i3 shortcut: Mod+Shift+a
```

The launcher opens native GTK AI workbench when Python GTK is available, then falls back to `yad` and terminal paths. Workbench is chat-first:
it has a transcript pane, prompt flow, action rail, context panel, permissions,
and logs. It can show status, tools registry, task board, audit/history,
desktop context, desktop control, provider/model, permissions, and env output
in Ooonana dialogs. Chat uses Ask, Status, Model, Provider, Tools, Clear, Save,
and Close buttons. Setup and shell still use a themed terminal.
For terminal-only launch:

```bash
OOONANA_AI_APP_NO_X=1 ooonana-ai-app
OOONANA_AI_APP_NO_X=1 OOONANA_AI_APP_COMMAND=tools ooonana-ai-app
```

Config:

```text
~/.config/ooonana/ai.env
docs/ooonana-ai.env.example
```

Ooonana package sets include Python 3. Shell fallback still handles basic provider, status, and tools commands when Python is damaged or missing.

More:

```text
docs/ooonana-ai.md
docs/jarvis-agi-research.md
```

## Build From Source

Build a fresh ISO with the Core 0.10.12.1 candidate packages. The launcher verifies
the signed repository and the F: workspace before building. It replaces the
previous release ISO after verification.

For prepared Windows/WSL release workspace, run in PowerShell:

```powershell
# First run needs 29 GiB free on F:; launcher also checks backing capacity on reuse.
$workspace = 'F:\Ooonana\ooonana-os\build-storage\release-stage.ext4'
$required = if (Test-Path -LiteralPath $workspace) { 8GB } else { 29GB }
if ((Get-PSDrive F).Free -lt $required) { throw 'Insufficient F: space for build workspace/output.' }
$repo = '/mnt/winf/Ooonana/ooonana-os/build/full-i3-repo-0.10.12.1-signed'
& 'F:\Ooonana\ooonana-os\Build-ISO.ps1' --repo $repo --preflight-only
if ($LASTEXITCODE -eq 0) {
    & 'F:\Ooonana\ooonana-os\Build-ISO.ps1' --repo $repo
}
```

Output: `F:\Ooonana\ooonana-os\release-current\ooonana-full-i3.iso`.
Chromium is preinstalled by default. Add `--without-chromium` to both commands
for `ooonana-full-i3-slim.iso`. To add Chromium after booting or installing the
slim edition, run `ooonana update && ooonana get chromium` with network access.
The launcher defaults to OoonanaTailless. Add `--personal-cursor` to both
commands to select the local Windows cursor for personal use.
`--public-cursor` explicitly selects OoonanaTailless, including when
`OOONANA_PERSONAL_CURSOR_DIR` is set.
Core 0.10 source needs its separate, verified candidate package repository.
The default `build/full-i3-repo` still contains stable 0.9.9 packages; the release
guard correctly refuses that ABI/version mismatch. This is not an Ooonana
package-manager failure. Alpine supplies imported third-party binaries/libraries;
Ooonana owns `.pkg` metadata, dependency handling, signatures, install/update and
rollback. Do not relabel old archives or bypass provenance checks.
`--repo` selects a repository without changing the stable `CURRENT` pointer or
installed WSL. It must exist and pass signatures, checksums and dependency checks;
selecting it does not certify a release. Other machines must supply their own path.
The Windows launcher now places rootfs, installer images, temporary files and
future kernel work in a separate F-backed ext4 workspace:
`F:\Ooonana\ooonana-os\build-storage\release-stage.ext4`. Ubuntu's distro VHD
stays on C:; no distro relocation, reimport or migration occurs. First use needs
29 GiB free on F: (21 GiB sparse scratch capacity plus 8 GiB output reserve).
Windows sparse-file setup avoids slow zero-filling of the entire workspace.
Later runs require free F: space plus already allocated workspace extents to
cover those 29 GiB, with at least 8 GiB actually free. The launcher and each
release phase check this physical budget; guest `df` alone is insufficient.
Keep normal Windows free-space headroom
on C: too; the launcher refuses below 1 GiB even when bulk staging stays on F:.
This is a minimum guard, not a recommended operating target.
The ext4 workspace is mounted only during the command and flushed/
unmounted afterward; UUID, label, size and exclusive-use checks refuse foreign
or damaged images rather than formatting them. Failed scratch can be retried
normally; mounted leftovers and insufficient capacity fail closed.
Do not delete the workspace while a build runs. It is reusable build storage,
not a moved WSL disk or a release backup. Raw rootfs trees must not live directly
on NTFS/DrvFS: Unix permissions and links need ext4. Direct Linux invocation of
`rebuild-full-i3-release.sh` still uses its configured native staging filesystem;
the F-backed behavior belongs to `run-iso-build-wsl.sh` / `Build-ISO.ps1`.
An interrupted first-time setup can leave `release-stage.ext4.creating`.
The launcher refuses to overwrite it. Stop its owning setup/build before
removing that incomplete scratch file; never remove a mounted finalized image
or any `ext4.vhdx` distro disk.
Run a fresh build after
packaged runtime, boot, kernel, cursor or package-input changes; do not reuse
older payloads. Host-only verification/docs repairs can reuse matching staged
media. ISO resume now checks completed provenance, kernel configuration, the
input fingerprint, signed repository and mounted-child safety before proceeding.
The release script validates package checksums and kernel config, builds in WSL,
and verifies the ISO before replacing the previous release.

F-backed Windows builds make a temporary ISO copy in the Windows temp
directory on C: and check its SHA-256 before QEMU boots it. The copy is removed
after use. To resume after an interrupted verification, add
`--resume-after-iso` to the same build command. Use `--verify-on-disk PATH` to
select another C: directory, such as `/mnt/c/Users/7ryan/AppData/Local/Temp`.
Destination disk headroom must cover the ISO plus 2 GiB. Verification also
needs guest RAM plus a 2 GiB reserve. The default 1536 MiB guest requires about
3.5 GiB available, with `OOONANA_QEMU_MEMORY` overrides counted. The Windows RAM
check includes conservatively estimated reusable WSL memory and requires at
least 1 GiB immediately free physical RAM. Linux availability is checked
separately.

`--verify-in-ram` uses guarded nonswappable tmpfs with an additional RAM budget
for the whole ISO. A 2.90 GB ISO and a 2 GiB guest need about 6.7 GiB available
on both Linux and Windows. The disk and RAM flags are mutually exclusive.
Guest I/O, filesystem, kernel, memory, and network watchdog errors fail
verification. [Completed existing-image verification and limits](docs/build-verification-recheck-20261014.md).

After upgrading `openvino-chat`, run `openvino setup` to update its separate
runtime. Model downloads require Internet and enough USB storage; inference
works offline only after runtime and model setup succeed.

Install host tools in WSL:

```bash
bash scripts/install-wsl-deps.sh
```

Build kernel:

```bash
# default x86-64 source is Linux 6.18.66
bash scripts/fetch-kernel-source.sh --force
bash scripts/build-kernel.sh \
  --config-fragment configs/kernel/ooonana-minimal-x86_64.fragment \
  --force
```

Build scratch rootfs, WSL tarball, disk, and installer ISO:

```bash
bash scripts/build-scratch-rootfs.sh --force
bash scripts/build-scratch-initramfs.sh --force
bash scripts/build-rootfs-tarball.sh --force
bash scripts/build-wsl-rootfs.sh --force
bash scripts/build-scratch-disk.sh --smoke --force
bash scripts/build-scratch-grub-iso.sh \
  --install \
  --disk-image /var/tmp/ooonana-os/build/ooonana-scratch-disk.raw \
  --iso /var/tmp/ooonana-os/build/ooonana-scratch.iso \
  --force
```

Build full-i3 WSL tarball:

```bash
bash scripts/build-wsl-rootfs.sh \
  --edition full-i3 \
  --rootfs /var/tmp/ooonana-os/build/full-i3-rootfs \
  --tarball /var/tmp/ooonana-os/build/ooonana-full-i3-wsl-rootfs.tar.gz \
  --force
```

Build output:

```text
/var/tmp/ooonana-os/build
```

Clean generated build files:

```bash
bash scripts/clean-build-artifacts.sh --yes
```

Keep kernel source/cache and installable packages while cleaning images:

```bash
bash scripts/clean-build-artifacts.sh --keep-source --keep-repo --yes
```

## Verification

Fast tests:

```bash
bash tests/test-ooonana-pkg.sh
bash tests/test-ooonana-ai.sh
bash tests/test-scratch-rootfs.sh
bash tests/test-installer.sh
```

QEMU proof markers:

```text
OOONANA_CLI_OK
OOONANA_BOOT_OK
OOONANA_INSTALL_OK
```

## Project Files

Top-level files:

```text
README.md                         project homepage
.gitignore                        generated artifact ignores
.gitattributes                    repo text/binary rules
AGENTS.md                         local Codex instruction file
```

Kernel and package config:

```text
configs/kernel/ooonana-minimal-x86_64.fragment
configs/packages/both.list
configs/packages/core.list
configs/packages/ooonana-repo.list
configs/packages/ooonana-cloud.list
configs/packages/full-i3.list
```

Ooonana package:

```text
packages/ooonana/usr/bin/ooonana
packages/ooonana/usr/bin/oonana
packages/ooonana/usr/bin/bunana
packages/ooonana/usr/bin/clear
packages/ooonana/usr/bin/neofetch
packages/ooonana/usr/bin/ooonana-ai
packages/ooonana/usr/bin/ooonana-ai-app
packages/ooonana/usr/lib/ooonana/ai/ooonana_ai.py
packages/ooonana/usr/lib/ooonana/repo/*.pkg
packages/ooonana/usr/lib/ooonana/repo/index.tsv
packages/ooonana/usr/lib/ooonana/repo/SHA256SUMS
packages/ooonana/usr/sbin/ooonana-install
packages/ooonana/etc/neofetch/config.conf
packages/ooonana/usr/share/ooonana/logo.txt
```

Build scripts:

```text
scripts/install-wsl-deps.sh
scripts/fetch-kernel-source.sh
scripts/build-kernel.sh
scripts/build-scratch-rootfs.sh
scripts/build-scratch-initramfs.sh
scripts/build-rootfs-tarball.sh
scripts/build-wsl-rootfs.sh
scripts/build-scratch-disk.sh
scripts/build-scratch-grub-iso.sh
scripts/install-wsl-distro.sh
scripts/run-qemu.sh
scripts/clean-build-artifacts.sh
scripts/import-apk-package.sh
scripts/import-i3-package-set.sh
scripts/build-full-i3-rootfs.sh
scripts/build-full-i3-live-initramfs.sh
scripts/build-full-i3-disk.sh
scripts/build-full-i3-iso.sh
scripts/verify-rufus-iso.sh
scripts/generate-ooonana-pdf.py
scripts/generate-ooonana-pdf-shell.py
scripts/build-ooonana-pdf-os.sh
scripts/inject-ooonana-pdf-root.sh
scripts/test-ooonana-pdf-chrome.ps1
scripts/lib/common.sh
```

Tests:

```text
tests/test-ooonana-pkg.sh
tests/test-ooonana-ai.sh
tests/test-import-apk-package.sh
tests/test-package-factory.sh
tests/test-i3-package-set.sh
tests/test-branding-assets.sh
tests/test-full-i3-rootfs.sh
tests/test-full-i3-live-initramfs.sh
tests/test-full-i3-disk.sh
tests/test-full-i3-iso.sh
tests/test-rufus-iso-verify.sh
tests/test-gui-installer.sh
tests/test-qemu-gui.sh
tests/test-logo-sync.sh
tests/test-ooonana-pdf.sh
tests/test-ooonana-pdf-os.sh
tests/test-ooonana-pdf-chrome-smoke.sh
tests/test-rootfs-tarball.sh
tests/test-scratch-rootfs.sh
tests/test-scratch-initramfs.sh
tests/test-scratch-disk.sh
tests/test-scratch-grub-iso.sh
tests/test-wsl-distro.sh
tests/test-rootfs-qemu.sh
tests/test-iso.sh
tests/test-installer.sh
tests/smoke-cli.sh
```

Docs:

```text
docs/logo.txt
docs/ooonana.pdf                bootable Ooonana OS PDF target
docs/ooonana-guide.pdf          docs-only field guide PDF
docs/ooonana-pdf-os.md
docs/ooonana-roadmap.md
docs/rufus-usb.md
docs/ooonana-ai.md
docs/superpowers/plans/2026-06-11-installer-gui-settings-ai.md
docs/ooonana-ai.env.example
docs/jarvis-agi-research.md
docs/superpowers/plans/2026-05-21-rootfs-qemu.md
```
