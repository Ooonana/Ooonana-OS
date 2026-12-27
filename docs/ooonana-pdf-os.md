# Ooonana OS PDF

[Download the interactive PDF](ooonana.pdf) and open the local file in
Chromium's built-in viewer. GitHub's preview cannot run the guest.
The [field guide](ooonana-guide.pdf) is a printable manual and
[the 0.5 lite edition](ooonana-lite.pdf) is retained for comparison.
The PDF guest has its own version and kernel. Changing x86-64 ISO storage
does not rebuild or update the embedded RISC-V system.

## Try the tour and shell

Open `docs/ooonana.pdf` in Chromium. The first page is an interactive tour.
Choose **Open Duck Desk** to feed Pip, **Switch workspace** to visit the
Workshop, or **Boot live Linux** to start the RISC-V shell. **Tour workspace**
returns to the tour. Reopen the PDF to reset both pages.

Current 0.6 build is based on [ading2210/linuxpdf](https://github.com/ading2210/linuxpdf):

- PDF JavaScript runs TinyEMU.
- TinyEMU boots a RISC-V Linux kernel.
- The PDF exposes a real 80x30 serial terminal plus on-page keyboard controls.
- Boot uses bounded VM batches; elapsed time stays live after kernel logs too.
- Chromium PDF viewer is the main target.
- Native RISC-V64 Linux 6.18.37 and static BusyBox 1.37.0 provide the shell and candidate package manager.
- The native guest boots from one RAM archive with a single copy of the shell and built-in package metadata. Its writable session uses bounded tmpfs.
- Boot console prints `OOONANA_PDF_BOOT_OK` after Ooonana init starts.
- Opaque graphite cards, orange monospaced terminal, rounded keyboard controls and a blank command input with Run / Enter; redundant input hints removed.
- The upstream one-second input-reset interval is removed from embedded JavaScript, not merely the initial widget appearance. Input remains editable without periodic replacement.
- Wait for the `ooonana#` prompt, then type in the command field. Enter at the caret submits, clears the field, and returns typing focus.
- With text selected, use **Run / Enter** or collapse the selection before pressing Enter. PDFium reports Return and deletion with selected text through the same keystroke fields. [PDFium native edit handling](https://pdfium.googlesource.com/pdfium/+/refs/heads/main/fpdfsdk/pwl/cpwl_edit.cpp).
- Native deletion, tail replacement, and middle-selection edits reach the guest. Virtual Backspace removes the last character from the command field and sends one DEL byte after the field's edit is committed.
- Boot status follows guest output through RAM setup and shell launch. The
  same status field gives a retry instruction if the guest fails or goes quiet.
- Full boot logs and fixed 80x30 terminal geometry keep status readable.

Ooonana cannot embed the x86_64 QEMU kernel directly. The current main PDF
uses its separately built native RISC-V64 kernel/rootfs. The builder also
retains the upstream 32-bit runtime as a fallback when no native runtime is supplied.

The PDF remains a minimal RISC-V terminal edition, not the x86_64 i3 desktop.
Native GTK panels, cursor theme, and OpenVINO models are not supported inside
the PDF emulator. `docs/ooonana-lite.pdf` remains the older 0.5 lite build until
separately rebuilt.

Native build (preferred):

```bash
bash scripts/build-native-pdf-runtime.sh --source VERIFIED_LINUX_6_18_37_TREE
# Use the fresh runtime path printed by the previous command:
bash scripts/build-ooonana-pdf-os.sh --native-runtime BUILT_RUNTIME --out docs/ooonana.pdf
node scripts/test-ooonana-pdf-vm.js /var/tmp/ooonana-os/linuxpdf/linuxpdf/out/compiled.js 240000
```

For payload-only changes, reuse verified binaries without rebuilding Linux/BusyBox:

```bash
bash scripts/build-native-pdf-runtime.sh --reuse-runtime EXISTING_VERIFIED_RUNTIME
# Embed the newly printed runtime, not the original:
bash scripts/build-ooonana-pdf-os.sh --native-runtime NEW_RUNTIME --out docs/ooonana.pdf
```

Reuse verifies manifest-covered kernel/config/BusyBox hashes, architecture/version
and standalone/nofork options, then creates a fresh applet-only root and injects
current PDF files. It never copies prior desktop/custom data or edits the original.
The native PDF packer uses `cpio` and creates the console device in a private
staging directory. The embedded repository contains base metadata. An explicitly
configured PDF source stays available when repacking a runtime.
The default work directory stays outside Git at `/var/tmp/ooonana-os`; set
`OOONANA_PDF_WORK_DIR` for a different emulator build location. Omitting
`--native-runtime` selects the older upstream RISC-V32 fallback, not the native build.

Docs-only guide:

```bash
python3 scripts/generate-ooonana-pdf.py
```

That writes `docs/ooonana-guide.pdf`.

## Status

- Native Linux/BusyBox build manifests, JavaScript VM boot/input/version/package-sync tests and static form/render checks are included. Real Chromium results are recorded below.
- PDF payload carries only portable CLI/comparator/help/logo, base metadata, source configs and public trust keys. Desktop GTK/Python/icons/wallpapers/installer/WSL extras and unsupported AI/dev/GUI bundles are excluded. Base indexes/checksums are rebuilt consistently; real package checksum/signature verification is unchanged.
- Real CLI backend, help, trust/source inputs and BusyBox shell enter bounded tmpfs through one deterministic seed archive, avoiding per-file runtime 9p opens/copies. Early console handoff reports mount/seed/session stages. Package backend bytes and verification stay unchanged. Dirty terminal rows paint at most 20 Hz with cached widget references; VM batches have a 12 ms deadline and 32-call cap. Loader diagnostics no longer update invisible form fields.
- All 116 canonical widgets were reopened with matching values/appearances/actions; the final static layout was inspected. PDF size fell about 7%; payload root about 35%.
- Regression checks now run the embedded script beyond its old one-second reset deadline and exercise both native and virtual Backspace through guest shell commands. Fixture checks cover tail replacement, middle selection positioning and Delete past end.
- Add release artifact upload for `ooonana.pdf`.

Runtime checks:

```sh
OOONANA_PDF_BOOT_ONLY=1 node scripts/test-ooonana-pdf-vm.js /var/tmp/ooonana-os/linuxpdf/linuxpdf/out/compiled.js 90000
node scripts/test-ooonana-pdf-vm.js /var/tmp/ooonana-os/linuxpdf/linuxpdf/out/compiled.js 240000
OOONANA_PDF_BENCHMARK=1 node scripts/test-ooonana-pdf-vm.js /var/tmp/ooonana-os/linuxpdf/linuxpdf/out/compiled.js 240000
```

October 5 host Node VM measurements (not browser timings):

| Command | Before | Minimal runtime |
| --- | ---: | ---: |
| `ooonana` | 35.9 s / 968 terminal writes | 2.4 s / 11 writes |
| `ooonana help packages` | 51.8 s | 3.0 s |
| `ooonana version` | 2.3 s | 2.3 s |
| `ooonana list` | exceeded 240 s | 63.4 s |
| `ooonana update` | prior native boot/input/sync suite passed | 51.1 s command |

October 8 follow-up: the previous shipped PDF reached a prompt after about 170 seconds on a slow host; first serial output froze its displayed boot row, so quiet init looked stalled. Rebuilt PDF removes that obsolete row and keeps elapsed/status updates alive until userspace readiness. Actual shipped page-open code (not only cached compiled JS) passed boot, stable input, native/virtual Backspace, middle editing, version and package sync in 207 seconds under concurrent QA load. A genuine 500,000 interpreted-instruction/second cap reached the prompt in 83 seconds. Timings are host Node VM measurements, not browser guarantees.

Earlier shipped-code benchmark under QA load: bare command 5.070s, topic help 6.457s, version 4.201s, list 129.932s, sync 86.228s. PDF grew to about 6.9 MiB because the seed archive duplicates shell/metadata bytes for faster sequential startup.

Latest October 8 optimization removes AWK processes used only to split checksum fields and lists cold builtin packages through one private verified metadata/index snapshot. It preserves signature/checksum/version refusal, missing-checksum rejection, explicit embedded-key trust policy and normal external-source precedence. Snapshot bytes, not separately reread originals, are sourced. Source fixtures cover corruption, CRLF sums, signed/unsigned policy and cleanup. Latest measured Node list 45.371s, sync 56.699s, bare command 2.406s, help 3.308s, version 2.198s; host load differs, so these are observations rather than speed guarantees. After the final stricter checksum-entry guard, rebuilt actual shipped script passed boot/stable input/native/virtual Backspace/middle edit/version/sync in 107s. All 116 fields and final rendered layout checked. Chromium interaction was still pending at that checkpoint.

The harness now reads page-open JavaScript and canonical fields from the actual PDF. Optional QA observation/rate hooks capture lexical bindings inside its try/catch wrapper, not merely Annex-B global aliases; a fixture verifies both paths. These hooks are injected only in the Node test context, never into the delivered PDF. `scripts/inspect-pdf-runtime.py` requires `pypdf`; select Python through `OOONANA_PDF_PYTHON`, or pipe its JSON output into the harness using `-`. Native probe requires both boot marker and prompt; panic/timeout fails and its owned child is always reaped.

Final cache hardening uses one private random directory per package invocation, inherited by subshells and removed by parent cleanup. It neither follows nor removes pre-created PID symlinks and refuses allocation failure. Allocation occurs after privilege handoff, avoiding `exec` leaks; bare help/version do not allocate. Current PDF embeds this guard too. Earlier timing observations above precede this last hardening change.

That guard exposed real guest `mktemp` failure on `0xc01027f3` (`rdtime`). TinyEMU did not implement `time/timeh` and discarded the time-enable counter bit. Builder now applies an idempotent architectural CSR patch: existing CLINT clock callback, machine plus supervisor permission gates, RV32 high word and RV64 high-word refusal. It neither substitutes instruction count for time nor bypasses kernel randomness. Compiled permission/width tests passed; final actual PDF boot/input/Backspace/middle edit/version/sync passed in 87s and was rendered/inspected again. Native kernel/BusyBox binaries remained hash-verified originals. Harness now rejects illegal guest instructions/cache-creation failure immediately. [RISC-V counter access specification](https://docs.riscv.org/reference/isa/priv/supervisor.html).

Actual package sync passes, but package operations still cost much more than simple
help/version. Browser field IPC and machine speed can change latency; measure the
user's Chromium viewer separately before claiming the two-minute issue resolved.

Native configuration includes legacy SBI console, PLIC, virtio/9p, 100 Hz tick and ISA fallback. Runtime uses `hvc1` when available for keyboard input. Slow RV64 JavaScript otherwise starves CPU progress with timer interrupts, so only the Emscripten RV64 emulator clock is scaled down 16x. Guest wall clock is therefore slower than real time; native host TinyEMU and RV32 timer rates are unchanged. New architectural time CSR reads follow whichever clock the machine actually uses. Init injection unlinks the BusyBox init symlink before replacing it, preserving the BusyBox executable.

Native runtime resolves SHMEM/tmpfs and sysctl dependencies. Temporary mounts use bounded RAM-backed tmpfs; BusyBox standalone/nofork avoids repeated applet ELF loading. `--reuse-runtime` verifies the existing binary manifest and every current fragment option rather than rebuilding kernels for PDF-only changes. New builds and `--reuse-kernel` use the same configuration gate: missing required features, enabled forbidden features and duplicate options refuse. The fragment records dependency-selected `RISCV_ALTERNATIVE=y` and `DEBUG_KERNEL=y`; these are architecture/menu requirements, not newly enabled debug instrumentation. Static PDF form/render checks are separate from runtime execution.

## Chromium viewer check — December 2, 2026

- Headless Chrome 158.0.8127.37 on Windows showed the `ooonana#` prompt after 150 seconds in the final run.
- Physical Backspace corrected `ooonana --versiox` to `ooonana --version`. Physical Enter ran it, cleared the field, and returned typing focus. The first frame showing `ooonana 0.10.0` was captured 5.3 seconds after Enter.
- Virtual Backspace immediately updated the field from `echo KEYPASSx` to `echo KEYPASS`. Delete at the end and Backspace at the beginning preserved the draft. After refocusing the field, physical Enter produced `KEYPASS` in the guest.
- Clicking **Run / Enter** returned the next `echo` result within 0.8 seconds.

The rebuilt PDF reused the verified Linux 6.18.37 guest payload. Comparison
confirmed identical page content, form field names and order, and embedded
runtime outside the command input handlers.

Chrome smoke:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/test-ooonana-pdf-chrome.ps1
```

The screenshot output is `docs/ooonana-pdf-chrome-smoke.png`. This helper captures the viewer. Keyboard and command latency checks need input in the running PDF.

## RAM boot measurements — December 3, 2026

The PDF shrank from 7.26 MB to 5.56 MB. In a controlled Node test with the
same verified kernel and BusyBox, loading a single RAM archive cut time to the
prompt from 177 to 128 seconds. Host load affects Chromium timing.

In a fresh native session, `ooonana list` verifies the embedded checksums
and reads the built-in catalog in place. Configured or refreshed repositories
use the regular package backend. The PDF installs its public index and
checksums as root-owned, guest-readable files.

The final PDF reached the prompt in 227 seconds in Windows Chrome
158.0.8127.37. Physical Enter and Backspace, virtual Backspace, and the
**Run / Enter** button passed. Version output took 9.5 seconds and the
built-in list took 20 seconds. The pre-fix list exceeded the 190-second timeout.
