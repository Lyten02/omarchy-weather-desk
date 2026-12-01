.pragma library
// The one visual contract of Weather Desk: state {weather, phase, season, rare} -> scene parameters.
// shell.qml (live desktop layer) and preview.qml (fixtures) both draw through Scene.qml, which reads only
// compose(); nothing here knows where the state came from.
//
// Ids (from weather-desk-state, one JSON object per run):
//   weather  clear fair partly_cloudy overcast fog drizzle rain showers snow thunder | unknown (service value)
//   phase    deep_night predawn dawn sunrise early_morning morning midday afternoon sunset twilight
//   season   winter spring summer autumn
//   rare     null | one of RARES. A valid rare id is always drawn, whatever weather/phase/season say:
//            the state program already decides whether it is natural, and manual picks bypass that on purpose.
// Missing/unknown phase or season falls back to the local clock/month, weather to "unknown", rare to null.
//
// Colours are "#rrggbb" strings; Scene converts them. East (morning sun) is the left edge, west the right.

var WEATHERS = ["clear", "fair", "partly_cloudy", "overcast", "fog", "drizzle", "rain", "showers", "snow", "thunder", "unknown"]
var PHASES = ["deep_night", "predawn", "dawn", "sunrise", "early_morning", "morning", "midday", "afternoon", "sunset", "twilight"]
var SEASONS = ["winter", "spring", "summer", "autumn"]
var RARES = ["rainbow", "blizzard", "full_moon", "meteors"]

// Frozen preview clock: meteors and the thunder glow are timed to be mid-way at this t.
var PREVIEW_T = 12

function rnd(i, k) {
    var x = Math.sin(i * 127.1 + k * 311.7) * 43758.5453
    return x - Math.floor(x)
}

function clamp01(x) { return x < 0 ? 0 : x > 1 ? 1 : x }

function rgb(h) {
    var n = parseInt(h.slice(1), 16)
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255]
}

function hex(c) {
    var s = "#"
    for (var i = 0; i < 3; i++) {
        var v = Math.round(Math.max(0, Math.min(255, c[i]))).toString(16)
        s += v.length < 2 ? "0" + v : v
    }
    return s
}

function mix(a, b, t) {
    var x = rgb(a), y = rgb(b)
    t = clamp01(t)
    return hex([x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t])
}

function css(h, a) {
    var c = rgb(h)
    return "rgba(" + c[0] + "," + c[1] + "," + c[2] + "," + clamp01(a).toFixed(3) + ")"
}

// Rough local-clock fallbacks, used only when the state program gave nothing usable.
function clockPhase(d) {
    var h = d.getHours() + d.getMinutes() / 60
    if (h < 4.5) return "deep_night"
    if (h < 5.5) return "predawn"
    if (h < 6.3) return "dawn"
    if (h < 7.2) return "sunrise"
    if (h < 9) return "early_morning"
    if (h < 11.5) return "morning"
    if (h < 14.5) return "midday"
    if (h < 17) return "afternoon"
    if (h < 18.5) return "sunset"
    if (h < 20) return "twilight"
    return "deep_night"
}

function clockSeason(d) {
    var m = d.getMonth()
    if (m === 11 || m < 2) return "winter"
    if (m < 5) return "spring"
    if (m < 8) return "summer"
    return "autumn"
}

function parse(text) {
    try {
        var o = JSON.parse(String(text).trim())
        return o && typeof o === "object" ? o : null
    } catch (e) {
        return null
    }
}

function normalize(o, d) {
    o = o && typeof o === "object" && !Array.isArray(o) ? o : {}
    d = d || new Date()
    return {
        weather: WEATHERS.indexOf(o.weather) >= 0 ? o.weather : "unknown",
        phase: PHASES.indexOf(o.phase) >= 0 ? o.phase : clockPhase(d),
        season: SEASONS.indexOf(o.season) >= 0 ? o.season : clockSeason(d),
        rare: RARES.indexOf(o.rare) >= 0 ? o.rare : null
    }
}

// WEATHER_DESK_PREVIEW: one state object or an array of them.
function previewCells(text) {
    var o = text ? parse(text) : null
    var list = Array.isArray(o) ? o : o ? [o] : SEASONS.map(function (s) { return { weather: "clear", phase: "midday", season: s } })
    var d = new Date()
    return list.map(function (c) { return normalize(c, d) })
}

