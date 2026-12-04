import QtQuick
import "Look.js" as Look

// Winter frost creeping in from one screen corner: a cold haze plus hexagonal dendrites (60-degree
// side branches) and loose ice stars. Drawn for the top-left corner and mirrored with flipX/flipY.
Item {
    id: fr

    property int seed: 0
    property real k: 1
    property bool flipX: false
    property bool flipY: false

    Canvas {
        id: cv
        anchors.fill: parent
        smooth: true
        antialiasing: true
        transform: Scale {
            origin.x: cv.width / 2
            origin.y: cv.height / 2
            xScale: fr.flipX ? -1 : 1
            yScale: fr.flipY ? -1 : 1
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var w = width, h = height, m = Math.min(w, h), k = fr.k
            if (m < 8) return
            // Elliptical haze in unit space scaled to the box: it reaches zero exactly at both inner
            // edges (x = w, y = h), so the clipped rectangle leaves no visible seam on the wallpaper.
            g.save()
            g.scale(w, h)
            var hz = g.createRadialGradient(0, 0, 0, 0, 0, 1)
            hz.addColorStop(0, "rgba(228,244,255,0.32)")
            hz.addColorStop(0.3, "rgba(190,226,255,0.14)")
            hz.addColorStop(0.6, "rgba(170,214,255,0.04)")
            hz.addColorStop(0.85, "rgba(170,214,255,0.008)")
            hz.addColorStop(1, "rgba(170,214,255,0)")
            g.fillStyle = hz
            g.fillRect(0, 0, 1, 1)
            g.restore()
            g.lineCap = "round"

            function seg(x, y, x2, y2, lw, a) {
                g.lineWidth = lw * 2.8
                g.strokeStyle = "rgba(150,210,255," + (a * 0.22).toFixed(3) + ")"
                g.beginPath(); g.moveTo(x, y); g.lineTo(x2, y2); g.stroke()
                g.lineWidth = lw
                g.strokeStyle = "rgba(242,250,255," + a.toFixed(3) + ")"
                g.beginPath(); g.moveTo(x, y); g.lineTo(x2, y2); g.stroke()
            }
            function branch(x, y, a, len, depth, lw, al) {
                var x2 = x + Math.cos(a) * len, y2 = y + Math.sin(a) * len
                seg(x, y, x2, y2, lw, al)
                if (depth <= 0 || len < 5 * k) return
                for (var s = 1; s <= 3; s++) {
                    var f = s / 4
                    var px = x + (x2 - x) * f, py = y + (y2 - y) * f
                    var sub = len * 0.4 * (1 - f * 0.55)
                    branch(px, py, a + Math.PI / 3, sub, depth - 1, lw * 0.62, al * 0.85)
                    branch(px, py, a - Math.PI / 3, sub, depth - 1, lw * 0.62, al * 0.85)
                }
            }
            for (var i = 0; i < 16; i++) {
                var sd = fr.seed * 50 + i
                var u = Math.pow(Look.rnd(sd, 1), 1.5), v = Look.rnd(sd, 2)
                var top = i % 2 === 0
                var sx = top ? w * u * 0.92 : 0, sy = top ? 0 : h * u * 0.92
                var dist = u
                var diag = Math.atan2(h, w)
                var a = (top ? Math.PI / 2 : 0) * 0.55 + diag * 0.45 + (v - 0.5) * 0.9
                var len = m * (0.2 + 0.22 * Look.rnd(sd, 3)) * (1 - dist * 0.7)
                branch(sx, sy, a, len, 2, 1.5 * k, 0.5 + 0.2 * (1 - dist))
            }
            for (var j = 0; j < 26; j++) {
                var sj = fr.seed * 70 + j
                var px = w * Math.pow(Look.rnd(sj, 4), 1.7) * 0.8
                var py = h * Math.pow(Look.rnd(sj, 5), 1.7) * 0.8
                var r = (2.5 + 4.5 * Look.rnd(sj, 6)) * k
                var rot = Look.rnd(sj, 7) * Math.PI
                for (var arm = 0; arm < 3; arm++) {
                    var aa = rot + arm * Math.PI / 3
                    seg(px - Math.cos(aa) * r, py - Math.sin(aa) * r, px + Math.cos(aa) * r, py + Math.sin(aa) * r, 0.9 * k, 0.5)
                }
            }
        }
    }
}
