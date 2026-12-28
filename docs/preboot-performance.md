# Core 0.10.12.8 · Before the first USB boot

December 28, 2026

Use the [verified local ISO](release-readiness.md) for the first hardware
baseline. Its signed package still has the original Task Manager and memory
helpers. They matched the installed Ooonana WSL copies before the upgrade.
Core 0.10.12.9 contains the desktop changes measured below.

## What to capture on the USB

Choose ordinary **Live** mode, wait two minutes at the desktop and open one
terminal. Run the following before launching Chromium or applying updates.

```sh
ooonana version
uname -r
ooonana-memory status
ooonana-health --sample 30 --json
```

Photograph the output before restarting. The sample includes CPU activity,
available memory, pressure stalls, disk writes and any recorded boot timings.
Missing counters mean no reading was available. For zram, compare the physical
RAM used with the amount of data it holds. Its logical capacity is a swap limit.
Record the firmware mode, boot choice and connected devices with the result.
Repeat with the same setup if pressure or disk writes are unexpectedly high.

Follow the [hardware checks](hardware-regression-checklist.md) for input,
brightness, network reconnect, suspend and shutdown. Wait for complete power
off before removing the USB.

## Idle samples

| Environment | Scope | Result |
| --- | --- | --- |
| Installed Ooonana WSL, 15 seconds | No desktop, shared WSL kernel | 0.03% CPU busy, about 7.34 GiB available at the end, zero measured memory pressure stalls |
| Ubuntu WSL, private Xvfb display, 36 seconds after warmup | i3, dock and window controls only | No measurable CPU ticks for i3 or the dock, about 0.03% of one core for controls. Combined final proportional memory about 115 MiB. |

The display sample excludes the panel, compositor, login services and other
applications. WSL has its own kernel and memory limits. Neither measurement
predicts the full USB desktop footprint. The tests left swap and zram policy
unchanged.

## Core 0.10.12.9 compared with the ISO

The GTK comparison loaded the old and updated Task Manager in the same
isolated session. Both used sorted 500-row tables. Each case alternated the
order of the two implementations, discarded four warmups and took the median
of 20 runs. These times cover updating the process model only. They exclude
reading live processes, rendering and startup.

| Rows with changed CPU readings | 0.10.12.8 | 0.10.12.9 |
| --- | ---: | ---: |
| 0 | 20.62 ms | 0.54 ms |
| 25 | 23.40 ms | 1.17 ms |
| 500 | 162.23 ms | 14.01 ms |

The new code reuses rows by PID and process start time. A changed row sends
one GTK update for the changed columns. After 11 and 51 complete replacements
the test process held 52,380 KiB of private memory at both checkpoints.
Removing all processes emptied the cache. This short check cannot establish
long-term memory use.

The memory command now reads one consistent snapshot. In an isolated BusyBox
fixture with a fixed memory file and no zram device, median status time fell
from 15.44 to 6.71 ms, and the panel's short query from 3.37 to 2.91 ms.
Each measurement used 30 timed runs after six warmups. Actual machine timings
will vary.

Additional checks cover incomplete zram counters, missing RAM readings, CPU
counter resets, device attachment and removal, and reusing a disk name with
a different kernel sequence number. These fixes affect reporting. They do
not change storage contents, drive mounting, zram allocation or kernel policy.

## Desktop verification

At 720 by 540 with 125% text, the original layout showed about one complete
process row. A launch without session variables also let the window cross the
top edge. The updated view uses the page selector in place of duplicate
headings and keeps the search and actions together when space permits.
The X11 fallback now detects i3 when desktop variables are absent.

The private GTK tests passed on that display in Glass, Graphite and Paper.
They also passed at 1366 by 768 with normal and 150% text. A separate i3
test launched the local app using Ctrl+Shift+Esc and the build wrapper with
its path redirected to the checkout. It filtered 192 real, disposable workers,
copied the selected details, cancelled one termination and stopped only the
confirmed worker in an isolated process namespace.

## Repository and media

The release verifier now reads each package record once and parses the same
bytes used for its checksum. The signed checksum list, index and build manifest
also use a single snapshot each. A regression fixture counts opens. The revised
verifier accepted the existing signed generation on both Windows and Ubuntu
WSL with native component checks enabled. It found 737 packages and 633
dependency nodes. An independent digest pass matched all 1,468 listed files.

The build-host change has no effect on an already flashed USB.
Use [the upgrade instructions](backend-update-policy.md) to install the
desktop changes. Keep measurements for each revision separate.
