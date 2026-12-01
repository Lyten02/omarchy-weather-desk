#!/usr/bin/env bash
# Install/update/uninstall simulation in throwaway HOMEs. A fake `systemctl` records calls instead of
# touching the real user manager; no root, no network, no display. Run: bash tests/test_install.sh
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
pass=0
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { pass=$((pass + 1)); }

fakebin=$root/fakebin
mkdir -p "$fakebin"
cat >"$fakebin/systemctl" <<'EOF'
#!/bin/sh
echo "$*" >>"$HOME/systemctl.log"
exit 0
EOF
chmod +x "$fakebin/systemctl"

# Fresh HOME without XDG_* variables (the defaults are what most users have).
newhome() {
  H=$root/home$1
  mkdir -p "$H"
  E=(env -i HOME="$H" PATH="$fakebin:/usr/bin:/bin" LANG=C.UTF-8 SYSTEMCTL=systemctl)
}
run() { "${E[@]}" "$@"; }
app() { echo "$H/.local/share/omarchy-weather-desk"; }

# 1. fresh install with a location
newhome 1
run bash "$repo/install.sh" --location 52.52,13.40 >"$root/out" 2>&1 || { cat "$root/out"; fail "fresh install"; }
A=$(app)
[[ -f $A/.omarchy-weather-desk && -x $A/bin/weather-desk-state && -f $A/qml/shell.qml && -f $A/qml/Desk.qml && -f $A/qml/Service.qml ]] || fail "app dir"
[[ $(readlink "$H/.local/bin/weather-desk-menu") == "$A/bin/weather-desk-menu" ]] || fail "bin link"
grep -qx "ExecStart=qs -p $A/qml/shell.qml" "$H/.config/systemd/user/weather-desk.service" || fail "unit ExecStart"
grep -qx "Exec=$A/bin/weather-desk-menu rare" "$H/.local/share/applications/omarchy-weather-desk-rare.desktop" || fail "desktop Exec"
[[ $(ls "$H/.local/share/applications" | grep -c '^omarchy-weather-desk-.*\.desktop$') == 5 ]] || fail "5 desktop entries"
grep -q '^lat=52.52$' "$H/.config/weather-desk/location.conf" || fail "location.conf"
grep -qx -- '--user enable weather-desk.service' "$H/systemctl.log" || fail "enable"
grep -qx -- '--user start weather-desk.service' "$H/systemctl.log" || fail "start"
! grep -q 'No location set' "$root/out" || fail "location reported missing"
s=$(run env WEATHER_DESK_OFFLINE=1 "$H/.local/bin/weather-desk-state")
python3 -c 'import json,sys; o=json.loads(sys.argv[1]); assert o["location"]=="config" and o["weather"]=="unknown", o' "$s" || fail "state via link"
ok

# 2. update keeps user settings, restarts the layer, does not overwrite location.conf
run "$H/.local/bin/weather-desk-state" set season winter
printf 'lat=1\nlon=2\n' >"$H/.config/weather-desk/location.conf"
: >"$H/systemctl.log"
run bash "$repo/install.sh" --location 3,4 >"$root/out" 2>&1 || { cat "$root/out"; fail "update"; }
grep -q 'updated' "$root/out" || fail "update message"
grep -q 'already exists; left unchanged' "$root/out" || fail "location overwrite warning"
grep -q '^lat=1$' "$H/.config/weather-desk/location.conf" || fail "location.conf overwritten"
[[ $(run "$H/.local/bin/weather-desk-state" get) == '{"season": "winter"}' ]] || fail "override lost"
grep -qx -- '--user try-restart weather-desk.service' "$H/systemctl.log" || fail "restart on update"
ls -d "$H"/.local/share/omarchy-weather-desk.* 2>/dev/null && fail "temp dirs left"
ok

# 3. menu through the installed launcher path (fake menu picks "Rain")
fake=$root/fake-menu; printf '#!/bin/sh\ncat >/dev/null\necho 7\n' >"$fake"; chmod +x "$fake"
exec_line=$(sed -n 's/^Exec=//p' "$H/.local/share/applications/omarchy-weather-desk-weather.desktop")
run env WEATHER_DESK_MENU_CMD="$fake" WEATHER_DESK_RELOAD_CMD=true $exec_line
[[ $(run "$H/.local/bin/weather-desk-state" get) == '{"season": "winter", "weather": "rain"}' ]] || fail "menu via desktop Exec"
ok

