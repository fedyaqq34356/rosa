pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    readonly property bool enabled: Prefs.weatherEnabled

    readonly property int every:
        Math.max(5, Prefs.weatherEveryMin) * 60 * 1000

    property int watchers: 0

    function hold()    { root.watchers++; }
    function release() { root.watchers = Math.max(0, root.watchers - 1); }

    readonly property bool wanted: root.enabled && root.watchers > 0

    property real fetchedAt: 0

    function fresh() {
        return root.fetchedAt > 0 && (Date.now() - root.fetchedAt) < root.every;
    }

    onWantedChanged: if (root.wanted) root.refresh(false)

    readonly property string place: {
        const env = Quickshell.env("WEATHER_PLACE");
        if (env && env !== "")
            return encodeURIComponent(env);
        return Prefs.weatherPlace !== "" ? encodeURIComponent(Prefs.weatherPlace) : "";
    }

    onPlaceChanged: if (root.wanted) refetch.restart()

    Timer {
        id: refetch
        interval: 400
        onTriggered: root.refresh(true)
    }

    property real temp: 0
    property real feels: 0
    property int humidity: 0
    property real wind: 0
    property string text: ""
    property string city: ""
    property int code: 113
    property bool day: true
    property var forecast: []

    property string soonKind: ""
    property real soonAt: 0
    property int soonChance: 0

    function isSnow(c) {
        return c === 179 || c === 227 || c === 230 || (c >= 320 && c <= 338)
            || c === 350 || c === 368 || c === 371 || c === 374 || c === 377
            || c === 392 || c === 395;
    }
    function isRain(c) {
        return !root.isSnow(c) && c >= 176 && c <= 389 && c !== 248 && c !== 260;
    }

    function findSoon(days) {
        const now = Date.now();
        let best = null;
        for (const d of days || []) {
            for (const h of d.hourly || []) {
                const parts = String(d.date).split("-").map(Number);
                const at = new Date(parts[0], parts[1] - 1, parts[2],
                                    Math.floor(Number(h.time) / 100), 0).getTime();
                if (at + 3 * 3600000 <= now || at > now + 3 * 3600000)
                    continue;
                const c = Number(h.weatherCode);
                const rain = Number(h.chanceofrain) || 0;
                const snow = Number(h.chanceofsnow) || 0;
                let kind = "";
                if (snow >= 50 || root.isSnow(c))
                    kind = "snow";
                else if (rain >= 50 || root.isRain(c))
                    kind = "rain";
                if (kind !== "" && (!best || at < best.at))
                    best = { kind: kind, at: Math.max(at, now),
                             chance: Math.max(rain, snow) };
            }
        }
        const falling = root.isRain(root.code) || root.isSnow(root.code);
        root.soonKind = best && !falling ? best.kind : "";
        root.soonAt = best ? best.at : 0;
        root.soonChance = best ? best.chance : 0;
    }
    property bool ready: false

    function kindFor(c) {
        if (c === 113) return 0;
        if (c === 116) return 1;
        if (c === 119 || c === 122) return 2;
        if (c === 143 || c === 248 || c === 260) return 3;
        if (c === 200 || (c >= 386 && c <= 395)) return 7;
        if (root.isSnow(c)) return 6;
        if (c === 176 || c === 263 || c === 266 || c === 293 || c === 296 || c === 353) return 4;
        if (root.isRain(c)) return 5;
        return 2;
    }
    function amountFor(c) {
        if (c === 308 || c === 314 || c === 359 || c === 389 || c === 395 || c === 338) return 1.0;
        if (c === 302 || c === 305 || c === 356 || c === 332 || c === 335) return 0.8;
        return 0.6;
    }
    readonly property int kind: root.kindFor(root.code)
    readonly property real amount: root.amountFor(root.code)

    property int nowMin: 0
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const d = new Date();
            root.nowMin = d.getHours() * 60 + d.getMinutes();
        }
    }
    readonly property real sunH: {
        const t = root.forecast.length > 0 ? root.forecast[0] : null;
        const rise = t && t.rise >= 0 ? t.rise : 6 * 60;
        const set = t && t.set >= 0 ? t.set : 21 * 60;
        const m = root.nowMin;
        if (m >= rise && m <= set)
            return Math.sin(Math.PI * (m - rise) / Math.max(1, set - rise));
        const gap = m < rise ? rise - m : m - set;
        return -Math.min(1, gap / 90);
    }
    readonly property real nightK: Math.max(0, Math.min(1, (0.08 - root.sunH) / 0.35))
    readonly property real warmK: Math.exp(-Math.pow((root.sunH - 0.06) / 0.16, 2))

    function clockMin(t) {
        const m = /^(\d{1,2}):(\d{2})\s*(AM|PM)?$/i.exec(String(t || "").trim());
        if (!m) return -1;
        let h = Number(m[1]) % 12;
        if (!m[3]) h = Number(m[1]);
        else if (m[3].toUpperCase() === "PM") h += 12;
        return h * 60 + Number(m[2]);
    }
    property string error: ""

    function glyphFor(code, daylight) {
        const c = code;
        if (c === 113) return daylight ? "󰖙" : "󰖔";
        if (c === 116 || c === 119) return daylight ? "󰖕" : "󰼱";
        if (c === 122 || c === 143) return "󰖐";
        if (c >= 176 && c <= 293) return "󰖗";
        if (c >= 296 && c <= 314) return "󰖖";
        if (c >= 317 && c <= 377) return "󰖘";
        if (c >= 386 && c <= 395) return "󰙾";
        if (c === 248 || c === 260) return "󰖑";
        return "󰖐";
    }

    readonly property string glyph: {
        const c = root.code;
        if (c === 113) return root.day ? "󰖙" : "󰖔";
        if (c === 116 || c === 119) return root.day ? "󰖕" : "󰼱";
        if (c === 122 || c === 143) return "󰖐";
        if (c >= 176 && c <= 293) return "󰖗";
        if (c >= 296 && c <= 314) return "󰖖";
        if (c >= 317 && c <= 377) return "󰖘";
        if (c >= 386 && c <= 395) return "󰙾";
        if (c === 248 || c === 260) return "󰖑";
        return "󰖐";
    }

    readonly property color tint: {
        const c = root.code;
        if (!root.day) return Colors.accentAlt;
        if (c === 113) return Colors.warn;
        if (c >= 386) return Colors.bad;
        if (c >= 176) return Colors.accentAlt;
        return Colors.fgDim;
    }

    function refresh(force) {
        if (!root.enabled)
            return;
        if (!force && root.fresh())
            return;
        fetch.running = false;
        fetch.running = true;
    }

    Process {
        id: fetch

        command: ["curl", "-sf", "--max-time", "12",
                  "https://wttr.in/" + root.place + "?format=j1"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") {
                    root.error = I18n.t("weather.noAnswer");
                    return;
                }
                try {
                    const j = JSON.parse(text);
                    const cur = j.current_condition[0];
                    const area = j.nearest_area && j.nearest_area[0];

                    const num = (v, old) => { const n = Number(v); return v === undefined || v === null || v === "" || !isFinite(n) ? old : n; };
                    root.temp = num(cur.temp_C, root.temp);
                    root.feels = num(cur.FeelsLikeC, root.temp);
                    root.humidity = num(cur.humidity, root.humidity);
                    root.wind = num(cur.windspeedKmph, root.wind);
                    root.code = num(cur.weatherCode, root.code);
                    root.text = cur.weatherDesc && cur.weatherDesc[0]
                        ? cur.weatherDesc[0].value : "";
                    root.city = area && area.areaName && area.areaName[0]
                        ? area.areaName[0].value : "";

                    const hour = new Date().getHours();
                    root.day = hour >= 6 && hour < 21;

                    const days = [];
                    for (const d of j.weather.slice(0, 3)) {
                        days.push({
                            date: d.date,
                            min: Number(d.mintempC),
                            max: Number(d.maxtempC),
                            code: Number(d.hourly[4].weatherCode),
                            rise: root.clockMin(d.astronomy && d.astronomy[0] ? d.astronomy[0].sunrise : ""),
                            set: root.clockMin(d.astronomy && d.astronomy[0] ? d.astronomy[0].sunset : "")
                        });
                    }
                    root.forecast = days;
                    root.findSoon(j.weather.slice(0, 2));

                    root.error = "";
                    root.ready = true;
                    root.fetchedAt = Date.now();
                    root.save();
                } catch (e) {
                    root.error = I18n.t("weather.badParse");
                }
            }
        }
    }

    Timer {
        interval: root.every
        running: root.wanted
        repeat: true
        onTriggered: root.refresh(true)
    }

    function save() {
        cache.temp = root.temp;
        cache.code = root.code;
        cache.text = root.text;
        cache.city = root.city;
        cache.fetchedAt = root.fetchedAt;
        cache.forecast = JSON.stringify(root.forecast);
        store.writeAdapter();
    }

    FileView {
        id: store
        path: Quickshell.statePath("weather.json")
        onLoaded: {
            if (root.ready || cache.text === "")
                return;
            root.temp = cache.temp;
            root.code = cache.code;
            root.text = cache.text;
            root.city = cache.city;
            root.fetchedAt = cache.fetchedAt;
            try {
                root.forecast = JSON.parse(cache.forecast || "[]");
            } catch (e) {
                root.forecast = [];
            }
            root.ready = true;
        }
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                store.writeAdapter();
        }

        JsonAdapter {
            id: cache
            property real temp: 0
            property int code: 113
            property string text: ""
            property string city: ""
            property real fetchedAt: 0
            property string forecast: "[]"
        }
    }
}