// Calm focal area (lower-centre ellipse where a wallpaper's subject usually sits; no stars there):
// > 1 outside, < 1 inside.
function offFocus(fx, fy) {
    var dx = (fx - 0.56) / 0.42, dy = (fy - 0.64) / 0.54
    return Math.sqrt(dx * dx + dy * dy)
}

// ---- phases --------------------------------------------------------------------------------------
// top/mid: sky wash; glow: horizon light (side -1 east/left, 1 west/right, 0 overhead); grade: whole-screen
// colour cast; night: star visibility; sun/moon: [x, y] as screen fractions or null; lit/shade: cloud light.
var PHASE = {
    deep_night:    { top: "#050918", mid: "#0c1734", glow: "#1d2c62", side: 0,  glowA: 0.18, grade: "#030714", gradeA: 0.30, night: 1.0,
                     sun: null, sunC: "#ffffff", moon: [0.80, 0.11], lit: "#3c4b72", shade: "#0a0e1e", ground: "#02040c", skyA: 0.62 },
    predawn:       { top: "#0a1030", mid: "#1d2456", glow: "#4a4a9a", side: -1, glowA: 0.42, grade: "#080c26", gradeA: 0.22, night: 0.75,
                     sun: null, sunC: "#ffffff", moon: [0.90, 0.25], lit: "#5a5f98", shade: "#151936", ground: "#05061a", skyA: 0.58 },
    dawn:          { top: "#1b2154", mid: "#7a4c8e", glow: "#ff8fa6", side: -1, glowA: 0.62, grade: "#281634", gradeA: 0.13, night: 0.32,
                     sun: null, sunC: "#ffc0a0", moon: null, lit: "#e89cb4", shade: "#43305e", ground: "#140a1c", skyA: 0.52 },
    sunrise:       { top: "#2c3f7c", mid: "#f2875a", glow: "#ffad45", side: -1, glowA: 0.78, grade: "#3a1d0c", gradeA: 0.07, night: 0.05,
                     sun: [0.05, 0.30], sunC: "#ffc66a", moon: null, lit: "#ffb08a", shade: "#77476a", ground: "#2a1408", skyA: 0.5 },
    early_morning: { top: "#4d7cc0", mid: "#efc48a", glow: "#ffd98c", side: -1, glowA: 0.55, grade: "#ffc878", gradeA: 0.035, night: 0.0,
                     sun: [0.13, 0.16], sunC: "#ffeab4", moon: null, lit: "#fff0dc", shade: "#a6b2c8", ground: "#d8e6f0", skyA: 0.44, mist: 0.16 },
    morning:       { top: "#2f7ad8", mid: "#7cb6ec", glow: "#fff0bc", side: -1, glowA: 0.34, grade: "#e9f4ff", gradeA: 0.0, night: 0.0,
                     sun: [0.25, 0.07], sunC: "#fff4d2", moon: null, lit: "#ffffff", shade: "#b4c3d8", ground: "#9fc0dc", skyA: 0.42 },
    midday:        { top: "#2471dc", mid: "#66aaf2", glow: "#fffbe8", side: 0,  glowA: 0.3, grade: "#ffffff", gradeA: 0.0, night: 0.0,
                     sun: [0.50, 0.03], sunC: "#fffaf0", moon: null, lit: "#ffffff", shade: "#c0cddd", ground: "#a6c8e6", skyA: 0.42 },
    afternoon:     { top: "#3874c8", mid: "#e8bd76", glow: "#ffc566", side: 1,  glowA: 0.42, grade: "#ffd9a0", gradeA: 0.03, night: 0.0,
                     sun: [0.76, 0.08], sunC: "#ffe39c", moon: null, lit: "#fff2d8", shade: "#b5a48c", ground: "#c9a878", skyA: 0.42 },
    sunset:        { top: "#3a2969", mid: "#ff7843", glow: "#ff5a36", side: 1,  glowA: 0.8,  grade: "#3c1206", gradeA: 0.09, night: 0.05,
                     sun: [0.94, 0.30], sunC: "#ff9648", moon: null, lit: "#ff9a6c", shade: "#592848", ground: "#2c0c10", skyA: 0.52 },
    twilight:      { top: "#121842", mid: "#5b3f8c", glow: "#c96a9c", side: 1,  glowA: 0.44, grade: "#0c0f2c", gradeA: 0.18, night: 0.5,
                     sun: null, sunC: "#ffffff", moon: [0.17, 0.15], lit: "#8a6caa", shade: "#20203f", ground: "#08081a", skyA: 0.56 }
}

