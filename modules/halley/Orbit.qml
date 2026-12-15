import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.modules.bar

// «Орбіта» під halley: мапа 10 зоряних систем фону (nebula-config crew/halley/solar.frag),
// розкладених так само, як вони лежать на полотні. Клік або цифра -- переліт туди
// (`nebula-fly N`), клік по значку -- до самого вікна. Вікна розносимо по системах за
// `halleyctl node list --json`: кожне належить найближчій. Під Hyprland не потрібна --
// там Super+Tab відкриває планетну Орбіту (services/Planet.qml).
// Відкриває halley-бінд Super+Tab: `etea-ipc orbit toggle`.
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
    readonly property var systems: [
        { n: 1, name: "Сонячна", about: "дім", gx: 0, gy: 0, tint: "#ffd27a" },
        { n: 2, name: "TRAPPIST-1", about: "червоний карлик, 7 планет", gx: 1, gy: 0, tint: "#ff6a4a" },
        { n: 3, name: "Kepler-16", about: "планета двох сонць", gx: -1, gy: 0, tint: "#ffb066" },
        { n: 4, name: "Альфа Центавра", about: "три зорі", gx: 0, gy: 1, tint: "#fff0c8" },
        { n: 5, name: "Cygnus X-1", about: "чорна діра", gx: 0, gy: -1, tint: "#9ecbff" },
        { n: 6, name: "PSR B1257+12", about: "пульсар", gx: 1, gy: 1, tint: "#c8b4ff" },
        { n: 7, name: "Кільце M57", about: "планетарна туманність", gx: -1, gy: -1, tint: "#6fe0d0" },
        { n: 8, name: "HL Тельця", about: "протопланетний диск", gx: 1, gy: -1, tint: "#ff9a5a" },
        { n: 9, name: "55 Рака", about: "п'ять планет", gx: -1, gy: 1, tint: "#ffc870" },
        { n: 10, name: "Бетельгейзе", about: "червоний надгігант", gx: 2, gy: 0, tint: "#ff5a3a" }
    ]
    readonly property int minX: -1
    readonly property int minY: -1
    readonly property int columns: 4
    readonly property int rows: 3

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

    onOpenChanged: {
        if (!open)
            return;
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
                            title: node.title ?? "",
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

        onVisibleChanged: {
            if (visible)
                keys.forceActiveFocus();
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.launcherShade
            opacity: panel.shown * 0.7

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
                    root.fly(root.systems[root.selected].n);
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

        Item {
            id: map

            readonly property real tile: 300
            readonly property real gap: 18

            width: root.columns * tile + (root.columns - 1) * gap
            height: root.rows * tile * 0.72 + (root.rows - 1) * gap + 48
            anchors.centerIn: parent
            opacity: panel.shown

            transform: Translate {
                y: (1 - panel.shown) * 16
            }

            Text {
                text: "ОРБІТА"
                color: Theme.windowLit
                font.family: Theme.font
                font.pixelSize: 13
                font.weight: Font.Medium
                font.letterSpacing: 2
            }

            Text {
                anchors.right: parent.right
                text: "1-0 або клік -- переліт · стрілки + Enter · Esc"
                color: Qt.alpha(Theme.text, 0.45)
                font.family: Theme.font
                font.pixelSize: 11
            }

            Repeater {
                model: root.systems

                Item {
                    id: tile

                    required property var modelData
                    required property int index
                    readonly property bool here: root.current === modelData.n
                    readonly property bool chosen: root.selected === index || pointer.containsMouse
                    readonly property var inside: root.windows[index] ?? []

                    x: (modelData.gx - root.minX) * (map.tile + map.gap)
                    y: 48 + (modelData.gy - root.minY) * (map.tile * 0.72 + map.gap)
                    width: map.tile
                    height: map.tile * 0.72

                    HandCard {
                        anchors.fill: parent
                        seed: "orbit-" + tile.modelData.n
                        rise: tile.chosen ? 0.12 : 0.04
                        starSpacing: 140
                        alive: panel.visible
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: "transparent"
                        border.width: tile.here ? 2 : 1
                        border.color: tile.here ? tile.modelData.tint : Qt.alpha(Theme.text, tile.chosen ? 0.35 : 0.08)

                        Behavior on border.color {
                            ColorAnimation { duration: Theme.fast }
                        }
                    }

                    MouseArea {
                        id: pointer

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.fly(tile.modelData.n)
                    }

                    // Зоря системи: світна цятка її кольору
                    Rectangle {
                        x: 18
                        y: 20
                        width: 22
                        height: 22
                        radius: 11
                        color: tile.modelData.tint
                        opacity: 0.95

                        Rectangle {
                            anchors.centerIn: parent
                            width: 44
                            height: 44
                            radius: 22
                            color: tile.modelData.tint
                            opacity: 0.18
                            z: -1
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        text: tile.modelData.n === 10 ? "0" : String(tile.modelData.n)
                        color: Qt.alpha(Theme.text, 0.4)
                        font.family: Theme.font
                        font.pixelSize: 13
                    }

                    ColumnLayout {
                        x: 18
                        y: 54
                        width: parent.width - 36
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: tile.modelData.name
                            color: Theme.text
                            elide: Text.ElideRight
                            font.family: Theme.font
                            font.pixelSize: 16
                            font.weight: Font.Medium
                        }

                        Text {
                            Layout.fillWidth: true
                            text: tile.here ? tile.modelData.about + " · ти тут" : tile.modelData.about
                            color: Qt.alpha(Theme.text, 0.55)
                            elide: Text.ElideRight
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }

                    // Вікна біля цієї системи
                    Row {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 16
                        spacing: 6

                        Repeater {
                            model: tile.inside.slice(0, 6)

                            Item {
                                id: win

                                required property var modelData

                                width: 32
                                height: 32

                                // Без значка -- перша літера назви
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !win.modelData.icon
                                    radius: 8
                                    color: Qt.alpha(Theme.text, 0.12)

                                    Text {
                                        anchors.centerIn: parent
                                        text: (win.modelData.title || "?").charAt(0).toUpperCase()
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 14
                                    }
                                }

                                Image {
                                    anchors.fill: parent
                                    source: win.modelData.icon
                                    sourceSize: Qt.size(56, 56)
                                    smooth: true
                                    opacity: iconPointer.containsMouse ? 1 : 0.85
                                }

                                MouseArea {
                                    id: iconPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.focusWindow(win.modelData.id)
                                }
                            }
                        }

                        Text {
                            visible: tile.inside.length > 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: "+" + (tile.inside.length - 6)
                            color: Qt.alpha(Theme.text, 0.6)
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
