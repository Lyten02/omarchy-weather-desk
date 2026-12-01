import QtQuick
import "Look.js" as Look

// Moon disc with soft maria. Not full: a waxing crescent with a faint earthshine on the dark part.
Item {
    id: moon

    property bool full: false

    onFullChanged: cv.requestPaint()

    Canvas {
        id: cv
        anchors.fill: parent
        smooth: true
        antialiasing: true
        onWidthChanged: requestPaint()

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var r = Math.min(width, height) / 2
            if (r < 1) return
            var disc = g.createRadialGradient(r * 0.82, r * 0.78, 0, r, r, r)
            disc.addColorStop(0, "rgba(255,253,244,1)")
            disc.addColorStop(0.7, "rgba(236,231,214,1)")
            disc.addColorStop(1, "rgba(205,198,178,1)")
            g.fillStyle = disc
            g.beginPath()
            g.arc(r, r, r, 0, Math.PI * 2)
            g.fill()
            for (var i = 0; i < 8; i++) {
                var mx = r * (0.45 + 1.1 * Look.rnd(i, 21)), my = r * (0.45 + 1.1 * Look.rnd(i, 22))
                var mr = r * (0.12 + 0.2 * Look.rnd(i, 23))
                var mg = g.createRadialGradient(mx, my, 0, mx, my, mr)
                mg.addColorStop(0, "rgba(130,124,108,0.22)")
                mg.addColorStop(1, "rgba(130,124,108,0)")
                g.fillStyle = mg
                g.fillRect(mx - mr, my - mr, 2 * mr, 2 * mr)
            }
            if (!moon.full) {
                g.globalCompositeOperation = "destination-out"
                g.fillStyle = "rgba(0,0,0,0.9)"
                g.beginPath()
                g.arc(r * 0.42, r * 0.86, r * 1.02, 0, Math.PI * 2)
                g.fill()
            }
        }
    }
}
