import QtQuick
import Quickshell

// Standalone Weather Desk (own Quickshell process):
//   qs -p ~/.local/share/omarchy-weather-desk/qml/shell.qml   (normally run by weather-desk.service)
// $WEATHER_DESK_STATE overrides the state program (default ~/.local/bin/weather-desk-state).
// The native Omarchy plugin entry is Service.qml; run only one of the two at a time.
ShellRoot {
    Desk {
        stateCmd: Quickshell.env("WEATHER_DESK_STATE") || (Quickshell.env("HOME") + "/.local/bin/weather-desk-state")
    }
}
