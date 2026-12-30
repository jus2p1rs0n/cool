import QtQuick
import Cool 1.0
import "../components"

// 引導：畫面變暗，只留一個地方是亮的，由寵物站在旁邊介紹。
// ask() 第一次使用時問要用哪一種方式；start() 直接開始；finished() 表示走完或離開。
Item {
    id: guide
    required property var win
    required property var bar                   // 上方浮島
    property bool shown: false
    property int index: -1                      // -1：選擇要怎麼開始
    readonly property var pet: Backend.settings.petEnabled !== false ? face.look : ({ name: "cool", label: "" })
    readonly property var stops: [
        { page: 0, on: function () { return bar.spots.brand }, t: "我是" + pet.name, s: "你的桌面夥伴" + (pet.label ? "，一隻" + pet.label : "") + "。不管在哪一頁，點這裡就會回到工作台：本月時數、要做的事都在那裡。" },
        { page: 0, on: function () { return bar.spots.nav }, t: "七個頁面在這排", s: "帳號、課程、報表、網路、瀏覽器和設定，點一下就換過去。有小圓點的，代表那一頁有事要處理。" },
        { page: 1, on: spotOf, t: "第一步：連結帳號", s: "按這裡登入 Cool English。登入在真正的瀏覽器裡進行，驗證由你自己操作，成功後才會記住。" },
        { page: 2, on: spotOf, t: "第二步：加入課程", s: "把課程網址貼進來，一次貼很多個也可以。分好類之後，整組一起打開。" },
        { page: 3, on: spotOf, t: "第三步：看時數", s: "按這裡取得每個月的學習時數，跟門檻比一比，就知道還差多少。" },
        { page: 0, on: function () { return bar.spots.search }, t: "找不到就搜尋", s: "頁面、課程、設定和動作都找得到。快捷鍵是 Ctrl K。" },
        { page: 0, on: function () { return bar.spots.terminal }, t: "也能用打字的", s: "這裡會打開終端機，直接輸入 cool 指令。第一次用可以輸入 /⁠tour，那邊也有引導。" },
        { page: 0, on: function () { return bar.spots.account }, t: "帳號與說明", s: "切換帳號、換深淺色都在這裡。想再看一次引導，或看完整的使用導覽，也從這裡打開。" },
        { page: 0, on: null, t: "最後，記得來找我", s: "視窗關掉後，我還會待在桌面底部。點我一下打開小面板，按右鍵有小遊戲和專注鐘；工作列右下角的小圖示，則用來管整個程式。" }
    ]
    readonly property var stop: index >= 0 ? stops[index] : null
    readonly property bool last: index === stops.length - 1
    signal finished()
    signal wantsTour()

    function ask() { index = -1; hole = Qt.rect(width / 2, height / 2, 0, 0); shown = true; forceActiveFocus() }
    function start() { ask(); step(1) }
    function close() { if (shown) { shown = false; finished() } }
    function step(d) {
        const to = index + d
        if (to < 0) return
        if (to >= stops.length) { close(); return }
        index = to
        win.launcherOpen = false
        if (win.page !== stops[to].page) win.go(stops[to].page)
        face.hops = 6
        measure()
    }
    function spotOf() { const p = win.pageItem(guide.stop.page); return p && p.spot ? p.spot : null }

    // 亮的那一塊；頁面滑進來、視窗改大小時會跟著走
    property rect hole: Qt.rect(0, 0, 0, 0)
    function measure() {
        const it = stop && stop.on ? stop.on() : null
        if (!it) { hole = Qt.rect(width / 2, height * 0.42, 0, 0); return }
        const p = it.mapToItem(guide, 0, 0)
        hole = Qt.rect(p.x - 8, p.y - 8, it.width + 16, it.height + 16)
    }
    Timer { interval: 80; repeat: true; running: guide.shown && guide.index >= 0; onTriggered: guide.measure() }

    visible: opacity > 0.01
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: M3.dMed } }
    Keys.onPressed: function (e) {
        if (e.key === Qt.Key_Escape) close()
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) step(1)
        else if (e.key === Qt.Key_Left) { if (index > 0) step(-1) }
        else return
        e.accepted = true
    }

    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: (w) => w.accepted = true; onClicked: if (guide.index >= 0) guide.step(1) }

    Rectangle { anchors.fill: parent; visible: !shade.visible; color: shade.border.color }      // 沒有要亮的地方：整片變暗
    // 一個邊框很粗的圓角方塊：中間空的就是亮的地方
    Rectangle {
        id: shade
        visible: hw > 4 && hh > 4
        readonly property real around: 4000
        property real hx: guide.hole.x
        property real hy: guide.hole.y
        property real hw: guide.hole.width
        property real hh: guide.hole.height
        Behavior on hx { NumberAnimation { duration: M3.calm ? 0 : 380; easing.type: Easing.OutCubic } }
        Behavior on hy { NumberAnimation { duration: M3.calm ? 0 : 380; easing.type: Easing.OutCubic } }
        Behavior on hw { NumberAnimation { duration: M3.calm ? 0 : 380; easing.type: Easing.OutCubic } }
        Behavior on hh { NumberAnimation { duration: M3.calm ? 0 : 380; easing.type: Easing.OutCubic } }
        x: hx - around; y: hy - around; width: hw + 2 * around; height: hh + 2 * around
        radius: around + Math.min(hw, hh) / 2
        color: "transparent"
        border.width: around; border.color: M3.alpha(M3.mix(M3.ink, "#000000", 0.6), M3.dark ? 0.72 : 0.58)
    }
    Rectangle {                                  // 亮邊，慢慢呼吸
        visible: shade.hw > 1
        x: shade.hx - 3; y: shade.hy - 3; width: shade.hw + 6; height: shade.hh + 6; radius: Math.min(width, height) / 2
        color: "transparent"; border.width: 3; border.color: M3.accent
        SequentialAnimation on opacity {
            running: guide.shown && !M3.calm; loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.35; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.35; to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
    }

    // ── 寵物與說明 ──
    Item {
        id: talk
        readonly property bool free: guide.hole.width < 1
        readonly property bool under: guide.hole.y + guide.hole.height / 2 < guide.height * 0.55
        width: Math.min(guide.index < 0 ? 560 : 500, guide.width - 60); height: sheet.height + 62
        x: free ? (guide.width - width) / 2 : Math.max(24, Math.min(guide.width - width - 24, guide.hole.x + guide.hole.width / 2 - width / 2))
        y: free ? (guide.height - height) / 2 : under ? guide.hole.y + guide.hole.height + 14 : guide.hole.y - height - 18
        Behavior on x { NumberAnimation { duration: M3.calm ? 0 : 420; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: M3.calm ? 0 : 420; easing.type: Easing.OutCubic } }

        PetView {
            id: face
            property int hops: 0
            z: 2; x: 26; width: 90; height: 72; y: 0
            visible: Backend.settings.petEnabled !== false
            action: guide.last || hops > 0 ? "happy" : "idle"
            Timer { interval: 200; repeat: true; running: guide.shown; onTriggered: { face.frame++; if (face.hops > 0) face.hops-- } }
        }
        Sheet {
            id: sheet
            y: 62; width: parent.width; height: words.height + 48; radius: M3.rXxl; lift: 30
            MouseArea { anchors.fill: parent }
            Column {
                id: words
                x: 28; y: 24; width: parent.width - 56; spacing: 10
                Text { width: parent.width; wrapMode: Text.WordWrap; text: guide.stop ? guide.stop.t : "嗨，我是" + guide.pet.name; color: M3.ink; font.pixelSize: M3.tTitle; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.4; color: M3.dim; font.pixelSize: M3.tBodyLg
                    text: guide.stop ? guide.stop.s : "第一次用 cool 嗎？我可以帶你在畫面上走一圈，大約一分鐘；喜歡自己讀的話，也有寫得很完整的使用導覽。" }
                Item { width: 1; height: 2 }
                Item {
                    width: parent.width; height: 42
                    Row {
                        visible: guide.index >= 0; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Repeater {
                            model: guide.stops.length
                            Rectangle {
                                required property int index
                                width: index === guide.index ? 20 : 8; height: 8; radius: 4
                                color: index <= guide.index ? M3.accent : M3.wash
                                Behavior on width { NumberAnimation { duration: M3.dMed } }
                            }
                        }
                    }
                    Btn { visible: guide.index < 0; text: "先不用"; kind: "text"; onClicked: guide.close() }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Btn { visible: guide.index < 0; text: "看完整導覽"; kind: "tonal"; onClicked: { guide.shown = false; guide.wantsTour() } }
                        Btn { visible: guide.index < 0; text: "帶我走一圈"; onClicked: guide.step(1) }
                        Btn { visible: guide.index >= 0 && !guide.last; text: "離開"; kind: "text"; onClicked: guide.close() }
                        Btn { visible: guide.index > 0; text: "上一步"; kind: "outlined"; onClicked: guide.step(-1) }
                        Btn { visible: guide.index >= 0; text: !guide.last ? "下一步" : Backend.accounts.length > 0 ? "開始使用" : "連結第一個帳號"
                            onClicked: { const add = guide.last && Backend.accounts.length === 0; guide.step(1); if (add) guide.win.ask(1, "add") } }
                    }
                }
            }
        }
    }
}
