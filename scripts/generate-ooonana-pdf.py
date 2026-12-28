#!/usr/bin/env python3
"""Generate docs/ooonana-guide.pdf without external PDF packages."""

from __future__ import annotations

import argparse
import textwrap
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "ooonana-guide.pdf"
def wrap_line(line: str, width: int = 82) -> list[str]:
    if line.startswith(("# ", "$ ")):
        return [line]
    return textwrap.wrap(line, width=width, break_on_hyphens=False) or [""]


def pdf_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


HEADINGS = {
    "Download the right image", "Live or persistent?", "First persistent boot",
    "Installer", "First boot", "WSL", "Desktop and hardware", "AI",
    "Package install", "Cloud repo", "If an upgrade stops", "Bootable PDF",
    "Persistence maintenance", "Prepare the SSD", "Verify a checkpoint",
    "Check the result", "Earlier test evidence",
}


def page_stream(lines: list[str], page: int = 1, count: int = 1) -> str:
    ink = "0.09 0.12 0.16"
    slate = "0.26 0.32 0.39"
    amber = "1 0.69 0.09"
    body = []

    def text(x: int, y: int, value: str, size: int, font: str, color: str) -> None:
        body.append(f"BT /{font} {size} Tf {color} rg {x} {y} Td ({pdf_escape(value)}) Tj ET")

    body.append(f"{ink} rg 0 738 612 54 re f")
    body.append(f"{amber} rg 49 758 10 10 re f")
    text(70, 759, "OOONANA OS    /    FIELD GUIDE", 10, "F2", "1 1 1")
    text(422, 759, "0.10.12.8  CANDIDATE", 11, "F1", amber)
    text(49, 686, lines[0].removeprefix("# "), 25, "F2", ink)
    body.append(f"{amber} rg 49 665 42 3 re f")
    y = 646
    for index, line in enumerate(lines[1:], 1):
        if line in HEADINGS:
            y -= 10
            text(49, y, line, 15, "F2", ink)
            y -= 22
        elif line.startswith("$ "):
            if not lines[index - 1].startswith("$ "):
                y -= 7
            code = line[2:]
            if len(code) > 74:
                raise ValueError(f"Command exceeds page width: {code}")
            body.append(f"0.94 0.95 0.96 rg 49 {y-7} 514 23 re f")
            body.append(f"{amber} rg 49 {y-7} 3 23 re f")
            text(60, y, code, 11, "F1", ink)
            y -= 23
        elif line:
            text(49, y, line, 12, "F3", slate)
            y -= 17
        else:
            y -= 10
    if y < 53:
        raise ValueError(f"Page {page} overlaps the footer")
    body.append("0.82 0.85 0.88 rg 49 54 514 1 re f")
    text(49, 32, "Ooonana OS    /    28 December 2026", 10, "F3", slate)
    text(508, 32, f"{page:02} / {count:02}", 11, "F1", ink)
    return "\n".join(body)


def paginate(lines: list[str], per_page: int = 48) -> list[list[str]]:
    pages: list[list[str]] = []
    current: list[str] = []
    section = ""
    headings = HEADINGS
    for line in lines:
        if line.startswith("# "):
            if current:
                pages.append(current)
            current = [line]
            section = ""
            continue
        if not line and (not current or len(current) >= per_page):
            continue  # A separator alone must not create an empty continued section.
        if line in headings and len(current) > per_page - 4:
            pages.append(current)
            current = []
        block = wrap_line(line)
        if len(current) + len(block) > per_page:
            pages.append(current)
            current = [section + " (continued)", ""] if section and line not in headings else []
        if line in headings:
            section = line
        current.extend(block)
    if current:
        pages.append(current)
    return pages


