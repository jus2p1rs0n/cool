import QtQuick
import QtQuick.Window
import Cool 1.0
import "../components"

// 更新紀錄：左邊挑版本，右邊看那一版改了什麼。從「設定、隱私與更新」或更新後的提示進來
Item {
    id: root
    readonly property bool slim: width < 900
    signal navigate(int page)
    property string version: ""                      // 空白 = 最新的一版
    readonly property var entries: Updater.log
    readonly property int at: Math.max(0, entries.findIndex(function (e) { return e.version === root.version }))
    readonly property var entry: entries[at] || ({})
    readonly property bool shown: Window.window ? Window.window.page === 7 && !Window.window.launcherOpen : false
    function pick(v) { if (v === version) return; version = v; pane.contentY = -pane.topMargin; fade.restart() }
    function act(v) { if (entries.some(function (e) { return e.version === v })) pick(v) }
    function step(by) { var e = entries[at + by]; if (e) pick(e.version) }
    Shortcut { sequence: "Escape"; enabled: root.shown; onActivated: root.navigate(6) }
    Shortcut { sequence: "Up"; enabled: root.shown; onActivated: root.step(-1) }
    Shortcut { sequence: "Down"; enabled: root.shown; onActivated: root.step(1) }

    Column {
        id: side
        x: M3.edge; y: M3.top; z: 1; spacing: M3.gap
        width: root.slim ? root.width - 2 * M3.edge : Math.max(250, Math.min(310, root.width * 0.24))
        Row {
            spacing: 6; height: 50
            IconBtn { icon: "arrow_back"; tip: "回到設定"; size: 40; tone: M3.well; anchors.verticalCenter: parent.verticalCenter; onClicked: root.navigate(6) }
            Text { leftPadding: 6; text: "更新紀錄"; color: M3.ink; font.pixelSize: M3.tHeadline; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
        }
        Choice {
            visible: root.slim; width: parent.width
            model: root.entries.map(function (e) { return { t: "v" + e.version, v: e.version } })
            current: root.entry.version || ""
            onPicked: (v) => root.pick(v)
        }
        Sheet {
            visible: !root.slim
            width: parent.width; height: Math.min(list.contentHeight + 16, root.height - y - M3.top - M3.bottom)
            ListView {
                id: list
                x: 8; y: 8; width: parent.width - 16; height: parent.height - 16
                model: root.entries; clip: true; boundsBehavior: Flickable.StopAtBounds; acceptedButtons: Qt.NoButton
                currentIndex: root.at
                highlightMoveDuration: M3.calm ? 0 : 260
                highlight: Item { Milk { anchors.fill: parent; anchors.margins: 2; radius: M3.inner(M3.rXl, 8); fill: M3.dropA; fill2: M3.dropB; lift: 7; rim: 0.75 } }
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool on: root.at === index
                    width: list.width; height: 62; z: 2
                    Rectangle { visible: !cell.on && hit.containsMouse; anchors.fill: parent; anchors.margins: 2; radius: M3.inner(M3.rXl, 8); color: M3.well }
                    Column {
                        x: 18; width: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Row {
                            spacing: 8
                            Text { text: "v" + cell.modelData.version; color: cell.on ? M3.accentInk : M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                            Text { visible: cell.modelData.current; text: "目前版本"; color: cell.on ? M3.accentInk : M3.c.success; font.pixelSize: M3.tMicro; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Text { width: parent.width; elide: Text.ElideRight; text: cell.modelData.title || ""; color: cell.on ? M3.alpha(M3.accentInk, 0.86) : M3.dim; font.pixelSize: M3.tMicro }
                    }
                    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pick(cell.modelData.version) }
                }
            }
        }
    }

    Page {
        id: pane
        objectName: "pageScroll"
        x: root.slim ? 0 : side.width + M3.gapLg; y: root.slim ? side.y + side.height + 4 : 0; width: root.width - x; height: root.height - y
        headRoom: root.slim ? 8 : M3.top; clip: root.slim
        onHeadRoomChanged: Qt.callLater(function () { pane.contentY = -pane.topMargin })
        Sheet {
            width: parent.width; height: detail.height + 64
            Column {
                id: detail
                x: 34; y: 32; width: Math.min(parent.width - 68, 820); spacing: 26
                NumberAnimation { id: fade; target: detail; property: "opacity"; from: 0; to: 1; duration: M3.dMed }
                Column {
                    width: parent.width; spacing: 8
                    Row {
                        spacing: 12
                        Text { text: "v" + (root.entry.version || ""); color: M3.accent; font.pixelSize: M3.tTitle; font.weight: Font.Bold }
                        Chip { visible: root.entry.current === true; text: "目前版本"; icon: "check_circle"; tone: M3.alpha(M3.c.success, 0.14); onTone: M3.c.success; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Text { width: parent.width; wrapMode: Text.Wrap; text: root.entry.title || "找不到更新紀錄"; color: M3.ink; font.pixelSize: M3.tHeadline; font.weight: Font.Bold }
                    Text { width: parent.width; wrapMode: Text.Wrap; visible: root.entry.date !== undefined; color: M3.dim; font.pixelSize: M3.tLabel; text: (root.entry.date || "") + " 發布" + (root.entry.when ? "，你在 " + root.entry.when + " 更新" : "") }
                }
                Changes { entry: root.entry; spacing: 24; textSize: M3.tBody }
            }
        }
    }
}
