import QtQuick
import "Look.js" as Look

// Summer light: golden dust motes floating in the sunlit side by day, fireflies glowing low along the
// edges at night. Slow Lissajous drift; fireflies fade in and out over seconds (never flash).
Item {
    id: mo

    property bool fireflies: false
    property real t: 0
    property real k: 1
    property real sunX: 0.5

    readonly property int count: Math.round((fireflies ? 22 : 30) * Math.max(0.45, Math.min(1.3, width / 2560)))

    Repeater {
        model: mo.count
        delegate: Item {
            required property int index
            readonly property real r1: Look.rnd(index, 61)
            readonly property real r2: Look.rnd(index, 62)
            readonly property real r3: Look.rnd(index, 63)
            readonly property real r4: Look.rnd(index, 64)
            readonly property real side: r1 < 0.5 ? r1 * 0.56 : 0.72 + (r1 - 0.5) * 0.56
            readonly property real bx: (mo.fireflies ? side : Math.max(0.02, Math.min(0.98, mo.sunX + (r1 - 0.5) * 0.7))) * mo.width
            readonly property real by: (mo.fireflies ? 0.55 + 0.42 * r2 : 0.08 + 0.7 * r2) * mo.height
            readonly property real amp: (mo.fireflies ? 60 : 40) * mo.k * (0.5 + r3)
            readonly property real size: (mo.fireflies ? 5 + 3 * r3 : 1.8 + 3 * r3 * r3) * mo.k
            readonly property real blink: mo.fireflies
                ? Math.pow(Math.max(0, Math.sin(mo.t * (0.35 + 0.3 * r4) + r1 * 40)), 2)
                : 0.45 + 0.55 * Math.sin(mo.t * (0.5 + r4) + r2 * 30)

            x: bx + Math.sin(mo.t * (0.11 + 0.12 * r3) + r4 * 6.283) * amp
            y: by + Math.cos(mo.t * (0.09 + 0.1 * r4) + r3 * 6.283) * amp * 0.6
            opacity: Math.max(0, blink) * (mo.fireflies ? 1 : 0.4 + 0.5 * r3)

            Rectangle {
                width: parent.size * 4
                height: width
                radius: width / 2
                x: -width / 2
                y: -height / 2
                color: mo.fireflies ? "#50d8ff6a" : "#26ffd98a"
            }
            Rectangle {
                width: parent.size
                height: width
                radius: width / 2
                x: -width / 2
                y: -height / 2
                color: mo.fireflies ? "#e6ff8a" : "#fff0c0"
            }
        }
    }
}
