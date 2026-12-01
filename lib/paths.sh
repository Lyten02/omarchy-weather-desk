# Shared by install.sh and uninstall.sh: every path Weather Desk may create, and ownership checks.
# shellcheck shell=bash

DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache}

APP=$DATA_HOME/omarchy-weather-desk
BIN_DIR=$HOME/.local/bin
BIN_LINKS=("$BIN_DIR/weather-desk-state" "$BIN_DIR/weather-desk-menu")
UNIT=$CONFIG_HOME/systemd/user/weather-desk.service
APPS_DIR=$DATA_HOME/applications
AXES=(weather season phase rare auto)
DESKTOPS=()
for _axis in "${AXES[@]}"; do DESKTOPS+=("$APPS_DIR/omarchy-weather-desk-$_axis.desktop"); done
unset _axis
CONF_DIR=$CONFIG_HOME/weather-desk
CACHE_DIR=$CACHE_HOME/weather-desk
MARKER=.omarchy-weather-desk
TOKEN=omarchy-weather-desk:managed
SYSTEMCTL=${SYSTEMCTL:-systemctl}

die() { printf 'weather-desk: %s\n' "$*" >&2; exit 1; }
warn() { printf 'weather-desk: warning: %s\n' "$*" >&2; }

# Our app directory: a real directory carrying our marker file.
is_our_app() { [[ -d $1 && ! -L $1 && -f $1/$MARKER ]]; }

# A link we made points into our app directory; a file we generated carries TOKEN.
is_ours() {
  local p=$1
  if [[ -L $p ]]; then
    [[ $(readlink "$p") == "$APP/"* ]]
  else
    [[ -f $p ]] && grep -qF "$TOKEN" "$p"
  fi
}
