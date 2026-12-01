import QtQuick

// Rainbow over the top of the picture with a faint secondary bow; the legs fade out before they reach
// the eyes. Painted once at half resolution.
Item {
    id: bow

    Canvas {
        id: cv
        width: Math.max(4, Math.ceil(bow.width / 2))
        height: Math.max(4, Math.ceil(bow.height * 0.8 / 2))
        smooth: true
        transform: Scale { xScale: 2; yScale: 2 }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var w = width, h = height, H = bow.height / 2
            var cx = w * 0.56, cy = H * 1.22, R = H * 1.08, band = H * 0.07
            function ring(rIn, rOut, a, reverse) {
                var gr = g.createRadialGradient(cx, cy, rIn, cx, cy, rOut)
                var cols = [[150, 90, 255], [70, 120, 255], [60, 215, 140], [255, 232, 90], [255, 150, 60], [255, 70, 70]]
                if (reverse) cols.reverse()
                gr.addColorStop(0, "rgba(" + cols[0] + ",0)")
                for (var i = 0; i < cols.length; i++)
                    gr.addColorStop(0.12 + i * 0.152, "rgba(" + cols[i] + "," + a + ")")
                gr.addColorStop(1, "rgba(" + cols[cols.length - 1] + ",0)")
                g.fillStyle = gr
                g.fillRect(0, 0, w, h)
            }
            ring(R - band, R + band, 0.62, false)
            ring(R * 1.17 - band * 1.2, R * 1.17 + band * 1.2, 0.16, true)
            g.globalCompositeOperation = "destination-in"
            var fade = g.createLinearGradient(0, 0, 0, h)
            fade.addColorStop(0, "rgba(0,0,0,1)")
            fade.addColorStop(0.45, "rgba(0,0,0,0.9)")
            fade.addColorStop(1, "rgba(0,0,0,0)")
            g.fillStyle = fade
            g.fillRect(0, 0, w, h)
        }
    }
}
