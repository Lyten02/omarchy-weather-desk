#!/usr/bin/env bash
# Remove Weather Desk for the current user. Only paths Weather Desk created are removed; anything
# else found at those paths is reported and left alone. Your wallpaper is never touched.
#
#   ./uninstall.sh [--purge]
#
# --purge  also delete Weather Desk's own settings and cache (location.conf, override.json, state.json)
# Environment for tests: SYSTEMCTL (default "systemctl").
set -euo pipefail

main() {
  local src purge=0
  src=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
  # shellcheck source=lib/paths.sh
  . "$src/lib/paths.sh"

  while (($#)); do
    case $1 in
      --purge) purge=1; shift ;;
      -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; return 0 ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
  done

  local have_systemd=0
  if command -v "$SYSTEMCTL" >/dev/null && "$SYSTEMCTL" --user show-environment >/dev/null 2>&1; then
    have_systemd=1
  fi
  if ((have_systemd)) && is_ours "$UNIT"; then
    "$SYSTEMCTL" --user disable --now weather-desk.service >/dev/null 2>&1 || true
  fi

  local p kept=()
  for p in "${BIN_LINKS[@]}" "${DESKTOPS[@]}" "$UNIT"; do
    if [[ -e $p || -L $p ]]; then
      if is_ours "$p"; then rm -f "$p"; else kept+=("$p"); fi
    fi
  done
  if [[ -e $APP || -L $APP ]]; then
    if is_our_app "$APP"; then rm -rf "$APP"; else kept+=("$APP"); fi
  fi

  if ((purge)); then
    rm -f "$CONF_DIR/location.conf" "$CONF_DIR/override.json" "$CONF_DIR"/.override.json.*.tmp \
          "$CACHE_DIR/state.json" "$CACHE_DIR/state.tmp"
    rmdir "$CONF_DIR" "$CACHE_DIR" 2>/dev/null || true
  fi

  ((have_systemd)) && "$SYSTEMCTL" --user daemon-reload || true
  command -v update-desktop-database >/dev/null && update-desktop-database -q "$APPS_DIR" 2>/dev/null || true

  if ((${#kept[@]})); then
    printf 'weather-desk: left alone (not created by Weather Desk):\n' >&2
    printf '  %s\n' "${kept[@]}" >&2
  fi
  echo "Weather Desk removed."
  ((purge)) || echo "Settings kept in $CONF_DIR (use --purge to delete them)."
}

main "$@"
exit
