import QtQuick
import "Look.js" as Look

// The season's own layer (see Look.SEASON). Only the active season's items exist.
Item {
    id: sd

    property var look
    property real t: 0
    property real k: 1

    readonly property string decor: look ? look.decor : ""

    // Season light at the edges, away from the focal area.
    Glow {
        width: sd.width * 0.55; height: sd.height * 0.9
        x: -width * 0.45; y: sd.height - height * 0.55
        color: sd.decor === "petals" ? sd.look.accent2 : sd.look.accent
        opacity: (sd.decor === "frost" ? 0.34 : sd.decor === "petals" ? 0.3 : sd.decor === "summer" ? 0.36 : 0.42) * (1 - sd.look.night * 0.4)
    }
    Glow {
        width: sd.width * 0.55; height: sd.height * 0.9
        x: sd.width - width * 0.55; y: sd.height - height * 0.55
        color: sd.decor === "petals" ? sd.look.accent2 : sd.look.accent
        opacity: (sd.decor === "frost" ? 0.34 : sd.decor === "petals" ? 0.3 : sd.decor === "summer" ? 0.36 : 0.42) * (1 - sd.look.night * 0.4)
    }

    Loader {
        anchors.fill: parent
        active: sd.decor === "frost"
        sourceComponent: Item {
            Frost { width: sd.width * 0.3; height: sd.height * 0.42; seed: 1; k: sd.k }
            Frost { x: sd.width - width; width: sd.width * 0.3; height: sd.height * 0.42; seed: 2; k: sd.k; flipX: true }
            Frost { y: sd.height - height; width: sd.width * 0.2; height: sd.height * 0.26; seed: 3; k: sd.k; flipY: true }
            Frost { x: sd.width - width; y: sd.height - height; width: sd.width * 0.2; height: sd.height * 0.26; seed: 4; k: sd.k; flipX: true; flipY: true }
            // Ice glints: each brightens and fades over about a second, a few seconds apart.
            Repeater {
                model: 10
                delegate: Item {
                    required property int index
                    readonly property real r1: Look.rnd(index, 71)
                    readonly property real r2: Look.rnd(index, 72)
                    readonly property bool onRight: index % 2 === 1
                    readonly property real s: (9 + 9 * r2) * sd.k
                    x: (onRight ? 1 - 0.22 * r1 : 0.22 * r1) * sd.width
                    y: (index < 6 ? 0.28 * r2 : 1 - 0.18 * r2) * sd.height
                    opacity: Math.pow(Math.max(0, Math.sin(sd.t * (0.35 + 0.3 * r2) + r1 * 30)), 10)
                    Rectangle { width: parent.s * 2; height: Math.max(1, 1.2 * sd.k); x: -width / 2; y: -height / 2; radius: height / 2; color: "#f4fbff" }
                    Rectangle { width: Math.max(1, 1.2 * sd.k); height: parent.s * 2; x: -width / 2; y: -height / 2; radius: width / 2; color: "#f4fbff" }
                    Rectangle { width: parent.s * 0.9; height: width; x: -width / 2; y: -height / 2; radius: width / 2; color: "#5ae4f4ff" }
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: sd.decor === "petals"
        sourceComponent: Item {
            Glow { width: sd.width * 0.45; height: sd.height * 0.65; x: -width * 0.35; y: -height * 0.35; color: sd.look.accent; opacity: 0.36 * (1 - sd.look.night * 0.5) }
            Glow { width: sd.width * 0.45; height: sd.height * 0.65; x: sd.width - width * 0.65; y: -height * 0.35; color: "#ffc6e0"; opacity: 0.3 * (1 - sd.look.night * 0.5) }
            Drift { anchors.fill: parent; shape: "petal"; t: sd.t; k: sd.k }
        }
    }

    Loader {
        anchors.fill: parent
        active: sd.decor === "summer"
        sourceComponent: Item {
            // Warm light leak on the sun side.
            Glow {
                width: sd.width * 0.7; height: sd.height * 1.1
                x: (sd.look.sunX < 0.5 ? -0.4 : 0.7) * sd.width
                y: -height * 0.3
                color: sd.look.accent
                opacity: 0.5 * sd.look.rays
            }
            Motes { anchors.fill: parent; fireflies: sd.look.fireflies; t: sd.t; k: sd.k; sunX: sd.look.sunX; visible: sd.look.fireflies || sd.look.rays > 0 }
        }
    }

    Loader {
        anchors.fill: parent
        active: sd.decor === "leaves"
        sourceComponent: Item {
            Glow {
                width: sd.width * 0.6; height: sd.height * 0.8
                x: (sd.look.sunX > 0.5 ? 0.62 : -0.22) * sd.width; y: -height * 0.4
                color: "#ffa040"
                opacity: 0.3 * (1 - sd.look.night * 0.5)
            }
            Drift { anchors.fill: parent; shape: "leaf"; t: sd.t; k: sd.k }
        }
    }
}
