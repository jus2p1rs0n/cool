import QtQuick
import "."

// 學習走勢：每月總時數連成一條曲線，加上門檻線與一句話的近況。
// 曲線用單調插值，不會在兩個月之間畫出比實際更高或更低的假峰值；本月還沒過完，最後一段畫虛線。
Sheet {
    id: card
    property var source: []                      // [{month:"2026-12", platform, video, practice}]，舊的在前
    // 網站不列出沒有時數的月份：中間缺的補 0，橫軸才是真的時間
    readonly property var months: {
        var out = []
        for (var i = 0; i < source.length; i++) {
            if (out.length) {
                var y = Number(source[i - 1].month.substring(0, 4)), m = Number(source[i - 1].month.substring(5)) + 1
                for (var k = 0; k < 60; k++, m++) {
                    if (m > 12) { m = 1; y++ }
                    var id = y + "-" + (m < 10 ? "0" : "") + m
                    if (id >= source[i].month) break
                    out.push({ month: id, platform: 0, video: 0, practice: 0, none: true })
                }
            }
            out.push(source[i])
        }
        return out
    }
    property int goal: 0                         // 分鐘；0 = 不畫門檻
    property string goalText: ""
    property string updated: ""
    signal picked(string month)

    property int kind: 0
    readonly property string key: ["platform", "video", "practice"][kind]
    readonly property bool goalOn: goal > 0 && kind === 0
    property int hot: -1
    height: 326

    function at(i) { return months[i] ? months[i][key] : 0 }
    function label(m) { return Number(m.substring(5)) + " 月" }
    function span(min) { var t = Math.round(min), h = Math.floor(t / 60); return (h > 0 ? h + " 小時" : "") + (h > 0 && t % 60 ? " " : "") + (t % 60 || h === 0 ? t % 60 + " 分" : "") }
    readonly property int n: months.length
    readonly property bool live: n > 0 && updated.substring(0, 7) === months[n - 1].month      // 最後一個月還在累積
    readonly property int doneCount: live ? n - 1 : n
    // 一句話：只拿過完的月份來比，本月才過幾天時不會看起來像退步
    readonly property string story: {
        if (doneCount < 2) return ""
        var a = at(doneCount - 1), b = at(doneCount - 2), d = a - b
        var s = label(months[doneCount - 1].month) + "比前一個月" + (Math.abs(d) < 1 ? "差不多" : (d > 0 ? "多 " : "少 ") + span(Math.abs(d)))
        if (doneCount >= 3) s += "，近 3 個月平均 " + span((a + b + at(doneCount - 3)) / 3)
        if (goalOn) {
            var run = 0
            while (run < doneCount && at(doneCount - 1 - run) >= goal) run++
            if (run > 1) s += "，連續 " + run + " 個月達標"
        }
        return s
    }

    Text { id: head; x: 28; y: 22; text: "學習走勢"; color: M3.ink; font.pixelSize: M3.tBodyLg + 1; font.weight: Font.Bold }
    Text { x: 28; y: head.y + head.height + 3; width: kinds.x - 44; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: card.story; color: M3.dim; font.pixelSize: M3.tLabel }
    Seg { id: kinds; anchors.right: parent.right; anchors.rightMargin: 22; y: 20; small: true; model: ["總時數", "影片", "學習"]; currentIndex: card.kind; onPicked: (i) => card.kind = i }

    Item {
        id: plot
        x: 66; y: 88; width: parent.width - 66 - 34; height: parent.height - 88 - 46
        readonly property real peak: { var m = card.goalOn ? card.goal * 1.1 : 1; for (var i = 0; i < card.n; i++) m = Math.max(m, card.at(i)); return m }
        // 刻度取整數小時（不到 3 小時用半小時）
        readonly property real step: { var h = peak / 60 / 3, all = [0.5, 1, 2, 3, 4, 5, 6, 8, 10, 15, 20, 30, 40, 50, 100, 200]; for (var i = 0; i < all.length; i++) if (all[i] >= h) return all[i] * 60; return Math.ceil(h / 100) * 6000 }
        readonly property real roof: Math.ceil(peak / step) * step
        function px(i) { return card.n < 2 ? width / 2 : i * width / (card.n - 1) }
        function py(v) { return height * (1 - v / roof) }

        Repeater {
            model: Math.round(plot.roof / plot.step) + 1
            delegate: Item {
                required property int index
                y: plot.py(index * plot.step); width: plot.width
                Rectangle { width: parent.width; height: 1; color: M3.ink; opacity: index === 0 ? 0.22 : 0.08 }
                Text { anchors.right: parent.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.top; text: index * plot.step / 60 + "h"; color: M3.dim; font.pixelSize: M3.tMicro }
            }
        }

        Canvas {
            id: ink
            x: -8; y: -8; width: plot.width + 16; height: plot.height + 16
            readonly property var deps: [card.months, card.kind, card.goalOn, card.goal, plot.roof, width, height, String(M3.accent), M3.dark]
            onDepsChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), n = card.n
                c.reset()
                if (n < 2) return
                c.translate(8, 8)
                var X = [], Y = [], s = [], m = [], i
                for (i = 0; i < n; i++) { X.push(plot.px(i)); Y.push(plot.py(card.at(i))) }
                for (i = 0; i < n - 1; i++) s.push((Y[i + 1] - Y[i]) / (X[i + 1] - X[i]))
                m.push(s[0])
                for (i = 1; i < n - 1; i++) m.push(s[i - 1] * s[i] <= 0 ? 0 : 2 * s[i - 1] * s[i] / (s[i - 1] + s[i]))
                m.push(s[n - 2])
                function run(from, to) {
                    for (var k = from; k < to; k++) { var h = (X[k + 1] - X[k]) / 3; c.bezierCurveTo(X[k] + h, Y[k] + m[k] * h, X[k + 1] - h, Y[k + 1] - m[k + 1] * h, X[k + 1], Y[k + 1]) }
                }
                var g = c.createLinearGradient(0, 0, 0, plot.height)
                g.addColorStop(0, M3.alpha(M3.accent, 0.26)); g.addColorStop(1, M3.alpha(M3.accent, 0.02))
                c.beginPath(); c.moveTo(X[0], plot.height); c.lineTo(X[0], Y[0]); run(0, n - 1); c.lineTo(X[n - 1], plot.height); c.closePath()
                c.fillStyle = g; c.fill()
                var solid = card.live ? n - 2 : n - 1
                c.strokeStyle = M3.accent; c.lineWidth = 2.5; c.lineJoin = "round"; c.lineCap = "round"
                if (solid > 0) { c.beginPath(); c.moveTo(X[0], Y[0]); run(0, solid); c.stroke() }
                if (solid < n - 1) {                                        // QML 的 Canvas 沿貝茲曲線畫虛線會抖，自己切段
                    var a = X[solid], w = X[n - 1] - a, count = Math.max(3, Math.round(Math.hypot(w, Y[n - 1] - Y[solid]) / 11))
                    var h3 = w / 3, y0 = Y[solid], y1 = y0 + m[solid] * h3, y3 = Y[n - 1], y2 = y3 - m[n - 1] * h3
                    var f = function (t) { var u = 1 - t; return u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3 }
                    for (i = 0; i < count; i++) { var t0 = i / count, t1 = (i + 0.5) / count; c.beginPath(); c.moveTo(a + w * t0, f(t0)); c.lineTo(a + w * t1, f(t1)); c.stroke() }
                }
            }
        }

        // 門檻
        Item {
            visible: card.goalOn
            y: plot.py(card.goal); width: plot.width
            Row { spacing: 6; clip: true; width: parent.width; Repeater { model: Math.ceil(plot.width / 14); Rectangle { width: 8; height: 1.5; color: M3.c.error; opacity: 0.75 } } }
            Text { x: card.n && Math.abs(plot.py(card.at(0)) - plot.py(card.goal)) < 26 && Math.abs(plot.py(card.at(card.n - 1)) - plot.py(card.goal)) >= 26 ? parent.width - width - 6 : 6; anchors.bottom: parent.top; anchors.bottomMargin: 3; text: "門檻 " + card.goalText; color: M3.dim; font.pixelSize: M3.tMicro; font.weight: Font.Bold }
        }

        // 滑到的月份
        Rectangle { visible: card.hot >= 0; x: plot.px(Math.max(0, card.hot)) - 0.5; width: 1; height: plot.height; color: M3.ink; opacity: 0.25 }
        Repeater {
            model: card.n
            delegate: Item {
                id: dot
                required property int index
                readonly property bool on: card.hot === index
                readonly property bool end: index === card.n - 1
                x: plot.px(index); y: plot.py(card.at(index))
                Rectangle {
                    anchors.centerIn: parent; width: dot.on ? 15 : 10; height: width; radius: width / 2
                    color: dot.end && card.live ? M3.sheetHi : M3.accent; border.width: 2; border.color: dot.end && card.live ? M3.accent : M3.sheetHi
                    Behavior on width { NumberAnimation { duration: M3.dShort } }
                }
            }
        }
        Repeater {
            model: card.n
            delegate: Text {
                required property int index
                readonly property int every: Math.max(1, Math.ceil(58 * card.n / Math.max(1, plot.width)))
                readonly property string m: card.months[index] ? card.months[index].month : ""
                visible: (card.n - 1 - index) % every === 0
                x: plot.px(index) - width / 2; y: plot.height + 10
                readonly property bool year: index < every || card.months[index - every].month.substring(0, 4) !== m.substring(0, 4)      // 換年的第一個標籤才寫年份
                text: (year ? m.substring(0, 4) + "/" : "") + Number(m.substring(5)) + (year ? "" : "月")
                color: card.hot === index ? M3.accent : M3.dim; font.pixelSize: M3.tMicro; font.weight: card.hot === index ? Font.Bold : Font.Normal
            }
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -16; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            function near(x) { return Math.max(0, Math.min(card.n - 1, Math.round((x - 16) / Math.max(1, plot.width) * (card.n - 1)))) }
            onPositionChanged: (e) => card.hot = near(e.x)
            onEntered: card.hot = near(mouseX)
            onExited: card.hot = -1
            onClicked: (e) => { const m = card.months[near(e.x)]; if (!m.none) card.picked(m.month) }
        }

        // 明細
        Rectangle {
            id: tip
            readonly property var r: card.months[card.hot] || null
            readonly property real at: r ? plot.px(card.hot) : 0
            visible: r !== null
            width: 206; height: tipCol.height + 24; radius: 20; color: M3.sheetHi; border.width: 1; border.color: M3.alpha(M3.ink, 0.12)
            x: at + 18 + width > plot.width ? at - width - 18 : at + 18
            y: Math.max(-6, Math.min(plot.height - height, plot.py(r ? r[card.key] : 0) - height / 2))
            Column {
                id: tipCol
                x: 16; y: 12; width: parent.width - 32; spacing: 5
                Text { text: tip.r ? tip.r.month.substring(0, 4) + " 年 " + card.label(tip.r.month) + (card.live && card.hot === card.n - 1 ? "（進行中）" : "") : ""; color: M3.dim; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                Repeater {
                    model: tip.r ? [["總時數", tip.r.platform], ["影片", tip.r.video], ["學習", tip.r.practice]] : []
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: tipCol.width; height: 20
                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: M3.dim; font.pixelSize: M3.tLabel }
                        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: M3.hmShort(modelData[1]); color: M3.ink; font.pixelSize: M3.tLabel; font.weight: index === card.kind ? Font.Bold : Font.Normal }
                    }
                }
            }
        }
    }
}
