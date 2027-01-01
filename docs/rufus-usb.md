# Prepare a USB drive

Use an x86-64 computer and a USB drive you can erase. Back up files and
any persistence store **before** flashing. Unplug unrelated removable drives
to make selection easier. The flashing tool overwrites the selected device.

## Download and verify

**Already built locally?** Use the ISO and checksum in `release-current` only
after `OOONANA_REBUILD_COMPLETE`. Skip the download and join steps.
[Build and recovery](build-storage.md) explains how to finish a checkpoint.

For the [published 0.10.12.1 candidate](https://github.com/Ooonana/Ooonana-OS/releases/tag/candidate-iso-0.10.12.1),
download both `.part.00` and `.part.01` plus `ooonana-full-i3.iso.sha256`
into a new empty directory. The 0.10.12.8 build has a different checksum.
In PowerShell, from the download directory, join the parts in order.

```powershell
if (Test-Path -LiteralPath '.\ooonana-full-i3.iso') { throw 'Choose an empty output folder.' }
cmd.exe /d /c 'copy /b ooonana-full-i3.iso.part.00+ooonana-full-i3.iso.part.01 ooonana-full-i3.iso'
if ($LASTEXITCODE -ne 0) { throw 'Joining the two parts failed.' }
```

For either route, run this check in the folder containing the ISO and
its own checksum. Stop if the checksum is missing or different.

```powershell
$expected = ((Get-Content -LiteralPath '.\ooonana-full-i3.iso.sha256' -Raw -ErrorAction Stop).Trim() -split '\s+')[0]
$actual = (Get-FileHash -LiteralPath '.\ooonana-full-i3.iso' -Algorithm SHA256 -ErrorAction Stop).Hash
if ($expected -notmatch '^[a-f0-9]{64}$' -or $actual -ne $expected) { throw 'ISO checksum mismatch' }
'ISO checksum verified'
```

## Flash and boot

1. In Rufus, match the target USB by model and capacity. Select the complete
   `ooonana-full-i3.iso`. Check that no files you need remain on the device.
2. Prefer **ISO Image mode** and keep the volume label `OOONANAUSB`. Use
   writable FAT32 for first-boot file setup. DD mode is a fallback and needs
   a separate ext4 partition for persistence.
3. Boot the USB via the firmware boot menu. The image has BIOS and UEFI
   paths. Secure Boot support is unverified. Check the [hardware checklist](hardware-regression-checklist.md)
   before treating a new image as tested.

| GRUB choice | What happens |
| --- | --- |
| Live | A temporary session uses RAM if no verified storage exists. With existing storage it uses a separate scratch overlay cleared on the next normal boot. |
| Persistent USB | Files, settings, packages and pairings live in a saved overlay on the boot USB. |
| Install or safe graphics install | The installer can change the selected destination disk. Check the full target path and preview before confirming. |

## Create persistent storage

On a writable FAT32 or ext4 ISO-mode USB, select **Persistent USB**. If
no store exists, check the device, choose the size in MiB and type `CREATE`
exactly. The minimum is 256 MiB. Setup reserves 256 MiB outside the file
and limits FAT32 files to 4095 MiB. It creates `ooonana-persistence.ext4`
on that USB. You do not need a separate partition for this path.

Keep the USB connected and the computer powered on until **Storage ready**
appears. The byte count marks the end of allocation. Formatting, verification
and flushing writes can take several more minutes.

For the partition alternative, use an existing suitable ext4 partition
labeled `OOONANA_PERSIST` on the same USB. Keep only one storage method.
Ambiguous identity, a mismatched base or inaccessible storage needs
[offline recovery](persistent-usb-safety.md). Never format a saved store
as a troubleshooting step.

Check `ooonana-persistence status`, save a small file, shut down cleanly
and boot the same menu choice again. Persistent writes happen during use.
Normal Live never creates a store and cannot be used as a secure erase.

## If Live opens a root console

At `root@ooonana`, check the boot attempt before starting X again. Each
new X server rotates the previous log to `/var/log/Xorg.0.log.old`.

```sh
test ! -f /run/ooonana/desktop.log || tail -n 30 /run/ooonana/desktop.log
tail -n 30 /var/log/Xorg.0.log
start-ooonana-i3 --user ooonana
```

The launcher starts X, switches to the live user and creates a desktop
D-Bus session. On 0.10.12.8, plain `startx` can open a root terminal.
If you started i3 there, save your work, run `i3-msg exit` in a terminal
inside that session and exit the original X terminal to return to the
console. Starting i3 directly skips the session setup.

The original 0.10.12.8 image lacks the desktop boot log. Its `ooonana doctor`
checks for apt and systemd even though the live image uses BusyBox init and
the Ooonana package manager. Run `ooonana-service-status` to check system
services. A console outside the graphical session can have no session bus
even when NetworkManager is working.

## Inspect a finished image in Ubuntu

```bash
bash scripts/verify-rufus-iso.sh \
  --iso /mnt/c/Ooonana/ooonana-os/release-current/ooonana-full-i3.iso \
  --edition full-i3
```

`OOONANA_RUFUS_ISO_OK` confirms the image layout. Firmware boot and device
behavior require separate checks.
