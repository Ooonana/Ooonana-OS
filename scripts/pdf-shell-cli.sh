#!/bin/sh
# PDF-only command entry point.
set -eu
version='@CORE_VERSION@'

list_pdf_builtin() (
  [ -f /etc/ooonana/pdf-initramfs ] &&
    [ "${OOONANA_ROOT:-}" = /run/ooonana/session ] &&
    [ "${OOONANA_REPO_DIR:-}" = /usr/lib/ooonana/repo ] &&
    [ "${OOONANA_CACHE_DIR:-}" = /run/ooonana/cache ] &&
    [ "${OOONANA_STATE_DIR:-}" = /run/ooonana/state ] &&
    [ "${OOONANA_SOURCES_DIR:-}" = /run/ooonana/sources.d ] &&
    [ "${OOONANA_REQUIRE_SIGNED_REPOS:-0}" = 0 ] &&
    [ -z "${OOONANA_BUILTIN_REPO_KEY:-}" ] &&
    [ ! -f "$OOONANA_CACHE_DIR/index.tsv" ] || return 1
  for source in "$OOONANA_SOURCES_DIR/"*.repo; do
    [ ! -f "$source" ] || return 1
  done

  # Verify the exact built-in catalog before reading it in place.
  cd "$OOONANA_REPO_DIR" || return 1
  [ ! -e SHA256SUMS.sig ] || return 1
  set -- ./*.pkg
  [ "$#" -eq 1 ] && [ "$1" = ./base.pkg ] || return 1
  sums="$(sha256sum SHA256SUMS 2>/dev/null)" || return 1
  [ "${sums%% *}" = '@PDF_REPO_SUMS@' ] || return 1
  sha256sum -c SHA256SUMS >/dev/null 2>&1 || return 1

  IFS="$(printf '\t')" read -r id release kind summary rest <index.tsv || return 1
  [ "$id" = base ] && [ -n "$release" ] && [ -n "$summary" ] || return 1
  state=available
  [ ! -f "$OOONANA_STATE_DIR/installed/base.pkg" ] || state=installed
  printf '%-14s %-8s %-10s %s\n' "$id" "$release" "$state" "$summary"
)

case "${1:-}" in
  version|--version|-v) printf 'ooonana %s\n' "$version"; exit 0 ;;
  list) if [ "$#" -eq 1 ] && list_pdf_builtin; then exit 0; fi ;;
  ''|help|usage|--help|-h)
    case "${2:-}" in
      '')
        printf '%s\n' "ooonana $version | PDF terminal" \
          'Usage: ooonana COMMAND' \
          '  version  me  list  search QUERY  show PACKAGE' \
          '  update  get PACKAGE  verify PACKAGE  check' \
          '  help packages  help repo  ai status'
        exit 0 ;;
      packages|get|install|upgrade|remove|repo|ai)
        topic="${2:-}"
        [ "$topic" != install ] || topic=get
        help_file="/run/ooonana/help/$topic"
        [ -f "$help_file" ] || help_file="/usr/share/ooonana/pdf-help/$topic"
        if [ -f "$help_file" ]; then cat "$help_file"; exit 0; fi ;;
    esac ;;
esac
backend=/run/ooonana/usr/bin/ooonana-pkg
[ -f "$backend" ] || backend=/usr/bin/ooonana-pkg
if [ -x /run/ooonana/bin/sh ]; then
  exec /run/ooonana/bin/sh "$backend" "$@"
fi
exec /bin/sh "$backend" "$@"
