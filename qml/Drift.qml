import QtQuick
import "Look.js" as Look

// Spring petals or autumn leaves falling slowly with sway, spin and a 3D tumble. They start mostly in
// the outer thirds of the screen so the calm focal area (Look.offFocus) stays clear.
Item {
    id: dr

    property string shape: "petal"   // petal | leaf
    property real t: 0
    property real k: 1

    readonly property bool leaf: shape === "leaf"
    readonly property var colors: leaf
        ? ["#e2602a", "#f2a531", "#c8401e", "#d98a2b", "#b5532a", "#f0c24a"]
        : ["#ffc0d9", "#ffe6f0", "#ffb0cc", "#fff4f8", "#ffd1e3"]
    readonly property int count: Math.round((leaf ? 22 : 30) * Math.max(0.45, Math.min(1.3, width / 2560)))

    Repeater {
        model: dr.count
        delegate: Item {
            id: p
            required property int index
            readonly property real r1: Look.rnd(index, 51)
            readonly property real r2: Look.rnd(index, 52)
            readonly property real r3: Look.rnd(index, 53)
            readonly property real r4: Look.rnd(index, 54)
            readonly property real r5: Look.rnd(index, 55)
            readonly property real size: (dr.leaf ? 34 + 24 * r3 : 22 + 14 * r3) * dr.k
            readonly property real speed: dr.height * (dr.leaf ? 0.045 : 0.03) * (0.6 + 0.8 * r3)
            readonly property real span: dr.height + size * 3
            readonly property real baseX: (r1 < 0.5 ? r1 * 0.6 : 0.7 + (r1 - 0.5) * 0.6) * dr.width
            readonly property string fill: dr.colors[index % dr.colors.length]

            width: size
            height: size
            x: baseX + Math.sin(dr.t * (0.3 + 0.4 * r4) + r5 * 6.283) * (36 + 50 * r2) * dr.k
            y: ((r2 * span + dr.t * speed) % span) - size * 2
            rotation: r5 * 360 + dr.t * (18 + 46 * r4) * (r5 < 0.5 ? -1 : 1)
            opacity: 0.6 + 0.4 * r3
            transform: Scale {
                origin.x: p.size / 2
                xScale: 0.22 + 0.78 * Math.abs(Math.cos(dr.t * (0.6 + 0.9 * p.r2) + p.r5 * 6.283))
            }

            Canvas {
                anchors.fill: parent
                antialiasing: true
                onPaint: {
                    var g = getContext("2d")
                    g.reset()
                    var w = width, h = height
                    var base = p.fill
                    var gr = g.createLinearGradient(0, h, 0, 0)
                    g.beginPath()
                    if (dr.leaf) {
                        gr.addColorStop(0, Look.css(Look.mix(base, "#5a1a08", 0.35), 0.95))
                        gr.addColorStop(1, Look.css(Look.mix(base, "#ffe0a0", 0.25), 0.95))
                        g.moveTo(w * 0.5, h * 0.03)
                        g.bezierCurveTo(w * 0.98, h * 0.28, w * 0.86, h * 0.7, w * 0.5, h * 0.9)
                        g.bezierCurveTo(w * 0.14, h * 0.7, w * 0.02, h * 0.28, w * 0.5, h * 0.03)
                    } else {
                        gr.addColorStop(0, Look.css(Look.mix(base, "#e0558e", 0.35), 0.95))
                        gr.addColorStop(1, Look.css(Look.mix(base, "#ffffff", 0.4), 0.9))
                        g.moveTo(w * 0.5, h * 0.96)
                        g.bezierCurveTo(w * 0.04, h * 0.7, w * 0.08, h * 0.18, w * 0.38, h * 0.06)
                        g.lineTo(w * 0.5, h * 0.18)
                        g.lineTo(w * 0.62, h * 0.06)
                        g.bezierCurveTo(w * 0.92, h * 0.18, w * 0.96, h * 0.7, w * 0.5, h * 0.96)
                    }
                    g.closePath()
                    g.fillStyle = gr
                    g.fill()
                    if (dr.leaf) {
                        g.strokeStyle = Look.css(Look.mix(base, "#3a1004", 0.5), 0.6)
                        g.lineWidth = Math.max(0.8, w * 0.035)
                        g.beginPath()
                        g.moveTo(w * 0.5, h * 0.1)
                        g.lineTo(w * 0.5, h)
                        g.stroke()
                    }
                }
            }
        }
    }
}
