#!/usr/bin/env bash
# Install or update Weather Desk for the current user. No root, no system files, no wallpaper changes.
#
#   ./install.sh [--no-start] [--location LAT,LON]
#
# --no-start          install files only; do not enable/start the user service
# --location LAT,LON  write $XDG_CONFIG_HOME/weather-desk/location.conf (only if it does not exist yet)
#
# Re-running updates an existing Weather Desk install. The install refuses to run, before changing
# anything, when any target path already exists and was not created by Weather Desk.
# Environment for tests/packagers: SYSTEMCTL (default "systemctl").
set -euo pipefail

src=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=lib/paths.sh
. "$src/lib/paths.sh"

start=1 location=""
while (($#)); do
  case $1 in
    --no-start) start=0; shift ;;
    --location) [[ $# -ge 2 ]] || die "--location needs LAT,LON"; location=$2; shift 2 ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "unknown option: $1 (see --help)" ;;
  esac
done

command -v python3 >/dev/null || die "python3 is required"
python3 -c 'import zoneinfo' 2>/dev/null || die "python3 >= 3.9 (zoneinfo) is required"
command -v qs >/dev/null || warn "qs (Quickshell) not found: the layer cannot start until it is installed"
command -v omarchy-menu-select >/dev/null || command -v fuzzel >/dev/null \
  || warn "neither omarchy-menu-select nor fuzzel found: the manual-choice menus will not open"
case $APP in *[[:space:]]*) die "install path contains whitespace: $APP" ;; esac

if [[ -n $location ]]; then
  [[ $location =~ ^(-?[0-9]+(\.[0-9]+)?),(-?[0-9]+(\.[0-9]+)?)$ ]] || die "--location expects LAT,LON, e.g. 52.52,13.40"
  lat=${BASH_REMATCH[1]} lon=${BASH_REMATCH[3]}
  awk -v a="$lat" -v o="$lon" 'BEGIN { exit !(a >= -90 && a <= 90 && o >= -180 && o <= 180) }' \
    || die "--location out of range (latitude -90..90, longitude -180..180)"
fi

# --- collision check: nothing is written until every target is free or ours ---
conflicts=()
if [[ -e $APP || -L $APP ]] && ! is_our_app "$APP"; then conflicts+=("$APP"); fi
for target in "${BIN_LINKS[@]}" "$UNIT" "${DESKTOPS[@]}"; do
  if [[ -e $target || -L $target ]] && ! is_ours "$target"; then conflicts+=("$target"); fi
done
if ((${#conflicts[@]})); then
  printf 'weather-desk: refusing to install, these paths exist and do not belong to Weather Desk:\n' >&2
  printf '  %s\n' "${conflicts[@]}" >&2
  printf 'Move or remove them yourself, then run install.sh again. Nothing was changed.\n' >&2
  exit 1
fi

updating=0
[[ -e $APP/$MARKER ]] && updating=1

# --- app directory: copy, then swap (old copy removed only after the new one is complete) ---
mkdir -p "$(dirname "$APP")"
tmp=$(mktemp -d "$APP.new.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/qml"
cp "$src"/bin/weather-desk-state "$src"/bin/weather-desk-menu "$tmp/bin/"
chmod 755 "$tmp"/bin/*
cp "$src"/qml/*.qml "$src"/qml/*.js "$tmp/qml/"
cp "$src"/examples/location.conf.example "$tmp/"
cp "$src"/uninstall.sh "$tmp/"
mkdir -p "$tmp/lib" && cp "$src"/lib/paths.sh "$tmp/lib/"
cp "$src"/VERSION "$tmp/" 2>/dev/null || true
printf 'omarchy-weather-desk\n' >"$tmp/$MARKER"
if [[ -d $APP ]]; then
  old=$(mktemp -d "$APP.old.XXXXXX"); rmdir "$old"
  mv "$APP" "$old"
  mv "$tmp" "$APP"
  rm -rf "$old"
else
  mv "$tmp" "$APP"
fi
trap - EXIT

# --- command links ---
mkdir -p "$BIN_DIR"
for name in weather-desk-state weather-desk-menu; do
  ln -sfn "$APP/bin/$name" "$BIN_DIR/$name"
done

# --- user service ---
mkdir -p "$(dirname "$UNIT")"
sed -e "s|@APP@|$APP|g" "$src/systemd/weather-desk.service.in" >"$UNIT.tmp"
mv "$UNIT.tmp" "$UNIT"

# --- launcher entries ---
mkdir -p "$APPS_DIR"
for axis in "${AXES[@]}"; do
  out="$APPS_DIR/omarchy-weather-desk-$axis.desktop"
  sed -e "s|@APP@|$APP|g" "$src/applications/omarchy-weather-desk-$axis.desktop.in" >"$out.tmp"
  mv "$out.tmp" "$out"
done
command -v update-desktop-database >/dev/null && update-desktop-database -q "$APPS_DIR" 2>/dev/null || true

# --- optional location ---
if [[ -n $location ]]; then
  conf="$CONF_DIR/location.conf"
  if [[ -e $conf || -L $conf ]]; then
    warn "$conf already exists; left unchanged"
  else
    mkdir -p "$CONF_DIR"
    printf '# Weather Desk location (sent to Open-Meteo, rounded to 0.01 deg)\nlat=%s\nlon=%s\n' "$lat" "$lon" >"$conf"
  fi
fi

# --- service activation ---
if command -v "$SYSTEMCTL" >/dev/null && "$SYSTEMCTL" --user show-environment >/dev/null 2>&1; then
  "$SYSTEMCTL" --user daemon-reload
  if ((start)); then
    "$SYSTEMCTL" --user enable weather-desk.service >/dev/null
    if ((updating)); then
      "$SYSTEMCTL" --user try-restart weather-desk.service || true
    fi
    "$SYSTEMCTL" --user start weather-desk.service || warn "service did not start (no graphical session?); see: journalctl --user -u weather-desk"
  fi
else
  warn "no systemd user manager reachable; start it later with: systemctl --user enable --now weather-desk.service"
fi

if ((updating)); then echo "Weather Desk updated in $APP"; else echo "Weather Desk installed in $APP"; fi
loc=$(WEATHER_DESK_OFFLINE=1 python3 "$APP/bin/weather-desk-state" | python3 -c 'import json,sys; print(json.load(sys.stdin)["location"] or "")' || true)
if [[ -z $loc ]]; then
  echo "No location set: weather stays 'unknown' (time of day and season still work)."
  echo "Set one with: ./install.sh --location LAT,LON  or  omarchy-weather-location --set NAME LAT,LON"
fi
echo "Manual choices: search 'Wallpaper weather/season/time of day/event' in the Omarchy menu (Super+Space)."
