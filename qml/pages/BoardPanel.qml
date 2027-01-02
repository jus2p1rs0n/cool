import QtQuick
import Cool 1.0
import "../components"

// 導覽結束後的排行榜：三張榜的總排行前五名，附網頁連結。完整的在「排行榜」頁
Dialog {
    id: panel
    property string version: ""                 // 剛更新到的版本；有的話可以看這次改了什麼
    signal wantsPage()
    signal wantsNews()
    function show() { Play.loadRanks(true); open() }

    title: "現在的排行榜"; subtitle: "玩小遊戲就能累積成績，想上榜再到「排行榜」頁按參加"; icon: "trophy"; preferredWidth: 620
    property int tab: 0
    readonly property bool have: Play.ranks.boards !== undefined
    readonly property var board: have ? Play.ranks.boards[Math.min(tab, Play.ranks.boards.length - 1)] : ({ col: "solo", unit: "關", none: "" })
    readonly property var best: { const d = have ? Play.ranks.data[board.col] : null; return d && d.all ? d.all.top.slice(0, 5) : [] }
    readonly property var medal: ["#e0a100", "#8d99a6", "#b8703a"]

    Seg { model: panel.have ? Play.ranks.boards.map(function (b) { return b.tab }) : ["單人過關", "對電腦", "多人對戰"]; currentIndex: panel.tab; onPicked: (i) => panel.tab = i }
    Item {
        width: parent.width; height: 5 * 50                // 換榜時高度不變
        EmptyState {
            visible: panel.best.length === 0
            anchors.verticalCenter: parent.verticalCenter
            icon: "trophy"; title: panel.have ? "這張榜還沒有人，第一名等你拿" : Play.ranksNote !== "" ? Play.ranksNote : "正在讀取排行榜"
            actionText: !panel.have && Play.ranksNote !== "" ? "再試一次" : ""; onAction: Play.loadRanks(true)
        }
        Column {
            width: parent.width
            Repeater {
                model: panel.best
                delegate: Rectangle {
                    id: line
                    required property var modelData
                    required property int index
                    width: parent.width; height: 50; radius: 20
                    color: index === 0 ? M3.wash : "transparent"
                    Rectangle { visible: line.index < 3; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: 15; color: panel.medal[line.index] || "transparent" }
                    Text { x: 10; width: 30; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: line.index + 1; color: line.index < 3 ? "#ffffff" : M3.dim; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                    PetView { visible: !!line.modelData.pet; x: 52; width: 40; height: 32; anchors.verticalCenter: parent.verticalCenter; species: line.modelData.pet || ""; fur: line.modelData.color || "auto"; art: "pixel" }
                    Text { x: line.modelData.pet ? 102 : 56; width: parent.width - x - pts.width - 24; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: line.modelData.name + " " + line.modelData.tag; color: M3.ink; font.pixelSize: M3.tBodyLg; font.weight: Font.Bold }
                    Text { id: pts; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: panel.board.col === "multi" ? "贏 " + line.modelData.n + " 場" : "共 " + line.modelData.n + " " + panel.board.unit; color: M3.dim; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                }
            }
        }
    }
    // 網頁連結：點整條就打開
    Rectangle {
        width: parent.width; height: 48; radius: 24; color: linkHit.containsMouse ? M3.wash : M3.well
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "open_in_new"; size: 20; color: M3.accent }
        Text { x: 50; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: Play.ranksUrl().replace("https://", ""); color: M3.accent; font.pixelSize: M3.tBody; font.weight: Font.Bold }
        MouseArea { id: linkHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Play.openRanks() }
    }
    Row {
        width: parent.width; spacing: 8
        Btn { visible: panel.version !== ""; text: "這次改了什麼"; kind: "text"; onClicked: panel.wantsNews() }
        FillSpacer {}
        Btn { text: "看完整排行榜"; kind: "tonal"; onClicked: panel.wantsPage() }
        Btn { text: "開始使用"; onClicked: panel.close() }
    }
}
