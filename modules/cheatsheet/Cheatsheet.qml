import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.modules.bar
import qs.services

// Every shortcut in one place: ETEA's own first, then the ones from your Hyprland config
// that carry a description, grouped the way the description names them ("Window: Move").
// Read from Hyprland each time it opens, so it never goes stale. Super + / or Escape closes.
// Під halley -- з його конфігу (розділ keybinds:), дії перекладені нижче (halleyActions).
Scope {
    id: root

    property bool open: false
    property var groups: []
    property string search: ""

    // ETEA's shortcuts, set up by scripts/dev.sh. mods and key match Hyprland's own names.
    readonly property var own: [
        { mods: 64, key: "Tab", keys: "Super + Tab", label: "Сонячна система: вибір столу" },
        { mods: 65, key: "Tab", keys: "Super + Shift + Tab", label: "Назад із Сонячної системи" },
        { mods: 64, key: "code:10", keys: "Super + 1 … 0", label: "Перелетіти на стіл" },
        { mods: 68, key: "Right", keys: "Ctrl + Super + ← →", label: "Сусідній стіл" },
        { mods: 64, key: "mouse_up", keys: "Super + коліщатко", label: "Сусідній стіл, а над віджетом -- його розмір" },
        { mods: 64, key: "A", keys: "Super + A", label: "Ліва панель: календар, завдання, таймер" },
        { mods: 64, key: "N", keys: "Super + N", label: "Центр керування і сповіщення" },
        { mods: 64, key: "Q", keys: "Super + Q", label: "Закрити вікно" },
        { mods: 64, key: "V", keys: "Super + V", label: "Історія буфера обміну" },
        { mods: 65, key: "S", keys: "Super + Shift + S", label: "Захоплення екрана, Tab -- запис" },
        { mods: 64, key: "Comma", keys: "Super + ,", label: "Налаштування" },
        { mods: 64, key: "Slash", keys: "Super + /", label: "Ці підказки" },
        { mods: 64, key: "mouse:272", keys: "Super + перетягування", label: "Посунути віджет або вікно" }
    ]
    // ---- halley ----
    readonly property bool halley: Quickshell.env("XDG_CURRENT_DESKTOP") === "Halley"
    readonly property string halleyConfig: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/halley/halley.rune"
    readonly property var halleyGroups: ["Вікна", "Полотно", "Фокус", "Столи", "Плитки", "ETEA", "Програми", "Січ", "Знімки й запис", "Звук", "Сесія", "Інше"]
    // Вбудовані дії halley: [група, що робить]
    readonly property var halleyActions: ({
        "close-focused": ["Вікна", "Закрити вікно"],
        "toggle-fullscreen": ["Вікна", "На весь екран"],
        "maximize-focused": ["Вікна", "Розгорнути"],
        "toggle-focused-pin": ["Вікна", "Шпилька: вікно стоїть на місці екрана поверх усіх"],
        "toggle-pins-hidden": ["Вікна", "Сховати / показати пришпилені"],
        "arrange-visible": ["Вікна", "Розкласти видимі вікна мозаїкою, ще раз -- назад"],
        "move-window": ["Вікна", "Посунути вікно"],
        "resize-window": ["Вікна", "Змінити розмір вікна"],
        "carry": ["Вікна", "Підхопити вікно (Carry)"],
        "carry-drop": ["Вікна", "Покласти підхоплене тут"],
        "carry-drawer": ["Вікна", "Що несеш"],
        "zoom-fit": ["Полотно", "Віддалити й показати все"],
        "zoom-in": ["Полотно", "Наблизити"],
        "zoom-out": ["Полотно", "Віддалити"],
        "zoom-reset": ["Полотно", "Звичайний масштаб"],
        "browse": ["Полотно", "Вікна поза видом і з інших столів"],
        "bring-back": ["Полотно", "Повернути взяте назад"],
        "center-last-focused": ["Полотно", "До останнього вікна"],
        "drag-pan": ["Полотно", "Тягнути полотно разом з вікном"],
        "pan-field": ["Полотно", "Тягнути полотно (по порожньому)"],
        "pan-field-always": ["Полотно", "Тягнути полотно звідусіль"],
        "cycle-focus": ["Фокус", "Недавні вікна"],
        "cycle-focus-backward": ["Фокус", "Недавні вікна, назад"],
        "tiling": ["Плитки", "Розкласти плитками"],
        "tile-toggle": ["Плитки", "Вікно: плитка чи вільне"],
        "screenshot": ["Знімки й запис", "Знімок засобами halley"],
        "reload": ["Сесія", "Перечитати конфіг halley"],
        "quit": ["Сесія", "Вийти з halley (спитає)"]
    })
    // Команди -- за початком; довші перед коротшими
    readonly property var halleyCommands: [
        ["etea-ipc orbit", "ETEA", "Орбіта: столи та їхні вікна"],
        ["etea-ipc panels right", "ETEA", "Центр керування і сповіщення"],
        ["etea-ipc settings", "ETEA", "Налаштування"],
        ["etea-ipc deck", "ETEA", "Nebula Deck"],
        ["etea-ipc pult", "ETEA", "Пульт"],
        ["etea-ipc clipboard", "ETEA", "Історія буфера обміну"],
        ["etea-ipc wake", "ETEA", "Не гасити екран"],
        ["etea-ipc cheatsheet", "ETEA", "Ці підказки"],
        ["etea-ipc capture", "Знімки й запис", "Захоплення екрана, Tab -- запис"],
        ["default-terminal", "Програми", "Термінал"],
        ["etea-ipc launcher", "Програми", "Запуск програм: програми, суми, >команда, :емодзі, ?пошук"],
        ["fuzzel", "Програми", "Запуск програм (Fuzzel)"],
        ["kando", "Програми", "Меню Kando"],
        ["nebula-hub-desktop", "Програми", "Nebula Hub"],
        ["qalculate", "Програми", "Калькулятор"],
        ["sich toggle dictate", "Січ", "Диктування: натиснув -- говориш, ще раз -- вставляє"],
        ["sich toggle", "Січ", "Голосова команда: натиснув -- говориш, ще раз -- виконує"],
        ["sich type", "Січ", "Написати команду текстом"],
        ["nebula-screenshot-satty", "Знімки й запис", "Скріншот з редактором"],
        ["sh -c 'grim", "Знімки й запис", "Скріншот у буфер"],
        ["nebula-ocr-wl", "Знімки й запис", "Розпізнати текст з екрана"],
        ["nebula-color-picker-wl", "Знімки й запис", "Піпетка"],
        ["nebula-record-toggle", "Знімки й запис", "Запис екрана"],
        ["pavucontrol", "Звук", "Мікшер звуку"],
        ["wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+", "Звук", "Гучніше"],
        ["wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "Звук", "Тихіше"],
        ["wpctl set-mute", "Звук", "Без звуку"],
        ["nebula-lock", "Сесія", "Заблокувати"]
    ]
    // Цілі ряди однакових дій -- одним рядком: [дія, група, що робить, клавіші замість останньої]
    readonly property var halleyFamilies: [
        [/^workspace-\d+$/, "Столи", "Перелетіти на стіл", "1 … 0"],
        [/^move-to-workspace-\d+$/, "Столи", "Відправити вікно на стіл, лишитись тут", "1 … 0"],
        [/^focus-(left|right|up|down)$/, "Фокус", "Сусіднє вікно в напрямку", "← → ↑ ↓"],
        [/^monitor-focus /, "Фокус", "Сусідній монітор", "← → ↑ ↓"],
        [/^(tile-move |resize-window-)/, "Вікна", "Розмір вікна (у плитках -- посунути плитку)", "← → ↑ ↓"]
    ]

    function halleyKey(key) {
        const names = {
            super: "Super", shift: "Shift", ctrl: "Ctrl", alt: "Alt",
            left: "←", right: "→", up: "↑", down: "↓",
            "scroll-up": "коліщатко ↑", "scroll-down": "коліщатко ↓",
            "click-left": "перетягування", "click-right": "правою, тягнути", "click-middle": "середня кнопка",
            print: "Print", escape: "Esc", minus: "−", equal: "=", space: "Пробіл", tab: "Tab",
            slash: "/", comma: ",", period: ".",
            xf86audioraisevolume: "Гучність +", xf86audiolowervolume: "Гучність −", xf86audiomute: "Без звуку"
        };
        const k = key.toLowerCase();
        return names[k] ?? (k.length === 1 ? k.toUpperCase() : key);
    }

    function halleyCombo(combo) {
        return combo.replace(/\$var\.mod/g, "super").split("+").map(root.halleyKey);
    }

    function buildHalley(text) {
        const found = root.halleyGroups.map(name => ({ name: name, binds: [] }));
        // Та сама дія на інших клавішах -- у той самий рядок: «Super + = · Super + коліщатко ↑»
        const add = (group, keys, label) => {
            const list = (found.find(g => g.name === group) ?? found[found.length - 1]).binds;
            const same = list.find(b => b.label === label);
            if (!same)
                list.push({ keys: keys, label: label });
            else if (!same.keys.split(" · ").includes(keys))
                same.keys += " · " + keys;
        };
        let inside = false;
        for (const line of text.split("\n")) {
            if (/^keybinds:/.test(line)) {
                inside = true;
                continue;
            }
            if (!inside)
                continue;
            if (/^end\b/.test(line))
                break;
            const m = line.match(/^\s*"([^"]+)"\s+"([^"]+)"/);
            if (!m)
                continue;
            const keys = root.halleyCombo(m[1]), action = m[2];
            const family = root.halleyFamilies.find(f => f[0].test(action));
            if (family) {
                add(family[1], keys.slice(0, -1).concat([family[3]]).join(" + "), family[2]);
                continue;
            }
            const known = root.halleyActions[action] ?? root.halleyCommands.find(c => action.startsWith(c[0]))?.slice(1);
            add(known?.[0] ?? "Інше", keys.join(" + "), known?.[1] ?? action);
        }
        root.groups = found.filter(g => g.binds.length);
    }

    // Ті самі дії, що вже описані рядком вище: у шпаргалці другий раз не потрібні
    readonly property var repeats: ["68 Left", "64 mouse_down"]

    readonly property var shown: {
        const wanted = search.trim().toLowerCase();
        if (!wanted)
            return groups;
        return groups.map(group => ({ name: group.name, binds: group.binds.filter(bind => `${bind.keys} ${bind.label}`.toLowerCase().includes(wanted)) })).filter(group => group.binds.length);
    }

    // Three columns, each group joining the shortest one, so no holes open between them
    readonly property var columns: {
        const result = [[], [], []], heights = [0, 0, 0];
        for (const group of shown) {
            const shortest = heights.indexOf(Math.min(...heights));
            result[shortest].push(group);
            heights[shortest] += group.binds.length + 3;
        }
        return result;
    }

    // Hyprland's names, the way a keyboard reads them
    function keyName(key) {
        const named = {
            "mouse:272": Lang.t("Clic gauche"),
            "mouse:273": Lang.t("Clic droit"),
            "mouse:274": Lang.t("Clic molette"),
            "mouse:275": Lang.t("Bouton arrière"),
            "mouse:276": Lang.t("Bouton avant"),
            "mouse_up": Lang.t("Molette ↑"),
            "mouse_down": Lang.t("Molette ↓"),
            "Return": Lang.t("Entrée"),
            "Escape": Lang.t("Échap"),
            "Delete": Lang.t("Suppr"),
            "Print": Lang.t("Impr"),
            "Slash": "/",
            "Comma": ",",
            "Period": ".",
            "Space": Lang.t("Espace"),
            "Left": "←",
            "Right": "→",
            "Up": "↑",
            "Down": "↓",
            "Page_Up": Lang.t("Page ↑"),
            "Page_Down": Lang.t("Page ↓")
        };
        if (named[key])
            return named[key];
        // Number row keycodes: 10 is 1, 19 is 0
        const code = key.match(/^code:(\d+)$/);
        if (code && code[1] >= 10 && code[1] <= 19)
            return String((code[1] - 9) % 10);
        return key.replace(/^XF86/, "").replace(/_/g, " ");
    }

    function keysOf(bind) {
        const mods = [];
        if (bind.modmask & 64)
            mods.push("Super");
        if (bind.modmask & 4)
            mods.push("Ctrl");
        if (bind.modmask & 8)
            mods.push("Alt");
        if (bind.modmask & 1)
            mods.push(Lang.t("Maj"));
        return mods.concat([keyName(bind.key)]).join(" + ");
    }

    function build(binds) {
        const taken = own.map(bind => `${bind.mods} ${bind.key}`).concat(repeats);
        const found = [{ name: "Оболонка", binds: own }];
        for (const bind of binds) {
            if (!bind.description || taken.includes(`${bind.modmask} ${bind.key}`))
                continue;
            const split = bind.description.indexOf(":");
            const name = split > 0 ? bind.description.slice(0, split).trim() : Lang.t("Autres");
            const label = split > 0 ? bind.description.slice(split + 1).trim() : bind.description;
            const group = found.find(other => other.name === name);
            const entry = { keys: keysOf(bind), label: label };
            group ? group.binds.push(entry) : found.push({ name: name, binds: [entry] });
        }
        groups = found;
    }

    onOpenChanged: {
        if (!open)
            return;
        search = "";
        reader.running = true;
    }

    GlobalShortcut {
        appid: "etea"
        name: "cheatsheet"
        onPressed: root.open = !root.open
    }

    IpcHandler {
        target: "cheatsheet"

        function toggle(): void {
            root.open = !root.open;
        }
    }

    Process {
        id: reader

        command: root.halley ? ["cat", root.halleyConfig] : ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.halley ? root.buildHalley(text) : root.build(JSON.parse(text));
                } catch (error) {
                    root.halley ? root.buildHalley("") : root.build([]);
                }
            }
        }
    }

    PanelWindow {
        id: panel

        property real shown: root.open ? 1 : 0

        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: shown > 0.01
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "etea:cheatsheet"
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
                field.forceActiveFocus();
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.launcherShade
            opacity: panel.shown * 0.85

            MouseArea {
                anchors.fill: parent
                onPressed: root.open = false
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: Theme.barReserve + 30
            anchors.bottomMargin: 30
            // The scrolling area reaches a little past the content, so the cards' stars and
            // ink have room; the margins give that room back to keep everything in place
            readonly property int room: 16

            anchors.leftMargin: 60 - room
            anchors.rightMargin: 60 - room
            spacing: 22 - room
            opacity: panel.shown

            transform: Translate {
                y: (1 - panel.shown) * 16
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: parent.room
                Layout.rightMargin: parent.room
                spacing: 18

                Text {
                    text: Lang.t("Raccourcis")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 34
                    font.weight: Font.Light
                }

                Item {
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.preferredWidth: 320
                    implicitHeight: 38
                    radius: 0
                    color: Qt.alpha(Theme.windowLit, 0.1)

                    TextInput {
                        id: field

                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: 16
                        clip: true
                        onTextChanged: root.search = text
                        Keys.onEscapePressed: root.open = false
                    }

                    Text {
                        visible: field.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        x: 14
                        text: Lang.t("Chercher un raccourci")
                        color: Qt.alpha(Theme.text, 0.4)
                        font.family: Theme.font
                        font.pixelSize: 16
                    }
                }
            }

            // Three columns of constellations, filled from the shortest one
            Flickable {
                id: scroller

                readonly property int room: parent.room

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: flow.implicitHeight + room * 2
                clip: true

                RowLayout {
                    id: flow

                    x: scroller.room
                    y: scroller.room
                    width: parent.width - scroller.room * 2
                    spacing: 18

                    Repeater {
                        model: root.columns

                        ColumnLayout {
                            id: column

                            required property var modelData

                            Layout.preferredWidth: (flow.width - flow.spacing * 2) / 3
                            Layout.alignment: Qt.AlignTop
                            spacing: 18

                            Repeater {
                                model: column.modelData

                                Item {
                                    id: group

                                    required property var modelData

                                    Layout.fillWidth: true
                                    implicitHeight: list.implicitHeight + 44

                                    HandCard {
                                        anchors.fill: parent
                                        seed: group.modelData.name
                                        rise: 0.04
                                        starSpacing: 220
                                        alive: panel.visible
                                    }

                                    ColumnLayout {
                                        id: list

                                        x: 20
                                        y: 20
                                        width: parent.width - 40
                                        spacing: 7

                                        Text {
                                            Layout.bottomMargin: 4
                                            text: group.modelData.name
                                            color: Theme.windowLit
                                            font.family: Theme.font
                                            font.pixelSize: 16
                                            font.weight: Font.Medium
                                        }

                                        Repeater {
                                            model: group.modelData.binds

                                            RowLayout {
                                                id: bind

                                                required property var modelData

                                                Layout.fillWidth: true
                                                spacing: 12

                                                Rectangle {
                                                    Layout.alignment: Qt.AlignTop
                                                    implicitWidth: keys.implicitWidth + 20
                                                    implicitHeight: 30
                                                    radius: 0
                                                    color: Qt.alpha(Theme.windowLit, 0.14)
                                                    border.width: 1
                                                    border.color: Qt.alpha(Theme.windowLit, 0.3)

                                                    Text {
                                                        id: keys

                                                        anchors.centerIn: parent
                                                        text: bind.modelData.keys
                                                        color: Theme.text
                                                        font.family: Theme.font
                                                        font.pixelSize: 14
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: bind.modelData.label
                                                    wrapMode: Text.WordWrap
                                                    color: Qt.alpha(Theme.text, 0.8)
                                                    font.family: Theme.font
                                                    font.pixelSize: 15
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
