import QtQuick
import QtQuick.Window
import Cool 1.0
import "../../components"

// 工作區：導覽列、啟動、視窗、日期與快捷鍵
Column {
    id: page
    signal notify(string text)
    width: parent ? parent.width : 0
    spacing: M3.gapLg

    Block {
        title: "導覽列與版面"
        Pref {
            title: "導覽列樣式"; desc: "收起時只留圖示，滑鼠移上去才展開頁面名稱"; icon: "dock_to_bottom"
            Seg { small: true; model: ["固定", "滑過展開"]; currentIndex: Backend.settings.sidebarMode === "hover" ? 1 : 0; onPicked: (i) => Backend.updateSetting("sidebarMode", ["click", "hover"][i]) }
        }
        Pref {
            title: "顯示頁面名稱"; desc: "關掉就只看圖示"; icon: "label"
            Toggle { checked: Backend.settings.showNavLabels !== false; onToggled: (v) => Backend.updateSetting("showNavLabels", v) }
        }
        Pref {
            title: "底部狀態列"; desc: "目前帳號、課程數量、主題和時間"; icon: "info"
            Toggle { checked: Backend.settings.showStatusBar !== false; onToggled: (v) => Backend.updateSetting("showStatusBar", v) }
        }
        Pref {
            title: "間距"; desc: "區塊和區塊之間要多寬"; icon: "density_medium"
            Seg { small: true; model: ["緊湊", "標準", "寬鬆"]; currentIndex: Backend.settings.density === "compact" ? 0 : Backend.settings.density === "wide" ? 2 : 1; onPicked: (i) => Backend.updateSetting("density", ["compact", "standard", "wide"][i]) }
        }
    }

    Block {
        title: "啟動與開課程"
        Pref {
            title: "回到上次的頁面"; desc: "打開程式時，接著上次看到的地方"; icon: "restore_page"
            Toggle { checked: Backend.settings.restoreSession !== false; onToggled: (v) => Backend.updateSetting("restoreSession", v) }
        }
        Pref {
            title: "啟動頁面"; desc: Backend.settings.restoreSession !== false ? "上面那項關掉後才會用到" : "每次打開都從這一頁開始"; icon: "rocket_launch"
            opacity: Backend.settings.restoreSession !== false ? 0.55 : 1
            Choice {
                model: [["工作台", 0], ["帳號", 1], ["課程", 2], ["報表", 3], ["網路", 4], ["遊戲", 8], ["排行榜", 9]].map(function (x) { return { t: x[0], v: x[1] } })
                current: Backend.settings.startPage || 0
                onPicked: (i) => Backend.updateSetting("startPage", i)
            }
        }
        Pref {
            title: "登入時的瀏覽器"; desc: "有頭會看到瀏覽器視窗，無頭在背景執行"; icon: "login"
            Seg { small: true; model: ["有頭", "無頭"]; currentIndex: Backend.settings.defaultLoginMode === "headless" ? 1 : 0; onPicked: (i) => Backend.updateSetting("defaultLoginMode", ["headed", "headless"][i]) }
        }
        Pref {
            title: "課程開啟後自動關閉"; desc: "時間到就關掉瀏覽器，等於加上 /timer"; icon: "timer"
            Seg {
                readonly property var vals: ["", "30:00", "1:00:00", "2:00:00", "3:00:00"]
                small: true; model: ["不限", "30 分", "1 小時", "2 小時", "3 小時"]
                currentIndex: Math.max(0, vals.indexOf(Backend.settings.launchTimer || "")); onPicked: (i) => Backend.updateSetting("launchTimer", vals[i])
            }
        }
        Pref {
            title: "延遲開始"; desc: "按下去之後等一段時間才開，等於加上 /delay"; icon: "schedule"
            Seg {
                readonly property var vals: ["", "5:00", "10:00", "30:00"]
                small: true; model: ["立即", "5 分", "10 分", "30 分"]
                currentIndex: Math.max(0, vals.indexOf(Backend.settings.launchDelay || "")); onPicked: (i) => Backend.updateSetting("launchDelay", vals[i])
            }
        }
        Pref {
            title: "開機時自動啟動"; desc: "登入 Windows 後就在系統匣待命，寵物也會出來"; icon: "power_settings_new"
            Toggle { enabled: Play.ready; checked: Play.autostart; onToggled: (v) => Play.autostart = v }
        }
        Pref {
            title: "桌面捷徑"; desc: Shell.onDesktop ? "桌面上已經有 cool，點兩下就能打開" : "在桌面放一個 cool，點兩下就能打開"; icon: "add_circle"
            Chip { visible: Shell.onDesktop; text: "已經在桌面"; icon: "check_circle"; tone: M3.alpha(M3.c.success, 0.14); onTone: M3.c.success }
            Btn { visible: !Shell.onDesktop; text: "放到桌面"; kind: "outlined"; small: true; onClicked: Window.window.putOnDesktop() }
        }
        Pref {
            title: "啟動時打開終端機"; icon: "terminal"
            Toggle { checked: Backend.settings.terminalAutoOpen === true; onToggled: (v) => Backend.updateSetting("terminalAutoOpen", v) }
        }
        Pref {
            title: "刪除前先問我"; desc: "刪帳號、課程和紀錄之前，會先跳出確認"; icon: "warning"
            Toggle { checked: Backend.settings.confirmDestructive !== false; onToggled: (v) => Backend.updateSetting("confirmDestructive", v) }
        }
        Pref { title: "正在使用的 cool.py"; desc: Backend.cliInfo; icon: "data_object" }
    }

    Block {
        title: "視窗"
        Pref {
            title: "介面縮放"; desc: "整體放大或縮小文字"; icon: "zoom_in"
            Slider { width: 260; from: 80; to: 120; step: 5; suffix: "%"; value: Backend.settings.uiScale || 100; onMoved: (v) => Backend.updateSetting("uiScale", Math.round(v)) }
        }
        Pref {
            title: "記住視窗大小和位置"; desc: "下次打開時放回原來的地方"; icon: "aspect_ratio"
            Toggle { checked: Backend.settings.rememberWindow !== false; onToggled: (v) => Backend.updateSetting("rememberWindow", v) }
        }
        Pref {
            title: "使用範圍"; desc: "螢幕有一塊壞掉時，框出看得到的地方，視窗、小遊戲和寵物都只開在裡面"; icon: "select"
            Chip { visible: Shell.areaOn; text: Shell.areaText; icon: "check_circle"; tone: M3.alpha(M3.c.success, 0.14); onTone: M3.c.success }
            Btn { visible: Shell.areaSaved; text: Shell.areaOn ? "改回整個螢幕" : "用上次的框"; kind: "text"; small: true; onClicked: Shell.useArea(!Shell.areaOn) }
            Btn { text: Shell.areaSaved ? "重新框選" : "框選"; kind: "outlined"; small: true; onClicked: Shell.pickArea() }
        }
        Pref {
            title: "關閉時收到系統匣"; desc: "按關閉只是收起來，寵物繼續待在桌面。要完全結束，在系統匣的圖示上按右鍵"; icon: "minimize"
            Toggle { checked: Backend.settings.closeToTray !== false; onToggled: (v) => Backend.updateSetting("closeToTray", v) }
        }
    }

    Block {
        title: "日期與時間"
        Pref { title: "介面語言"; icon: "language"; Chip { text: "繁體中文" } }
        Pref {
            title: "日期寫法"; icon: "calendar_month"
            Seg { small: true; model: ["2026 年 12 月 23 日", "12/23"]; currentIndex: Backend.settings.dateFormat === "short" ? 1 : 0; onPicked: (i) => Backend.updateSetting("dateFormat", ["long", "short"][i]) }
        }
        Pref {
            title: "24 小時制"; icon: "schedule"
            Toggle { checked: Backend.settings.hour24 !== false; onToggled: (v) => Backend.updateSetting("hour24", v) }
        }
    }

    Block {
        title: "快捷鍵"
        Repeater {
            model: [["搜尋頁面、課程與動作", ["Ctrl", "K"]], ["開關終端機", ["Ctrl", "`"]], ["使用導覽", ["F1"]], ["關閉面板或對話框", ["Esc"]], ["在搜尋結果裡移動", ["↑", "↓"]], ["執行選到的項目", ["Enter"]]]
            delegate: Item {
                required property var modelData
                width: parent.width; height: 42
                Text { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[0]; color: M3.ink; font.pixelSize: M3.tBody }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Repeater {
                        model: modelData[1]
                        delegate: Rectangle {
                            required property var modelData
                            width: Math.max(32, cap.implicitWidth + 20); height: 30; radius: 11; color: M3.wellHi
                            Text { id: cap; anchors.centerIn: parent; text: parent.modelData; color: M3.ink; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                        }
                    }
                }
            }
        }
    }
}
