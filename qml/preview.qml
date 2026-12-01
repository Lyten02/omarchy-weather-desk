import QtQuick
import Quickshell
import Quickshell.Wayland
import "Look.js" as Look

// Fixture preview of Weather Desk: the same Scene.qml as the live layer, over a backdrop image,
// one cell per state. It does not run weather-desk-state and changes nothing. It covers the whole
// screen (layer Top) until you quit it, so run it on a spare workspace/output or a nested compositor:
//   WEATHER_DESK_PREVIEW='{"weather":"snow","phase":"sunset","season":"winter"}' qs -p qml/preview.qml
//
// Environment:
//   WEATHER_DESK_PREVIEW   JSON state object or array of them: {"weather","phase","season","rare"}
//                          (default: clear midday in the 4 seasons). Grid: 2x2 up to 4, 3x3 up to 9,
//                          4 columns up to 12, then wider.
//   WEATHER_DESK_T         frozen clock in seconds (default Look.PREVIEW_T = 12); "live" animates.
//   WEATHER_DESK_BACKDROP  image under the scene (default: Omarchy's current background,
//                          ~/.local/state/omarchy/current/background); "none" = black.
//   WEATHER_DESK_LABELS    1/0: state caption per cell (default on for several cells).
// Prints "weather-desk preview ready" once the cells have had time to paint.
ShellRoot {
    id: root

    readonly property var cells: Look.previewCells(Quickshell.env("WEATHER_DESK_PREVIEW") || "")
    readonly property string tEnv: Quickshell.env("WEATHER_DESK_T") || ""
    readonly property real frozenT: tEnv === "live" ? -1 : (tEnv !== "" && !isNaN(Number(tEnv)) ? Number(tEnv) : Look.PREVIEW_T)
    readonly property string backdropEnv: Quickshell.env("WEATHER_DESK_BACKDROP") || ""
    readonly property string backdrop: backdropEnv === "none" ? ""
        : (backdropEnv || Quickshell.env("HOME") + "/.local/state/omarchy/current/background")
    readonly property string labelsEnv: Quickshell.env("WEATHER_DESK_LABELS") || ""
    readonly property bool labels: labelsEnv !== "" ? labelsEnv !== "0" : cells.length > 1

    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#000000"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "weather-desk-preview"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Item {
            id: grid
            anchors.fill: parent
            readonly property int n: root.cells.length
            readonly property int cols: n <= 1 ? 1 : n <= 4 ? 2 : n <= 9 ? 3 : n <= 12 ? 4 : Math.ceil(Math.sqrt(n * 16 / 9))
            readonly property int rows: Math.ceil(n / cols)
            readonly property real cw: Math.floor(Math.min(width / cols, height / rows * 16 / 9))
            readonly property real ch: Math.floor(cw * 9 / 16)

            Repeater {
                model: root.cells
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: grid.cw
                    height: grid.ch
                    x: Math.floor((grid.width - grid.cols * grid.cw) / 2 + (index % grid.cols) * grid.cw)
                    y: Math.floor((grid.height - grid.rows * grid.ch) / 2 + Math.floor(index / grid.cols) * grid.ch)
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: root.backdrop !== ""
                        source: root.backdrop !== "" ? "file://" + root.backdrop : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: Math.ceil(grid.cw)
                        smooth: true
                    }

                    Scene {
                        anchors.fill: parent
                        weather: modelData.weather
                        phase: modelData.phase
                        season: modelData.season
                        rare: modelData.rare
                        frozenT: root.frozenT
                    }

                    Rectangle {
                        visible: root.labels
                        x: 8; y: parent.height - height - 8
                        width: caption.implicitWidth + 16
                        height: caption.implicitHeight + 8
                        radius: 4
                        color: "#a0000000"
                        Text {
                            id: caption
                            anchors.centerIn: parent
                            color: "#ffffff"
                            font.pixelSize: Math.max(11, Math.round(grid.ch / 34))
                            text: [modelData.weather, modelData.phase, modelData.season].concat(modelData.rare ? [modelData.rare] : []).join(" · ")
                        }
                    }
                }
            }
        }
    }

    Timer {
        interval: 3000
        running: true
        onTriggered: console.log("weather-desk preview ready")
    }
}
