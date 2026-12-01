import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "Look.js" as Look

// Weather Desk layer: weather x time-of-day x season atmosphere over the wallpaper, on every monitor.
// Shared by both ways of running it, which differ only in who owns the process and stateCmd:
//   shell.qml    standalone `qs -p .../qml/shell.qml` (weather-desk.service, ./install.sh)
//   Service.qml  native Omarchy plugin service, loaded inside omarchy-shell (manifest.json)
//
// Layer: wlr-layer-shell Bottom = above the wallpaper (omarchy-background / OWE on Background), below
// normal windows and the bar (Top). Empty input mask (click-through), no keyboard focus, exclusive
// zone ignored (does not reserve space). No sound, no monitor brightness changes.
//
// State: every 60 s runs stateCmd (async) and reads one JSON object {weather, phase, season, rare};
// ids and fallbacks in Look.js. WEATHER_DESK_FIXTURE='<json>' replaces the program with a fixed state
// (for tests).
//
// Stays out of the way: fades out while Omarchy's wallpaper engine (OWE) plays a background intro
// (boot or wake, read from owed.sock; without OWE this is skipped); the clock stops (static frame) while
// the session is locked, the monitors are off, or the monitor's workspace has windows.
Scope {
    id: root

    // Absolute path of the weather-desk-state program.
    required property string stateCmd
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string fixture: Quickshell.env("WEATHER_DESK_FIXTURE") || ""
    readonly property int staleMs: 20 * 60 * 1000

    property var st: Look.normalize(fixture ? Look.parse(fixture) : null, new Date())
    property double lastOk: 0
    property bool owedIntro: false
    property bool owedQuiet: false
    property bool ready: false

    function accept(text) {
        var o = Look.parse(text)
        if (!o) {
            fail("not a JSON object: " + String(text).slice(0, 120))
            return
        }
        var next = Look.normalize(o, new Date())
        if (JSON.stringify(next) !== JSON.stringify(st))
            st = next
        lastOk = Date.now()
    }

    function fail(why) {
        console.warn("weather-desk: " + root.stateCmd + ": " + why)
    }

    function owedStatus(line) {
        var s = Look.parse(line)
        if (!s) return
        owedIntro = !!s.intro
        owedQuiet = !!s.locked || !!s.monitors_off
        ready = true
    }

    Process {
        id: stateProc
        command: [root.stateCmd]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") root.accept(text)
        }
        onExited: (code, status) => { if (code !== 0) root.fail("exit " + code) }
    }

    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: root.fixture === ""
        onTriggered: {
            // Nothing usable for a while (missing program, errors): clock-based phase/season, unknown weather.
            if (Date.now() - root.lastOk > root.staleMs) {
                var fallback = Look.normalize(null, new Date())
                if (JSON.stringify(fallback) !== JSON.stringify(root.st)) root.st = fallback
            }
            if (!stateProc.running) stateProc.running = true
        }
    }

    // OWE daemon status (intro playing, locked, monitors off). One persistent connection, one line per request.
    property int owedFails: 0
    Socket {
        id: owed
        path: root.runtimeDir + "/owe/owed.sock"
        parser: SplitParser { onRead: data => root.owedStatus(data) }
        onConnectedChanged: {
            if (connected) {
                root.owedFails = 0
                write('{"cmd":"status"}\n')
                flush()
            } else {
                root.owedIntro = false
                root.owedQuiet = false
            }
        }
        onError: root.owedFails++
    }

    Timer {
        // Every second; without owed, retry every 30 s (each failed connect logs a warning).
        interval: owed.connected || root.owedFails < 3 ? 1000 : 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (owed.connected) { owed.write('{"cmd":"status"}\n'); owed.flush() }
            else owed.connected = true
        }
    }

    // Without OWE (or before its first answer) start after a short grace period anyway.
    Timer { interval: 5000; running: !root.ready; onTriggered: root.ready = true }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            readonly property var hmon: Hyprland.monitorFor(modelData)
            readonly property var ws: hmon ? hmon.activeWorkspace : null
            readonly property bool covered: !!ws && ws.toplevels.values.length > 0
            readonly property bool hidden: !root.ready || root.owedIntro

            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "weather-desk"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            Scene {
                anchors.fill: parent
                weather: root.st.weather
                phase: root.st.phase
                season: root.st.season
                rare: root.st.rare
                running: !win.hidden && !win.covered && !root.owedQuiet
                opacity: win.hidden ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: win.hidden ? 400 : 2500; easing.type: Easing.InOutQuad } }
            }
        }
    }
}
