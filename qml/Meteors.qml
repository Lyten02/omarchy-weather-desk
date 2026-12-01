import QtQuick
import "Look.js" as Look

// Shooting stars across the upper sky: three independent emitters, each a 1.3 s streak every 6.5-10 s
// that eases in and out. Emitter 0 is mid-flight at Look.PREVIEW_T so frozen previews show one.
Item {
    id: mt

    property real t: 0
    property real k: 1

    Repeater {
        model: 3
        delegate: Item {
            required property int index
            readonly property real period: 6.5 + 3.5 * Look.rnd(index, 41)
            readonly property real off: index === 0 ? 0.55 - Look.PREVIEW_T : Look.rnd(index, 42) * period
            readonly property real tt: mt.t + off
            readonly property int cyc: Math.floor(tt / period)
            readonly property real local: tt - cyc * period
            readonly property real dur: 1.3
            readonly property real p: Math.min(1, local / dur)
            readonly property int s: cyc * 7 + index
            readonly property real dir: Look.rnd(s, 45) < 0.5 ? -1 : 1
            readonly property real ang: 18 + 20 * Look.rnd(s, 46)
            readonly property real rad: ang * Math.PI / 180
            readonly property real travel: mt.width * 0.2

            visible: local < dur
            x: mt.width * (0.08 + 0.84 * Look.rnd(s, 43)) + dir * Math.cos(rad) * travel * p
            y: mt.height * (0.02 + 0.15 * Look.rnd(s, 44)) + Math.sin(rad) * travel * p
            rotation: dir > 0 ? ang : 180 - ang
            opacity: Math.sin(Math.PI * p)

            Rectangle {
                width: mt.width * 0.085 * (0.35 + 0.65 * Math.min(1, parent.p * 2.5))
                height: Math.max(1.2, 2.2 * mt.k)
                x: -width
                y: -height / 2
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#00e8f0ff" }
                    GradientStop { position: 1; color: "#f4f8ff" }
                }
            }
            Rectangle {
                width: 5 * mt.k
                height: width
                radius: width / 2
                x: -width / 2
                y: -height / 2
                color: "#ffffff"
            }
        }
    }
}
