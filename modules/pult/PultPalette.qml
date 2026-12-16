import QtQuick
import QtQuick.Shapes
import qs.config
import qs.modules.bar

// «Палітра»: один колір на весь ETEA (Config.accent) -- бар, світло вікон, сяйва, Пульт.
// «Колір місця» -- як було: колір зоряної системи (halley) чи планети сторінки (Hyprland).
// Готові палітри або свій відтінок повзунком; згори -- як це виглядатиме. Друга вкладка --
// «Світи»: тема фону ETEA (те, що раніше було «Шпалерами»).
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string tab: "colors"
    property real customHue: 0.55
    property real time: 0

    readonly property color shown: root.pult.accent

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime
    }

    function pick(hex, quiet) {
        if (!quiet)
            root.pult.sound("click"); // повзунок відтінку -- без клацання на кожен крок
        Config.accent = hex;
    }

    Row {
        id: tabs

        y: root.height * 0.08
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "colors", label: "Кольори" }, { id: "worlds", label: "Світи" }]

            Item {
                required property var modelData
                readonly property bool on: root.tab === modelData.id
                width: tabLabel.width
                height: tabLabel.height + 10 * root.s

                Text {
                    id: tabLabel
                    text: parent.modelData.label
                    color: Qt.alpha("#ffffff", parent.on ? 1 : 0.55)
                    font.family: "Montserrat"
                    font.weight: parent.on ? Font.Medium : Font.Normal
                    font.pixelSize: Math.round(20 * root.s)
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: root.shown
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

    // ── Кольори ──
    Item {
        id: colors

        anchors.top: tabs.bottom
        anchors.topMargin: 30 * root.s
        anchors.bottom: parent.bottom
        width: root.width
        visible: root.tab === "colors"

        // Як виглядатиме: куля зі сяйвом, заголовок, лінія з іскрою
        Item {
            id: sample

            width: parent.width
            height: 260 * root.s

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: sample.height * 0.55
                        centerY: sample.height * 0.5
                        centerRadius: sample.height * 0.62
                        focalX: centerX
                        focalY: centerY
                        GradientStop { position: 0.6; color: Qt.darker(root.shown, 2.2) }
                        GradientStop { position: 0.78; color: Qt.darker(root.shown, 3.6) }
                        GradientStop { position: 0.8; color: root.shown }
                        GradientStop { position: 0.86; color: Qt.alpha(root.shown, 0.25) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathAngleArc {
                        centerX: sample.height * 0.55
                        centerY: sample.height * 0.5
                        radiusX: sample.height * 0.62
                        radiusY: radiusX
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }

            Column {
                x: sample.height * 1.3
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12 * root.s

                GradientText {
                    text: Config.accent ? (root.pult.paletteName(Config.accent) || "Свій колір") : "Колір місця"
                    tint: root.shown
                    font.pixelSize: Math.round(52 * root.s)
                }

                Text {
                    text: Config.accent ? (root.pult.halley ? "на весь ETEA і фон полотна halley" : "на весь ETEA: бар, вікна, сяйва, Пульт") : "як система halley чи планета сторінки"
                    color: Qt.alpha("#ffffff", 0.6)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }

                Item {
                    width: 300 * root.s
                    height: 24 * root.s

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 2
                        color: Qt.alpha("#ffffff", 0.12)

                        Rectangle {
                            width: parent.width * (0.5 + 0.35 * Math.sin(root.time * 0.8))
                            height: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Qt.alpha(root.shown, 0.2) }
                                GradientStop { position: 1; color: root.shown }
                            }

                            Spark {
                                x: parent.width - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                size: 18 * root.s
                                glow: 1
                            }
                        }
                    }
                }
            }
        }

        // Готові палітри + «колір місця»
        Grid {
            id: swatches

            anchors.top: sample.bottom
            anchors.topMargin: 26 * root.s
            columns: 4
            spacing: 14 * root.s

            Repeater {
                model: [{ name: "Колір місця", color: "" }].concat(root.pult.palettes)

                Rectangle {
                    id: swatch

                    required property var modelData
                    readonly property bool picked: (Config.accent ?? "").toLowerCase() === modelData.color.toLowerCase()
                    readonly property color tint: modelData.color ? modelData.color : root.pult.halley ? root.pult.tints[root.pult.current - 1] : Planets.find(Theme.pageBody).light // світло самої планети, без палітри

                    width: (colors.width - 3 * swatches.spacing) / 4
                    height: 64 * root.s
                    radius: 14 * root.s
                    color: Qt.alpha(tint, area.containsMouse ? 0.18 : 0.08)
                    border.width: picked ? 2 : 1
                    border.color: picked ? tint : Qt.alpha(tint, 0.35)

                    Rectangle {
                        x: 14 * root.s
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26 * root.s
                        height: width
                        radius: width / 2
                        color: swatch.tint
                    }

                    Text {
                        x: 52 * root.s
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 8 * root.s
                        elide: Text.ElideRight
                        text: swatch.modelData.name
                        color: "#ffffff"
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(15 * root.s)
                    }

                    Spark {
                        visible: swatch.picked
                        x: parent.width - width - 6 * root.s
                        y: 6 * root.s
                        size: 14 * root.s
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pick(swatch.modelData.color)
                    }
                }
            }
        }

        // Свій відтінок
        Text {
            id: ownTitle

            anchors.top: swatches.bottom
            anchors.topMargin: 30 * root.s
            text: "Свій відтінок"
            color: Qt.alpha("#ffffff", 0.55)
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
        }

        Item {
            id: hueBar

            anchors.top: ownTitle.bottom
            anchors.topMargin: 14 * root.s
            width: colors.width
            height: 30 * root.s

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 12 * root.s
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.hsla(0.0, 0.75, 0.66, 1) }
                    GradientStop { position: 0.17; color: Qt.hsla(0.17, 0.75, 0.66, 1) }
                    GradientStop { position: 0.33; color: Qt.hsla(0.33, 0.75, 0.66, 1) }
                    GradientStop { position: 0.5; color: Qt.hsla(0.5, 0.75, 0.66, 1) }
                    GradientStop { position: 0.67; color: Qt.hsla(0.67, 0.75, 0.66, 1) }
                    GradientStop { position: 0.83; color: Qt.hsla(0.83, 0.75, 0.66, 1) }
                    GradientStop { position: 1.0; color: Qt.hsla(1.0, 0.75, 0.66, 1) }
                }
            }

            Spark {
                x: root.customHue * (hueBar.width - width)
                anchors.verticalCenter: parent.verticalCenter
                size: 28 * root.s
                glow: 1
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -8 * root.s
                cursorShape: Qt.PointingHandCursor
                function set(x) {
                    root.customHue = Math.max(0, Math.min(1, x / width));
                    const c = Qt.hsla(root.customHue, 0.75, 0.66, 1);
                    // #rrggbb: Config зберігає рядок
                    const hex = v => Math.round(v * 255).toString(16).padStart(2, "0");
                    root.pick("#" + hex(c.r) + hex(c.g) + hex(c.b), true);
                }
                onPressed: mouse => set(mouse.x)
                onPositionChanged: mouse => set(mouse.x)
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
}
