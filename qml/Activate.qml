import QtQuick
import QtQuick.Window
import Cool 1.0
import "components"

Window {
    id: win
    width: 520; height: Math.max(560, card.height + 72); minimumWidth: 460; minimumHeight: 520
    title: "cool"
    color: M3.ground
    readonly property string st: License.state
    readonly property bool asking: st === "none" || st === "sending"
    property bool typing: false
    Component.onCompleted: { M3.backdrop = back; M3.overlay = win.contentItem; const a = Shell.workArea(win); minimumWidth = Math.min(460, a.width); minimumHeight = Math.min(520, a.height - 40); height = Math.min(height, a.height - 40); x = a.x + (a.width - width) / 2; y = a.y + (a.height - height) / 2 + 16; show() }

    Item { id: back; anchors.fill: parent; Pool { anchors.fill: parent; shift: 1 } }
    Sheet {
        id: card
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 48); height: col.height + 64; radius: M3.rXxl; lift: 30
        Column {
            id: col
            x: 36; y: 32; width: parent.width - 72; spacing: 14
            Image { anchors.horizontalCenter: parent.horizontalCenter; source: "image://appicon/cool"; width: 92; height: 92; mipmap: true }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; color: M3.ink; font.pixelSize: M3.tHeadline; font.weight: Font.Bold
                text: win.st === "pending" ? "等作者同意" : win.st === "denied" ? "這次沒有通過" : win.st === "approved" ? "可以使用了" : "申請使用 cool"
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; lineHeight: 1.35; color: M3.dim; font.pixelSize: M3.tBody
                text: win.st === "pending" ? "申請已經送出，通過後會自動打開。可以先關掉這個視窗，下次打開會接著等。"
                    : win.st === "denied" ? "如果是誤會，把下面的電腦代號告訴作者，請作者改成同意，再按重新檢查。"
                    : "cool 是免費的。作者同意後，這台電腦就能永久使用，之後不用連線驗證。如果你是花錢買的，請向賣家退款。"
            }
            Field { id: name; visible: win.asking; hint: "你的名字，讓作者認得你"; max: 24; onAccepted: License.request(text) }
            Btn { visible: win.asking; enabled: win.st !== "sending"; anchors.horizontalCenter: parent.horizontalCenter; text: win.st === "sending" ? "正在送出" : "送出申請"; onClicked: License.request(name.text) }
            Btn { visible: win.st === "pending" || win.st === "denied"; anchors.horizontalCenter: parent.horizontalCenter; kind: "tonal"; text: "重新檢查"; icon: "refresh"; onClicked: License.check() }
            Text { visible: License.error !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: License.error; color: M3.c.error; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
            Btn { visible: !win.typing && win.st !== "approved"; anchors.horizontalCenter: parent.horizontalCenter; kind: "text"; small: true; text: "我已經有驗證碼"; onClicked: { win.typing = true; code.forceInput() } }
            Row {
                visible: win.typing && win.st !== "approved"; width: parent.width; spacing: 8
                Field { id: code; width: parent.width - use.width - 8; hint: "貼上驗證碼"; max: 200; onAccepted: License.enter(text) }
                Btn { id: use; text: "使用"; kind: "tonal"; onClicked: License.enter(code.text) }
            }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; lineHeight: 1.3; color: M3.dim; font.pixelSize: M3.tMicro
                text: "電腦代號 " + License.tag + "\n送出的只有名字、打亂過的電腦識別碼和程式版本，不含你的帳號或密碼。" }
        }
    }
}