def build_lines() -> list[str]:
    return [
        "# Ooonana OS 0.10.12.8 field guide",
        "Start here to try the desktop, keep changes on a USB drive or install Ooonana. "
        "The full-i3 edition runs on x86-64 computers. The PDF tour runs separately.",
        "",
        "Download the right image",
        "The published USB candidate is 0.10.12.1. Join parts 00 and 01 in that order "
        "and check the complete ISO against its own SHA-256 file. See docs/rufus-usb.md. "
        "The local 0.10.12.8 ISO passed automated BIOS and UEFI boots. Hardware tests remain.",
        "",
        "Back up the USB before flashing. Match its model and capacity in Rufus. "
        "Choose ISO Image mode and keep the OOONANAUSB label for file-based storage.",
        "",
        "Live or persistent?",
        "Live discards session changes. It uses RAM or a temporary area on an existing "
        "verified USB store. That area clears on the next normal boot. Save work elsewhere.",
        "",
        "Persistent USB reopens the saved session on the same stick. Files, settings, "
        "packages and pairings are written during use. Shut down before unplugging.",
        "",
        "First persistent boot",
        "On a writable FAT32 or ext4 stick, choose Persistent USB. Review the target and "
        "size, then type CREATE to make ooonana-persistence.ext4. FAT32 allows 256 to "
        "4095 MiB subject to free space. Leave at least 256 MiB free outside the file.",
        "",
        "Use only one store. A separate OOONANA_PERSIST partition is an alternative. "
        "If identity checks fail, stop and read docs/persistent-usb-safety.md.",
        "# Your first session",
        "The installed system, Live USB and WSL have different startup paths. Record the "
        "mode and Core version before troubleshooting.",
        "",
        "Installer",
        "Use Live to try the desktop before installing. For a disk install, check the full "
        "device path, capacity, partition plan and swap choice in the preview. Back up the "
        "target. Choose your own account and password before authorizing disk writes.",
        "",
        "First boot",
        "The live account uses ooonana for both username and password. On installed "
        "systems use the account created during installation. Choose Glass, Graphite or "
        "Paper in Settings. Files can set the wallpaper and lock image independently.",
        "",
        "WSL",
        "In PowerShell, check the registered name and open the installed nested desktop.",
        "$ wsl.exe -d Ooonana --exec ooonana version",
        "$ wsl.exe -d Ooonana --exec /usr/local/bin/start-ooonana-i3 --nested",
        "",
        "If the display, session bus or i3 fails, check the startup panel and use Retry "
        "desktop. The Windows host supplies the WSL kernel. USB boot requires its own test.",
        "",
        "Desktop and hardware",
        "Use the dock to select a window and the panel to open system controls. Check "
        "Settings and Task Manager before changing services. Compressed swap uses RAM.",
        "",
        "AI",
        "Run ooonana ai status first. Keep credentials private. If you see insufficient_memory, "
        "try a smaller model or shorter context. A cloud provider requires its own access.",
        "# Updates and recovery",
        "Use the Ooonana terminal for package operations. To keep upgrades on a USB, "
        "start in Persistent USB mode. Normal Live discards changes at reboot.",
        "",
        "Package install",
        "Refresh metadata and preview the proposed changes before installing anything.",
        "$ ooonana update",
        "$ ooonana upgrade --dry-run",
        "$ ooonana upgrade",
        "",
        "Check the plan before answering Continue? [y/N]. For Core only, use ooonana "
        "upgrade ooonana-core. Restart the desktop after panel or compositor updates.",
        "",
        "Cloud repo",
        "Check ooonana sources and ooonana repo doctor. The direct cloud repository is "
        "https://ooonana.gitlab.io/ooonana-repo. A failed refresh can leave cached "
        "metadata. Resolve warnings before relying on an empty plan.",
        "",
        "If an upgrade stops",
        "Read the error before retrying. For an interrupted transaction, ooonana recover "
        "uses its recorded checkpoint. Keep custom configuration and review any new "
        ".ooonana-new files. See docs/backend-update-policy.md for recovery limits.",
        "",
        "Persistence maintenance",
        "Check ooonana-persistence status. Back up saved data offline before replacing "
        "an image. Boot files, the USB kernel and GRUB require fresh media.",
        "",
        "Bootable PDF",
        "Open docs/ooonana.pdf in Chromium. Choose Boot live Linux and wait for ooonana#. "
        "Type ooonana --version and press Run / Enter. Reopening resets the guest.",
        "# Verify a local ISO",
        "The 0.10.12.8 build finished. Skip to the checksum for that ISO. Only resume a "
        "build that stopped before verification. See docs/build-storage.md for setup.",
        "",
        "Prepare the SSD",
        "Keep the checkout separate from build data on C:. Ubuntu WSL supplies the tools. "
        "Keep the sparse ext4 file and its identity together. Preserve the recovery copy.",
        "",
        "Verify a checkpoint",
        "Run the preflight first. Continue only after OOONANA_RELEASE_PREFLIGHT_OK.",
        r"$ Set-Location 'C:\Ooonana\ooonana-os'",
        r"$ .\Build-ISO.ps1 --resume-after-iso --preflight-only",
        "",
        "This command tests existing media and promotes the result locally on success.",
        r"$ .\Build-ISO.ps1 --resume-after-iso",
        "",
        "Check the result",
        "Look for service checks, BIOS and UEFI boot passes and OOONANA_REBUILD_COMPLETE. "
        "Only then verify the output from Ubuntu. If any step fails, keep the log and stage.",
        "$ cd /mnt/c/Ooonana/ooonana-os/release-current",
        "$ sha256sum -c ooonana-full-i3.iso.sha256",
        "",
        "Earlier test evidence",
        "Earlier private runs covered checksum installation/reinstallation and recovery. "
        "Disposable nonroot Flatpak install/update and picker journeys passed on earlier "
        "fixtures. Those results cannot certify the new media or physical devices.",
        "",
        "Record the hash and firmware mode in the hardware checklist. "
        "See docs/release-readiness.md before publishing any release.",
    ]


