import QtQuick
import "Look.js" as Look

// Summer god rays: soft wedges fanning out of the sun, painted once at half resolution.
// The parent rotates it very slowly.
Item {
    id: rays

    property color color: "#ffd27a"

    onColorChanged: cv.requestPaint()

    Canvas {
        id: cv
        width: Math.max(4, Math.ceil(rays.width / 2))
        height: Math.max(4, Math.ceil(rays.height / 2))
        smooth: true
        transform: Scale { xScale: 2; yScale: 2 }
        onWidthChanged: requestPaint()

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var c = rays.color
            var r = width / 2
            for (var i = 0; i < 13; i++) {
                var a = (i / 13) * Math.PI * 2 + Look.rnd(i, 31) * 0.4
                var half = 0.018 + 0.045 * Look.rnd(i, 32)
                var len = r * (0.65 + 0.35 * Look.rnd(i, 33))
                var gr = g.createRadialGradient(r, r, 0, r, r, len)
                gr.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.34))
                gr.addColorStop(0.35, Qt.rgba(c.r, c.g, c.b, 0.12))
                gr.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0))
                g.fillStyle = gr
                g.beginPath()
                g.moveTo(r, r)
                g.lineTo(r + Math.cos(a - half) * len, r + Math.sin(a - half) * len)
                g.lineTo(r + Math.cos(a + half) * len, r + Math.sin(a + half) * len)
                g.closePath()
                g.fill()
            }
        }
    }
}
