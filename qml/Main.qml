import QtQuick
import QtQuick.Window
import Cool 1.0
import "components"
import "pages"
import "chrome"

Window {
    id: win
    width: 1366; height: 860; minimumWidth: 1060; minimumHeight: 640
    title: "cool · 學習工作台"
    color: M3.ground

    // ───────── 狀態 ─────────
    property int page: initialPage()                 // 一開始就是要看的那一頁，不會先建首頁再換過去
    property int lastPage: page
    property string settingsSection: ""
    property bool termOpen: false
    property bool launcherOpen: false
    property string toastText: ""
    property string toastShown: ""                   // 收起動畫期間仍要看得到剛才的字
    property string toastIcon: "check_circle"
    property int termHeight: 320
    property int termWidth: 520
    property bool locked: false
    property int lockAfter: 10
    property string unlockError: ""
    readonly property bool termSide: Backend.settings.terminalDock === "right"
    readonly property bool navLabels: Backend.settings.showNavLabels !== false
    readonly property bool navHoverOnly: Backend.settings.sidebarMode === "hover"
    readonly property bool statusOn: Backend.settings.showStatusBar !== false
    // page 是頁面的編號，存在設定裡（上次的頁面、啟動頁面），所以新的頁面往後加，排在哪裡由這張表決定
    readonly property var nav: [
        { page: 0, label: "工作台", icon: "space_dashboard", sub: "本月時數與最近活動" }, { page: 1, label: "帳號", icon: "group", sub: "登入、Cookie 與頭像" },
        { page: 2, label: "課程", icon: "menu_book", sub: "課程網址與分類" }, { page: 3, label: "報表", icon: "monitoring", sub: "每月學習時間與匯出" },
        { page: 4, label: "網路", icon: "lan", sub: "發出的請求與原始紀錄" }, { page: 5, label: "瀏覽器", icon: "language", sub: "接管並排好瀏覽器視窗" },
        { page: 8, label: "遊戲", icon: "sports_esports", sub: "和寵物玩小遊戲、開多人大廳" }, { page: 9, label: "排行榜", icon: "trophy", sub: "每種遊戲的前三名與歷任第一" },
        { page: 6, label: "設定", icon: "tune", sub: "外觀、終端機、報表、隱私" }
    ]
    function tabOf(p) { const i = nav.findIndex(function (n) { return n.page === p }); return i < 0 ? nav.length - 1 : i }      // 更新紀錄算在設定底下
    readonly property int expiredCount: Backend.accounts.filter(function (a) { return a.cookie === "expired" }).length
    readonly property int runningCount: Backend.sessions.filter(function (s) { return s.status === "active" }).length
    readonly property string themeName: {
        for (var i = 0; i < Backend.themes.length; i++) if (Backend.themes[i].id === Backend.settings.themeId) return Backend.themes[i].name || Backend.themes[i].label || Backend.themes[i].id
        return "自訂配色"
    }
    property string clock: ""
    function readClock() { clock = Backend.settings.hour24 === false ? Qt.formatTime(new Date(), "hh:mm AP") : Qt.formatTime(new Date(), "hh:mm") }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: win.readClock() }
    Connections { target: Backend; function onSettingsChanged() { win.readClock() } }

    signal hiddenToTray()
    signal wantsAttention()                          // 視窗收著，但有東西非看不可（例如開出瀏覽器）

    // ───────── 動作 ─────────
    function go(i) { page = i; launcherOpen = false }
    function ask(i, what) {                          // 到某一頁並直接做一件事，例如打開新增表單
        go(i)
        var it = slots.itemAt(i).item
        if (it && it.act) it.act(what)
    }
    function toastWith(t, icon) { toastIcon = icon; toastText = t; toastShown = t; toastTimer.restart() }
    function toast(t) { toastWith(t, iconFor(t)) }
    // 圖示依訊息性質：出問題用警示、還在做用沙漏、要你先做別的用說明，真的做完才打勾
    function iconFor(t) {
        if (/失敗|失效|無法|找不到|不存在|錯誤|拒絕/.test(t)) return "error"
        if (/正在|請稍候|…$/.test(t)) return "hourglass_top"
        if (/成功/.test(t)) return "check_circle"
        return !/請|沒有|不|已經|已被/.test(t) && /已|完成$|有效$/.test(t) ? "check_circle" : "info"
    }
    function toggleDark() { Backend.setScheme(Backend.seed, Backend.variant, !Backend.dark, Backend.contrast) }
    function putOnDesktop() {
        if (Shell.putOnDesktop()) toastWith("已經放到桌面，點兩下 cool 就能打開", "check_circle")
        else toastWith("沒辦法在桌面建立捷徑，請確認桌面資料夾可以寫入", "error")
    }
    function openTour() { tour.open() }
    function openGuide(to) { guide.start(); if (to > 0) guide.go(to) }
    function pageItem(i) { const s = slots.itemAt(i); return s ? s.item : null }
    function welcomed() {
        Backend.updateSetting("tourSeen", true)
        if (welcoming && introStage < 2) { stageDone(2); return }
        deskTimer.start()
    }
    function openIntro() { intro.play() }

    // ───────── 更新後（或第一次使用）走一次：介紹影片 → 寵物導覽 → 排行榜面板 ─────────
    // introStage 記走到哪裡：1 影片放過了、2 導覽看過了、3 全部走完。中途關掉程式，下次從那一步接著走
    readonly property int introStage: Backend.settings.introStage || 0
    property bool welcoming: false
    readonly property bool covered: intro.shown || guide.shown || tour.shown || locked      // 已經有東西蓋在上面
    function stageDone(n) { Backend.updateSetting("introStage", n); welcome.start() }
    Timer {
        id: welcome
        interval: 700; repeat: true
        onTriggered: {
            if (!win.visible || win.visibility === Window.Minimized || win.covered || boardPanel.shown || news.shown) return      // 看得到視窗才開始
            stop()
            if (win.introStage < 1) intro.play()
            else if (win.introStage < 2) guide.ask(Backend.settings.tourSeen === true)
            else if (win.introStage < 3) boardPanel.show()
            else { win.welcoming = false; deskTimer.start() }
        }
    }
    property bool big: false                         // 收起來之前是不是放大的；show() 會把放大的視窗變回小的，所以自己記
    onVisibilityChanged: (now) => { if (now === Window.Maximized || now === Window.Windowed) big = now === Window.Maximized }
    function showFull() {                            // 從寵物或系統匣叫出完整視窗
        if (moved) { moved = false; showNormal(); place() }
        else if (visibility === Window.Hidden || visibility === Window.Minimized) { if (big) showMaximized(); else showNormal() }
        raise(); requestActivate()
    }
    function unlockWith(text) {
        if (Backend.hasUnlockPassword() && !Backend.verifyUnlock(text)) { unlockError = "密碼不正確，請再試一次"; return false }
        locked = false; unlockError = ""
        Backend.resetIdle()
        toastWith("已解除鎖定", "lock_open")
        return true
    }
    function initialPage() {
        var s = Backend.settings
        var want = s.restoreSession !== false && (s.lastPage || 0) > 0 ? s.lastPage : s.startPage || 0
        return nav.some(function (n) { return n.page === want }) ? want : want === 7 ? 6 : 0
    }

    // ───────── 視窗大小：記得上次的位置；螢幕不夠高就直接放到最大 ─────────
    function place() {
        var s = Backend.settings, a = Shell.workArea(win)
        var keep = s.rememberWindow !== false && s.windowWidth > 0
        var w = Math.min(keep ? s.windowWidth : 1440, a.width - 24), h = Math.min(keep ? s.windowHeight : 900, a.height - 24)
        minimumWidth = Math.min(1060, a.width - 24); minimumHeight = Math.min(640, a.height - 24)      // 只能用一小塊螢幕時，視窗也要放得進去
        width = Math.max(minimumWidth, w); height = Math.max(minimumHeight, h)
        x = keep ? Math.max(a.x, Math.min(a.x + a.width - width, s.windowX)) : a.x + (a.width - width) / 2
        y = keep ? Math.max(a.y, Math.min(a.y + a.height - height, s.windowY)) : a.y + (a.height - height) / 2
        if (keep && s.windowMaximized !== undefined ? s.windowMaximized === true : a.height < 820) showMaximized()
        else show()
    }
    Connections {
        target: Shell
        function onAreaChanged() {
            if (win.visibility === Window.Hidden || win.visibility === Window.Minimized) { win.moved = true; return }
            win.showNormal(); win.place()
        }
    }
    property bool moved: false                       // 收起來的時候換過使用範圍，下次打開再放好
    function keepPlace() {
        if (visibility === Window.Hidden || visibility === Window.Minimized) return
        Backend.updateSetting("windowMaximized", visibility === Window.Maximized)
        if (visibility === Window.Windowed) Backend.saveWindowGeometry(width, height, x, y)
    }

    Component.onCompleted: {
        M3.backdrop = back
        M3.overlay = overlay
        Shell.adopt(win, 62)
        page = page; lastPage = page                 // 之後只由導覽改變，不再跟著設定跑
        place()
        termOpen = Backend.settings.terminalAutoOpen === true
        if (intro.wanted && introStage < 3) { welcoming = true; welcome.start() }
        else if (Backend.settings.tourSeen !== true) guide.ask()          // 第一次使用：問要寵物帶著走，還是自己看導覽
        else deskTimer.start()
    }
    onClosing: function (close) {
        keepPlace()
        if (Backend.settings.closeToTray !== false && Backend.trayAvailable) {
            close.accepted = false
            win.hide()
            win.hiddenToTray()
        } else Backend.quitApp()                     // 桌面寵物也算一個視窗，只關這一個的話程式會留著
    }
    readonly property color edgeColor: M3.mix(M3.ground, M3.ink, M3.dark ? 0.22 : 0.16)
    onEdgeColorChanged: Shell.tint(edgeColor, M3.dark)
    Connections { target: Shell; function onFramedChanged() { Shell.tint(win.edgeColor, M3.dark) } }

    // 內嵌終端：打開時若還沒有任何分頁，直接開一個真正的 shell（並自動執行 cool.py）
    onTermOpenChanged: if (termOpen && Backend.terminalCount === 0) Backend.startTerminal(Backend.defaultTerminal)
    function keepPage() { if (Backend.settings.restoreSession !== false && Backend.settings.lastPage !== page) Backend.updateSetting("lastPage", page) }
    Timer { id: pageTimer; interval: 900; onTriggered: win.keepPage() }          // 等換頁動畫跑完再寫檔
    Connections { target: Application; function onAboutToQuit() { win.keepPage(); win.keepPlace() } }      // 從系統匣結束時不會經過 onClosing
    onPageChanged: {
        pageTimer.restart()
        pool.shift = (tabOf(page) % 2) + tabOf(page) / 12
        Qt.callLater(function () { win.lastPage = win.page })
    }

    Connections {
        target: Updater
        function onToast(text) { win.toast(text) }
        function onUpdated(from, to) { if (win.welcoming) boardPanel.version = to; else news.show(to) }      // 正在看影片或導覽：改放在排行榜面板的按鈕
        function onFound(v) { win.toastWith("有新版本 v" + v + "，到「設定、隱私與更新」就能更新", "system_update") }
    }
    Connections {
        target: Backend
        function onTerminalRequested() { win.termOpen = true }
        function onToast(text) { win.toast(text) }
        function onSessionOpened(sid, live) { if (live) win.go(4) }
        function onLockRequested(minutes) { win.lockAfter = minutes; win.unlockError = ""; win.locked = true }
    }

    Binding { target: M3; property: "dock"; value: win.termOpen && !win.termSide ? drawer.height + 8 : 0 }
    Shortcut { sequence: "F1"; enabled: !win.covered; onActivated: tour.open() }
    Shortcut { sequence: "Ctrl+K"; enabled: !win.covered; onActivated: win.launcherOpen = !win.launcherOpen }
    Shortcut { sequence: "Ctrl+`"; enabled: !win.covered; onActivated: win.termOpen = !win.termOpen }
    Shortcut { sequence: "Escape"; enabled: win.launcherOpen; onActivated: win.launcherOpen = false }
    Timer { id: toastTimer; interval: 2800; onTriggered: win.toastText = "" }
    // 程式開好之後在背景先編譯這些頁面，第一次點過去才不會頓一下（main.cpp 會讀）
    readonly property list<string> preload: ["pages/Dash.qml", "pages/Accounts.qml", "pages/Courses.qml", "pages/Reports.qml", "pages/Network.qml", "pages/Browser.qml", "pages/Settings.qml", "pages/settings/Appearance.qml", "pages/Games.qml", "pages/Ranks.qml"]

    // ───────── 內容層（玻璃會模糊這一層）─────────
    Item {
        id: back
        anchors.fill: parent
        GraphicsInfo.onApiChanged: M3.gpu = GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.OpenGL && GraphicsInfo.api !== GraphicsInfo.Vulkan
        Pool { id: pool; anchors.fill: parent; Behavior on shift { NumberAnimation { duration: M3.calm ? 0 : 900; easing.type: Easing.OutCubic } } }
        Item {
            id: stage
            width: parent.width - (win.termSide && win.termOpen ? drawer.width + 6 : 0); height: parent.height
            Behavior on width { NumberAnimation { duration: M3.dMed; easing.type: Easing.OutCubic } }
            Repeater {
                id: slots
                model: ["Dash", "Accounts", "Courses", "Reports", "Network", "Browser", "Settings", "Changelog", "Games", "Ranks"]
                delegate: Loader {
                    id: slot
                    required property var modelData
                    required property int index
                    property bool seen: false
                    readonly property bool current: win.page === index
                    property real enter: current ? 1 : 0
                    onCurrentChanged: if (current) { seen = true; from = win.tabOf(index) >= win.tabOf(win.lastPage) ? 1 : -1 }
                    property int from: 1
                    onLoaded: {
                        if (item.navigate) item.navigate.connect(win.go)
                        if (item.ask) item.ask.connect(win.ask)
                        if (item.notify) item.notify.connect(win.toast)
                        if (item.toastWith) item.toastWith.connect(win.toastWith)
                        if (item.openTerminal) item.openTerminal.connect(function () { win.termOpen = true })
                        if (item.host !== undefined) item.host = winHost
                    }
                    Component.onCompleted: if (current) seen = true
                    source: seen ? "pages/" + modelData + ".qml" : ""
                    width: stage.width; height: stage.height
                    // 進場：從導覽移動的方向滑進來；離開的頁面立刻淡掉，不會兩頁疊在一起
                    Behavior on enter { NumberAnimation { duration: slot.current ? M3.dLong : M3.dShort * 0.8; easing.type: Easing.OutCubic } }
                    opacity: enter
                    visible: enter > 0.01
                    x: current ? (1 - enter) * 46 * from : 0
                }
            }
        }
    }

    // 內嵌瀏覽器：有頭（/show）開出的 Edge / Chrome 視窗由這裡接管並排版，顯示在「瀏覽器」頁。
    // 這個元件一直存在，所以視窗一開出來就會被接管；不在瀏覽器頁、被遮罩蓋住時會先隱藏。
    WindowHost {
        id: winHost
        objectName: "winHost"
        managed: true                                // 排版、圓角與動畫在 pages/BrowserStage.qml
        readonly property int browserPage: 5
        x: M3.edge; y: M3.top + 50 + M3.gap
        width: stage.width - 2 * M3.edge
        height: win.height - y - M3.bottom
        active: win.page === browserPage && !launcher.visible && !news.visible && !boardPanel.visible && !intro.visible && !win.locked && !tour.shown && !guide.shown && !topBar.menuOpen
        property int lastCount: 0
        onCountChanged: {
            const added = count > lastCount
            lastCount = count
            if (added && win.page !== browserPage) { win.go(browserPage); win.toast("瀏覽器已放進「瀏覽器」頁") }
            if (added && !win.visible) win.wantsAttention()
        }
    }

    // ───────── 終端機面板 ─────────
    Item {
        id: drawer
        objectName: "termDrawer"
        width: win.termSide ? Math.max(360, Math.min(win.termWidth, parent.width - 700)) : parent.width - 28
        height: win.termSide ? parent.height - M3.top - 14 - (win.statusOn ? 36 : 0) : Math.max(260, Math.min(win.termHeight, parent.height * 0.72))
        property real v: win.termOpen ? 1 : 0
        Behavior on v { NumberAnimation { duration: win.termOpen ? M3.dLong : M3.dMed; easing.type: win.termOpen ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.6 } }
        x: win.termSide ? parent.width - (width + 14) * v + 40 * (1 - v) : 14
        y: win.termSide ? M3.top : parent.height - (height + (win.statusOn ? 48 : 14)) * v + 40 * (1 - v)
        visible: v > 0.001
        // 只在需要時才建立（含 Chromium / xterm）；沒有任何終端機時整個釋放，閒置記憶體明顯較低。
        // 以型別載入：用 asynchronous 或網址載入，會把約 1.3 秒的模組載入凍結挪到第一次打開終端機的那一刻。
        Loader {
            anchors.fill: parent
            active: win.termOpen || Backend.terminalCount > 0
            sourceComponent: TermDrawer {
                active: win.termOpen
                onClose: win.termOpen = false
                onResized: function (dy) {
                    if (win.termSide) win.termWidth = Math.max(360, Math.min(win.width - 700, win.termWidth + dy))
                    else win.termHeight = Math.max(260, Math.min(win.height - 190, win.termHeight + dy))
                }
            }
        }
    }

    // ───────── 浮在上面的外殼 ─────────
    StatusPill { win: win; visible: win.statusOn && win.width >= 560; x: Math.round((parent.width - width) / 2); y: parent.height - height - 9 }
    TopBar { id: topBar; win: win; anchors.fill: parent; capRoom: caption.width + 8 }

    // 對話框與指令面板都放在這一層
    Item { id: overlay; anchors.fill: parent; z: 100 }
    // 更新後第一次打開：列出這次改了什麼
    Dialog {
        id: news
        property var entry: ({})
        function show(v) {
            const e = Updater.log.find(function (x) { return x.version === v })
            if (!e) { win.toast("已更新到 v" + v); return }
            entry = e
            open()
        }
        parent: overlay
        title: "已更新到 v" + (entry.version || ""); subtitle: entry.title || ""; icon: "system_update"; preferredWidth: 640
        Flickable {
            width: parent.width; height: Math.min(contentHeight, win.height - 300); contentHeight: newsBody.height; clip: true
            boundsBehavior: Flickable.StopAtBounds
            Changes { id: newsBody; entry: news.entry }
        }
        Row {
            width: parent.width; spacing: 8
            Btn { text: "看以前的紀錄"; kind: "text"; onClicked: { news.close(); win.ask(7, news.entry.version) } }
            FillSpacer {}
            Btn { text: "知道了"; onClicked: news.close() }
        }
    }
    BoardPanel {
        id: boardPanel
        parent: overlay
        onClosed: if (win.welcoming) win.stageDone(3)
        onWantsPage: { win.go(9); close() }
        onWantsNews: { const v = version; close(); news.show(v) }
    }
    // 還沒有桌面捷徑：問一次要不要放。回答過就不再問，之後在「設定、工作區」都能改
    Timer { id: deskTimer; interval: 1500; repeat: true; onTriggered: {
        if (Backend.settings.desktopAsked === true || Shell.onDesktop) { stop(); return }
        if (win.visible && !win.welcoming && !news.shown && !win.covered && !win.launcherOpen && overlay.children.every(function (d) { return d.shown !== true })) { stop(); desk.open() }
    } }
    Dialog {
        id: desk
        parent: overlay
        title: "要在桌面放一個 cool 嗎"; subtitle: "以後在桌面點兩下就能打開，不用再找資料夾"; icon: "rocket_launch"; preferredWidth: 480
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 0
            Column {
                spacing: 8; topPadding: 6; bottomPadding: 10
                Image { source: "image://appicon/cool"; width: 96; height: 96; sourceSize: Qt.size(256, 256); smooth: true; mipmap: true; anchors.horizontalCenter: parent.horizontalCenter }
                Text { text: "cool"; color: M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold; anchors.horizontalCenter: parent.horizontalCenter }
            }
        }
        Row {
            width: parent.width; spacing: 8
            Btn { text: "不用了"; kind: "text"; onClicked: { Backend.updateSetting("desktopAsked", true); desk.close() } }
            FillSpacer {}
            Btn { text: "放到桌面"; onClicked: { Backend.updateSetting("desktopAsked", true); desk.close(); win.putOnDesktop() } }
        }
    }
    Launcher {
        id: launcher
        z: 150
        parent: win.contentItem
        shown: win.launcherOpen
        nav: win.nav
        anchors.fill: parent
        onDismissed: win.launcherOpen = false
        onChosen: function (item) {
            win.launcherOpen = false
            if (item.kind === "page") win.go(item.value)
            else if (item.kind === "account") { Backend.select(item.value); win.go(1) }
            else if (item.kind === "course") { Backend.openUrl(item.value); win.go(2) }
            else if (item.kind === "setting") win.ask(6, item.value)
            else if (item.kind === "game") win.ask(8, item.value)
            else if (item.kind === "action") {
                if (item.value === "theme") win.toggleDark()
                else if (item.value === "guide") win.openGuide()
                else if (item.value === "terminal") win.termOpen = !win.termOpen
                else if (item.value === "export") { win.go(3); Backend.exportReport("txt") }
                else if (item.value === "refresh") { win.go(3); Backend.refreshReports() }
                else if (item.value === "addAccount") win.ask(1, "add")
                else if (item.value === "addCourse") win.ask(2, "add")
                else if (item.value === "focus") { win.go(0); Play.startFocus(Play.focus.on ? 0 : Play.focus.minutes) }
                else if (item.value === "quiet") { Play.setQuiet(!Play.quiet); win.toast(Play.quiet ? "寵物到 " + Play.quietTill + " 都不會說話" : "已解除勿擾") }
            }
        }
    }
    Tour {
        id: tour
        anchors.fill: parent
        z: 200
        onFinished: win.welcomed()
        onGoPage: function (p) { win.go(p) }
    }
    Guide {
        id: guide
        win: win; bar: topBar
        anchors.fill: parent
        z: 200
        onFinished: win.welcomed()
        onWantsTour: tour.open()
    }
    Intro {
        id: intro
        win: win
        anchors.fill: parent
        z: 210
        onDone: if (win.welcoming && win.introStage < 1) win.stageDone(1)
    }
    LockScreen { win: win; anchors.fill: parent; z: 300 }
    Caption { id: caption; win: win; z: 400; opacity: guide.shown ? 0.35 : 1 }        // 引導時變暗，免得看起來像在介紹它；照樣按得到
}