# 4. uninstall from the installed copy: foreign file at a managed path and unrelated files survive
rm "$H/.local/share/applications/omarchy-weather-desk-auto.desktop"
echo 'mine' >"$H/.local/share/applications/omarchy-weather-desk-auto.desktop"
echo 'other' >"$H/.local/share/applications/other.desktop"
echo 'other' >"$H/.local/bin/other-tool"
: >"$H/systemctl.log"
run bash "$A/uninstall.sh" >"$root/out" 2>&1 || { cat "$root/out"; fail "uninstall"; }
[[ ! -e $A && ! -e $H/.local/bin/weather-desk-state && ! -e $H/.config/systemd/user/weather-desk.service ]] || fail "leftovers"
[[ $(cat "$H/.local/share/applications/omarchy-weather-desk-auto.desktop") == mine ]] || fail "foreign file removed"
grep -q 'left alone' "$root/out" || fail "foreign file not reported"
[[ -f $H/.local/share/applications/other.desktop && -f $H/.local/bin/other-tool ]] || fail "unrelated removed"
[[ -f $H/.config/weather-desk/location.conf ]] || fail "settings removed without --purge"
grep -qx -- '--user disable --now weather-desk.service' "$H/systemctl.log" || fail "disable"
run bash "$repo/uninstall.sh" --purge >/dev/null 2>&1 || fail "purge"
[[ ! -e $H/.config/weather-desk && ! -e $H/.cache/weather-desk ]] || fail "purge leftovers"
[[ -f $H/.local/share/applications/omarchy-weather-desk-auto.desktop ]] || fail "purge removed foreign file"
ok

# 5. collisions: refuse before writing anything
for kind in file symlink dangling appdir; do
  newhome "c$kind"
  case $kind in
    file) mkdir -p "$H/.local/bin"; echo user >"$H/.local/bin/weather-desk-menu" ;;
    symlink) mkdir -p "$H/.local/bin"; echo x >"$H/target"; ln -s "$H/target" "$H/.local/bin/weather-desk-state" ;;
    dangling) mkdir -p "$H/.local/share/applications"; ln -s /nonexistent "$H/.local/share/applications/omarchy-weather-desk-phase.desktop" ;;
    appdir) mkdir -p "$(app)"; echo keep >"$(app)/notes.txt" ;;
  esac
  snap() { (cd "$H" && find . ! -name systemctl.log | sort); }
  before=$(snap)
  if run bash "$repo/install.sh" >"$root/out" 2>&1; then fail "collision $kind accepted"; fi
  grep -q 'refusing to install' "$root/out" || fail "collision $kind message"
  [[ $(snap) == "$before" ]] || fail "collision $kind changed files"
  # uninstall must not remove the foreign object either
  run bash "$repo/uninstall.sh" --purge >/dev/null 2>&1 || fail "uninstall on foreign $kind"
  [[ $(snap) == "$before" ]] || fail "uninstall removed foreign $kind"
done
ok

# 6. XDG overrides and no systemd: files go to XDG dirs, install still succeeds
newhome x
E+=(XDG_DATA_HOME="$H/data" XDG_CONFIG_HOME="$H/cfg" PATH="/usr/bin:/bin" SYSTEMCTL=/nonexistent)
run bash "$repo/install.sh" >"$root/out" 2>&1 || { cat "$root/out"; fail "xdg install"; }
[[ -f $H/data/omarchy-weather-desk/.omarchy-weather-desk && -f $H/cfg/systemd/user/weather-desk.service \
   && -f $H/data/applications/omarchy-weather-desk-season.desktop ]] || fail "xdg paths"
grep -q 'No location set' "$root/out" || fail "no-location hint"
grep -q 'no systemd user manager' "$root/out" || fail "no-systemd warning"
run bash "$repo/uninstall.sh" >/dev/null 2>&1 || fail "xdg uninstall"
[[ -z $(find "$H/data" "$H/cfg" -type f) ]] || fail "xdg leftovers"
ok

echo "install tests: $pass groups passed"
