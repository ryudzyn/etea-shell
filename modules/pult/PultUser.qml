import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.modules.bar
import qs.config

// «Я»: ти в короні затемнення, привітання і вихід із сесії. Небезпечне (вийти,
// перезапустити, вимкнути) треба утримати: кнопка розростається в чорну діру, і коли та
// поглине все -- команда виконується. Відпустив раніше -- діра відступає.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property string greeting: {
        const h = new Date().getHours();
        return h < 5 ? "Доброї ночі" : h < 12 ? "Доброго ранку" : h < 18 ? "Добрий день" : h < 23 ? "Добрий вечір" : "Доброї ночі";
    }
    property bool hasFace: false
    property real time: 0

    readonly property var actions: [
        { id: "lock", icon: "lock", label: "Блок", hold: false },
        { id: "logout", icon: "logout", label: "Вийти", hold: true },
        { id: "suspend", icon: "sleep", label: "Сон", hold: false },
        { id: "reboot", icon: "restart", label: "Перезапуск", hold: true },
        { id: "poweroff", icon: "power", label: "Вимкнути", hold: true }
    ]
    readonly property var holdWords: ({ logout: "Утримуй, щоб вийти…", reboot: "Утримуй, щоб перезапустити…", poweroff: "Утримуй, щоб вимкнути…" })

    property int pressedAt: -1 // яку кнопку тримають мишею
    property real press: 0 // 0..1, до виконання
    // Перегляд (`etea-ipc pult preview poweroff 0.6`) лише малює діру, виконати нічого не може
    readonly property int previewAt: actions.findIndex(a => a.id === pult.previewWhat)
    readonly property int holding: pressedAt >= 0 ? pressedAt : previewAt
    readonly property real hold: pressedAt >= 0 ? press : (previewAt >= 0 ? pult.previewAmount : 0)

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime
    }

    NumberAnimation {
        id: grow

        target: root
        property: "press"
        to: 1
        duration: (1 - root.press) * 1800
        easing.type: Easing.InQuad
        onFinished: {
            if (root.press >= 1 && root.pressedAt >= 0)
                root.pult.session(root.actions[root.pressedAt].id);
        }
    }

    NumberAnimation {
        id: shrink

        target: root
        property: "press"
        to: 0
        duration: root.press * 500
        easing.type: Easing.OutCubic
        onFinished: root.pressedAt = -1
    }

    Process {
        running: true
        command: ["test", "-f", Quickshell.env("HOME") + "/.face"]
        onExited: code => root.hasFace = code === 0
    }

    // Аватар у короні
    Item {
        id: halo

        readonly property real r: 120 * root.s
        width: r * 4
        height: width
        x: 40 * root.s
        y: root.height * 0.13

        ShaderEffect {
            anchors.fill: parent
            property vector2d resolution: Qt.vector2d(width, height)
            property real time: root.time
            property real hole: 0
            property real disk: 0.5
            property color tint: root.pult.accent
            fragmentShader: Qt.resolvedUrl("../../shaders/pult-hole.frag.qsb")
        }

        // Тонка орбіта з іскрою, що по ній біжить
        Rectangle {
            anchors.centerIn: parent
            width: halo.r * 2.9
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Theme.text, 0.28)
        }

        Spark {
            readonly property real a: -2.2 + root.time * 0.12
            x: halo.width / 2 + Math.cos(a) * halo.r * 1.45 - width / 2
            y: halo.height / 2 + Math.sin(a) * halo.r * 1.45 - height / 2
            size: 22 * root.s
            glow: 0.8
        }

        Item {
            id: face

            anchors.centerIn: parent
            width: halo.r * 2 - 4
            height: width

            Image {
                id: picture

                anchors.fill: parent
                visible: false
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(width * 2, height * 2)
                source: root.hasFace ? "file://" + Quickshell.env("HOME") + "/.face" : ""
                layer.enabled: true
            }

            Rectangle {
                id: mask

                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                visible: root.hasFace
                source: picture
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            // Без ~/.face: темна куля з першою літерою імені
            Rectangle {
                anchors.fill: parent
                visible: !root.hasFace
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.darker(root.pult.accent, 2.6) }
                    GradientStop { position: 1.0; color: "#050505" }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.user.charAt(0).toUpperCase()
                    color: root.pult.accent
                    font.family: "Montserrat"
                    font.weight: Font.Light
                    font.pixelSize: halo.r
                }
            }
        }
    }

    GradientText {
        id: title

        x: 0
        anchors.top: halo.bottom
        anchors.topMargin: -30 * root.s
        maxWidth: root.width
        text: root.greeting + ",\n" + root.user
        tint: root.pult.accent
        lineHeight: 0.92
        font.pixelSize: Math.round(76 * root.s)
    }

    Text {
        id: line

        anchors.top: title.bottom
        anchors.topMargin: 10 * root.s
        text: root.holding >= 0 ? root.holdWords[root.actions[root.holding].id] : "працюю " + root.pult.span(root.pult.uptime)
        color: root.holding >= 0 ? root.pult.accent : Qt.alpha(Theme.text, 0.6)
        font.family: "Montserrat"
        font.pixelSize: Math.round(19 * root.s)
    }

    Row {
        id: buttons

        anchors.top: line.bottom
        anchors.topMargin: 50 * root.s
        spacing: 34 * root.s

        Repeater {
            model: root.actions

            Item {
                id: button

                required property var modelData
                required property int index
                readonly property bool held: root.holding === index
                readonly property bool swallowed: root.holding >= 0 && !held

                width: 92 * root.s
                height: 120 * root.s
                opacity: swallowed ? 1 - root.hold * 0.9 : 1
                // Сусідів затягує до діри
                transform: Translate {
                    x: button.swallowed ? (root.holding - button.index) * (button.width + buttons.spacing) * root.hold * root.hold * 0.5 : 0
                }

                // Сама діра виростає з кнопки
                ShaderEffect {
                    readonly property real size: (button.held ? 76 + root.hold * 560 : 0) * root.s
                    visible: button.held && root.hold > 0
                    width: size
                    height: size
                    x: circle.x + circle.width / 2 - size / 2
                    y: circle.y + circle.height / 2 - size / 2
                    z: 2
                    property vector2d resolution: Qt.vector2d(width, height)
                    property real time: root.time
                    property real hole: Math.min(1, root.hold * 1.6)
                    property real disk: 0.34
                    property color tint: root.pult.accent
                    fragmentShader: Qt.resolvedUrl("../../shaders/pult-hole.frag.qsb")
                }

                Rectangle {
                    id: circle

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 76 * root.s
                    height: width
                    radius: width / 2
                    color: area.containsMouse ? Qt.alpha(Theme.text, 0.1) : "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Theme.text, area.containsMouse ? 0.5 : 0.22)

                    Icon {
                        anchors.centerIn: parent
                        name: button.modelData.icon
                        size: Math.round(28 * root.s)
                        tint: button.modelData.id === "poweroff" ? root.pult.accent : Theme.text
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: circle.bottom
                    anchors.topMargin: 12 * root.s
                    text: button.modelData.label
                    color: Qt.alpha(Theme.text, 0.7)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }

                MouseArea {
                    id: area

                    anchors.fill: circle
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: {
                        if (!button.modelData.hold)
                            return;
                        shrink.stop();
                        root.pressedAt = button.index;
                        grow.restart();
                        root.pult.sound("charge");
                    }
                    onReleased: {
                        if (!button.modelData.hold) {
                            if (containsMouse)
                                root.pult.session(button.modelData.id);
                            return;
                        }
                        grow.stop();
                        if (root.press < 1) {
                            shrink.restart();
                            root.pult.silence("charge");
                        }
                    }
                }
            }
        }
    }
}
