import QtQuick
import "Look.js" as Look

// Falling rain streaks or snow flakes. Cheap by construction: particles sit still inside three depth
// layers (far ones thin, slow and faint), and only the layers move. Each layer holds two copies of the
// same field stacked vertically and scrolls by (t * speed) mod field height, so it wraps seamlessly;
// snow layers are split into groups that sway with their own phase. Per frame that is about a dozen
// bindings instead of one per particle. Position is a pure function of the scene clock t, so a frozen t
// gives a stable still. The field is rotated for wind instead of computing slanted paths.
Item {
    id: pr

    property string kind: "none"   // none drizzle rain showers thunder snow blizzard
    property real density: 1
    property real t: 0
    property real k: 1
    property color tint: "white"

    readonly property bool snowy: kind === "snow" || kind === "blizzard"
    readonly property real angle: ({ drizzle: 5, rain: 10, showers: 8, thunder: 16, snow: 6, blizzard: 52 })[kind] || 0
    // The rotated field must still cover the whole screen.
    readonly property real rad: angle * Math.PI / 180
    readonly property real fieldW: width * Math.cos(rad) + height * Math.sin(rad) + 40 * k
    readonly property real fieldH: width * Math.sin(rad) + height * Math.cos(rad) + 40 * k
    // Densities are per 2560x1440 of screen; the field is larger than the screen when tilted.
    readonly property real areaK: (fieldW * fieldH) / (2560 * 1440)
    readonly property int count: kind === "none" ? 0
        : Math.round(density * areaK * ({ drizzle: 150, rain: 270, showers: 240, thunder: 320, snow: 240, blizzard: 190 })[kind])
    readonly property real fall: ({ drizzle: 0.85, rain: 1.6, showers: 1.75, thunder: 2.0, snow: 0.075, blizzard: 0.6 })[kind] || 0
    readonly property real alpha: ({ drizzle: 0.36, rain: 0.55, showers: 0.58, thunder: 0.62, snow: 0.9, blizzard: 0.9 })[kind] || 0
    readonly property real lenK: ({ drizzle: 0.55, rain: 1, showers: 1, thunder: 1.15 })[kind] || 1
    readonly property int groups: kind === "snow" ? 3 : 1
    // Showers come and go. Opacity of the whole field is costly to change (every particle is re-batched),
    // so it moves in 5 % steps: about one change per second instead of one per frame.
    readonly property real gust: kind === "showers"
        ? Math.round(20 * (0.15 + 0.85 * Math.pow(0.5 + 0.5 * Math.sin(t * 0.19 + 1.7 * Math.sin(t * 0.053)), 1.3))) / 20
        : 1

    Item {
        id: field
        anchors.centerIn: parent
        width: pr.fieldW
        height: pr.fieldH
        rotation: pr.angle
        opacity: pr.gust
        visible: pr.count > 0

        Repeater {
            model: pr.count > 0 ? 3 : 0
            delegate: Item {
                id: band   // not "layer": that name is Item's own layer property inside nested items
                required property int index
                readonly property int li: index
                readonly property real depth: [0.35, 0.65, 1.0][index]
                // share of particles: more far ones than near ones
                readonly property int n: Math.round(pr.count * [0.45, 0.33, 0.22][index] / pr.groups)
                readonly property real speed: pr.height * pr.fall * (pr.snowy ? 0.5 + 0.9 * depth : 0.6 + 0.7 * depth)
                width: field.width
                height: field.height * 2
                y: ((pr.t * speed) % field.height) - field.height

                Repeater {
                    model: pr.groups
                    delegate: Item {
                        id: grp
                        required property int index
                        readonly property int gi: index
                        width: field.width
                        height: band.height
                        x: pr.snowy ? Math.sin(pr.t * (0.4 + 0.25 * gi + 0.1 * band.li) + gi * 2.1 + band.li) * (14 + 26 * band.depth) * pr.k : 0

                        Repeater {
                            model: 2
                            delegate: Item {
                                id: copy
                                required property int index
                                y: index * field.height
                                width: field.width
                                height: field.height

                                Repeater {
                                    model: pr.snowy ? 0 : band.n
                                    delegate: Rectangle {
                                        required property int index
                                        readonly property int s: (band.li * 4 + grp.gi) * 1000 + index
                                        readonly property real d: band.depth * (0.85 + 0.3 * Look.rnd(s, 3))
                                        readonly property real len: Math.max(5 * pr.k, band.speed * 0.032 * pr.lenK * (0.8 + 0.4 * Look.rnd(s, 4)))
                                        x: Look.rnd(s, 1) * field.width
                                        y: Look.rnd(s, 2) * field.height
                                        width: Math.max(1, 2.1 * pr.k * d)
                                        height: len
                                        radius: width / 2
                                        opacity: pr.alpha * (0.25 + 0.75 * Math.min(1, d))
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: Qt.rgba(pr.tint.r, pr.tint.g, pr.tint.b, 0) }
                                            GradientStop { position: 1; color: pr.tint }
                                        }
                                    }
                                }

                                Repeater {
                                    model: pr.snowy ? band.n : 0
                                    delegate: Item {
                                        required property int index
                                        readonly property int s: (band.li * 4 + grp.gi) * 1000 + index
                                        // The nearest flakes are large, soft and faint, like out-of-focus bokeh.
                                        readonly property bool bokeh: band.li === 2 && Look.rnd(s, 7) < 0.25
                                        readonly property real d: band.depth * (0.85 + 0.3 * Look.rnd(s, 3))
                                        readonly property real size: (bokeh ? 16 + 8 * Look.rnd(s, 6) : 3 + 8 * d * d) * pr.k
                                        x: Look.rnd(s, 1) * field.width
                                        y: Look.rnd(s, 2) * field.height
                                        opacity: pr.alpha * (bokeh ? 0.32 : 0.35 + 0.65 * Math.min(1, d))
                                        // soft halo (calm snow and bokeh only; a blizzard is streaks, and twice the nodes cost CPU)
                                        Rectangle {
                                            readonly property real w: parent.size * (parent.bokeh ? 1 : 2.2)
                                            visible: pr.kind !== "blizzard" || parent.bokeh
                                            x: -w / 2; y: -height / 2
                                            width: w
                                            height: w
                                            radius: w / 2
                                            color: pr.tint
                                            opacity: parent.bokeh ? 0.55 : 0.22
                                        }
                                        Rectangle {
                                            visible: !parent.bokeh
                                            x: -width / 2; y: -height / 2
                                            width: parent.size * (pr.kind === "blizzard" ? 1.2 : 1)
                                            height: pr.kind === "blizzard" ? parent.size * 4 : parent.size
                                            radius: width / 2
                                            color: pr.tint
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
