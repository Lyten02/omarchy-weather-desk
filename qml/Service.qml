import QtQuick

// Native Omarchy plugin service (manifest.json: kinds ["service"], entryPoints.service).
// omarchy-shell creates this object while the plugin is enabled and destroys it when the plugin is
// disabled or removed; the layer windows live and die with it. No separate Quickshell process or systemd unit.
// The state program is the copy shipped in this plugin folder, not ~/.local/bin.
Item {
    visible: false

    Desk {
        stateCmd: decodeURIComponent(Qt.resolvedUrl("../bin/weather-desk-state").toString().replace(/^file:\/\//, ""))
    }
}
