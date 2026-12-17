import QtQuick
import qs.config
import qs.modules.bar
import qs.services

// «Таймер»: орбіта-циферблат на 60 поділок. Дуга -- скільки лишилось, на її кінці іскра;
// у таймері іскру можна тягнути по колу, і це ставить хвилини. Три режими: таймер і
// секундомір (сервіс Chrono) та помодоро (сервіс Focus, той самий, що в барі). Усе йде й
// без Пульта.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string mode: Focus.running ? "pomodoro" : Chrono.watchRunning && !Chrono.timerRunning ? "stopwatch" : "timer"

    // Частка кола, яку займає дуга
    readonly property real fraction: mode === "timer" ? Math.min(1, Chrono.timerLeft / 3600) : mode === "stopwatch" ? (Chrono.elapsed % 60) / 60 : 1 - Focus.done
    readonly property bool going: mode === "timer" ? Chrono.timerRunning : mode === "stopwatch" ? Chrono.watchRunning : Focus.running
    readonly property string digits: mode === "timer" ? Chrono.clock(Math.ceil(Chrono.timerLeft - 0.001)) : mode === "stopwatch" ? Chrono.clock(Chrono.elapsed, true) : Chrono.clock(Focus.left)
    readonly property string under: mode === "timer" ? (Chrono.timerRunning ? "з " + Chrono.clock(Chrono.length) : "тягни іскру, щоб змінити") : mode === "stopwatch" ? (Chrono.laps.length ? root.laps(Chrono.laps.length) : "секундомір") : (Focus.mode === "focus" ? "фокус · раунд " + (Focus.rounds + 1) : "перерва")

    // 1 коло, 2 кола, 5 кіл, 21 коло
    function laps(n) {
        const ten = n % 10, hundred = n % 100;
        return n + (ten === 1 && hundred !== 11 ? " коло" : ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14) ? " кола" : " кіл");
    }

    function toggle() {
        root.pult.sound("click");
        if (mode === "timer")
            Chrono.toggleTimer();
        else if (mode === "stopwatch")
            Chrono.toggleWatch();
        else
            Focus.toggle();
    }

    function reset() {
        if (mode === "timer")
            Chrono.resetTimer();
        else if (mode === "stopwatch")
            Chrono.resetWatch();
        else
            Focus.reset();
    }

    PinButton {
        anchors.right: parent.right
        y: root.height * 0.045
        z: 3
        pult: root.pult
        s: root.s
        item: "timer"
    }

    // Режими
    Row {
        id: tabs

        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.1
        spacing: 10 * root.s

        Repeater {
            model: [{ id: "timer", label: "Таймер" }, { id: "stopwatch", label: "Секундомір" }, { id: "pomodoro", label: "Помодоро" }]

            Rectangle {
                required property var modelData
                readonly property bool on: root.mode === modelData.id
                width: tabLabel.width + 36 * root.s
                height: 42 * root.s
                radius: height / 2
                color: on ? Qt.alpha(Theme.text, 0.1) : "transparent"
                border.width: 1
                border.color: Qt.alpha(Theme.text, on ? 0.25 : 0.08)

                Text {
                    id: tabLabel
                    anchors.centerIn: parent
                    text: parent.modelData.label
                    color: Qt.alpha(Theme.text, parent.on ? 1 : 0.6)
                    font.family: "Montserrat"
                    font.weight: parent.on ? Font.Medium : Font.Normal
                    font.pixelSize: Math.round(17 * root.s)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.mode = parent.modelData.id
                }
            }
        }
    }

    // Циферблат
    Item {
        id: dial

        readonly property real r: 250 * root.s
        width: r * 2 + 60 * root.s
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: tabs.bottom
        anchors.topMargin: 36 * root.s

        readonly property real tip: -Math.PI / 2 + root.fraction * Math.PI * 2

        Canvas {
            id: face

            anchors.fill: parent
            property real fraction: root.fraction
            property color tint: root.pult.accent
            onFractionChanged: requestPaint()
            onTintChanged: requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                const c = width / 2, r = dial.r;
                // Поділки: кожна п'ята довша; пройдені -- кольором місця
                for (let i = 0; i < 60; i++) {
                    const a = -Math.PI / 2 + i / 60 * Math.PI * 2;
                    const long = i % 5 === 0;
                    const lit = i / 60 < fraction;
                    const r0 = r - (long ? 26 : 14) * root.s, r1 = r - 4 * root.s;
                    g.strokeStyle = lit ? Qt.alpha(tint, long ? 1 : 0.8) : Qt.alpha(Theme.text, long ? 0.35 : 0.14);
                    g.lineWidth = long ? 2.5 : 1.5;
                    g.beginPath();
                    g.moveTo(c + Math.cos(a) * r0, c + Math.sin(a) * r0);
                    g.lineTo(c + Math.cos(a) * r1, c + Math.sin(a) * r1);
                    g.stroke();
                }
                // Орбіта і дуга поступу
                g.lineWidth = 1;
                g.strokeStyle = Qt.alpha(Theme.text, 0.12);
                g.beginPath();
                g.arc(c, c, r + 14 * root.s, 0, Math.PI * 2);
                g.stroke();
                if (fraction > 0) {
                    g.lineWidth = 3;
                    g.strokeStyle = tint;
                    g.beginPath();
                    g.arc(c, c, r + 14 * root.s, -Math.PI / 2, -Math.PI / 2 + fraction * Math.PI * 2);
                    g.stroke();
                }
            }
        }

        // Мітки хвилин 0, 15, 30, 45 -- лише в таймері
        Repeater {
            model: root.mode === "timer" ? [0, 15, 30, 45] : []

            Text {
                required property int modelData
                readonly property real a: -Math.PI / 2 + modelData / 60 * Math.PI * 2
                readonly property real rr: dial.r - 52 * root.s
                x: dial.width / 2 + Math.cos(a) * rr - width / 2
                y: dial.height / 2 + Math.sin(a) * rr - height / 2
                text: modelData === 0 ? "60" : modelData
                color: Qt.alpha(Theme.text, 0.4)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }
        }

        Spark {
            x: dial.width / 2 + Math.cos(dial.tip) * (dial.r + 14 * root.s) - width / 2
            y: dial.height / 2 + Math.sin(dial.tip) * (dial.r + 14 * root.s) - height / 2
            size: (drag.pressed ? 34 : 26) * root.s
            glow: 1
        }

        Column {
            anchors.centerIn: parent
            spacing: 6 * root.s

            GradientText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.digits
                tint: root.pult.accent
                font.pixelSize: Math.round((root.digits.length > 7 ? 92 : 118) * root.s)
                font.features: { "tnum": 1 } // цифри однакової ширини, щоб не тремтіли
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.under
                color: Qt.alpha(Theme.text, 0.55)
                font.family: "Montserrat"
                font.pixelSize: Math.round(17 * root.s)
            }

            // Помодоро: іскра за кожен завершений раунд
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.mode === "pomodoro" && Focus.rounds > 0
                spacing: 8 * root.s
                topPadding: 8 * root.s

                Repeater {
                    model: Math.min(Focus.rounds, 8)

                    Spark {
                        size: 14 * root.s
                        color: root.pult.accent
                    }
                }
            }
        }

        // Тягнеш по колу -- хвилини таймера (поки він стоїть)
        MouseArea {
            id: drag

            anchors.fill: parent
            enabled: root.mode === "timer" && !Chrono.timerRunning
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            function set(mx, my) {
                const dx = mx - width / 2, dy = my - height / 2;
                if (Math.hypot(dx, dy) < dial.r * 0.55)
                    return; // у середині -- не крутимо, щоб випадковий клік не збив час
                let a = Math.atan2(dy, dx) + Math.PI / 2;
                if (a < 0)
                    a += Math.PI * 2;
                const minutes = Math.round(a / (Math.PI * 2) * 60);
                Chrono.setLength((minutes === 0 ? 60 : minutes) * 60);
            }
            onPressed: mouse => set(mouse.x, mouse.y)
            onPositionChanged: mouse => set(mouse.x, mouse.y)
            onWheel: wheel => Chrono.setLength(Math.max(60, Math.min(3600 * 3, Chrono.length + (wheel.angleDelta.y > 0 ? 60 : -60))))
        }
    }

    // Пресети
    Row {
        id: presets

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: dial.bottom
        anchors.topMargin: 30 * root.s
        spacing: 12 * root.s
        visible: root.mode !== "stopwatch"

        Repeater {
            model: root.mode === "timer" ? [{ label: "1 хв", s: 60 }, { label: "5 хв", s: 300 }, { label: "10 хв", s: 600 }, { label: "25 хв", s: 1500 }, { label: "60 хв", s: 3600 }] : [{ label: "25 / 5", w: 25, r: 5 }, { label: "50 / 10", w: 50, r: 10 }, { label: "90 / 15", w: 90, r: 15 }]

            Rectangle {
                required property var modelData
                readonly property bool on: root.mode === "timer" ? Chrono.length === modelData.s : Config.focusMinutes === modelData.w && Config.restMinutes === modelData.r
                width: presetLabel.width + 30 * root.s
                height: 38 * root.s
                radius: height / 2
                color: on ? Qt.alpha(root.pult.accent, 0.2) : "transparent"
                border.width: 1
                border.color: on ? root.pult.accent : Qt.alpha(Theme.text, presetArea.containsMouse ? 0.4 : 0.15)

                Text {
                    id: presetLabel
                    anchors.centerIn: parent
                    text: parent.modelData.label
                    color: Theme.text
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }

                MouseArea {
                    id: presetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.mode === "timer" ? Chrono.setLength(parent.modelData.s) : Focus.usePreset(parent.modelData.w, parent.modelData.r)
                }
            }
        }
    }

    // Кнопки: скинути, старт/пауза, коло
    Row {
        id: buttons

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: root.mode === "stopwatch" ? dial.bottom : presets.bottom
        anchors.topMargin: 30 * root.s
        spacing: 30 * root.s

        RoundButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: "restart"
            onClicked: root.reset()
        }

        RoundButton {
            icon: root.going ? "pause" : "play"
            big: true
            onClicked: root.toggle()
        }

        RoundButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: "add"
            opacity: root.mode === "stopwatch" && Chrono.watchRunning ? 1 : 0
            enabled: opacity > 0
            onClicked: Chrono.lap()
        }
    }

    // Кола секундоміра
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: buttons.bottom
        anchors.topMargin: 26 * root.s
        width: 420 * root.s
        spacing: 8 * root.s
        visible: root.mode === "stopwatch"

        Repeater {
            model: Chrono.laps.slice(0, 5)

            Item {
                required property real modelData
                required property int index
                width: parent.width
                height: 26 * root.s

                Text {
                    text: "коло " + (Chrono.laps.length - index)
                    color: Qt.alpha(Theme.text, 0.6)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }

                Text {
                    anchors.right: parent.right
                    text: Chrono.clock(modelData / 1000, true)
                    color: Theme.text
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    component RoundButton: Rectangle {
        id: button

        property string icon
        property bool big: false
        signal clicked

        width: (big ? 84 : 58) * root.s
        height: width
        radius: width / 2
        color: big ? Theme.text : area.containsMouse ? Qt.alpha(Theme.text, 0.12) : "transparent"
        border.width: big ? 0 : 1
        border.color: Qt.alpha(Theme.text, 0.2)

        Behavior on opacity {
            NumberAnimation { duration: 200 }
        }

        Icon {
            anchors.centerIn: parent
            name: button.icon
            size: Math.round((button.big ? 34 : 24) * root.s)
            tint: button.big ? "#050505" : Theme.text
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }
}
