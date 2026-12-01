import QtQuick
import "Look.js" as Look

// One weather/time/season scene, transparent, drawn over the wallpaper. Used unchanged by shell.qml
// (live, one per monitor) and preview.qml (fixtures), so the preview shows exactly what runs.
//
// Motion: a single clock t (seconds) advanced by a 25 fps timer; every moving thing is a function of t.
// running=false stops the timer (frame stays, no redraws). frozenT >= 0 pins t for stills.
// No video, no shaders, no flashes: the thunder glow rises over 0.5 s and fades over 2 s, once per 13 s.
Item {
    id: scene

    property string weather: "unknown"
    property string phase: "midday"
    property string season: "summer"
    property var rare: null
    property bool running: true
    property real frozenT: -1
    property real t: frozenT >= 0 ? frozenT : 0

    readonly property var look: Look.compose(weather, phase, season, rare)
    readonly property real k: Math.max(0.2, height / 1440)
    readonly property int fade: 3000

    clip: true

    function ca(c, a) { return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a))) }

    Timer {
        id: clock
        property double last: 0
        interval: 40
        repeat: true
        running: scene.running && scene.frozenT < 0 && scene.visible && scene.opacity > 0
        onRunningChanged: last = Date.now()
        onTriggered: {
            var now = Date.now()
            scene.t += Math.min(0.1, Math.max(0, (now - last) / 1000))
            last = now
        }
    }

    // Smoothed look values: a new state cross-fades over a few seconds instead of jumping.
    property color skyTop: look.skyTop
    property color skyMid: look.skyMid
    property real skyA: look.skyA
    property color ground: look.ground
    property real groundA: look.groundA
    property color glowC: look.glow
    property real glowA: look.glowA
    property color gradeC: look.grade
    property real gradeA: look.gradeA
    property real dimA: look.dimA
    property color vignetteC: look.vignette
    property real vignetteA: look.vignetteA
    property real mistA: look.mist
    property real starsA: look.stars
    property real sunA: look.sunA
    property real sunX: look.sunX
    property real sunY: look.sunY
    property color sunC: look.sunC
    property real moonA: look.moonA
    property real moonX: look.moonX
    property real moonY: look.moonY
    property real cloudA: look.cloudA
    property real ceilA: look.ceil
    property real fogA: look.fog
    property color fogC: look.fogC
    property real raysA: look.rays
    property real decorA: look.decorA
    property color ceilC: look.cloudShade
    Behavior on skyTop { ColorAnimation { duration: scene.fade } }
    Behavior on skyMid { ColorAnimation { duration: scene.fade } }
    Behavior on skyA { NumberAnimation { duration: scene.fade } }
    Behavior on ground { ColorAnimation { duration: scene.fade } }
    Behavior on groundA { NumberAnimation { duration: scene.fade } }
    Behavior on glowC { ColorAnimation { duration: scene.fade } }
    Behavior on glowA { NumberAnimation { duration: scene.fade } }
    Behavior on gradeC { ColorAnimation { duration: scene.fade } }
    Behavior on gradeA { NumberAnimation { duration: scene.fade } }
    Behavior on dimA { NumberAnimation { duration: scene.fade } }
    Behavior on vignetteC { ColorAnimation { duration: scene.fade } }
    Behavior on vignetteA { NumberAnimation { duration: scene.fade } }
    Behavior on mistA { NumberAnimation { duration: scene.fade } }
    Behavior on starsA { NumberAnimation { duration: scene.fade } }
    Behavior on sunA { NumberAnimation { duration: scene.fade } }
    Behavior on sunX { NumberAnimation { duration: scene.fade; easing.type: Easing.InOutSine } }
    Behavior on sunY { NumberAnimation { duration: scene.fade; easing.type: Easing.InOutSine } }
    Behavior on sunC { ColorAnimation { duration: scene.fade } }
    Behavior on moonA { NumberAnimation { duration: scene.fade } }
    Behavior on moonX { NumberAnimation { duration: scene.fade; easing.type: Easing.InOutSine } }
    Behavior on moonY { NumberAnimation { duration: scene.fade; easing.type: Easing.InOutSine } }
    Behavior on cloudA { NumberAnimation { duration: scene.fade } }
    Behavior on ceilA { NumberAnimation { duration: scene.fade } }
    Behavior on fogA { NumberAnimation { duration: scene.fade } }
    Behavior on fogC { ColorAnimation { duration: scene.fade } }
    Behavior on raysA { NumberAnimation { duration: scene.fade } }
    Behavior on decorA { NumberAnimation { duration: scene.fade } }

    // ---- light and sky ---------------------------------------------------------------------------
    Rectangle { anchors.fill: parent; color: scene.ca(scene.gradeC, scene.gradeA) }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0.03, 0.035, 0.05, scene.dimA) }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: scene.ca(scene.skyTop, scene.skyA) }
            GradientStop { position: 0.18; color: scene.ca(scene.skyMid, scene.skyA * 0.72) }
            GradientStop { position: 0.42; color: scene.ca(scene.skyMid, scene.skyA * 0.2) }
            GradientStop { position: 0.62; color: scene.ca(scene.skyMid, 0) }
            GradientStop { position: 0.84; color: scene.ca(scene.ground, 0) }
            GradientStop { position: 1.0; color: scene.ca(scene.ground, scene.groundA) }
        }
    }

    // Horizon light: east (left) before noon, west (right) after, overhead at night/noon.
    Glow {
        width: scene.width * (scene.look.glowSide === 0 ? 1.3 : 0.95)
        height: scene.height * 1.15
        x: scene.look.glowSide < 0 ? -width * 0.5 : scene.look.glowSide > 0 ? scene.width - width * 0.5 : (scene.width - width) / 2
        y: scene.look.glowSide === 0 ? -height * 0.62 : scene.height * 0.3 - height / 2
        color: scene.glowC
        opacity: scene.glowA
    }

    // Early-morning ground mist.
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: parent.height * 0.45
        visible: scene.mistA > 0.005
        opacity: scene.mistA * (0.85 + 0.15 * Math.sin(scene.t * 0.07))
        gradient: Gradient {
            GradientStop { position: 0; color: "#00f2f4f8" }
            GradientStop { position: 0.7; color: "#b0f2f4f8" }
            GradientStop { position: 1; color: "#e0f2f4f8" }
        }
    }

    Glow { anchors.fill: parent; invert: true; color: scene.vignetteC; opacity: scene.vignetteA }

    // ---- stars, sun, moon --------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: scene.starsA
        visible: opacity > 0.01
        Repeater {
            model: 110
            delegate: Rectangle {
                required property int index
                readonly property real fx: Look.rnd(index, 81)
                readonly property real fy: 0.5 * Math.pow(Look.rnd(index, 82), 1.3)
                readonly property real r3: Look.rnd(index, 83)
                readonly property real r4: Look.rnd(index, 84)
                visible: Look.offFocus(fx, fy) > 1.05
                x: fx * scene.width
                y: fy * scene.height
                width: (1 + 1.9 * r3 * r3) * scene.k * 1.2
                height: width
                radius: width / 2
                color: r4 < 0.2 ? "#cfe0ff" : r4 > 0.9 ? "#ffe9c9" : "#ffffff"
                // Only every fourth star twinkles: one binding per star per frame adds up.
                opacity: (0.35 + 0.65 * r3) * (index % 4 === 0 ? 0.62 + 0.38 * Math.sin(scene.t * (0.6 + 1.6 * r4) + fx * 40) : 0.8)
            }
        }
    }

    Item {
        id: sun
        x: scene.sunX * scene.width
        y: scene.sunY * scene.height
        opacity: scene.sunA
        visible: opacity > 0.01
        Rays {
            width: scene.height * 2; height: width
            x: -width / 2; y: -height / 2
            color: scene.sunC
            visible: scene.raysA > 0.01
            opacity: scene.raysA * (0.75 + 0.25 * Math.sin(scene.t * 0.23))
            rotation: (scene.t * 0.8) % 360
        }
        Glow { width: scene.height * 1.5; height: width; x: -width / 2; y: -height / 2; color: scene.sunC; opacity: 0.7 }
        Glow { width: scene.height * 0.45; height: width; x: -width / 2; y: -height / 2; color: scene.sunC; opacity: 0.85 }
        Glow { width: scene.height * 0.1; height: width; x: -width / 2; y: -height / 2; color: "#fffdf4"; core: 0.4 }
    }

    Item {
        id: moon
        readonly property real r: scene.height * scene.look.moonR
        x: scene.moonX * scene.width
        y: scene.moonY * scene.height
        opacity: scene.moonA
        visible: opacity > 0.01
        Glow {
            width: moon.r * (scene.look.moonFull ? 16 : 9); height: width
            x: -width / 2; y: -height / 2
            color: "#c9dcff"
            opacity: scene.look.moonFull ? 0.5 : 0.32
        }
        Moon { width: moon.r * 2; height: width; x: -moon.r; y: -moon.r; full: scene.look.moonFull }
    }
    // Full-moon light washing the scene silver.
    Glow {
        visible: scene.look.moonFull
        width: scene.width * 1.1; height: scene.height * 1.4
        x: scene.moonX * scene.width - width / 2; y: scene.moonY * scene.height - height / 2
        color: "#b8ccff"
        opacity: 0.16 * scene.moonA
    }

    Loader {
        anchors.fill: parent
        active: scene.look.rainbow
        sourceComponent: Rainbow { opacity: scene.look.rainbowA }
    }

    Loader {
        anchors.fill: parent
        active: scene.look.meteors
        sourceComponent: Meteors { t: scene.t; k: scene.k }
    }

    // ---- clouds ------------------------------------------------------------------------------------
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: parent.height * 0.5
        visible: scene.ceilA > 0.005
        gradient: Gradient {
            GradientStop { position: 0; color: scene.ca(scene.ceilC, scene.ceilA) }
            GradientStop { position: 0.45; color: scene.ca(scene.ceilC, scene.ceilA * 0.45) }
            GradientStop { position: 1; color: scene.ca(scene.ceilC, 0) }
        }
    }

    Item {
        anchors.fill: parent
        opacity: scene.cloudA
        visible: opacity > 0.01
        Repeater {
            model: 9
            delegate: Item {
                required property int index
                readonly property bool shown: index < Math.round(scene.look.cover * 9)
                readonly property real span: scene.width + width
                readonly property real speed: scene.width * 0.006 * (0.5 + Look.rnd(index, 13))
                width: scene.width * (0.3 + 0.25 * Look.rnd(index, 11)) * (1 + scene.look.flat * 0.5)
                height: scene.height * (0.17 + 0.12 * Look.rnd(index, 12)) * (1 - scene.look.flat * 0.3)
                x: ((Look.rnd(index, 14) * span + scene.t * speed) % span) - width
                y: scene.height * (-0.07 + 0.25 * Look.rnd(index, 15)) * (1 - scene.look.flat * 0.4)
                opacity: shown ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 4000 } }
                Cloud { anchors.fill: parent; seed: index; lit: scene.look.cloudLit; shade: scene.look.cloudShade; flat: scene.look.flat }
            }
        }
    }

    // Thunder: a slow glow deep in the clouds, never a strobe.
    Glow {
        readonly property real local: ((scene.t - 11.2) % 13 + 13) % 13
        readonly property int cyc: Math.floor((scene.t - 11.2) / 13)
        visible: scene.look.lightning && local < 2.6
        width: scene.width * 0.6; height: scene.height * 0.5
        x: scene.width * (0.05 + 0.55 * Look.rnd(cyc, 91)); y: -height * 0.2
        color: "#cdd8ff"
        opacity: 0.42 * (local < 0.5 ? Math.sin(local / 0.5 * Math.PI / 2) : Math.pow(Math.max(0, 1 - (local - 0.5) / 2.1), 2))
    }

    // ---- fog, precipitation ------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        // a blizzard gusts: the white haze swells and thins
        opacity: scene.fogA * (scene.look.blizzard ? 0.75 + 0.25 * Math.sin(scene.t * 0.37) : 1)
        visible: opacity > 0.01
        Rectangle { anchors.fill: parent; color: scene.ca(scene.fogC, 0.14) }
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                readonly property real cy: [0.2, 0.5, 0.72, 0.9][index]
                readonly property real a: [0.34, 0.16, 0.3, 0.42][index]
                width: scene.width * 1.6
                height: scene.height * 0.38
                x: -scene.width * 0.3 + Math.sin(scene.t * (0.025 + 0.01 * index) + index * 2) * scene.width * 0.12
                y: scene.height * cy - height / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: scene.ca(scene.fogC, 0) }
                    GradientStop { position: 0.5; color: scene.ca(scene.fogC, a) }
                    GradientStop { position: 1; color: scene.ca(scene.fogC, 0) }
                }
            }
        }
    }

    Precip {
        anchors.fill: parent
        kind: scene.look.precip
        density: scene.look.density
        tint: scene.look.precipC
        t: scene.t
        k: scene.k
    }

    // ---- season ------------------------------------------------------------------------------------
    SeasonDecor {
        anchors.fill: parent
        look: scene.look
        t: scene.t
        k: scene.k
        opacity: scene.decorA
    }
}
