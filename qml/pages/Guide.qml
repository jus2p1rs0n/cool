import QtQuick
import Cool 1.0
import "../components"

// 引導：畫面變暗，只留一個地方是亮的，由寵物站在旁邊介紹。
// ask() 第一次使用時問要用哪一種方式，ask(true) 是更新後只介紹新的；start() 直接開始；finished() 表示走完或離開。
Item {
    id: guide
    required property var win
    required property var bar                   // 上方浮島
    property bool shown: false
    property bool fresh: false                  // 只講這一版新的（有 fresh 的那幾步，照數字排）
    property int index: -1                      // -1：選擇要怎麼開始
    readonly property var pet: Backend.settings.petEnabled !== false ? face.look : ({ name: "cool", label: "" })
    readonly property bool hasAcc: Backend.accounts.length > 0
    readonly property bool hasCourse: Backend.courses.length > 0
    readonly property int months: Backend.reports.length

    // 一步只講一個東西，亮的就是它（on）。畫面上還沒有的東西就不講（need 是 false）。
    // more：一行一件事，直線前面是粗體的名稱
    readonly property var glass: face.arts.find(function (a) { return a.id === "glass" }) || ({ open: false })
    // act：到那一頁之後先做的事（設定要開哪個分類）
    readonly property var all: [
        { c: "總覽", page: 0, on: bar.spots.nav, t: "全部功能都在這一排", s: "cool 分成九個頁面，點名字就換過去。",
          more: ["工作台|一打開先看這個月讀了多久", "帳號|登入 Cool English，可以放好幾個帳號", "課程|把課程網址存起來，一次全部打開", "報表|每個月的學習時數，和目標比一比", "網路、瀏覽器、設定|看過程、看開著的課程、改外觀", "遊戲、排行榜|休息時跟我玩，看看大家玩到第幾關", "小圓點|紅色是有帳號要重新登入，綠色是有工作正在跑"] },
        { c: "總覽", page: 0, on: bar.spots.brand, t: "迷路了就點這裡", s: "不管在哪一頁，點「cool」都會回到工作台。" },

        { c: "工作台", page: 0, on: spot("tank"), t: "這缸水就是你這個月的進度", s: hasAcc ? "大大的數字是這個月在 Cool English 停留的時間：時、分、秒。" : "連結帳號以後，這裡會顯示這個月在 Cool English 停留的時間。現在還沒有資料，所以是 0。",
          more: ["水位|越接近目標，水就越高；滿了就是達標", "標題下面那行字|直接告訴你還差幾小時幾分", "目標|一開始是 12 小時，可以到「設定、報表」改成老師規定的時數"] },
        { c: "工作台", page: 0, on: spot("fetch"), t: hasAcc ? "按這裡抓最新的時數" : "第一次用，從這裡開始", s: hasAcc ? "數字不是即時的。讀完課程後按一下，才會向網站拿最新的時間。" : "按「連結帳號」，會帶你到登入的地方。連結好之後，這顆按鈕會變成「取得本月報表」。" },
        { c: "工作台", page: 0, on: spot("beads"), t: "四張小卡是捷徑", s: "每一張都能點，會直接跳到那一頁。",
          more: ["帳號|有幾個、有沒有要重新登入的", "課程網址|存了幾個、總共開過幾次", "月報表|抓到幾個月的資料", "網路紀錄|最近一次工作是什麼時候"] },
        { c: "工作台", page: 0, on: spot("clock"), t: "想專心，就按專注鐘", s: "選幾分鐘再按「開始專注」，時間到我會叫你休息。",
          more: ["不會增加網站時數|這只是你自己的計時器", "今天專注幾分鐘|滿 1 分鐘就會記下來，還會算連續幾天達標"] },

        { c: "帳號", page: 1, on: hasAcc ? spot("add") : spot("form"), t: hasAcc ? "要加帳號就按這裡" : "在這裡登入你的帳號", s: hasAcc ? "按下去會展開表單，填好再按「登入並連結」。" : "填好之後按「登入並連結」，就會打開瀏覽器幫你登入。",
          more: ["帳號和密碼|登入 Cool English 用的學校 Google 信箱", "顯示名稱|自己取的，方便分辨，可以不填", "有頭|看得到瀏覽器。第一次登入、要手機確認時選這個", "無頭|在背景登入，不會跳出視窗", "登入成功才會儲存|失敗的話什麼都不會留下"] },
        { c: "帳號", page: 1, need: hasAcc, on: spot("list"), t: "你的帳號都列在這裡", s: "點一個就換成用它。開課程、查時數，都用選到的這個。",
          more: ["綠色「登入有效」|可以直接用", "紅色「已過期」|網站要你重新登入", "右邊三顆小按鈕|檢查還有沒有效、改名字、移除"] },
        { c: "帳號", page: 1, need: hasAcc, on: spot("login"), t: "過期了怎麼辦", s: "通常不用管，開課程或查時數時會先自動續登。",
          more: ["無頭登入|自動續登沒成功時，先試這個", "有頭登入|Google 要你確認是本人時，用這個在視窗裡完成", "檢查 Cookie|問網站登入還算不算數；過期了會先在背景自動續登，不開視窗"] },

        { c: "課程", page: 2, on: spot("add"), t: "把課程網址存進來", s: "到 Cool English 複製課程的網址，按「新增網址」貼上就好。",
          more: ["一次貼很多個|夾著其他文字也沒關係，會自己挑出網址", "分類|例如「影片」「學習」，之後可以整類一起打開", "別名|自己取的名字，可以不填"] },
        { c: "課程", page: 2, need: hasCourse, on: spot("group"), t: "整類課程一次打開", s: "同一類的課程放在一起，點名稱可以展開，看到每一個網址。",
          more: ["全部有頭|打開看得到的瀏覽器，自己操作課程時用", "全部無頭|在背景打開，看不到視窗；要停就到「網路」頁按「終止」", "鉛筆和垃圾桶|改分類名稱、刪掉整類"] },
        { c: "課程", page: 2, on: spot("who"), t: "打開前，先看是用哪個帳號", s: hasAcc ? "課程會用這裡寫的帳號打開，時數也算在它身上。要換人，點右上角的頭像。" : "連結帳號後，這裡會寫著課程要用誰的身分打開。時數就算在那個帳號身上。" },
        { c: "課程", page: 2, on: spot("kinds"), t: "有些連結不會算時數", s: "這裡可以檢查每個連結是哪一種，免得白讀。",
          more: ["先選年級|國小、國中、普高、技高能看的課程不一樣", "檢查清單裡的連結|只檢查你存的這些", "不記錄的自動移開|打開後，不算時數的連結會集中到另一類"] },

        { c: "報表", page: 3, on: spot("fetch"), t: "按這裡更新時數", s: "會用現在選到的帳號，向 Cool English 拿每個月的學習時數。" + (months > 0 ? "" : "拿到之後，這一頁會出現本月進度、走勢圖和每月明細。") },
        { c: "報表", page: 3, need: months > 0, on: spot("month"), t: "這個月讀了多少", s: "左邊的水球是完成幾成，右邊是實際的時間。",
          more: ["還差多少|寫在時間下面，達標後會改成超過多少", "影片|看影片的時間", "學習|做練習、閱讀這些活動的時間"] },
        { c: "報表", page: 3, need: months > 1, on: spot("trend"), t: "看自己有沒有進步", s: "每個點是一個月，線往上就是讀得比較多。",
          more: ["橫的虛線|每個月的目標", "右上角的按鈕|改看總時數、影片或學習", "點一個月|會跳到下面那個月的詳細數字"] },
        { c: "報表", page: 3, need: months > 0, on: spot("out"), t: "要交給老師就匯出", s: "把時數存成檔案，可以選文字檔、JSON 或 CSV。CSV 能用 Excel 打開。" },

        { c: "網路", page: 4, on: spot("list"), t: "每一次工作都記在這裡", s: "登入、開課程、更新報表，做過什麼都查得到。平常不用看，出問題時再來。",
          more: ["正在運行|現在還在跑的工作。點進去按「終止」就會停", "歷史紀錄|以前做過的，點一筆，右邊會顯示過程", "登入或更新失敗|來這裡看是哪一步沒過"] },

        { c: "瀏覽器", page: 5, on: spot("stage"), t: "打開的課程會排在這裡", s: "用「有頭」打開的瀏覽器，會收進這一頁，不會散在桌面上。",
          more: ["一個大的配幾個小的|點小的，就會換上來變大", "彈出全部|變回一般的瀏覽器視窗", "全部關閉|一次關掉所有課程"] },

        { c: "遊戲", page: 8, on: spot("modes"), t: "讀累了，來玩一局", s: "先選要怎麼玩，再選下面的遊戲。",
          more: ["對電腦|贏了升一級，對手會變強", "兩人同一台|兩個人用同一個鍵盤", "多人大廳|同一個網路的人一起玩", "單人計分|一關一關往上過"] },
        { c: "遊戲", page: 8, on: spot("list"), t: "一共十四種遊戲", s: "點一種，旁邊會換成它的設定和玩法。名字下面是你現在的等級或關卡。" },
        { c: "遊戲", page: 8, on: spot("play"), t: "調好就按開始玩", s: "遊戲會蓋住整個螢幕，按 Esc 先收起來，按 Back 離開。",
          more: ["上面幾排加減|時間、目標、對手，每種遊戲各自記住", "改按鍵|每一個鍵都能換", "玩完有積分|可以換新寵物和皮膚"] },

        { c: "排行榜", page: 9, on: spot("tabs"), t: "排行榜有三張", s: "單人過關、對電腦、多人對戰分開排。" },
        { c: "排行榜", page: 9, on: spot("table"), t: "每種遊戲的前三名", s: "點一種遊戲，旁邊會顯示完整名次，還有誰曾經是第一名。最右邊一欄是你自己的成績。" },
        { c: "排行榜", page: 9, on: spot("mine"), t: "要不要上榜，你決定", s: "沒按「參加排行榜」之前，成績只留在這台電腦。參加以後隨時能退出，成績會一起刪掉。" },
        { c: "排行榜", page: 9, fresh: 3, on: spot("web"), t: "想用網頁看，按這裡", s: "排行榜有網頁版，手機也能打開，網址可以直接傳給朋友。" },

        { c: "設定", page: 6, on: spot("list"), t: "想改什麼，先選分類", s: "點左邊的分類，右邊就會換內容。改了馬上生效，不用按儲存。",
          more: ["外觀|顏色、深淺色、字體大小", "寵物|換造型、名字，或把我關掉", "報表|每個月的目標時數", "隱私與更新|更新到新版、上鎖、清除資料", "找不到的話|在上面的搜尋框打字"] },

        { c: "工具", page: 0, on: bar.spots.search, t: "懶得找，就用搜尋", s: "放大鏡可以搜尋頁面、課程、帳號和設定，點了就直接過去。快捷鍵是 Ctrl K。" },
        { c: "工具", page: 0, on: bar.spots.terminal, t: "喜歡打指令的人用這個", s: "這是終端機。按鈕能做的事，這裡打字也能做；不會用也完全沒關係。",
          more: ["cool -l|登入帳號", "cool -g|打開課程", "cool -t|查學習時數", "/tour|命令列版的新手引導"] },
        { c: "工具", page: 0, on: bar.spots.account, t: "換帳號，還有找說明", s: "點頭像會打開選單。",
          more: ["上半部|所有帳號，點一個就換過去", "帶我走一圈|再看一次這個介紹", "使用導覽|每個功能的完整說明，也可以按 F1", "加入 Discord 群組|有問題可以來問"] },

        { c: "寵物", page: 0, need: Backend.settings.petEnabled !== false, on: null, t: "我平常在桌面上", s: "不用打開這個視窗，也能找我幫忙。我在螢幕下方走來走去。",
          more: ["點我一下|頭上會出現小面板，看得到本月時數", "在我身上按右鍵|更新報表、開課程、專注鐘、小遊戲", "怕吵|到「設定、寵物」打開勿擾，我會安靜 1 小時", "按住拖曳|把我放到別的地方"] },
        { c: "寵物", page: 6, act: "pet/畫風", fresh: 1, on: spot("art"), t: "我多了一種樣子：玻璃", s: glass.open ? "14 隻寵物都有玻璃版，你已經解鎖了，點一下就能換。桌面、儀表板和小遊戲裡都會一起變。"
                : "14 隻寵物都有玻璃版，解鎖以後在這裡換。桌面、儀表板和小遊戲裡都會一起變。下一步告訴你怎麼拿。" },
        { c: "寵物", page: 8, need: !glass.open, fresh: 2, on: spot("modes"), t: "玻璃寵物要到多人大廳拿", s: "選「多人大廳」，開一個大廳或加入別人的都可以，自己一個人也行。",
          more: ["走到最上面|攤位後面的圍籬外，站著 5 支大冰淇淋", "每一支都點一下|點過的會打勾，也會告訴你還差幾支", "5 支都點完|14 隻玻璃寵物一次全部解鎖，在大廳按 C 就能換", "不用一次點完|點過的會記住，下次再來"] },
        { c: "寵物", page: 0, on: null, t: "關掉視窗，不等於結束", s: "按右上角的叉叉只是把視窗收起來。要再打開或真的結束，找工作列右下角的 cool 小圖示。",
          more: ["點小圖示|打開我的小面板", "右鍵選「打開 cool」|把這個視窗叫回來", "右鍵選「結束 cool」|真的關掉整個程式"] }
    ].filter(function (x) { return x.need !== false })
    readonly property var stops: fresh ? all.filter(function (x) { return x.fresh > 0 }).sort(function (a, b) { return a.fresh - b.fresh }) : all
    readonly property var chapters: { const out = []; stops.forEach(function (x, i) { if (!out.length || out[out.length - 1].c !== x.c) out.push({ c: x.c, at: i }) }); return out }
    readonly property var stop: index >= 0 ? stops[Math.min(index, stops.length - 1)] : null
    readonly property bool last: index >= stops.length - 1
    signal finished()
    signal wantsTour()

    function ask(onlyNew) { fresh = onlyNew === true; index = -1; hole = Qt.rect(width / 2, height / 2, 0, 0); shown = true; forceActiveFocus() }
    function start() { ask(); step(1) }
    function close() { if (shown) { unscroll(); shown = false; finished() } }
    function step(d) {
        if (index + d < 0) return
        if (index + d >= stops.length) close(); else go(index + d)
    }
    function go(to) {
        const next = Math.max(0, Math.min(stops.length - 1, to))
        if (stop && stops[next].page !== stop.page) unscroll()      // 同一頁就從現在的位置捲過去
        index = next
        win.launcherOpen = false
        if (win.page !== stop.page) win.go(stop.page)
        if (stop.act) Qt.callLater(function () { const p = guide.stop && guide.stop.act ? win.pageItem(guide.stop.page) : null; if (p) p.act(guide.stop.act) })
        face.hops = 6
        measure()
        settle.restart()
    }

    // 頁面上叫這個名字的元件。頁面可能還沒載入，所以回傳函式，要量的時候才去找
    function spot(name) { return function () { const p = win.pageItem(guide.stop.page), it = p && p.spots ? p.spots[name] : null; return typeof it === "function" ? it() : it || null } }
    function target() { const on = stop ? stop.on : null; return typeof on === "function" ? on() : on }
    function scroller() { const p = stop ? win.pageItem(stop.page) : null; return p && p.topMargin !== undefined && p.contentItem ? p : null }
    function unscroll() { const p = scroller(); if (p) { roll.stop(); p.contentY = -p.topMargin } }
    function reveal() {                         // 要講的東西在畫面外，或旁邊放不下說明，就把頁面捲過去
        const p = scroller(), it = target()
        if (!p || !it || typeof stop.on !== "function") return
        const y = it.mapToItem(p.contentItem, 0, 0).y
        if (talk.side !== "corner" && y >= p.contentY + p.topMargin && y + it.height <= p.contentY + p.height - 40) return
        const low = -p.topMargin, high = Math.max(low, p.contentHeight + p.bottomMargin - p.height)
        roll.target = p; roll.to = Math.max(low, Math.min(high, y - p.topMargin - 14)); roll.restart()
    }
    NumberAnimation { id: roll; property: "contentY"; duration: M3.calm ? 0 : 420; easing.type: Easing.OutCubic }
    Timer { id: settle; interval: 420; onTriggered: if (guide.shown) guide.reveal() }      // 等頁面滑進來、排好版

    // 亮的那一塊；頁面滑進來、視窗改大小時會跟著走。超出視窗的部分不算
    property rect hole: Qt.rect(0, 0, 0, 0)
    function measure() {
        const it = target()
        if (!it || !it.visible || it.width < 1) { hole = Qt.rect(width / 2, height * 0.42, 0, 0); return }
        const p = it.mapToItem(guide, 0, 0), pad = 8
        const x = Math.max(6, p.x - pad), y = Math.max(4, p.y - pad)
        hole = Qt.rect(x, y, Math.min(width - 6, p.x + it.width + pad) - x, Math.min(height - 6, p.y + it.height + pad) - y)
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
        readonly property real bend: Math.min(hw / 2, hh / 2, 34)      // 按鈕是膠囊，大塊的是圓角方塊
        radius: around + bend
        color: "transparent"
        border.width: around; border.color: M3.alpha(M3.mix(M3.ink, "#000000", 0.6), M3.dark ? 0.72 : 0.58)
    }
    Rectangle {                                  // 亮邊，慢慢呼吸
        visible: shade.hw > 1
        x: shade.hx - 3; y: shade.hy - 3; width: shade.hw + 6; height: shade.hh + 6; radius: shade.bend + 3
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
        // 說明站在亮的地方旁邊，不蓋住它：先試下面、上面，再試右邊、左邊；都放不下才疊在角落
        readonly property rect h: guide.hole
        readonly property string side: free ? "free" : h.y + h.height + 8 + height <= guide.height - 6 ? "under" : h.y - 14 - height >= 0 ? "over"
            : h.x + h.width + 18 + width <= guide.width - 12 ? "right" : h.x - 18 - width >= 12 ? "left" : "corner"
        function keep(v, size, room) { return Math.max(18, Math.min(room - size - 18, v)) }
        width: Math.min(560, guide.width - 60); height: sheet.height + 62
        x: side === "free" ? (guide.width - width) / 2 : side === "right" ? h.x + h.width + 18 : side === "left" ? h.x - 18 - width : side === "corner" ? guide.width - width - 34 : keep(h.x + h.width / 2 - width / 2, width, guide.width)
        y: side === "free" ? (guide.height - height) / 2 : side === "under" ? h.y + h.height + Math.min(14, guide.height - 6 - h.y - h.height - height) : side === "over" ? h.y - height - 14 : side === "corner" ? guide.height - height - 26 : keep(h.y + h.height / 2 - height / 2, height, guide.height)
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
                    text: guide.stop ? guide.stop.s : guide.fresh ? "cool 更新好了。這次有新的寵物樣子，還有網頁版的排行榜。我帶你看，很快就好。" : "第一次用 cool 嗎？我帶你一頁一頁看：每個地方是做什麼的、第一次要按哪裡。隨時可以離開，也可以只看想看的部分。" }
                Column {                         // 一行一件事
                    visible: guide.stop !== null && guide.stop.more !== undefined
                    width: parent.width; spacing: 7
                    Repeater {
                        model: guide.stop && guide.stop.more ? guide.stop.more : []
                        delegate: Item {
                            id: fact
                            required property string modelData
                            readonly property var cut: modelData.split("|")
                            width: parent.width; height: factText.height
                            Rectangle { x: 3; y: 8; width: 7; height: 7; radius: 4; color: M3.accent }
                            Text {
                                id: factText
                                x: 20; width: parent.width - 20; wrapMode: Text.WordWrap; lineHeight: 1.25; textFormat: Text.StyledText
                                text: "<b>" + fact.cut[0] + "</b>　" + fact.cut[1]; color: M3.ink; font.pixelSize: M3.tBody
                            }
                        }
                    }
                }
                Item { width: 1; height: 2 }
                Flow {                           // 章節：看到哪裡，也可以直接跳過去；視窗很矮時讓位給內容
                    visible: guide.index >= 0 && !guide.fresh && guide.height >= 700
                    width: parent.width; spacing: 4
                    Repeater {
                        model: guide.chapters
                        delegate: Rectangle {
                            id: chap
                            required property var modelData
                            readonly property bool on: guide.stop !== null && guide.stop.c === modelData.c
                            width: chapText.implicitWidth + 16; height: 26; radius: 13
                            color: on ? M3.accent : chapHit.containsMouse ? M3.wash : M3.well
                            Text { id: chapText; anchors.centerIn: parent; text: chap.modelData.c; color: chap.on ? M3.accentInk : guide.index > chap.modelData.at ? M3.ink : M3.dim; font.pixelSize: M3.tMicro; font.weight: Font.Bold }
                            MouseArea { id: chapHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: guide.go(chap.modelData.at) }
                        }
                    }
                }
                Item {
                    width: parent.width; height: 42
                    Text { visible: guide.index >= 0; anchors.verticalCenter: parent.verticalCenter; text: (guide.index + 1) + " / " + guide.stops.length; color: M3.dim; font.pixelSize: M3.tLabel }
                    Btn { visible: guide.index < 0; text: "先不用"; kind: "text"; onClicked: guide.close() }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Btn { visible: guide.index < 0 && !guide.fresh; text: "看完整導覽"; kind: "tonal"; onClicked: { guide.shown = false; guide.wantsTour() } }
                        Btn { visible: guide.index < 0 && guide.fresh; text: "從頭走一圈"; kind: "tonal"; onClicked: guide.start() }
                        Btn { visible: guide.index < 0; text: guide.fresh ? "看新的東西" : "帶我走一圈"; onClicked: guide.step(1) }
                        Btn { visible: guide.index >= 0 && !guide.last; text: "離開"; kind: "text"; onClicked: guide.close() }
                        Btn { visible: guide.index > 0; text: "上一步"; kind: "outlined"; onClicked: guide.step(-1) }
                        Btn { visible: guide.index >= 0; text: !guide.last ? "下一步" : guide.win.welcoming ? "看排行榜" : Backend.accounts.length > 0 ? "開始使用" : "連結第一個帳號"
                            onClicked: { const add = guide.last && !guide.win.welcoming && Backend.accounts.length === 0; guide.step(1); if (add) guide.win.ask(1, "add") } }
                    }
                }
            }
        }
    }
}
