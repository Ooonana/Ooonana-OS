#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GENERATOR="$ROOT/scripts/generate-ooonana-pdf.py"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
PDF="$tmp/ooonana-guide.pdf"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "missing: $needle"
}

[[ -x "$GENERATOR" ]] || fail "missing executable PDF generator"
python3 -B - "$GENERATOR" <<'PY'
import importlib.util
import sys
spec = importlib.util.spec_from_file_location("guide", sys.argv[1])
guide = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guide)
pages = guide.paginate(["Bootable PDF", *(["body"] * 47), "", "Persistence maintenance", "details"])
assert len(pages) == 2 and pages[1][0] == "Persistence maintenance"
manual = guide.paginate(guide.build_lines())
assert len(manual) == 4
assert all(page[0].startswith("# ") and len(page) <= 48 for page in manual)
PY
python3 "$GENERATOR" --output "$PDF" >/dev/null
[[ -s "$PDF" ]] || fail "missing PDF"
cmp "$PDF" "$ROOT/docs/ooonana-guide.pdf" || fail "checked-in field guide is stale"
head="$(LC_ALL=C head -c 8 "$PDF")"
[[ "$head" == "%PDF-1.4" ]] || fail "bad PDF header"
pdf_text="$(LC_ALL=C strings "$PDF")"
assert_contains "$pdf_text" "Ooonana OS 0.10.12.8 field guide"
assert_contains "$pdf_text" "ooonana.gitlab.io/ooonana-repo"
assert_contains "$pdf_text" "start-ooonana-i3"
assert_contains "$pdf_text" "28 December 2026"
assert_contains "$pdf_text" "The 0.10.12.8 build finished."
assert_contains "$pdf_text" "--resume-after-iso --preflight-only"
assert_contains "$pdf_text" "/mnt/c/Ooonana/ooonana-os/release-current"
assert_contains "$pdf_text" "OOONANA_REBUILD_COMPLETE"
assert_contains "$pdf_text" "checksum installation/reinstallation"
assert_contains "$pdf_text" "/usr/local/bin/start-ooonana-i3"
assert_contains "$pdf_text" "insufficient_memory"
assert_contains "$pdf_text" "Disposable nonroot Flatpak install/update"
assert_contains "$pdf_text" "picker journeys passed"
[[ "$pdf_text" != *"Installed WSL migration stays deferred"* ]] || fail "stale WSL replacement status"
[[ "$pdf_text" != *"held on Chromium sandbox"* ]] || fail "stale Chromium blocker"

printf 'ok ooonana-pdf\n'
