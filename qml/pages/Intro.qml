import QtQuick
import Cool 1.0
import "../components"

// 介紹影片：更新後（或第一次使用）先放一次，之後在頭像選單可以再看。放完、跳過或放不出來都會發 done()
Item {
    id: intro
    required property var win
    property bool shown: false
    readonly property alias wanted: film.wanted
    signal done()
    function play() { if (shown) return; shown = true; forceActiveFocus(); film.running = true }
    function close() { if (!shown) return; shown = false; film.running = false; out.restart(); done() }

    visible: opacity > 0.01
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: M3.dMed } }
    Timer { id: out; interval: 600; onTriggered: if (!intro.shown) film.stop() }      // 淡出之後才放掉解碼器
    Keys.onPressed: function (e) {
        if (e.key === Qt.Key_Escape) close()
        else if (e.key === Qt.Key_Space) film.running = !film.running
        else if (e.key === Qt.Key_M) film.muted = !film.muted
        else return
        e.accepted = true
    }
    // 視窗收起來或上鎖就先停，回來再繼續
    readonly property bool away: !win.visible || win.visibility === Window.Minimized || win.locked
    onAwayChanged: if (shown) film.running = !away

    Rectangle { anchors.fill: parent; color: M3.ground }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: (w) => w.accepted = true }

    Column {
        id: col
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(64, (parent.height - height) / 2 + 14)
        width: Math.min(1280, intro.width - 96, (intro.height - 176) * 16 / 9); spacing: 18
        Item {
            width: parent.width; height: width * 9 / 16
            Milk { anchors.fill: parent; radius: width * 0.022; lift: 30 }
            EmptyState { visible: !film.showing; anchors.verticalCenter: parent.verticalCenter; icon: "movie"; title: "影片準備中" }
            IntroVideo {
                id: film
                anchors.fill: parent
                onEnded: intro.close()
                onFailed: intro.close()
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: film.running = !film.running }
        }
        Item {
            width: parent.width; height: 44
            IconBtn { id: sound; anchors.verticalCenter: parent.verticalCenter; size: 44; tone: M3.well; icon: film.muted ? "volume_off" : "volume_up"; tip: film.muted ? "打開聲音" : "靜音"; onClicked: film.muted = !film.muted }
            Rectangle {
                anchors.left: sound.right; anchors.leftMargin: 18; anchors.right: skip.left; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                height: 8; radius: 4; color: M3.well
                Rectangle { width: Math.max(8, parent.width * film.progress); height: 8; radius: 4; color: M3.accent }
            }
            Btn { id: skip; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "跳過"; kind: "tonal"; onClicked: intro.close() }
        }
    }
}