// ---- weather -------------------------------------------------------------------------------------
// cover: clouds 0..1; dark: storm darkness; dull: sky greyed; vis: sun/moon/stars getting through;
// flat: stratus instead of cumulus; precip + density; dimA: extra darkening.
var WEATHER = {
    clear:         { cover: 0.0,  dark: 0.0,  dull: 0.0,  vis: 1.0,  fog: 0.0,  flat: 0.0, precip: "none",    density: 0,   dimA: 0.0 },
    fair:          { cover: 0.24, dark: 0.0,  dull: 0.0,  vis: 1.0,  fog: 0.0,  flat: 0.0, precip: "none",    density: 0,   dimA: 0.0 },
    partly_cloudy: { cover: 0.52, dark: 0.12, dull: 0.1,  vis: 0.8,  fog: 0.0,  flat: 0.1, precip: "none",    density: 0,   dimA: 0.02 },
    overcast:      { cover: 1.0,  dark: 0.45, dull: 0.6,  vis: 0.12, fog: 0.08, flat: 0.75, precip: "none",   density: 0,   dimA: 0.07 },
    fog:           { cover: 0.3,  dark: 0.1,  dull: 0.5,  vis: 0.35, fog: 0.9,  flat: 0.9, precip: "none",    density: 0,   dimA: 0.02 },
    drizzle:       { cover: 0.85, dark: 0.3,  dull: 0.45, vis: 0.22, fog: 0.15, flat: 0.55, precip: "drizzle", density: 1,  dimA: 0.05 },
    rain:          { cover: 1.0,  dark: 0.55, dull: 0.6,  vis: 0.06, fog: 0.12, flat: 0.6, precip: "rain",    density: 1,   dimA: 0.09 },
    showers:       { cover: 0.66, dark: 0.4,  dull: 0.22, vis: 0.6,  fog: 0.0,  flat: 0.1, precip: "showers", density: 1,   dimA: 0.04 },
    snow:          { cover: 0.9,  dark: 0.18, dull: 0.5,  vis: 0.25, fog: 0.12, flat: 0.5, precip: "snow",    density: 1,   dimA: 0.0 },
    thunder:       { cover: 1.0,  dark: 0.82, dull: 0.7,  vis: 0.0,  fog: 0.05, flat: 0.3, precip: "thunder", density: 1,   dimA: 0.14 },
    unknown:       { cover: 0.0,  dark: 0.0,  dull: 0.25, vis: 0.6,  fog: 0.0,  flat: 0.0, precip: "none",    density: 0,   dimA: 0.0 }
}

// ---- seasons -------------------------------------------------------------------------------------
// Season tints the sky and the light, and owns one decor: winter frost crystals and glints, spring
// petals and blossom light, summer god rays and golden motes (fireflies at night), autumn leaves and
// amber light. Decor never adds precipitation: snow only falls when the weather (or a rare event) says so.
var SEASON = {
    winter: { tint: "#bfe2ff", skyAmt: 0.16, accent: "#9fd6ff", accent2: "#e8f6ff", grade: "#7fb8ff", gradeA: 0.05, cloud: "#e2f0ff", decor: "frost" },
    spring: { tint: "#ffd2e8", skyAmt: 0.10, accent: "#ff9cc8", accent2: "#8fe3a0", grade: "#ffc4de", gradeA: 0.025, cloud: "#fff0f6", decor: "petals" },
    summer: { tint: "#ffd58a", skyAmt: 0.10, accent: "#ffc04a", accent2: "#fff0b0", grade: "#ffb347", gradeA: 0.045, cloud: "#fff6e0", decor: "summer" },
    autumn: { tint: "#ffb070", skyAmt: 0.14, accent: "#ff8a3d", accent2: "#d9542a", grade: "#ff7a2a", gradeA: 0.05, cloud: "#ffe2c4", decor: "leaves" }
}

