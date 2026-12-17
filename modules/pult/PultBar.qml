import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.modules.bar
import qs.services

// Стиль бару «Пульт» (Config.barStyle === "pult"): тонка лінія в мові Пульта. Зліва іскра,
// що відкриває Пульт, і назва місця (система halley чи планета сторінки); посередині годинник;
// справа трей, гучність і іскра центру керування. Сторінок немає: під halley вони не діють.
Item {
    id: root

    property real line: 0 // де в поверхні бару сама смуга (ставить Bar.qml)
    readonly property bool halley: Quickshell.env("XDG_CURRENT_DESKTOP") === "Halley"
    // Назви й кольори систем -- ті самі, що в modules/halley/Orbit.qml
    readonly property var systems: ["Сонячна", "TRAPPIST-1", "Kepler-16", "Альфа Центавра", "Cygnus X-1", "PSR B1257+12", "Кільце M57", "HL Тельця", "55 Рака", "Бетельгейзе"]
    readonly property var tints: ["#ffd27a", "#ff6a4a", "#ffb066", "#fff0c8", "#9ecbff", "#c8b4ff", "#6fe0d0", "#ff9a5a", "#ffc870", "#ff5a3a"]
    property int current: 1
    property date now: new Date()

    property color accent: Config.accent ? Config.accent : halley ? tints[current - 1] : Theme.planet.light
    Behavior on accent {
        ColorAnimation { duration: 900; easing.type: Easing.InOutQuad }
    }
    readonly property string place: halley ? systems[current - 1] : Theme.planet.name ?? ""
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real s: Theme.barScale

    PwObjectTracker {
        objects: [root.sink].filter(node => node)
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 1000
        onTriggered: {
            root.now = new Date();
            if (root.halley && root.now.getSeconds() % 3 === 0)
                where.running = true;
        }
    }

    Process {
        id: where
        command: ["sh", "-c", "cat \"$HOME/.cache/nebula/fly-current\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text);
                if (n >= 1 && n <= 10)
                    root.current = n;
            }
        }
    }

    // Серпанок, що тане донизу, і тонка лінія кольором місця
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        y: 0
        height: root.line + Theme.barHeight + 14
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.62) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.line + Theme.barHeight - 1
        width: parent.width - 120
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.2; color: Qt.alpha(Theme.second, 0.4) }
            GradientStop { position: 0.5; color: Qt.alpha(root.accent, 0.7) }
            GradientStop { position: 0.8; color: Qt.alpha(Theme.second, 0.4) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    // Зліва: Пульт і місце
    Row {
        id: leftSide

        x: Theme.barSide
        y: root.line + (Theme.barHeight - height) / 2
        spacing: 12 * root.s

        Item {
            width: 26 * root.s
            height: width

            Spark {
                anchors.centerIn: parent
                size: (pultArea.containsMouse ? 24 : 20) * root.s
                color: root.accent
                glow: 0.25

                Behavior on size {
                    NumberAnimation { duration: 160 }
                }
            }

            MouseArea {
                id: pultArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Menus.pultToggle()
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.place
            color: Qt.alpha(Theme.text, 0.8)
            font.family: "Montserrat"
            font.pixelSize: Math.round(14 * root.s)
            font.letterSpacing: 0.5
        }
    }

    // Посередині: годинник
    Row {
        id: middle

        anchors.horizontalCenter: parent.horizontalCenter
        y: root.line + (Theme.barHeight - height) / 2
        spacing: 12 * root.s

        GradientText {
            anchors.verticalCenter: parent.verticalCenter
            text: Config.time(root.now, { suffix: false })
            tint: root.accent
            font.pixelSize: Math.round(19 * root.s)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.locale("uk_UA").toString(root.now, "ddd, d MMMM")
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(13 * root.s)
        }
    }

    // Справа: трей, гучність, центр керування
    Row {
        id: rightSide

        anchors.right: parent.right
        anchors.rightMargin: Theme.barSide
        y: root.line + (Theme.barHeight - height) / 2
        spacing: 16 * root.s

        Tray {
            anchors.verticalCenter: parent.verticalCenter
        }

        // Мова: клік -- наступна, правий клік -- вибір (меню бару, як у звичайному стилі)
        Item {
            id: language

            anchors.verticalCenter: parent.verticalCenter
            visible: Keyboard.layouts.length > 1
            width: languageLabel.width + 16 * root.s
            height: 26 * root.s

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.alpha(root.accent, languageArea.containsMouse ? 0.22 : 0.1)
                border.width: 1
                border.color: Qt.alpha(root.accent, 0.45)
            }

            Text {
                id: languageLabel
                anchors.centerIn: parent
                text: Keyboard.code.toUpperCase()
                color: Theme.text
                font.family: "Montserrat"
                font.weight: Font.DemiBold
                font.pixelSize: Math.round(12 * root.s)
                font.letterSpacing: 1
            }

            MouseArea {
                id: languageArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        Menus.toggle("keyboard", language.mapToItem(null, language.width / 2, 0).x);
                    else
                        Keyboard.next();
                }
            }
        }

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: volume.width
            height: volume.height
            visible: root.sink !== null

            Row {
                id: volume
                spacing: 6 * root.s

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.sink?.audio?.muted ? "speaker-x" : "speaker-high"
                    size: Math.round(18 * root.s)
                    tint: Qt.alpha(Theme.text, 0.8)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round((root.sink?.audio?.volume ?? 0) * 100)
                    color: Qt.alpha(Theme.text, 0.75)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(13 * root.s)
                }
            }

            // Коліщатко -- гучність, клік -- без звуку
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onWheel: wheel => {
                    if (root.sink?.audio)
                        root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
                }
                onClicked: {
                    if (root.sink?.audio)
                        root.sink.audio.muted = !root.sink.audio.muted;
                }
            }
        }

        Item {
            width: 26 * root.s
            height: width

            Spark {
                anchors.centerIn: parent
                size: (ccArea.containsMouse || Menus.rightOpen ? 22 : 18) * root.s
                color: Menus.rightOpen ? root.accent : Theme.text
                glow: Menus.rightOpen ? 1 : 0.4
            }

            MouseArea {
                id: ccArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Menus.togglePanel("right")
            }
        }
    }

    // Для маски бару: кліки проходять крізь проміжки
    readonly property Item leftPart: leftSide
    readonly property Item middlePart: middle
    readonly property Item rightPart: rightSide
}
