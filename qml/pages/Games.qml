import QtQuick
import Cool 1.0
import "../components"

// 遊戲：左邊選哪一種，右邊調設定、看玩法、開始。設定和紀錄跟寵物選單是同一份，在哪一邊改都一樣
Page {
    id: root
    objectName: "pageScroll"
    signal navigate(int page)
    signal ask(int page, string what)
    signal notify(string text)

    title: "小遊戲"
    note: slim ? "" : "和寵物一起玩。開始後會蓋住整個螢幕，按 Esc 收起來，按 Back 離開"
    actions: [
        Chip { anchors.verticalCenter: parent.verticalCenter; implicitHeight: 34; text: "積分 " + root.st.points; icon: "star"; tone: M3.wash; onTone: M3.accent },
        Btn { text: "換寵物和皮膚"; icon: "pets"; kind: "tonal"; onClicked: root.ask(6, "pet") }
    ]
    spots: ({ modes: modes, list: list, play: playBtn, how: how, log: logBox })

    readonly property var st: Play.state
    readonly property bool busy: st.playing !== "" || st.joined === true
    property int pick: 0
    readonly property var info: { Play.games; Play.state; return Play.about(pick) }     // 有人在寵物選單改了設定，這裡也跟著換
    function act(what) { const g = Play.games.find(function (x) { return x.key === what }); if (g) pick = g.id }
    Component.onCompleted: { const l = Play.log; if (l.length) pick = l[0].id }

    Binding { target: Play; property: "finding"; value: root.visible && root.st.net === true && !root.st.joined }

    // ── 正在玩，或人在大廳 ──
    Sheet {
        visible: root.busy
        width: parent.width; height: 74; radius: 37
        Icon { x: 26; anchors.verticalCenter: parent.verticalCenter; name: "sports_esports"; size: 28; fill: 1; color: M3.accent }
        Column {
            x: 70; anchors.verticalCenter: parent.verticalCenter; spacing: 2; width: parent.width - 70 - busyRow.width - 40
            Text { width: parent.width; elide: Text.ElideRight; text: root.st.playing !== "" ? "正在玩" + root.st.playing : root.st.hosting ? "你開的大廳正開著" : "你在「" + (root.st.hall || "大廳") + "」裡"; color: M3.ink; font.pixelSize: M3.tBodyLg; font.weight: Font.Bold }
            Text { visible: root.st.joined === true; width: parent.width; elide: Text.ElideRight; text: "現在 " + root.st.people + " 個人，最多 " + root.st.hallCap + " 個"; color: M3.dim; font.pixelSize: M3.tLabel }
        }
        Row {
            id: busyRow
            anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            Btn { text: root.st.joined ? "離開大廳" : "結束這一局"; kind: "tonal"; onClicked: root.st.joined ? Play.leaveHall() : Play.stop() }
            Btn { text: root.st.playing !== "" ? "回到遊戲" : "回到大廳"; onClicked: Play.resume() }
        }
    }

    // ── 怎麼玩：對電腦、兩人同一台、多人大廳、單人 ──
    Item {
        id: modes
        width: parent.width; height: modeSeg.height
        enabled: !root.busy; opacity: enabled ? 1 : 0.5
        Seg { id: modeSeg; model: root.st.modes; currentIndex: root.st.mode; onPicked: (i) => Play.setMode(i) }
        Text {
            anchors.left: modeSeg.right; anchors.leftMargin: 16; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
            color: M3.dim; font.pixelSize: M3.tLabel
            text: ["贏了升一級，對手會越來越強", "兩個人用同一個鍵盤，左右各一組按鍵", "同一個網路裡的人可以一起玩", "過關就到下一關，每一關都比較難"][root.st.mode] || ""
        }
    }

    Grid {
        width: parent.width; spacing: M3.gapLg; columns: root.slim ? 1 : 2

        Column {
            id: leftCol
            width: root.slim ? parent.width : Math.round((parent.width - M3.gapLg) * 0.56); spacing: M3.gapLg

            // ── 十四種遊戲 ──
            Grid {
                id: list
                width: parent.width
                readonly property int n: Math.max(2, Math.floor((width + M3.gap) / (186 + M3.gap)))
                readonly property real w: (width - (n - 1) * spacing) / n
                columns: n; spacing: M3.gap
                Repeater {
                    model: Play.games.length
                    delegate: Item {
                        id: tile
                        required property int index
                        readonly property var g: Play.games[index] || ({ name: "", sub: "", won: 0, played: 0 })
                        readonly property bool on: root.pick === index
                        width: list.w; height: 92
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.pick = index
                        Keys.onReturnPressed: root.pick = index
                        transform: Jelly { target: tile; pressed: tileHit.pressed }
                        Milk { anchors.fill: parent; radius: M3.rXl; fill: tile.on ? M3.dropA : M3.sheet; fill2: tile.on ? M3.dropB : M3.sheet; lift: tile.on ? 10 : 6 }
                        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 52; radius: 26; color: tile.on ? M3.alpha("#ffffff", 0.9) : M3.dark ? "#efe6d8" : M3.well }
                        GameIcon { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; game: tile.index }
                        Column {
                            x: 78; width: parent.width - 90; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                            Text { width: parent.width; elide: Text.ElideRight; text: tile.g.name; color: tile.on ? M3.accentInk : M3.ink; font.pixelSize: M3.tBodyLg; font.weight: Font.Bold }
                            Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: tile.g.sub; color: tile.on ? M3.alpha(M3.accentInk, 0.86) : M3.dim; font.pixelSize: M3.tMicro }
                        }
                        StateLayer { id: tileHit; anchors.fill: parent; radius: M3.rXl; onClicked: root.pick = tile.index }
                        FocusRing {}
                    }
                }
            }

            // ── 最近的比賽 ──
            Sheet {
                id: logBox
                property bool all: false
                readonly property bool two: width > 620
                readonly property int show: Math.min(Play.log.length, all ? 60 : 8)
                width: parent.width; height: logCol.height + 44
                Column {
                    id: logCol
                    x: 26; y: 22; width: parent.width - 52; spacing: 4
                    SectionTitle {
                        title: "最近的比賽"
                        Btn { visible: Play.log.length > 8; text: logBox.all ? "收起來" : "看全部 " + Play.log.length + " 場"; kind: "text"; small: true; onClicked: logBox.all = !logBox.all }
                        Btn { text: "排行榜"; kind: "text"; small: true; onClicked: root.navigate(9) }
                    }
                    EmptyState { visible: Play.log.length === 0; title: "還沒有比賽紀錄"; desc: "選一種遊戲按「開始玩」，打完的每一場都會記在這裡。" }
                    Grid {
                        width: parent.width; columns: logBox.two ? 2 : 1; columnSpacing: 20; rowSpacing: 2
                        Repeater {
                            model: logBox.show
                            delegate: Item {
                                id: entry
                                required property int index
                                readonly property var e: Play.log[index] || ({ id: 0, name: "", mode: "", won: 0, text: "", when: "" })
                                width: logBox.two ? (logCol.width - 20) / 2 : logCol.width; height: 50
                                GameIcon { x: 2; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; game: entry.e.id }
                                Column {
                                    x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46 - res.width - 14; spacing: 1
                                    Text { width: parent.width; elide: Text.ElideRight; text: entry.e.name + "　" + entry.e.mode; color: M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: entry.e.text; color: M3.dim; font.pixelSize: M3.tMicro }
                                }
                                Column {
                                    id: res
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                    Text { anchors.right: parent.right; text: entry.e.won > 0 ? "贏" : entry.e.won < 0 ? "輸" : "完成"; color: entry.e.won > 0 ? M3.c.success : entry.e.won < 0 ? M3.c.error : M3.dim; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                                    Text { anchors.right: parent.right; text: entry.e.when; color: M3.dim; font.pixelSize: M3.tMicro }
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            width: root.slim ? parent.width : parent.width - leftCol.width - M3.gapLg; spacing: M3.gapLg

            // ── 多人大廳 ──
            Sheet {
                visible: root.st.net === true && !root.st.joined
                width: parent.width; height: hallCol.height + 44
                Column {
                    id: hallCol
                    x: 26; y: 22; width: parent.width - 52; spacing: 10
                    SectionTitle { title: "多人大廳"; desc: "一個人開，其他人加入。進去以後站上攤位，就能湊人開始。第一次開大廳時，Windows 防火牆詢問請選「私人網路」" }
                    Item {
                        width: parent.width; height: 42
                        Btn { text: root.st.joining ? "連線中…" : "開一個大廳"; icon: "add_home"; enabled: !root.st.joining && root.st.playing === ""; onClicked: Play.host() }
                        Row {
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            IconBtn { size: 34; icon: "remove"; tip: "少一個人"; color: M3.accent; onClicked: Play.setCap(root.st.cap - 1) }
                            Text { width: 84; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: "最多 " + root.st.cap + " 人"; color: M3.ink; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                            IconBtn { size: 34; icon: "add"; tip: "多一個人"; color: M3.accent; onClicked: Play.setCap(root.st.cap + 1) }
                        }
                    }
                    Repeater {
                        model: root.st.found
                        delegate: Rectangle {
                            id: room
                            required property var modelData
                            width: hallCol.width; height: 56; radius: 28; color: M3.well
                            Column {
                                x: 22; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 22 - 100; spacing: 1
                                Text { width: parent.width; elide: Text.ElideRight; text: room.modelData.name; textFormat: Text.PlainText; color: M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                                Text { width: parent.width; elide: Text.ElideRight; text: room.modelData.same ? room.modelData.people + " / " + room.modelData.cap + " 人" : "版本不同，兩邊都更新到最新版才能一起玩"; color: M3.dim; font.pixelSize: M3.tMicro }
                            }
                            Btn { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; small: true; text: "加入"; enabled: room.modelData.same && !root.st.joining && room.modelData.people < room.modelData.cap; onClicked: Play.join(room.modelData.address) }
                        }
                    }
                    Text { visible: root.st.found.length === 0; width: parent.width; text: "附近還沒有人開大廳，有人開了會自己出現。"; color: M3.dim; font.pixelSize: M3.tLabel; wrapMode: Text.WordWrap }
                    Row {
                        width: parent.width; spacing: 8
                        Field { id: addr; width: parent.width - 8 - joinBtn.width; hint: "或輸入位址，例如 192.168.1.5"; max: 60; onAccepted: joinBtn.clicked() }
                        Btn { id: joinBtn; text: "加入"; kind: "tonal"; enabled: !root.st.joining; onClicked: if (addr.text.trim() !== "") Play.join(addr.text.trim()); else addr.forceInput() }
                    }
                    Text { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; text: root.st.status; color: M3.accent; font.pixelSize: M3.tLabel; lineHeight: 1.25 }
                }
            }

            // ── 選到的這一種 ──
            Sheet {
                width: parent.width; height: col.height + 48
                Column {
                    id: col
                    x: 26; y: 24; width: parent.width - 52; spacing: 6
                    Row {
                        spacing: 14; bottomPadding: 4
                        Rectangle { width: 56; height: 56; radius: 28; color: M3.dark ? "#efe6d8" : M3.well; GameIcon { anchors.centerIn: parent; width: 44; height: 44; game: root.pick } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 2; width: col.width - 70
                            Text { text: root.info.name; color: M3.ink; font.pixelSize: M3.tTitle; font.weight: Font.Bold }
                            Text { visible: text !== ""; text: { const g = Play.games[root.pick]; return g && g.played ? "玩過 " + g.played + " 場，贏 " + g.won + " 場" : "" } color: M3.accent; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                            Text { width: parent.width; wrapMode: Text.WordWrap; text: root.info.goal; color: M3.dim; font.pixelSize: M3.tLabel; lineHeight: 1.25 }
                        }
                    }
                    Repeater {
                        model: root.st.net ? 0 : root.info.steps.length
                        delegate: Item {
                            id: stepRow
                            required property int index
                            readonly property var s: root.info.steps[index] || ({ kind: 0, name: "", value: "" })
                            width: col.width; height: 44
                            Text { anchors.verticalCenter: parent.verticalCenter; text: stepRow.s.name; color: M3.ink; font.pixelSize: M3.tBody; font.weight: Font.Bold }
                            Rectangle {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 216; height: 38; radius: 19; color: M3.well
                                IconBtn { x: 2; anchors.verticalCenter: parent.verticalCenter; size: 34; icon: "remove"; tip: "往下調"; color: M3.accent; onClicked: Play.step(root.pick, stepRow.s.kind, -1) }
                                Text { anchors.centerIn: parent; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: stepRow.s.value; color: M3.ink; font.pixelSize: M3.tLabel; font.weight: Font.Bold }
                                IconBtn { anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; size: 34; icon: "add"; tip: "往上調"; color: M3.accent; onClicked: Play.step(root.pick, stepRow.s.kind, 1) }
                            }
                        }
                    }
                    Text { visible: text !== ""; width: parent.width; topPadding: 4; wrapMode: Text.WordWrap; text: root.info.offBoard ? "這樣玩不算排行榜：" + root.info.offBoard : ""; color: M3.c.warning; font.pixelSize: M3.tLabel; lineHeight: 1.25 }
                    Item { width: 1; height: 4 }
                    Flow {
                        width: parent.width; spacing: 8
                        Btn { id: playBtn; visible: !root.st.net || root.st.joined === true; enabled: Play.ready && root.st.playing === ""; text: root.st.joined ? "自己練習" : "開始玩"; icon: "play_arrow"; onClicked: Play.start(root.pick) }
                        Btn { visible: !root.busy; text: "改按鍵"; icon: "keyboard"; kind: "tonal"; onClicked: Play.editKeys(root.pick) }
                        Btn { text: root.info.sound ? "聲音開" : "聲音關"; icon: root.info.sound ? "volume_up" : "volume_off"; kind: "outlined"; onClicked: Play.setSound(root.pick, !root.info.sound) }
                        Btn { visible: !root.info.deep; text: root.info.solid ? "3D 場景" : "平面場景"; icon: root.info.solid ? "view_in_ar" : "crop_landscape"; kind: "outlined"; onClicked: Play.setSolid(root.pick, !root.info.solid) }
                    }
                }
            }

            // ── 玩法 ──
            Sheet {
                id: how
                width: parent.width; height: howCol.height + 44
                Column {
                    id: howCol
                    x: 26; y: 22; width: parent.width - 52; spacing: 10
                    SectionTitle { title: "怎麼玩" }
                    Repeater {
                        model: root.info.moves
                        delegate: Item {
                            id: mv
                            required property var modelData
                            width: howCol.width; height: Math.max(32, said.height, keys.height)
                            Flow {
                                id: keys
                                width: 148; spacing: 4; anchors.verticalCenter: parent.verticalCenter
                                Repeater {
                                    model: mv.modelData.keys
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: Math.max(modelData.key ? 30 : 0, kt.implicitWidth + (modelData.key ? 16 : 4)); height: 28; radius: 11; color: modelData.key ? M3.wellHi : "transparent"
                                        Text { id: kt; anchors.centerIn: parent; text: parent.modelData.t; color: parent.modelData.key ? M3.ink : M3.dim; font.pixelSize: M3.tLabel; font.weight: parent.modelData.key ? Font.Bold : Font.Normal }
                                    }
                                }
                            }
                            Text { id: said; x: 160; width: parent.width - 160; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; text: mv.modelData.t; color: M3.ink; font.pixelSize: M3.tLabel; lineHeight: 1.25 }
                        }
                    }
                    Repeater {
                        model: root.info.tips
                        delegate: Text { required property var modelData; required property int index; width: howCol.width; topPadding: index === 0 ? 4 : 0; wrapMode: Text.WordWrap; text: "小技巧：" + modelData; color: M3.dim; font.pixelSize: M3.tLabel; lineHeight: 1.3 }
                    }
                }
            }
        }
    }

}
