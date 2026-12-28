# Ooonana OS roadmap

## Finish the current full-i3 candidate

1. Match the 0.10.12.8 image to the [verified checksum](release-readiness.md).
   Keep the [later source measurements](preboot-performance.md) separate.
2. Run the [physical checklist](hardware-regression-checklist.md) on that
   exact image. Include shutdown, brightness, touchpad gestures, display
   changes, Wi-Fi and Bluetooth and silent audio routing.
3. Verify installed sign-in, lock and wake, dialogs, keyboard input and
   desktop contrast in all [three themes](desktop-style.md).
4. Validate installation, persistence, recovery and interrupted upgrades on
   disposable storage. Inspect target identity before any destructive test.
5. Review [the release record](release-readiness.md) before publication.
   Keep final release images distinct from package and source updates.

## Maintain independently

- Keep the minimal system and full-i3 bootable. Test native package provenance,
  dependency closure, configuration preservation and rollback with every base change.
- Track installed WSL separately from physical USB results. Keep build data on
  the active SSD and recovery media offline when practical.
- Test [the interactive PDF](ooonana-pdf-os.md) in Chromium after changes to
  its guest or input bridge. Its RISC-V system has a separate release cycle.
- Keep model downloads optional. Cloud quota, live inference and any OpenVINO
  overhaul need separate acceptance. Do not infer those results from UI tests.
