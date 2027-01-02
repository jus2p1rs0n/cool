import QtQuick
import Cool 1.0
import "../components"

// 排行榜：三張榜，每種遊戲前三名排成一張表；點一種遊戲看頒獎台、第四名以後和歷任第一名。跟網頁、Discord 是同一份資料
Page {
    id: root
    objectName: "pageScroll"
    signal navigate(int page)
    signal ask(int page, string what)
    signal notify(string text)

    title: "排行榜"
    note: slim ? "" : "小遊戲的成績，跟網頁和 Discord 是同一份"
    actions: [
        Btn { text: Play.ranksBusy ? "讀取中…" : "重新整理"; icon: "refresh"; kind: "tonal"; enabled: !Play.ranksBusy; onClicked: Play.loadRanks(true) },
        Btn { id: webBtn; visible: !root.slim; text: "在瀏覽器打開"; icon: "open_in_new"; kind: "outlined"; onClicked: Play.openRanks() }
    ]
    spots: ({ tabs: tabs, table: table, detail: detail, mine: mine, web: webBtn })

    Component.onCompleted: Play.loadRanks()
    onVisibleChanged: if (visible) Play.loadRanks()
    Timer { interval: 90000; repeat: true; running: root.visible; onTriggered: Play.loadRanks(true) }

    readonly property bool have: Play.ranks.boards !== undefined
    property int tab: 0
    property string game: "all"
    readonly property var board: have ? Play.ranks.boards[Math.min(tab, Play.ranks.boards.length - 1)] : ({ col: "solo", tab: "單人過關", unit: "關", sum: "共過", one: "過到第", foot: "", none: "" })
    readonly property var rows: {
        const out = [{ key: "all", name: "總排行", id: -1 }]
        Play.games.forEach(function (g) { out.push({ key: g.key, name: g.name, id: g.id }) })
        return out
    }
    readonly property var mineBy: {                  // 我在這張榜上的成績：不參加也看得到自己的
        const out = { all: 0 }
        Play.games.forEach(function (g) { const n = g[root.board.col] || 0; out[g.key] = n; out.all += n })
        return out
    }
    readonly property var cur: of(game)
    readonly property string gameName: { const r = rows.find(function (x) { return x.key === root.game }); return r ? r.name : "" }
    function of(key) { const d = have ? Play.ranks.data[board.col] : null; return d && d[key] ? d[key] : { count: 0, top: [], past: [] } }
    function score(key, n) { return board.col === "multi" ? "贏 " + n + " 場" : key === "all" ? "共 " + n + " " + board.unit : "第 " + n + " " + board.unit }
    readonly property var petNames: ({ cat: "貓", dog: "狗", rabbit: "兔", fox: "狐狸", panda: "熊貓", penguin: "企鵝", chick: "小雞", slime: "史萊姆", owl: "貓頭鷹", frog: "青蛙", hamster: "倉鼠", turtle: "烏龜", unicorn: "獨角獸", dragon: "小龍" })
    function petName(r) { return r && r.pet && petNames[r.pet] ? petNames[r.pet] : "" }      // 沒記到或不認得就是空的
    function isMe(r) { return Play.me.on === true && r !== undefined && r.tag === Play.me.tag && r.name === Play.me.name }
    readonly property var medal: ["#e0a100", "#8d99a6", "#b8703a"]

    component RankPet: PetView {                     // 那局用的寵物；以前的成績沒有記，就不畫
        property var rec
        visible: root.petName(rec) !== ""
        species: visible ? rec.pet : ""
        fur: visible ? rec.color || "auto" : ""
        art: "pixel"                                 // 別人用哪種畫風沒有記
    }

    Row {
        id: tabs
        spacing: 12
        Seg { model: root.have ? Play.ranks.boards.map(function (b) { return b.tab }) : ["單人過關", "對電腦", "多人對戰"]; currentIndex: root.tab; onPicked: (i) => root.tab = i }
        Text { visible: !root.slim; anchors.verticalCenter: parent.verticalCenter; text: root.board.foot; color: M3.dim; font.pixelSize: M3.tLabel }
    }

    Sheet {
        visible: !root.have
        width: parent.width; height: 300
        EmptyState {
            anchors.verticalCenter: parent.verticalCenter
            icon: "trophy"; title: Play.ranksNote !== "" ? Play.ranksNote : "正在讀取排行榜"
            actionText: Play.ranksNote !== "" ? "再試一次" : ""; onAction: Play.loadRanks(true)
        }
    }
    Text { visible: root.have && Play.ranksNote !== ""; text: Play.ranksNote + "。下面是上次讀到的。"; color: M3.c.warning; font.pixelSize: M3.tLabel }

    Grid {
        visible: root.have
        width: parent.width; spacing: M3.gapLg; columns: root.slim ? 1 : 2

        // ── 所有遊戲的前三名 ──
        Sheet {
            id: table
            width: root.slim ? parent.width : Math.round((parent.width - M3.gapLg) * 0.62); height: tcol.height + 32
            readonly property real first: Math.max(128, width * 0.235)
            readonly property real cell: (width - 28 - first) / 4
            Column {
                id: tcol
                x: 14; y: 16; width: parent.width - 28
                Row {
                    height: 38
                    Repeater {
                        model: ["遊戲", "第一名", "第二名", "第三名", "我的成績"]
                        delegate: Item {
                            id: th
                            required property var modelData
                            required property int index
                            width: index === 0 ? table.first : table.cell; height: 38
                            Rectangle { visible: th.index > 0 && th.index < 4; x: 0; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: root.medal[th.index - 1] || "transparent" }
                            Text { x: th.index === 0 ? 14 : th.index < 4 ? 19 : 0; anchors.verticalCenter: parent.verticalCenter; text: th.modelData; color: M3.dim; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                        }
                    }
                }
                Repeater {
                    model: root.rows.length
                    delegate: Rectangle {
                        id: tr
                        required property int index
                        readonly property var r: root.rows[index] || ({ key: "", name: "", id: -1 })
                        readonly property var d: root.of(r.key)
                        readonly property bool on: root.game === r.key
                        width: tcol.width; height: 50; radius: 20
                        color: on ? M3.wash : trHit.containsMouse ? M3.well : "transparent"
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.game = r.key
                        Keys.onReturnPressed: root.game = r.key
                        Icon { visible: tr.r.id < 0; x: 13; anchors.verticalCenter: parent.verticalCenter; name: "trophy"; size: 24; fill: 1; color: M3.accent }
                        GameIcon { visible: tr.r.id >= 0; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; game: Math.max(0, tr.r.id) }
                        Text { x: 48; width: table.first - 52; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: tr.r.name; color: tr.on ? M3.accent : M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                        Row {
                            x: table.first; height: parent.height
                            Repeater {
                                model: 3
                                delegate: Item {
                                    id: td
                                    required property int index
                                    readonly property var p: tr.d.top[index]
                                    width: table.cell; height: 50
                                    RankPet { id: tp; rec: td.p; width: 30; height: 24; anchors.verticalCenter: parent.verticalCenter }
                                    Text { visible: !td.p; anchors.verticalCenter: parent.verticalCenter; text: "還沒有"; color: M3.alpha(M3.dim, 0.55); font.pixelSize: M3.tLabel }
                                    Column {
                                        visible: td.p !== undefined; x: tp.visible ? 33 : 0; width: parent.width - 8 - x; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: td.p ? td.p.name : ""; color: root.isMe(td.p) ? M3.accent : M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                                        Text { width: parent.width; elide: Text.ElideRight; text: td.p ? root.score(tr.r.key, td.p.n) : ""; color: M3.dim; font.pixelSize: M3.tMicro }
                                    }
                                }
                            }
                            Text { width: table.cell; height: 50; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: root.mineBy[tr.r.key] ? root.score(tr.r.key, root.mineBy[tr.r.key]) : "還沒有"; color: root.mineBy[tr.r.key] ? M3.ink : M3.alpha(M3.dim, 0.55); font.pixelSize: M3.tLabel; font.weight: root.mineBy[tr.r.key] ? Font.Bold : Font.Normal }
                        }
                        MouseArea { id: trHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.game = tr.r.key }
                        FocusRing {}
                    }
                }
            }
        }

        Column {
            width: root.slim ? parent.width : parent.width - table.width - M3.gapLg; spacing: M3.gapLg

            // ── 頒獎台：水柱越高名次越前面 ──
            Sheet {
                id: detail
                width: parent.width; height: dcol.height + 46
                Column {
                    id: dcol
                    x: 24; y: 22; width: parent.width - 48; spacing: 10
                    SectionTitle {
                        title: root.gameName; desc: root.cur.count ? root.cur.count + " 個人上榜" : root.board.none
                        Btn { visible: root.game !== "all"; text: "去玩"; icon: "play_arrow"; kind: "tonal"; small: true; onClicked: root.ask(8, root.game) }
                    }
                    Row {
                        id: stand
                        visible: root.cur.top.length > 0
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 12
                        height: root.cur.top.slice(0, 3).some(function (r) { return root.petName(r) !== "" }) ? 272 : 226
                        Repeater {
                            model: [1, 0, 2]                       // 第二、第一、第三
                            delegate: Item {
                                id: pod
                                required property int modelData
                                readonly property var p: root.cur.top[modelData]
                                readonly property int tall: [158, 122, 92][modelData]
                                width: Math.min(118, (dcol.width - 24) / 3); height: stand.height
                                Item {
                                    anchors.bottom: parent.bottom; width: parent.width; height: pod.tall
                                    opacity: pod.p ? 1 : 0.4
                                    Milk { anchors.fill: parent; radius: M3.rXl; fill: pod.modelData === 0 && pod.p ? M3.dropA : M3.well; fill2: pod.modelData === 0 && pod.p ? M3.dropB : M3.well; lift: pod.modelData === 0 && pod.p ? 10 : 0 }
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: 38; height: 38; radius: 19; color: root.medal[pod.modelData]; Text { anchors.centerIn: parent; text: pod.modelData + 1; color: "#ffffff"; font.pixelSize: 20; font.weight: Font.Bold } }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 13; text: pod.p ? root.score(root.game, pod.p.n) : "等你來"; color: pod.modelData === 0 && pod.p ? M3.accentInk : M3.ink; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                                }
                                RankPet { id: pp; rec: pod.p; anchors.horizontalCenter: parent.horizontalCenter; y: pod.height - pod.tall - height + 3; width: 80; height: 64 }
                                Column {
                                    visible: pod.p !== undefined
                                    y: pod.height - pod.tall - height - (pp.visible ? 64 : 8); width: parent.width
                                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: pod.p ? pod.p.name : ""; color: root.isMe(pod.p) ? M3.accent : M3.ink; font.pixelSize: M3.tBodyLg; font.weight: Font.Bold }
                                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pod.p ? pod.p.tag + (root.petName(pod.p) ? " · " + root.petName(pod.p) : "") : ""; color: M3.dim; font.pixelSize: M3.tMicro }
                                }
                            }
                        }
                    }
                    EmptyState { visible: root.cur.top.length === 0; title: "第一名還空著"; actionText: "去拿第一"; onAction: root.ask(8, root.game) }
                    Repeater {
                        model: Math.max(0, root.cur.top.length - 3)
                        delegate: Item {
                            id: more
                            required property int index
                            readonly property var p: root.cur.top[index + 3] || ({ name: "", tag: "", n: 0 })
                            width: dcol.width; height: 36
                            Text { x: 4; width: 26; anchors.verticalCenter: parent.verticalCenter; text: more.index + 4; color: M3.dim; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                            RankPet { id: mp; rec: more.p; x: 32; width: 30; height: 24; anchors.verticalCenter: parent.verticalCenter }
                            Text { x: mp.visible ? 68 : 36; width: parent.width - x - ms.width - 10; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: more.p.name + " " + more.p.tag; color: root.isMe(more.p) ? M3.accent : M3.ink; font.pixelSize: M3.tBody }
                            Text { id: ms; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; text: root.score(root.game, more.p.n); color: M3.ink; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                        }
                    }
                    Text { visible: root.cur.past.length > 0; topPadding: 8; text: "曾經的第一名"; color: M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                    Repeater {
                        model: root.cur.past
                        delegate: Item {
                            id: was
                            required property var modelData
                            width: dcol.width; height: 32
                            Text { x: 4; width: 92; anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDate(new Date(was.modelData.at), "yyyy/M/d"); color: M3.dim; font.pixelSize: M3.tLabel }
                            RankPet { id: wp; rec: was.modelData; x: 94; width: 30; height: 24; anchors.verticalCenter: parent.verticalCenter }
                            Text { x: wp.visible ? 128 : 100; width: parent.width - x - ws.width - 10; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: was.modelData.name + " " + was.modelData.tag; color: M3.ink; font.pixelSize: M3.tLabel }
                            Text { id: ws; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; text: root.score(root.game, was.modelData.n); color: M3.ink; font.pixelSize: M3.tLabel }
                        }
                    }
                }
            }

            // ── 要不要參加 ──
            Sheet {
                id: mine
                width: parent.width; height: mcol.height + 46
                Column {
                    id: mcol
                    x: 24; y: 22; width: parent.width - 48; spacing: 12
                    SectionTitle { title: Play.me.on ? "你已經參加了" : "要不要參加" }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.35; color: M3.dim; font.pixelSize: M3.tLabel
                        text: Play.me.on ? "你顯示的名字是「" + Play.me.name + " " + Play.me.tag + "」，有進步時會自動更新，旁邊會放上那局用的寵物。退出會把你的成績從榜上刪掉，包括曾經的第一名。"
                            : "參加後，寵物的名字「" + Play.me.name + "」會出現在這裡、網頁和 Discord。只送出寵物名字、過到第幾關、打贏第幾級、多人贏過幾場、那局用的寵物和一個隨機編號，不會送出帳號或學習資料。拿過第一名會留下紀錄，隨時可以退出。"
                    }
                    Text { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; text: Play.me.status; color: M3.accent; font.pixelSize: M3.tLabel }
                    Row {
                        spacing: 8
                        Btn { visible: !Play.me.on; enabled: Play.ready; text: "參加排行榜"; icon: "trophy"; onClicked: Play.setOnBoard(true) }
                        Btn { visible: Play.me.on === true; text: "退出排行榜"; kind: "tonal"; onClicked: quit.open() }
                    }
                }
            }
        }
    }

    Dialog {
        id: quit
        title: "退出排行榜"; icon: "trophy"; preferredWidth: 460
        subtitle: "你的成績和曾經第一名的紀錄都會從榜上刪掉。之後再參加，會用還留在這台電腦的成績重新上榜。"
        Row {
            width: parent.width; spacing: 8
            FillSpacer {}
            Btn { text: "不退出"; kind: "text"; onClicked: quit.close() }
            Btn { text: "退出"; danger: true; onClicked: { quit.close(); Play.setOnBoard(false) } }
        }
    }
}
