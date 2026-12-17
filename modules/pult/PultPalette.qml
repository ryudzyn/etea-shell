import QtQuick
import qs.config
import qs.modules.bar

// «Палітра»: гами, як у Nebula Hub. Гама -- чотири кольори: фон, акцент, другий і текст.
// Акцент -- Config.accent (бар, світло вікон, сяйва, Пульт, фон halley), решта --
// Config.schemeBg/Second/Text; усе перетікає плавно (Theme). Плитки: «колір місця» (як було --
// колір зоряної системи чи планети сторінки), вісім гам хаба, десять наших палітр, твої
// збережені (✕ -- видалити) і «нова» -- з того, що зараз. Нижче -- правка кожного кольору:
// відтінок, насиченість, світлота. Правиш збережену -- зберігається в ній, решту -- у «своїй».
// Друга вкладка -- «Світи»: тема фону ETEA.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string tab: "colors"

    // Гами хаба (nebula-hub static/theme.css: bg, accent, cyan, text) і наші палітри (лише акцент)
    readonly property var presets: [
        { name: "Nebula", bg: "#070b18", accent: "#9b8cff", second: "#5fd4ff", text: "#dfe5ff" },
        { name: "Phosphor", bg: "#061113", accent: "#5ee8b4", second: "#4cc9de", text: "#c6f4e2" },
        { name: "Amber", bg: "#0e0904", accent: "#ffb347", second: "#ffd47e", text: "#ffd9a3" },
        { name: "Crimson", bg: "#0f0405", accent: "#ff3b3b", second: "#ff8a6a", text: "#ffcfcc" },
        { name: "Ultraviolet", bg: "#0c0617", accent: "#ff4fd8", second: "#a46bff", text: "#f6dcff" },
        { name: "Glacier", bg: "#0a1016", accent: "#8fe3ff", second: "#c9f1ff", text: "#e6f4ff" },
        { name: "Solar", bg: "#070b1c", accent: "#ffc23d", second: "#ff7a3d", text: "#fff1d6" },
        { name: "Reef", bg: "#04131a", accent: "#ff7f66", second: "#3fe0d0", text: "#dcfbf6" }
    ].concat(root.pult.palettes.map(p => ({ name: p.name, bg: "", accent: p.color, second: "", text: "" })))
    readonly property var saved: Config.schemePalettes ?? []
    readonly property bool editingSaved: saved.some(p => p.name === Config.schemeName)

    // Що зараз на екрані -- з цього починається правка і «нова»
    function current() {
        return { bg: String(Theme.bg), accent: Config.accent || String(root.pult.accent), second: String(Theme.second), text: String(Theme.ink) };
    }

    function hex(c) {
        const h = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        const q = Qt.color(c);
        return "#" + h(q.r) + h(q.g) + h(q.b);
    }

    function apply(scheme) {
        root.pult.sound("click");
        Config.schemeName = scheme.name;
        Config.accent = scheme.accent ?? "";
        Config.schemeBg = scheme.bg ?? "";
        Config.schemeSecond = scheme.second ?? "";
        Config.schemeText = scheme.text ?? "";
    }

    function place() {
        apply({ name: "", accent: "", bg: "", second: "", text: "" });
    }

    function addNew() {
        let n = saved.length + 1;
        while (saved.some(p => p.name === `палітра ${n}`))
            n++;
        const scheme = Object.assign({ name: `палітра ${n}` }, current());
        for (const k of ["bg", "accent", "second", "text"])
            scheme[k] = hex(scheme[k]);
        Config.schemePalettes = saved.concat([scheme]);
        apply(scheme);
    }

    function remove(name) {
        Config.schemePalettes = saved.filter(p => p.name !== name);
        if (Config.schemeName === name)
            Config.schemeName = "своя";
    }

    // Один колір змінили повзунком
    function setColor(key, value) {
        const scheme = Object.assign(current(), { [key]: hex(value) });
        for (const k of ["bg", "accent", "second", "text"])
            scheme[k] = hex(scheme[k]);
        const name = editingSaved ? Config.schemeName : "своя";
        if (editingSaved)
            Config.schemePalettes = saved.map(p => p.name === name ? Object.assign({ name: name }, scheme) : p);
        Config.schemeName = name;
        Config.accent = scheme.accent;
        Config.schemeBg = scheme.bg;
        Config.schemeSecond = scheme.second;
        Config.schemeText = scheme.text;
    }

    Row {
        id: tabs

        y: root.height * 0.06
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "colors", label: "Гами" }, { id: "worlds", label: "Світи" }]

            Item {
                required property var modelData
                readonly property bool on: root.tab === modelData.id
                width: tabLabel.width
                height: tabLabel.height + 10 * root.s

                Text {
                    id: tabLabel
                    text: parent.modelData.label
                    color: Qt.alpha(Theme.text, parent.on ? 1 : 0.55)
                    font.family: "Montserrat"
                    font.weight: parent.on ? Font.Medium : Font.Normal
                    font.pixelSize: Math.round(20 * root.s)
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: root.pult.accent
                    opacity: parent.on ? 1 : 0
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8 * root.s
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tab = parent.modelData.id
                }
            }
        }
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: tabs.verticalCenter
        visible: root.tab === "colors"
        text: Config.schemeName || (Config.accent ? root.pult.paletteName(Config.accent) || "своя" : "колір місця")
        color: root.pult.accent
        font.family: "Montserrat"
        font.weight: Font.Medium
        font.pixelSize: Math.round(17 * root.s)
    }

    // ── Гами ──
    Flickable {
        id: list

        anchors.top: tabs.bottom
        anchors.topMargin: 24 * root.s
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height * 0.06
        width: root.width
        visible: root.tab === "colors"
        clip: true
        contentHeight: body.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body

            width: list.width
            spacing: 20 * root.s

            Grid {
                id: tiles

                columns: 4
                spacing: 12 * root.s

                readonly property real tileW: (body.width - 3 * spacing) / 4

                // Колір місця
                Tile {
                    label: "колір місця"
                    bg: "#05060a"
                    accent: root.pult.halley ? root.pult.tints[root.pult.current - 1] : Planets.find(Theme.pageBody).light
                    second: Qt.lighter(accent, 1.25)
                    ink: "#ffffff"
                    on: !Config.accent && !Config.schemeName
                    onPicked: root.place()
                }

                Repeater {
                    model: root.presets

                    Tile {
                        required property var modelData
                        label: modelData.name
                        bg: modelData.bg || "#05060a"
                        accent: modelData.accent
                        second: modelData.second || Qt.lighter(modelData.accent, 1.25)
                        ink: modelData.text || "#ffffff"
                        on: Config.schemeName === modelData.name
                        onPicked: root.apply(modelData)
                    }
                }

                Repeater {
                    model: root.saved

                    Tile {
                        required property var modelData
                        label: modelData.name
                        bg: modelData.bg
                        accent: modelData.accent
                        second: modelData.second
                        ink: modelData.text
                        on: Config.schemeName === modelData.name
                        removable: true
                        onPicked: root.apply(modelData)
                        onRemoved: root.remove(modelData.name)
                    }
                }

                // Своя, ще не збережена
                Tile {
                    visible: Config.schemeName === "своя"
                    label: "своя"
                    bg: Theme.bg
                    accent: root.pult.accent
                    second: Theme.second
                    ink: Theme.ink
                    on: true
                }

                Tile {
                    label: "+ нова"
                    bg: "transparent"
                    accent: root.pult.accent
                    second: root.pult.accent
                    ink: Theme.text
                    adder: true
                    onPicked: root.addNew()
                }
            }

            Text {
                topPadding: 6 * root.s
                text: root.editingSaved ? "Кольори «" + Config.schemeName + "» -- правки зберігаються в ній" : "Свої кольори -- з того, що зараз; «+ нова» збереже їх палітрою"
                color: Qt.alpha(Theme.text, 0.55)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }

            ColorRow {
                label: "фон"
                value: Theme.bg
                onPicked: c => root.setColor("bg", c)
            }

            ColorRow {
                label: "акцент"
                value: root.pult.accent
                onPicked: c => root.setColor("accent", c)
            }

            ColorRow {
                label: "другий"
                value: Theme.second
                onPicked: c => root.setColor("second", c)
            }

            ColorRow {
                label: "текст"
                value: Theme.ink
                onPicked: c => root.setColor("text", c)
            }
        }
    }

    // ── Світи ──
    PultWallpaper {
        anchors.top: tabs.bottom
        anchors.bottom: parent.bottom
        width: root.width
        visible: root.tab === "worlds"
        pult: root.pult
        s: root.s
    }

    // Плитка гами: шматочок Пульта в її кольорах -- фон, смужка акценту, іскра другого, «Аа»
    component Tile: Item {
        id: tile

        property string label
        property color bg
        property color accent
        property color second
        property color ink
        property bool on: false
        property bool removable: false
        property bool adder: false
        signal picked
        signal removed

        width: tiles.tileW
        height: 92 * root.s

        Rectangle {
            anchors.fill: parent
            radius: 14 * root.s
            color: tile.adder ? Qt.alpha(Theme.text, area.containsMouse ? 0.08 : 0.03) : tile.bg
            border.width: tile.on ? 2 : 1
            border.color: tile.on ? tile.accent : Qt.alpha(Theme.text, area.containsMouse ? 0.4 : 0.14)
        }

        Item {
            visible: !tile.adder
            x: 12 * root.s
            y: 12 * root.s
            width: parent.width - 24 * root.s
            height: 40 * root.s

            Text {
                text: "Аа"
                color: tile.ink
                font.family: "Montserrat"
                font.weight: Font.DemiBold
                font.pixelSize: Math.round(20 * root.s)
            }

            Spark {
                anchors.right: parent.right
                anchors.top: parent.top
                size: 14 * root.s
                color: tile.second
                glow: 0.6
            }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 3 * root.s
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: tile.accent }
                    GradientStop { position: 1; color: tile.second }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tile.adder ? parent.height / 2 - height / 2 : 10 * root.s
            width: parent.width - 20 * root.s
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.label
            color: tile.adder ? Theme.text : Qt.alpha(tile.ink, 0.85)
            font.family: "Montserrat"
            font.pixelSize: Math.round(14 * root.s)
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.picked()
        }

        Text {
            visible: tile.removable && area.containsMouse || tile.removable && removeArea.containsMouse
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6 * root.s
            text: "✕"
            color: Qt.alpha(tile.ink, removeArea.containsMouse ? 1 : 0.6)
            font.pixelSize: Math.round(14 * root.s)

            MouseArea {
                id: removeArea
                anchors.fill: parent
                anchors.margins: -6 * root.s
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.removed()
            }
        }
    }

    // Рядок кольору: кружечок і три повзунки -- відтінок, насиченість, світлота
    component ColorRow: Row {
        id: row

        property string label
        property color value
        signal picked(color c)

        // Своє HSL, щоб сірий (відтінок -1) не скидав повзунок відтінку
        property real h: value.hslHue < 0 ? h : value.hslHue
        property real sat: value.hslSaturation
        property real lit: value.hslLightness

        spacing: 14 * root.s

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 30 * root.s
            height: width
            radius: width / 2
            color: row.value
            border.width: 1
            border.color: Qt.alpha(Theme.text, 0.3)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 80 * root.s
            text: row.label
            color: Qt.alpha(Theme.text, 0.75)
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
        }

        Repeater {
            model: [
                { key: "h", stops: [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6, 1].map(x => Qt.hsla(x, 0.75, 0.6, 1)) },
                { key: "sat", stops: [Qt.hsla(row.h, 0, row.lit, 1), Qt.hsla(row.h, 1, row.lit, 1)] },
                { key: "lit", stops: [Qt.hsla(row.h, row.sat, 0, 1), Qt.hsla(row.h, row.sat, 0.5, 1), Qt.hsla(row.h, row.sat, 1, 1)] }
            ]

            Item {
                id: slider

                required property var modelData
                readonly property real v: modelData.key === "h" ? row.h : modelData.key === "sat" ? row.sat : row.lit

                anchors.verticalCenter: parent.verticalCenter
                width: (body.width - 30 * root.s - 80 * root.s - 4 * row.spacing) / 3
                height: 26 * root.s

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 8 * root.s
                    radius: height / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: slider.modelData.stops[0] }
                        GradientStop { position: slider.modelData.stops.length > 2 ? 1 / (slider.modelData.stops.length - 1) : 1; color: slider.modelData.stops[1] }
                        GradientStop { position: slider.modelData.stops.length > 3 ? 2 / (slider.modelData.stops.length - 1) : 1; color: slider.modelData.stops[Math.min(2, slider.modelData.stops.length - 1)] }
                        GradientStop { position: slider.modelData.stops.length > 4 ? 3 / 6 : 1; color: slider.modelData.stops[Math.min(3, slider.modelData.stops.length - 1)] }
                        GradientStop { position: slider.modelData.stops.length > 4 ? 4 / 6 : 1; color: slider.modelData.stops[Math.min(4, slider.modelData.stops.length - 1)] }
                        GradientStop { position: slider.modelData.stops.length > 4 ? 5 / 6 : 1; color: slider.modelData.stops[Math.min(5, slider.modelData.stops.length - 1)] }
                        GradientStop { position: 1; color: slider.modelData.stops[slider.modelData.stops.length - 1] }
                    }
                }

                Spark {
                    x: slider.v * (slider.width - width)
                    anchors.verticalCenter: parent.verticalCenter
                    size: 20 * root.s
                    color: Theme.text
                    glow: 0.8
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6 * root.s
                    cursorShape: Qt.PointingHandCursor
                    function set(x) {
                        // Делегат Repeater живе в Row -- беремо його як батька, не за id
                        const owner = slider.parent;
                        const v = Math.max(0, Math.min(1, x / slider.width));
                        const h = slider.modelData.key === "h" ? v : owner.h;
                        const s = slider.modelData.key === "sat" ? v : owner.sat;
                        const l = slider.modelData.key === "lit" ? v : owner.lit;
                        if (slider.modelData.key === "h")
                            owner.h = v;
                        owner.picked(Qt.hsla(h, s, l, 1));
                    }
                    onPressed: mouse => set(mouse.x - 6 * root.s)
                    onPositionChanged: mouse => set(mouse.x - 6 * root.s)
                }
            }
        }
    }
}
