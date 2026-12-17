import QtQuick
import Quickshell
import qs.config
import qs.modules.bar

// «Шпалери»: світи ETEA -- планети або один із шейдерів «Глибокого космосу» (те саме, що
// Налаштування → Тема, Config.deepSpace). Згори живе прев'ю того, що зараз; повзунок
// відтінку відбирає світи за кольором; картка оживає під мишею, клік -- застосувати.
// Під halley фон полотна свій (сонячна система), світ ETEA видно в Hyprland -- про це рядок.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property real time: 0
    property real hue: 0 // 0 -- усі кольори
    property string hovered: ""

    readonly property var choices: [{ id: "", name: "Планети", line: "кожен стіл -- своя планета", light: Theme.planet.light, skyTop: "#05060a", skyLow: "#1a1a22" }].concat(Planets.deep)
    readonly property var current: choices.find(c => c.id === Config.deepSpace) ?? choices[0]
    readonly property var shown: hue < 0.03 ? choices : choices.filter(c => {
        const h = Qt.color(c.light).hslHue;
        const want = (hue - 0.03) / 0.97;
        const d = Math.abs(h - want);
        return Math.min(d, 1 - d) < 0.09;
    })

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime
    }

    // Прев'ю світу: шейдер «Глибокого космосу» або планета поточного столу
    component Preview: Item {
        id: preview

        required property var world
        property bool live: true

        clip: true

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: preview.world.skyTop ?? "#05060a" }
                GradientStop { position: 1; color: preview.world.skyLow ?? "#14181e" }
            }
        }

        // Шейдерна тема -- жива; відео-теми й планети -- силует світла
        // Лише коли справді живе: без шейдера ShaderEffect бере вбудований, а той чекає source
        Loader {
            anchors.fill: parent
            active: preview.live && preview.world.deep === true && !preview.world.video

            sourceComponent: ShaderEffect {
                property real time: root.time
                property real camOffset: 0
                property vector2d resolution: Qt.vector2d(width, height)
                property real scene: 3
                fragmentShader: Qt.resolvedUrl("../../shaders/deep-" + preview.world.id + ".frag.qsb")
            }
        }

        Rectangle {
            visible: !(preview.live && preview.world.deep === true && !preview.world.video)
            width: preview.height * 0.7
            height: width
            radius: width / 2
            x: preview.width * 0.62 - width / 2
            y: preview.height * 0.52 - height / 2
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(preview.world.light ?? Theme.text, 1.2) }
                GradientStop { position: 1; color: Qt.darker(preview.world.light ?? Theme.text, 3.5) }
            }
            opacity: 0.85
        }
    }

    // Те, що зараз
    Item {
        id: hero

        y: root.height * 0.08
        width: root.width
        height: 300 * root.s

        Preview {
            anchors.fill: parent
            world: root.current
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Theme.text, 0.15)
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.45
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.75) }
            }
        }

        Column {
            x: 22 * root.s
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18 * root.s

            Text {
                text: "Зараз"
                color: root.pult.accent
                font.family: "Montserrat"
                font.pixelSize: Math.round(14 * root.s)
                font.letterSpacing: 1
            }

            GradientText {
                text: root.current.name
                tint: root.current.light ?? root.pult.accent
                font.pixelSize: Math.round(40 * root.s)
            }
        }
    }

    Text {
        id: note

        anchors.top: hero.bottom
        anchors.topMargin: 12 * root.s
        width: root.width
        wrapMode: Text.WordWrap
        visible: root.pult.halley
        text: "Під halley фон полотна -- сонячна система; вибраний світ видно в Hyprland."
        color: Qt.alpha(Theme.text, 0.45)
        font.family: "Montserrat"
        font.pixelSize: Math.round(15 * root.s)
    }

    // Повзунок відтінку: ліворуч -- усі, далі веселка
    Item {
        id: hueBar

        anchors.top: note.visible ? note.bottom : hero.bottom
        anchors.topMargin: 22 * root.s
        width: root.width
        height: 30 * root.s

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 12 * root.s
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#555555" }
                GradientStop { position: 0.03; color: "#ff4a4a" }
                GradientStop { position: 0.19; color: "#ffb04a" }
                GradientStop { position: 0.35; color: "#e8f04a" }
                GradientStop { position: 0.5; color: "#4af07a" }
                GradientStop { position: 0.66; color: "#4ac8f0" }
                GradientStop { position: 0.82; color: "#8a6af0" }
                GradientStop { position: 1.0; color: "#ff4ad0" }
            }
            opacity: 0.85
        }

        Spark {
            x: root.hue * (hueBar.width - width)
            anchors.verticalCenter: parent.verticalCenter
            size: 28 * root.s
            glow: 1
        }

        Text {
            anchors.right: parent.right
            anchors.bottom: parent.top
            anchors.bottomMargin: 4 * root.s
            text: root.hue < 0.03 ? root.choices.length + " світів" : root.shown.length + " з " + root.choices.length
            color: Qt.alpha(Theme.text, 0.5)
            font.family: "Montserrat"
            font.pixelSize: Math.round(14 * root.s)
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8 * root.s
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => root.hue = Math.max(0, Math.min(1, mouse.x / width))
            onPositionChanged: mouse => root.hue = Math.max(0, Math.min(1, mouse.x / width))
        }
    }

    // Світи
    Flickable {
        id: list

        anchors.top: hueBar.bottom
        anchors.topMargin: 18 * root.s
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height * 0.08
        width: root.width
        clip: true
        contentHeight: grid.height
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: grid

            columns: 2
            spacing: 14 * root.s

            Repeater {
                model: root.shown

                Item {
                    id: card

                    required property var modelData
                    readonly property bool picked: Config.deepSpace === modelData.id
                    width: (list.width - grid.spacing) / 2
                    height: 150 * root.s

                    Preview {
                        anchors.fill: parent
                        world: card.modelData
                        live: area.containsMouse
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: card.picked ? 2 : 1
                        border.color: card.picked ? root.pult.accent : Qt.alpha(Theme.text, area.containsMouse ? 0.4 : 0.12)
                    }

                    Column {
                        x: 14 * root.s
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10 * root.s

                        Text {
                            text: card.modelData.name
                            color: Theme.text
                            font.family: "Montserrat"
                            font.weight: Font.Medium
                            font.pixelSize: Math.round(17 * root.s)
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.6)
                        }

                        Text {
                            text: card.picked ? "зараз" : card.modelData.line
                            color: card.picked ? root.pult.accent : Qt.alpha(Theme.text, 0.65)
                            font.family: "Montserrat"
                            font.pixelSize: Math.round(13 * root.s)
                        }
                    }

                    Spark {
                        visible: card.picked
                        x: parent.width - width - 10 * root.s
                        y: 10 * root.s
                        size: 18 * root.s
                        glow: 1
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.deepSpace = card.modelData.id
                    }
                }
            }
        }
    }
}
