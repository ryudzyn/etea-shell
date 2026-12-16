pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// The keyboard's languages. Settings picks them, the bar shows the one in use and a
// click moves to the next. Until you pick some here, Hyprland's own config decides.
Singleton {
    id: root

    property var layouts: [] // the codes in use, like ["us", "fr"]
    property int current: 0
    property string currentName: "" // "English (US)", as Hyprland names it
    property var known: [] // every layout xkb knows: { code, name }
    readonly property string code: layouts[current] ?? ""
    // Під halley -- через `halleyctl keyboard` (патч Nebula pkgs/halley/keyboard-layout.patch)
    readonly property bool halley: Quickshell.env("XDG_CURRENT_DESKTOP") === "Halley"

    signal switched()

    function next() {
        if (halley)
            halleyAsk(["next"]);
        else
            switcher.exec(["hyprctl", "switchxkblayout", "all", "next"]);
    }

    function select(index) {
        if (halley)
            halleyAsk(["set", String(index)]);
        else
            switcher.exec(["hyprctl", "switchxkblayout", "all", String(index)]);
    }

    property var halleyPending: null // клік під час опитування: виконаємо одразу після нього

    function halleyAsk(args) {
        if (halleyReader.running) {
            if (args.length)
                halleyPending = args;
            return;
        }
        halleyReader.command = ["halleyctl", "keyboard"].concat(args);
        halleyReader.running = true;
    }

    // «1\tEnglish (US)\tUkrainian…»: номер активної, далі назви. Коди -- за назвами з evdev.lst
    function halleyRead(text) {
        const parts = text.trim().split("\t");
        const active = parseInt(parts[0]);
        if (isNaN(active) || parts.length < 2)
            return;
        const names = parts.slice(1);
        const before = currentName;
        layouts = names.map(name => known.find(layout => layout.name === name)?.code ?? name.slice(0, 2).toLowerCase());
        current = active;
        currentName = names[active] ?? "";
        if (before && currentName !== before)
            switched();
    }

    function choose(list) {
        Config.keyboardLayouts = list;
        apply();
    }

    function apply() {
        if (!Config.keyboardLayouts.length || halley)
            return; // під halley розкладки задає halley.rune
        applier.exec(["hyprctl", "eval", `hl.config({ input = { kb_layout = "${Config.keyboardLayouts.join(",")}" } })`]);
    }

    function nameOf(code) {
        return known.find(layout => layout.code === code)?.name ?? code.toUpperCase();
    }

    Process {
        id: switcher
    }

    Process {
        id: applier

        onExited: reader.running = true
    }

    // What the main keyboard is set to right now
    Process {
        id: reader

        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const keyboards = JSON.parse(text).keyboards;
                    const main = keyboards.find(keyboard => keyboard.main) ?? keyboards[0];
                    root.layouts = main.layout.split(",").map(code => code.trim()).filter(code => code);
                    root.current = main.active_layout_index ?? 0;
                    root.currentName = main.active_keymap ?? "";
                } catch (error) {}
            }
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "activelayout") {
                const before = root.currentName;
                root.currentName = event.data.split(",").slice(1).join(",");
                reader.running = true;
                if (root.currentName !== before)
                    root.switched();
            } else if (event.name === "configreloaded") {
                // A reload brings Hyprland's own layouts back, ours go on top again
                root.apply();
                reader.running = true;
            }
        }
    }

    Process {
        id: halleyReader

        command: ["halleyctl", "keyboard"]
        stdout: StdioCollector {
            onStreamFinished: root.halleyRead(text)
        }
        onExited: {
            if (root.halleyPending) {
                const args = root.halleyPending;
                root.halleyPending = null;
                Qt.callLater(() => root.halleyAsk(args));
            }
        }
    }

    // Alt+Shift перемикає в самому halley, подій про це немає -- питаємо щосекунди
    Timer {
        running: root.halley
        repeat: true
        triggeredOnStart: true
        interval: 1000
        onTriggered: root.halleyAsk([])
    }

    // The names behind the codes, from xkb's own list
    FileView {
        path: "/usr/share/X11/xkb/rules/evdev.lst"
        onLoaded: {
            const lines = text().split("\n"), found = [];
            let inside = false;
            for (const line of lines) {
                if (line.startsWith("!")) {
                    inside = line.startsWith("! layout");
                    continue;
                }
                const match = inside && line.match(/^\s+(\S+)\s+(.+)$/);
                if (match)
                    found.push({ code: match[1], name: match[2].trim() });
            }
            root.known = found.sort((a, b) => a.name.localeCompare(b.name));
        }
    }

    Component.onCompleted: {
        if (halley)
            return;
        apply();
        reader.running = true;
    }
}