function compose(weather, phase, season, rare) {
    var P = PHASE[phase] || PHASE.midday
    var W = WEATHER[weather] || WEATHER.unknown
    var S = SEASON[season] || SEASON.summer
    var night = P.night
    var gray = night > 0.5 ? "#151a26" : "#7c8594"
    var L = {}

    L.night = night
    L.skyTop = mix(mix(P.top, S.tint, S.skyAmt * 0.6), gray, W.dull)
    L.skyMid = mix(mix(P.mid, S.tint, S.skyAmt), gray, W.dull * 0.85)
    L.skyA = P.skyA * (night > 0.3 ? 1 : 0.78) * (1 - W.dark * 0.15)
    L.ground = mix(P.ground, S.accent, 0.18)
    L.groundA = 0.16 + 0.06 * night
    L.glow = mix(P.glow, S.accent, 0.14)
    L.glowSide = P.side
    L.glowA = P.glowA * (1 - W.dull * 0.75)
    L.grade = mix(P.grade, S.grade, 0.35)
    L.gradeA = P.gradeA + S.gradeA * (1 - night * 0.5)
    L.dimA = W.dimA
    L.vignette = night > 0.5 ? "#01020a" : mix(P.shade, "#000000", 0.8)
    L.vignetteA = 0.26 + 0.18 * night + W.dark * 0.12
    L.mist = (P.mist || 0) * (1 - W.dark)

    L.stars = night * W.vis * (1 - W.cover * 0.85)
    L.sunA = P.sun ? W.vis : 0
    L.sunX = P.sun ? P.sun[0] : 0.5
    L.sunY = P.sun ? P.sun[1] : -0.3
    L.sunC = mix(P.sunC, S.accent, 0.12)

    L.moonFull = rare === "full_moon"
    if (P.moon) {
        L.moonX = P.moon[0]; L.moonY = P.moon[1]
        L.moonA = L.moonFull ? Math.max(0.85, W.vis) : 0.25 + 0.75 * W.vis
        if (W.vis < 0.1 && !L.moonFull) L.moonA = 0
    } else if (L.moonFull) {
        // A pale daytime full moon, opposite the sun.
        L.moonX = P.sun && P.sun[0] > 0.5 ? 0.16 : 0.84
        L.moonY = 0.12
        L.moonA = 0.75
    } else {
        L.moonX = 0.84; L.moonY = -0.3; L.moonA = 0
    }
    L.moonR = L.moonFull ? 0.05 : 0.032

    L.cover = W.cover
    L.flat = W.flat
    L.cloudLit = mix(mix(mix(P.lit, S.cloud, 0.18), gray, W.dark * 0.6), "#000000", W.dark * 0.35)
    L.cloudShade = mix(P.shade, "#07080e", W.dark * 0.6)
    L.cloudA = W.cover > 0 ? 0.5 + 0.38 * W.cover : 0
    L.ceil = W.cover >= 0.85 ? 0.22 + 0.4 * W.dark : 0

    L.fog = W.fog
    L.fogC = mix(mix(P.lit, "#cfd4dc", 0.45), S.cloud, 0.12)

    L.precip = W.precip
    L.density = W.density
    L.precipC = W.precip === "snow" ? mix("#ffffff", P.lit, 0.15) : mix(P.lit, "#e6eef9", 0.55)
    L.lightning = weather === "thunder"

    L.rainbow = rare === "rainbow"
    L.rainbowA = night > 0.5 ? 0.28 : 0.4
    L.meteors = rare === "meteors"
    L.blizzard = rare === "blizzard"
    if (L.blizzard) {
        L.precip = "blizzard"
        L.density = 1
        L.precipC = "#f4f8ff"
        L.fog = Math.max(L.fog, 0.4)
        L.fogC = mix(L.fogC, "#e8eef6", 0.5)
        L.cover = Math.max(L.cover, 0.8)
        L.cloudA = Math.max(L.cloudA, 0.8)
        L.ceil = Math.max(L.ceil, 0.35)
        L.stars *= 0.2
        L.sunA *= 0.35
    }

    L.season = season
    L.decor = S.decor
    L.accent = S.accent
    L.accent2 = S.accent2
    var wet = L.precip !== "none"
    L.decorA = (night > 0.5 ? 0.62 : 1) * (wet ? 0.72 : 1) * (L.blizzard ? 0.6 : 1)
    L.rays = S.decor === "summer" && night < 0.5 && L.sunA > 0.3 ? L.sunA : 0
    L.fireflies = S.decor === "summer" && night >= 0.3 && !wet
    return L
}