def write_pdf(pages: list[list[str]], out: Path) -> None:
    objects: list[str] = ["", "", "<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold >>",
                          "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>",
                          "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>"]
    page_ids: list[int] = []
    for number, lines in enumerate(pages, 1):
        stream = page_stream(lines, number, len(pages))
        content_id = len(objects) + 1
        objects.append(f"<< /Length {len(stream.encode('latin-1', 'replace'))} >>\nstream\n{stream}\nendstream")
        page_id = len(objects) + 1
        objects.append(
            f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
            f"/Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R >> >> /Contents {content_id} 0 R >>"
        )
        page_ids.append(page_id)

    kids = " ".join(f"{page_id} 0 R" for page_id in page_ids)
    objects[0] = "<< /Type /Catalog /Pages 2 0 R >>"
    objects[1] = f"<< /Type /Pages /Kids [{kids}] /Count {len(page_ids)} >>"

    out.parent.mkdir(parents=True, exist_ok=True)
    data = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
    offsets = [0]
    for index, obj in enumerate(objects, start=1):
        offsets.append(len(data))
        data.extend(f"{index} 0 obj\n".encode("ascii"))
        data.extend(obj.encode("latin-1", "replace"))
        data.extend(b"\nendobj\n")
    xref_at = len(data)
    data.extend(f"xref\n0 {len(objects) + 1}\n".encode("ascii"))
    data.extend(b"0000000000 65535 f \n")
    for offset in offsets[1:]:
        data.extend(f"{offset:010d} 00000 n \n".encode("ascii"))
    data.extend(
        f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref_at}\n%%EOF\n".encode("ascii")
    )
    out.write_bytes(data)


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate the Ooonana OS field guide PDF")
    parser.add_argument("--output", type=Path, default=OUT)
    args = parser.parse_args()

    output = args.output.expanduser().resolve()
    write_pdf(paginate(build_lines()), output)
    print(output)


if __name__ == "__main__":
    main()
