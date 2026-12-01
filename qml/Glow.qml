import QtQuick

// Soft radial light painted once into a small canvas and scaled up (light is low-frequency, so a
// 192 px texture covers a whole screen). Non-square sizes give an elliptical glow.
// invert: transparent centre, colour at the rim and corners (vignette).
Item {
    id: glow

    property color color: "white"
    property real core: 0
    property bool invert: false
    readonly property int res: 192

    onColorChanged: cv.requestPaint()
    onCoreChanged: cv.requestPaint()
    onInvertChanged: cv.requestPaint()

    Canvas {
        id: cv
        width: glow.res
        height: glow.res
        smooth: true
        transform: Scale { xScale: glow.width / glow.res; yScale: glow.height / glow.res }

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var c = glow.color
            var r = glow.res / 2
            var gr = g.createRadialGradient(r, r, 0, r, r, r)
            function stop(p, a) { gr.addColorStop(Math.min(1, p), Qt.rgba(c.r, c.g, c.b, a)) }
            if (glow.invert) {
                stop(0, 0); stop(0.5, 0); stop(0.78, 0.35); stop(1, 1)
            } else {
                var k = glow.core
                stop(0, 1)
                if (k > 0) stop(k, 1)
                stop(k + (1 - k) * 0.1, 0.62)
                stop(k + (1 - k) * 0.25, 0.3)
                stop(k + (1 - k) * 0.48, 0.12)
                stop(k + (1 - k) * 0.75, 0.035)
                stop(1, 0)
            }
            g.fillStyle = gr
            g.fillRect(0, 0, glow.res, glow.res)
        }
    }
}
