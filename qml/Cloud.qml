import QtQuick
import "Look.js" as Look

// One cloud: overlapping lit puffs over a shaded base, painted once at half resolution.
// flat 0 = cumulus heap, 1 = stratus sheet. Repaints only when the light changes.
Item {
    id: cloud

    property int seed: 0
    property string lit: "#ffffff"
    property string shade: "#a0a8b8"
    property real flat: 0

    onLitChanged: cv.requestPaint()
    onShadeChanged: cv.requestPaint()
    onFlatChanged: cv.requestPaint()

    Canvas {
        id: cv
        width: Math.max(4, Math.ceil(cloud.width / 2))
        height: Math.max(4, Math.ceil(cloud.height / 2))
        smooth: true
        transform: Scale { xScale: 2; yScale: 2 }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var w = width, h = height, f = cloud.flat
            var mid = Look.mix(cloud.lit, cloud.shade, 0.5)
            // Every blob is clamped inside the canvas: a gradient cut by the canvas edge shows as a hard line.
            function blob(x, y, r, sy, c0, a0, c1, a1, lift) {
                r = Math.min(r, x, w - x, (y) / sy, (h - y) / sy)
                if (r < 2) return
                g.save()
                g.translate(x, y)
                g.scale(1, sy)
                var gr = g.createRadialGradient(-r * 0.1, -r * lift, r * 0.04, 0, 0, r)
                gr.addColorStop(0, Look.css(c0, a0))
                gr.addColorStop(0.5, Look.css(c1, a1))
                gr.addColorStop(1, Look.css(c1, 0))
                g.fillStyle = gr
                g.fillRect(-r, -r, 2 * r, 2 * r)
                g.restore()
            }
            // soft body and shaded base
            blob(w * 0.5, h * 0.58, w * 0.5, 0.42 + 0.2 * f, cloud.lit, 0.22, mid, 0.12, 0)
            for (var b = 0; b < 4; b++) {
                var bx = w * (0.25 + 0.5 * Look.rnd(cloud.seed * 17 + b, 5))
                blob(bx, h * (0.7 - 0.06 * f), w * (0.22 + 0.1 * Look.rnd(cloud.seed * 17 + b, 6)), 0.3 + 0.1 * f,
                     cloud.shade, 0.4, cloud.shade, 0.18, 0)
            }
            // lit puffs heaped toward the middle, light from above
            for (var i = 0; i < 34; i++) {
                var s = cloud.seed * 31 + i
                var u = Look.rnd(s, 1), v = Look.rnd(s, 2), z = Look.rnd(s, 3)
                var px = w * (0.12 + 0.76 * u)
                var edge = 1 - Math.abs(px / w - 0.5) * 2
                var rr = h * (0.16 + 0.2 * z) * (0.45 + 0.55 * edge) * (1 + f * 0.6)
                var py = h * (0.64 - (0.26 * edge + 0.1 * v) * (1 - f * 0.75))
                blob(px, py, rr, 1 - 0.45 * f, cloud.lit, 0.42, mid, 0.2, 0.35)
            }
        }
    }
}
