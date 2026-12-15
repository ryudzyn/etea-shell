import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config

// «Орбіта» під halley: зоряна мапа 10 систем фону (nebula-config crew/halley/solar.frag),
// розкладених так само, як вони лежать на полотні, а праворуч -- картка вибраної системи:
// живе прев'ю (той самий solar.frag, перекладений для Qt у crew/etea) і її вікна з назвами.
// Клік по зорі, цифра або «летіти» -- переліт (`nebula-fly N`), клік по вікну -- до нього.
// Вікна розносимо по системах за `halleyctl node list --json`: кожне належить найближчій.
// Під Hyprland не потрібна -- там Super+Tab відкриває планетну Орбіту (services/Planet.qml).
// Відкриває halley-бінд Super+Tab: `etea-ipc orbit toggle`. Макет: crew/halley/orbit-mockup.html.
Scope {
    id: root

    property bool open: false
    property int selected: 0
    property int current: 1 // куди востаннє летіли, з ~/.cache/nebula/fly-current
    property var windows: [] // по системі: [{ id, title, icon }]

    // Сітка полотна: центр системи = дім (1280, 720) + (gx, gy) * 26000. Мусить збігатися
    // з sys_center() у solar.frag і nebula-fly у crew/halley/default.nix.
    readonly property real home: 1280
    readonly property real homeY: 720
    readonly property real cell: 26000
    // kind -- силует у shaders/orbit-star.frag; view -- ширина прев'ю в одиницях полотна
    readonly property var systems: [
        { n: 1, name: "Сонячна", about: "дім", gx: 0, gy: 0, tint: "#ffd27a", kind: 0, view: 24000 },
        { n: 2, name: "TRAPPIST-1", about: "червоний карлик, 7 планет", gx: 1, gy: 0, tint: "#ff6a4a", kind: 1, view: 9000 },
        { n: 3, name: "Kepler-16", about: "планета двох сонць", gx: -1, gy: 0, tint: "#ffb066", kind: 2, view: 9000 },
        { n: 4, name: "Альфа Центавра", about: "три зорі", gx: 0, gy: 1, tint: "#fff0c8", kind: 3, view: 16000 },
        { n: 5, name: "Cygnus X-1", about: "чорна діра", gx: 0, gy: -1, tint: "#9ecbff", kind: 4, view: 12000 },
        { n: 6, name: "PSR B1257+12", about: "пульсар", gx: 1, gy: 1, tint: "#c8b4ff", kind: 5, view: 9000 },
        { n: 7, name: "Кільце M57", about: "планетарна туманність", gx: -1, gy: -1, tint: "#6fe0d0", kind: 6, view: 9000 },
        { n: 8, name: "HL Тельця", about: "протопланетний диск", gx: 1, gy: -1, tint: "#ff9a5a", kind: 7, view: 15000 },
        { n: 9, name: "55 Рака", about: "п'ять планет", gx: -1, gy: 1, tint: "#ffc870", kind: 8, view: 12000 },
        { n: 10, name: "Бетельгейзе", about: "червоний надгігант", gx: 2, gy: 0, tint: "#ff5a3a", kind: 9, view: 16000 }
    ]
    readonly property var chosen: systems[selected]

    function toggle() {
        open = !open;
    }

    function fly(n) {
        Quickshell.execDetached(["nebula-fly", String(n)]);
        current = n;
        open = false;
    }

    function focusWindow(id) {
        Quickshell.execDetached(["halleyctl", "node", "focus", "id:" + id]);
        open = false;
    }

    // Сусід у напрямку на мапі; якщо там порожньо -- лишаємось
    function step(dx, dy) {
        const s = systems[selected];
        const i = systems.findIndex(o => o.gx === s.gx + dx && o.gy === s.gy + dy);
        if (i >= 0)
            selected = i;
    }

    // Наведення з наміром: система стає вибраною, лише якщо миша на ній затрималась, а
    // поки курсор на картці -- вибір заморожений. Дорогою від зорі до картки миша
    // пролітає над іншими системами, і картка не повинна на них перемикатись.
    property int aiming: -1

    function aim(i) {
        aiming = i;
        if (i >= 0 && i !== selected)
            aimTimer.restart();
        else
            aimTimer.stop();
    }

    Timer {
        id: aimTimer

        interval: 300
        onTriggered: {
            if (root.aiming >= 0 && !cardHover.hovered)
                root.selected = root.aiming;
        }
    }

    onOpenChanged: {
        if (!open)
            return;
        aimTimer.stop();
        selected = Math.max(0, systems.findIndex(s => s.n === current));
        currentRead.running = true;
        nodes.running = true;
    }

    IpcHandler {
        target: "orbit"

        function toggle(): void {
            root.toggle();
        }
    }

    Process {
        id: currentRead

        command: ["sh", "-c", "cat \"$HOME/.cache/nebula/fly-current\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text);
                if (n >= 1 && n <= 10) {
                    root.current = n;
                    root.selected = root.systems.findIndex(s => s.n === n);
                }
            }
        }
    }

    Process {
        id: nodes

        command: ["halleyctl", "node", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = root.systems.map(() => []);
                let outputs = [];
                try {
                    outputs = JSON.parse(text);
                } catch (e) {
                    root.windows = found;
                    return;
                }
                for (const output of outputs) {
                    for (const node of output.nodes ?? []) {
                        if (node.kind !== "Surface" || node.parent !== null)
                            continue;
                        let best = 0, bestDistance = Infinity;
                        root.systems.forEach((s, i) => {
                            const d = Math.hypot(node.x - (root.home + s.gx * root.cell), node.y - (root.homeY + s.gy * root.cell));
                            if (d < bestDistance) {
                                bestDistance = d;
                                best = i;
                            }
                        });
                        // Ігри Steam (steam_app_N) власного .desktop не мають -- значок Steam
                        const appId = (node.app_id ?? "").startsWith("steam_app_") ? "steam" : (node.app_id ?? "");
                        const app = DesktopEntries.heuristicLookup(appId);
                        found[best].push({
                            id: node.id,
                            title: node.title || app?.name || appId,
                            icon: Quickshell.iconPath(app?.icon ?? appId, true)
                        });
                    }
                }
                root.windows = found;
            }
        }
    }

    PanelWindow {
        id: panel

        property real shown: root.open ? 1 : 0
        property real time: 0

        screen: Quickshell.screens[0]
        visible: shown > 0.01
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "etea:orbit"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Behavior on shown {
            NumberAnimation { duration: Theme.launcherFade; easing.type: Easing.OutCubic }
        }

        NumberAnimation on time {
            running: panel.visible
            from: 0
            to: 3600
            duration: 3600000
            loops: Animation.Infinite
        }

        onVisibleChanged: {
            if (visible)
                keys.forceActiveFocus();
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.launcherShade
            opacity: panel.shown * 0.72

            MouseArea {
                anchors.fill: parent
                onPressed: root.open = false
            }
        }

        Item {
            id: keys

            focus: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Tab)
                    root.open = false;
                else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                    root.fly(event.key - Qt.Key_0);
                else if (event.key === Qt.Key_0)
                    root.fly(10);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                    root.fly(root.chosen.n);
                else if (event.key === Qt.Key_Left)
                    root.step(-1, 0);
                else if (event.key === Qt.Key_Right)
                    root.step(1, 0);
                else if (event.key === Qt.Key_Up)
                    root.step(0, -1);
                else if (event.key === Qt.Key_Down)
                    root.step(0, 1);
                else
                    return;
                event.accepted = true;
            }
        }

        // Усе в пікселях 2560-широкого екрана, як у макеті
        Item {
            id: stage

            readonly property real sx: 400 // крок мапи між системами
            readonly property real sy: 330
            readonly property real cardGap: 380
            readonly property real cardWidth: 560
            readonly property real total: 3 * sx + cardGap + cardWidth
            readonly property real mapLeft: (width - total) / 2
            readonly property real ox: mapLeft + sx // центр колонки gx = 0
            readonly property real oy: height / 2

            anchors.fill: parent
            opacity: panel.shown

            transform: Translate {
                y: (1 - panel.shown) * 16
            }

            Text {
                x: stage.mapLeft - 120
                y: stage.oy - stage.sy - 170
                text: "ОРБІТА"
                color: root.systems[root.current - 1].tint
                font.family: Theme.font
                font.pixelSize: 13
                font.weight: Font.Medium
                font.letterSpacing: 2
            }

            Text {
                x: stage.mapLeft - 120
                width: stage.total + 240
                y: stage.oy - stage.sy - 170
                horizontalAlignment: Text.AlignRight
                text: "1-0 або клік -- переліт · стрілки + Enter · Esc"
                color: Qt.alpha(Theme.text, 0.45)
                font.family: Theme.font
                font.pixelSize: 11
            }

            // Пунктир сузір'я між сусідніми системами
            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.strokeStyle = "rgba(143,168,216,0.16)";
                    ctx.lineWidth = 1.5;
                    ctx.setLineDash([6, 8]);
                    for (const a of root.systems)
                        for (const b of root.systems)
                            if (a.n < b.n && Math.abs(a.gx - b.gx) + Math.abs(a.gy - b.gy) === 1) {
                                ctx.beginPath();
                                ctx.moveTo(stage.ox + a.gx * stage.sx, stage.oy + a.gy * stage.sy);
                                ctx.lineTo(stage.ox + b.gx * stage.sx, stage.oy + b.gy * stage.sy);
                                ctx.stroke();
                            }
                }
            }

            Repeater {
                model: root.systems

                Item {
                    id: sys

                    required property var modelData
                    required property int index
                    readonly property bool here: root.current === modelData.n
                    readonly property bool lit: root.selected === index
                    readonly property int count: (root.windows[index] ?? []).length

                    x: stage.ox + modelData.gx * stage.sx
                    y: stage.oy + modelData.gy * stage.sy

                    // «Ти тут»: кільце, що дихає
                    Rectangle {
                        visible: sys.here
                        anchors.centerIn: parent
                        width: 150
                        height: 150
                        radius: 75
                        color: "transparent"
                        border.width: 2
                        border.color: sys.modelData.tint

                        SequentialAnimation on scale {
                            running: sys.here && panel.visible
                            loops: Animation.Infinite
                            NumberAnimation { from: 1; to: 1.12; duration: 1200; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1.12; to: 1; duration: 1200; easing.type: Easing.InOutSine }
                        }

                        SequentialAnimation on opacity {
                            running: sys.here && panel.visible
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.85; to: 0.3; duration: 1200; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.3; to: 0.85; duration: 1200; easing.type: Easing.InOutSine }
                        }
                    }

                    ShaderEffect {
                        anchors.centerIn: parent
                        width: 220
                        height: 220
                        scale: sys.lit || starHover.containsMouse ? 1.15 : 1
                        property real time: panel.time
                        property real kind: sys.modelData.kind
                        property real lit: sys.lit ? 1 : 0
                        property color tint: sys.modelData.tint
                        fragmentShader: Qt.resolvedUrl("../../shaders/orbit-star.frag.qsb")

                        Behavior on scale {
                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }
                    }

                    Text {
                        x: 26
                        y: -48
                        text: sys.modelData.n === 10 ? "0" : String(sys.modelData.n)
                        color: Qt.alpha(Theme.text, 0.45)
                        font.family: Theme.font
                        font.pixelSize: 12
                    }

                    Column {
                        x: -170
                        y: 84
                        width: 340
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: sys.modelData.name
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 17
                            style: Text.Raised
                            styleColor: "#000000"
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: sys.modelData.about + (sys.here ? " · ти тут" : "") + (sys.count ? ` · вікон: ${sys.count}` : "")
                            color: Qt.alpha(Theme.text, 0.55)
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: starHover

                        x: -80
                        y: -80
                        width: 160
                        height: 160
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.aim(sys.index)
                        onExited: {
                            if (root.aiming === sys.index)
                                root.aim(-1);
                        }
                        onClicked: root.fly(sys.modelData.n)
                    }
                }
            }

            // Картка вибраної системи
            Rectangle {
                id: card

                x: stage.mapLeft + 3 * stage.sx + stage.cardGap
                y: stage.oy - 400
                width: stage.cardWidth
                height: content.implicitHeight + 36
                radius: 14
                color: Qt.rgba(10 / 255, 12 / 255, 18 / 255, 0.94)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.12)

                HoverHandler {
                    id: cardHover
                }

                // кліки по порожньому місцю картки не закривають «Орбіту»
                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    id: content

                    x: 18
                    y: 18
                    width: parent.width - 36
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 300
                        radius: 10
                        color: "#05060a"
                        border.width: 1
                        border.color: Qt.alpha(Theme.text, 0.08)
                        clip: true

                        ShaderEffect {
                            anchors.fill: parent
                            anchors.margins: 1
                            readonly property var centre: Qt.point(root.home + root.chosen.gx * root.cell, root.homeY + root.chosen.gy * root.cell)
                            property real alpha: 1
                            property real u_time: panel.time
                            property real u_intensity: 1
                            property point u_resolution: Qt.point(width, height)
                            property point u_camera_center: centre
                            property point u_camera_size: Qt.point(root.chosen.view, root.chosen.view * height / Math.max(1, width))
                            property vector3d u_base_color: Qt.vector3d(5 / 255, 6 / 255, 10 / 255)
                            property vector3d u_accent_color: Qt.vector3d(0x8f / 255, 0xa8 / 255, 0xd8 / 255)
                            fragmentShader: Qt.resolvedUrl("../../shaders/solar.frag.qsb")
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 10

                        Text {
                            text: root.chosen.name
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 20
                            font.weight: Font.Medium
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.chosen.about + (root.chosen.n === root.current ? " · ти тут" : "")
                            color: Qt.alpha(Theme.text, 0.55)
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }

                    Text {
                        visible: (root.windows[root.selected] ?? []).length === 0
                        Layout.fillWidth: true
                        Layout.margins: 8
                        wrapMode: Text.WordWrap
                        text: "тут поки порожньо -- відкрите після перельоту вікно ляже сюди"
                        color: Qt.alpha(Theme.text, 0.55)
                        font.family: Theme.font
                        font.pixelSize: 12
                    }

                    Repeater {
                        model: root.windows[root.selected] ?? []

                        Rectangle {
                            id: row

                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: 46
                            radius: 8
                            color: rowPointer.containsMouse ? Qt.alpha(Theme.text, 0.06) : "transparent"

                            Rectangle {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                height: 32
                                radius: 8
                                visible: !row.modelData.icon
                                color: Qt.alpha(Theme.text, 0.12)

                                Text {
                                    anchors.centerIn: parent
                                    text: (row.modelData.title || "?").charAt(0).toUpperCase()
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                }
                            }

                            Image {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                height: 32
                                source: row.modelData.icon
                                sourceSize: Qt.size(64, 64)
                                smooth: true
                            }

                            Text {
                                x: 52
                                width: parent.width - 60
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: row.modelData.title
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: rowPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.focusWindow(row.modelData.id)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        implicitHeight: 42
                        radius: 8
                        color: goPointer.containsMouse ? Qt.alpha(Theme.text, 0.05) : "transparent"
                        border.width: 1
                        border.color: root.chosen.tint

                        Text {
                            anchors.centerIn: parent
                            text: "летіти · " + (root.chosen.n === 10 ? "0" : root.chosen.n)
                            color: root.chosen.tint
                            font.family: Theme.font
                            font.pixelSize: 13
                        }

                        MouseArea {
                            id: goPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.fly(root.chosen.n)
                        }
                    }
                }
            }
        }
    }
}
