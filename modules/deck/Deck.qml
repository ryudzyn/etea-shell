import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.modules.bar
import qs.modules.bar.menus
import qs.modules.panels
import qs.services

// Nebula Deck: the desk control pad, on screen until the real one (ESP32 + 2.8″ touch) is
// built. Four pages, the same as the pad will have: launch, music and tasks, the machine,
// and voice effects. Super + B opens and closes it; 1-4 or ← → turn pages, Esc closes.
// Voice effects drive `nebula-voice` (nebula-config, constellations/voicefx.nix).
Scope {
    id: root

    property bool open: false
    property int page: 0
    readonly property var pages: ["Запуск", "Музика і задачі", "Система", "Голос"]

    // Voice: what is on now and how strong, as nebula-voice reports it
    property string fx: "off"
    property int amount: 70
    property string voiceError: ""
    property bool micMuted: false
    property real disk: 0

    // 6 columns x 3 rows on the voice page: details stay within ~13 characters so they don't elide
    readonly property var effects: [
        { id: "off", label: "Без ефекту", detail: "твій голос", tint: "#8a93a8" },
        { id: "robot", label: "Робот", detail: "металевий", tint: "#5b7cfa" },
        { id: "bass", label: "Бас", detail: "тон нижче", tint: "#c98a4b" },
        { id: "squirrel", label: "Білка", detail: "писк", tint: "#f5a524" },
        { id: "radio", label: "Рація", detail: "хрип, смуга", tint: "#3fae5a" },
        { id: "hall", label: "Луна", detail: "великий зал", tint: "#9b6bd6", blend: true },
        { id: "alien", label: "Прибулець", detail: "зсув частот", tint: "#1fbf9f" },
        { id: "mega", label: "Мегафон", detail: "гучно, різко", tint: "#e5484d" },
        { id: "demon", label: "Демон", detail: "низько, хрип", tint: "#b4232a" },
        { id: "child", label: "Дитина", detail: "трохи вище", tint: "#f08cb4" },
        { id: "phone", label: "Телефон", detail: "кодек GSM", tint: "#6e8bb8" },
        { id: "canyon", label: "Каньйон", detail: "повтори", tint: "#c2763a", blend: true },
        { id: "ghost", label: "Привид", detail: "пливе, луна", tint: "#a9b8d6", blend: true },
        { id: "choir", label: "Хор", detail: "шість голосів", tint: "#e3c35b", blend: true },
        { id: "water", label: "Під водою", detail: "глухо, хвилі", tint: "#2f8fd8", blend: true },
        { id: "vinyl", label: "Платівка", detail: "тріск, 1930", tint: "#8b6d4e" },
        { id: "woman", label: "Жінка", detail: "тон вище", tint: "#e86fa8" }
    ]
    readonly property var currentEffect: effects.find(e => e.id === fx) ?? effects[0]

    readonly property var launchers: [
        { icon: "layout", label: "Робота", detail: "Super + F1", tint: "#5b7cfa", cmd: ["mode-work"] },
        { icon: "checklist", label: "Навчання", detail: "Super + F2", tint: "#f5a524", cmd: ["mode-study"] },
        { icon: "energy", label: "Гра", detail: "Super + F3", tint: "#e5484d", cmd: ["mode-play"] },
        { icon: "speed", label: "Claude", detail: "у терміналі", tint: "#d97757", cmd: ["wezterm", "start", "--cwd", Quickshell.env("HOME"), "--", "zsh", "-ic", "claude"] },
        { icon: "search", label: "Zen", detail: "браузер", tint: "#9b6bd6", cmd: ["zen"] },
        { icon: "keyboard", label: "Термінал", detail: "wezterm", tint: "#3fae5a", cmd: ["wezterm"] },
        { icon: "microphone", label: "Мікрофон", detail: "", tint: "#8a93a8", cmd: [] },
        { icon: "lock", label: "Блок", detail: "заблокувати екран", tint: "#1f6feb", cmd: ["etea-ipc", "lock", "lock"] }
    ]

    function toggle() {
        open = !open;
    }

    function launch(item) {
        if (item.label === "Мікрофон") {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
            micMuted = !micMuted;
            return;
        }
        Quickshell.execDetached(item.cmd);
        open = false;
    }

    function setVoice(id) {
        fx = id;
        voiceError = "";
        voiceSet.command = ["nebula-voice", id, String(amount)];
        voiceSet.running = true;
    }

    onOpenChanged: {
        if (!open)
            return;
        voiceStatus.running = true;
        micStatus.running = true;
        diskStatus.running = true;
    }

    GlobalShortcut {
        appid: "etea"
        name: "deck"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "deck"

        function toggle(): void {
            root.toggle();
        }
        // `etea-ipc deck page 4` -- straight to a page ("show" is taken by qs ipc itself)
        function page(number: int): void {
            root.page = Math.max(0, Math.min(3, number - 1));
            root.open = true;
        }
        // For the real pad later and for scripts: `etea-ipc deck voice robot`
        function voice(effect: string): void {
            root.setVoice(effect);
        }
    }

    Process {
        id: voiceStatus

        command: ["nebula-voice", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [id, amt] = text.trim().split(/\s+/);
                if (id)
                    root.fx = id;
                if (amt)
                    root.amount = Number(amt);
            }
        }
    }

    Process {
        id: voiceSet

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    root.voiceError = text.trim().split("\n").pop();
            }
        }
        onExited: code => {
            if (code !== 0 && !root.voiceError)
                root.voiceError = code === 127 ? "nebula-voice ще не встановлено (потрібен sysup)" : "nebula-voice: помилка " + code;
        }
    }

    // A slider drag fires many times: apply once it settles
    Timer {
        id: amountApply

        interval: 180
        onTriggered: {
            if (root.fx !== "off")
                root.setVoice(root.fx);
        }
    }

    Process {
        id: micStatus

        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: root.micMuted = text.includes("MUTED")
        }
    }

    Process {
        id: diskStatus

        command: ["sh", "-c", "df --output=pcent / | tail -1"]
        stdout: StdioCollector {
            onStreamFinished: root.disk = (parseInt(text) || 0) / 100
        }
    }

    Timer {
        running: root.open && root.page === 2
        repeat: true
        interval: 10000
        onTriggered: diskStatus.running = true
    }

    PanelWindow {
        id: panel

        property real shown: root.open ? 1 : 0

        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: shown > 0.01
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "etea:deck"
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
            opacity: panel.shown * 0.6

            MouseArea {
                anchors.fill: parent
                onPressed: root.open = false
            }
        }

        Item {
            id: keys

            focus: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    root.open = false;
                else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4)
                    root.page = event.key - Qt.Key_1;
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                    root.page = (root.page + 1) % 4;
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
                    root.page = (root.page + 3) % 4;
                else
                    return;
                event.accepted = true;
            }
        }

        Item {
            id: card

            width: 820
            height: 500
            anchors.centerIn: parent
            opacity: panel.shown

            transform: Translate {
                y: (1 - panel.shown) * 16
            }

            // swallow clicks so they don't reach the shade behind
            MouseArea {
                anchors.fill: parent
            }

            HandCard {
                anchors.fill: parent
                seed: "nebula-deck"
                rise: 0.05
                starSpacing: 260
                alive: panel.visible
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                // Title, clock and the page tabs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18

                    Text {
                        text: "NEBULA DECK"
                        color: Theme.windowLit
                        font.family: Theme.font
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        font.letterSpacing: 2
                    }

                    Text {
                        visible: root.fx !== "off"
                        text: "● голос: " + root.currentEffect.label.toLowerCase()
                        color: root.currentEffect.tint
                        font.family: Theme.font
                        font.pixelSize: 12
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: root.pages

                        Item {
                            id: tab

                            required property string modelData
                            required property int index
                            readonly property bool current: root.page === index

                            implicitWidth: tabText.implicitWidth + 4
                            implicitHeight: 26

                            Text {
                                id: tabText

                                anchors.centerIn: parent
                                text: `${tab.index + 1} ${tab.modelData}`
                                color: tab.current ? Theme.text : Qt.alpha(Theme.text, tabPointer.containsMouse ? 0.8 : 0.5)
                                font.family: Theme.font
                                font.pixelSize: 12
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 2
                                color: Theme.windowLit
                                opacity: tab.current ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.fast }
                                }
                            }

                            MouseArea {
                                id: tabPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.page = tab.index
                            }
                        }
                    }
                }

                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: root.page

                    // 1 -- launch
                    GridLayout {
                        columns: 4
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            model: root.launchers

                            QuickTile {
                                required property var modelData

                                Layout.fillHeight: true
                                icon: modelData.label === "Мікрофон" && root.micMuted ? "microphone-off" : modelData.icon
                                label: modelData.label
                                detail: modelData.label === "Мікрофон" ? (root.micMuted ? "вимкнено" : "увімкнено") : modelData.detail
                                tint: modelData.tint
                                on: modelData.label === "Мікрофон" && root.micMuted
                                onToggled: root.launch(modelData)
                            }
                        }
                    }

                    // 2 -- music and tasks
                    RowLayout {
                        spacing: 16

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property var player: Music.player

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.alpha(Theme.windowLit, 0.06)
                                border.width: 1
                                border.color: Qt.alpha(Theme.windowLit, 0.14)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Text {
                                    text: "МУЗИКА"
                                    color: Qt.alpha(Theme.text, 0.55)
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.letterSpacing: 1.5
                                }

                                Image {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    fillMode: Image.PreserveAspectCrop
                                    source: parent.parent.player?.trackArtUrl ?? ""
                                    asynchronous: true

                                    Rectangle {
                                        anchors.fill: parent
                                        visible: parent.status !== Image.Ready
                                        color: Qt.alpha(Theme.windowLit, 0.1)

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "music"
                                            size: 40
                                            tint: Qt.alpha(Theme.text, 0.4)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: parent.parent.player?.trackTitle ?? "Нічого не грає"
                                    elide: Text.ElideRight
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: parent.parent.player?.trackArtist ?? "увімкни Spotify або будь-який плеєр"
                                    elide: Text.ElideRight
                                    color: Qt.alpha(Theme.text, 0.6)
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 28

                                    Repeater {
                                        model: [
                                            { icon: "skip-back", act: "previous" },
                                            { icon: "play", act: "toggle" },
                                            { icon: "skip-forward", act: "next" }
                                        ]

                                        Item {
                                            id: control

                                            required property var modelData
                                            readonly property var player: Music.player

                                            implicitWidth: 40
                                            implicitHeight: 40
                                            opacity: player ? 1 : 0.35
                                            scale: controlPointer.pressed ? 0.9 : 1

                                            Rectangle {
                                                anchors.fill: parent
                                                visible: control.modelData.act === "toggle"
                                                color: Qt.alpha(Theme.windowLit, 0.25)
                                                border.width: 1
                                                border.color: Theme.windowLit
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: control.modelData.act === "toggle" && control.player?.isPlaying ? "pause" : control.modelData.icon
                                                size: 22
                                            }

                                            MouseArea {
                                                id: controlPointer

                                                anchors.fill: parent
                                                enabled: !!control.player
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (control.modelData.act === "toggle")
                                                        control.player.togglePlaying();
                                                    else if (control.modelData.act === "next")
                                                        control.player.next();
                                                    else
                                                        control.player.previous();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.alpha(Theme.windowLit, 0.06)
                                border.width: 1
                                border.color: Qt.alpha(Theme.windowLit, 0.14)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8

                                Text {
                                    text: Tasks.hub ? "ЗАДАЧІ · HUB" : "ЗАДАЧІ"
                                    color: Qt.alpha(Theme.text, 0.55)
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.letterSpacing: 1.5
                                }

                                Text {
                                    visible: Tasks.items.length === 0
                                    Layout.topMargin: 20
                                    Layout.fillWidth: true
                                    text: "Порожньо. Чисте небо."
                                    horizontalAlignment: Text.AlignHCenter
                                    color: Qt.alpha(Theme.text, 0.5)
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }

                                Repeater {
                                    model: Tasks.items.slice(0, 6)

                                    Item {
                                        id: task

                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        implicitHeight: 42

                                        Rectangle {
                                            anchors.fill: parent
                                            color: Qt.alpha(Theme.text, taskPointer.containsMouse ? 0.09 : 0.04)
                                        }

                                        Rectangle {
                                            width: 3
                                            height: parent.height
                                            color: task.modelData.done ? "#3fae5a" : task.modelData.overdue ? "#e5484d" : task.modelData.doing ? "#f5a524" : Theme.windowLit
                                        }

                                        Column {
                                            x: 14
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 24

                                            Text {
                                                width: parent.width
                                                text: task.modelData.text
                                                elide: Text.ElideRight
                                                color: Qt.alpha(Theme.text, task.modelData.done ? 0.45 : 1)
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.strikeout: task.modelData.done
                                            }

                                            Text {
                                                width: parent.width
                                                text: [task.modelData.doing ? "у роботі" : "", task.modelData.due ?? "", task.modelData.board ?? ""].filter(s => s).join(" · ")
                                                visible: text !== ""
                                                elide: Text.ElideRight
                                                color: Qt.alpha(Theme.text, 0.5)
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                            }
                                        }

                                        MouseArea {
                                            id: taskPointer

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Tasks.hub ? Tasks.toggleCard(task.modelData.id) : Tasks.toggle(task.index)
                                        }
                                    }
                                }

                                Item {
                                    Layout.fillHeight: true
                                }
                            }
                        }
                    }

                    // 3 -- the machine
                    GridLayout {
                        columns: 3
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            model: [
                                { label: "ПРОЦЕСОР", value: Math.round(Machine.cpu * 100) + "%", ratio: Machine.cpu, tint: "#5b7cfa" },
                                { label: "ПАМ'ЯТЬ", value: Math.round(Machine.memory * 100) + "%", ratio: Machine.memory, tint: "#3fae5a" },
                                { label: "ТЕМПЕРАТУРА", value: Machine.temperature ? Math.round(Machine.temperature) + "°" : "—", ratio: Machine.temperature / 100, tint: Machine.temperature > 80 ? "#e5484d" : "#f5a524" },
                                { label: "ЗАВАНТАЖЕННЯ ↓", value: Machine.rate(Machine.download), ratio: Math.min(1, Machine.download / 12500000), tint: "#1fbf9f" },
                                { label: "ВІДДАЧА ↑", value: Machine.rate(Machine.upload), ratio: Math.min(1, Machine.upload / 12500000), tint: "#9b6bd6" },
                                { label: "ДИСК /", value: Math.round(root.disk * 100) + "%", ratio: root.disk, tint: root.disk > 0.9 ? "#e5484d" : "#c98a4b" }
                            ]

                            Item {
                                id: gauge

                                required property var modelData

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.fill: parent
                                    color: Qt.alpha(gauge.modelData.tint, 0.07)
                                    border.width: 1
                                    border.color: Qt.alpha(gauge.modelData.tint, 0.2)
                                }

                                Text {
                                    x: 16
                                    y: 14
                                    text: gauge.modelData.label
                                    color: Qt.alpha(Theme.text, 0.55)
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.letterSpacing: 1.5
                                }

                                Text {
                                    x: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: gauge.modelData.value
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 34
                                    font.weight: Font.Light
                                }

                                // the value as a filled line along the bottom
                                Rectangle {
                                    x: 16
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 18
                                    width: parent.width - 32
                                    height: 3
                                    color: Qt.alpha(gauge.modelData.tint, 0.18)

                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(1, gauge.modelData.ratio))
                                        height: parent.height
                                        color: gauge.modelData.tint

                                        Behavior on width {
                                            NumberAnimation { duration: Theme.normal }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 4 -- voice effects
                    ColumnLayout {
                        spacing: 14

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 6
                            rowSpacing: 12
                            columnSpacing: 12

                            Repeater {
                                model: root.effects

                                QuickTile {
                                    required property var modelData

                                    Layout.fillHeight: true
                                    icon: modelData.id === "off" ? "microphone" : "speaker-high"
                                    label: modelData.label
                                    detail: modelData.detail
                                    tint: modelData.tint
                                    on: root.fx === modelData.id
                                    onToggled: root.setVoice(modelData.id)
                                }
                            }
                        }

                        // Strength mixes your clean voice back in -- only for the space effects
                        // (nebula-voice ignores it for character voices, they'd sound doubled)
                        RowLayout {
                            readonly property bool active: root.fx === "off" || root.currentEffect.blend === true

                            Layout.fillWidth: true
                            spacing: 16
                            enabled: active
                            opacity: active ? 1 : 0.35

                            Text {
                                text: "СИЛА"
                                color: Qt.alpha(Theme.text, 0.55)
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.letterSpacing: 1.5
                            }

                            MenuSlider {
                                Layout.fillWidth: true
                                entering: false
                                tint: root.currentEffect.tint
                                value: root.amount / 100
                                onMoved: v => {
                                    root.amount = Math.round(v * 100);
                                    amountApply.restart();
                                }
                            }

                            Text {
                                Layout.preferredWidth: 44
                                text: root.amount + "%"
                                horizontalAlignment: Text.AlignRight
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 13
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.voiceError || (root.fx === "off" ? "Друзі чують твій звичайний голос." : `Друзі чують: ${root.currentEffect.label.toLowerCase()}${root.currentEffect.blend ? "" : " (повністю, сила лише для просторових)"}. Мікрофон — Nebula FX.`)
                            elide: Text.ElideRight
                            color: root.voiceError ? "#e5484d" : Qt.alpha(Theme.text, 0.6)
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
