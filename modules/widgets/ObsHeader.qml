import QtQuick
import Quickshell.Hyprland
import qs.config

// Заголовок віджета: дрібний розріджений підпис над тонкою лінією. У "Пейзажах" лінія й
// дрібниці навколо -- у стилі світу (Theme.skin, див. SkinCard).
Column {
    id: root

    property string text: ""
    property real sky: 1080
    // Позивний світу над заголовком (сол марсохода) і мітка сектора -- лише там, де віджет
    // каже, де ти є: годинник і довідка про планету
    property bool badge: false

    readonly property string skin: Theme.skin
    readonly property color accent: Theme.link
    readonly property int page: Hyprland.focusedWorkspace?.id ?? 1

    // Сол Curiosity: від посадки 2012-08-06 05:17:57 UTC, марсіанська доба 88 775.244 с
    property int sol: 0
    function updateSol() {
        sol = Math.floor((Date.now() - Date.UTC(2012, 7, 6, 5, 17, 57)) / 88775244);
    }
    Component.onCompleted: updateSol()
    Timer {
        interval: 600000
        running: root.badge && root.skin === "rover"
        repeat: true
        onTriggered: root.updateSol()
    }

    width: parent.width
    spacing: sky * 0.006

    // Позивний є в кожного світу -- тож годинник і довідка однакової висоти на всіх столах
    Text {
        visible: root.badge && root.skin !== ""
        text: ({
            sun: "КОРОНА · 1.5 МЛН °C",
            shield: "▲ ТЕПЛОЗАХИСТ OK",
            haze: "ТИСК 92 БАР · SO₂",
            map: "48.16° N · 24.50° E",
            rover: "SOL " + root.sol + " · ROVER LINK OK",
            ice: "ЛІД 15–25 КМ · ОКЕАН",
            geyser: "ГЕЙЗЕРИ АКТИВНІ",
            shards: "УРВИЩЕ ВЕРОНА · 20 КМ",
            nitrogen: "N₂ СТРУМЕНІ · 8 КМ",
            grid: "ПОЯС · 2.77 А.О."
        })[root.skin] ?? ""
        color: root.accent
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0102
        font.letterSpacing: root.sky * 0.0018
    }

    Item {
        width: parent.width
        height: title.implicitHeight

        Row {
            spacing: root.sky * 0.006

            Text {
                visible: root.skin === "sun"
                text: "☉"
                color: root.accent
                font.family: Theme.font
                font.pixelSize: root.sky * 0.011
            }

            Text {
                id: title
                text: root.text
                color: Qt.alpha(Theme.skyInk, 0.62)
                font.family: Theme.font
                font.pixelSize: root.sky * 0.011
                font.letterSpacing: root.sky * 0.0016
            }
        }

        Rectangle {
            visible: root.badge && root.skin === "grid"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: sec.implicitWidth + root.sky * 0.011
            height: sec.implicitHeight + root.sky * 0.002
            color: root.accent

            Text {
                id: sec
                anchors.centerIn: parent
                text: "SEC-" + String(root.page).padStart(2, "0")
                color: "#111111"
                font.family: Theme.font
                font.pixelSize: root.sky * 0.0093
                font.letterSpacing: root.sky * 0.0018
            }
        }
    }

    Item {
        width: parent.width
        height: 2 // однакова для всіх світів, щоб віджети не стрибали при перемиканні столів

        // Звичайна тонка лінія
        Rectangle {
            visible: root.skin === ""
            width: parent.width
            height: 1
            color: Qt.alpha(Theme.skyInk, 0.28)
        }

        // Сонце: лінія-жарина зі світінням навколо
        Rectangle {
            visible: root.skin === "sun"
            width: parent.width
            height: root.sky * 0.006
            anchors.verticalCenter: parent.verticalCenter
            opacity: 0.35
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: root.accent }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            visible: root.skin === "sun"
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.25; color: root.accent }
                GradientStop { position: 0.5; color: "#fff3d0" }
                GradientStop { position: 0.75; color: root.accent }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // Лід: лінія, що тане праворуч
        Rectangle {
            visible: root.skin === "ice"
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0.88, 0.94, 1, 0.5) }
                GradientStop { position: 1; color: Qt.rgba(0.88, 0.94, 1, 0.05) }
            }
        }

        // Марсохід -- дрібний пунктир, сітка -- довгі штрихи
        Row {
            visible: root.skin === "rover" || root.skin === "grid"
            readonly property real dash: root.skin === "grid" ? root.sky * 0.0074 : root.sky * 0.0028
            readonly property real gap: root.skin === "grid" ? root.sky * 0.0037 : root.sky * 0.0028
            spacing: gap

            Repeater {
                model: parent.visible ? Math.floor(root.width / (parent.dash + parent.gap)) : 0

                Rectangle {
                    width: parent.dash
                    height: 1
                    color: Qt.alpha(Theme.skyInk, 0.28)
                }
            }
        }

        // Меркурій: попереджувальні смуги жару на початку, далі тонка бурштинова лінія
        Canvas {
            visible: root.skin === "shield"
            width: parent.width
            height: root.sky * 0.004
            anchors.verticalCenter: parent.verticalCenter
            onWidthChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const h = height, w = width * 0.22, step = h * 2;
                c.save(); c.beginPath(); c.rect(0, 0, w, h); c.clip();
                for (let x = -h; x < w + h; x += step) {
                    c.fillStyle = "#ffb347";
                    c.beginPath(); c.moveTo(x, h); c.lineTo(x + h, 0); c.lineTo(x + h * 2, 0); c.lineTo(x + h, h); c.closePath(); c.fill();
                }
                c.restore();
                c.fillStyle = "rgba(255,179,71,0.45)";
                c.fillRect(w + h, h / 2 - 0.5, width - w - h, 1);
            }
        }

        // Венера: кислотно-жовта лінія, по якій зрідка пробігає блискавка
        Rectangle {
            visible: root.skin === "haze"
            anchors.fill: parent
            color: Qt.rgba(0.95, 0.85, 0.30, 0.45)

            Rectangle {
                id: bolt
                height: parent.height + 2
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * 0.3
                opacity: 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#fffbe8" }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
            SequentialAnimation {
                id: strike
                ScriptAction { script: bolt.x = Math.random() * bolt.parent.width * 0.7 }
                NumberAnimation { target: bolt; property: "opacity"; to: 1; duration: 40 }
                NumberAnimation { target: bolt; property: "opacity"; to: 0.2; duration: 60 }
                NumberAnimation { target: bolt; property: "opacity"; to: 1; duration: 40 }
                NumberAnimation { target: bolt; property: "opacity"; to: 0; duration: 260 }
            }
            Timer {
                running: root.skin === "haze" && root.visible
                repeat: true
                interval: 4000 + Math.random() * 5000
                onTriggered: { strike.restart(); interval = 4000 + Math.random() * 5000; }
            }
        }

        // Земля: стежка на мапі -- пунктир із крапок
        Row {
            visible: root.skin === "map"
            anchors.verticalCenter: parent.verticalCenter
            readonly property real dot: Math.max(2, root.sky * 0.0022)
            spacing: dot * 2

            Repeater {
                model: parent.visible ? Math.floor(root.width / (parent.dot * 3)) : 0

                Rectangle {
                    width: parent.dot
                    height: width
                    radius: width / 2
                    color: Qt.alpha(root.accent, 0.7)
                }
            }
        }

        // Енцелад: крижана лінія, а на її правому кінці -- "тигрові смуги", тріщини, з яких
        // безперервно здіймаються й тануть клубочки пари (як справжні гейзери південного полюса)
        Item {
            id: geysers
            visible: root.skin === "geyser"
            anchors.fill: parent
            readonly property bool live: visible && root.visible
            readonly property real vent: root.sky * 0.011

            Rectangle {
                width: parent.width * 0.7
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(0.55, 0.80, 1, 0.75) }
                    GradientStop { position: 1; color: Qt.rgba(0.80, 0.92, 1, 0.25) }
                }
            }

            Repeater {
                model: geysers.visible ? 4 : 0

                Item {
                    id: vent
                    required property int index
                    x: geysers.width * (0.74 + index * 0.07)
                    width: geysers.vent
                    height: 1

                    // тріщина: темно-синій вигнутий штрих зі світлим краєм
                    Canvas {
                        width: vent.width * 1.4
                        height: vent.width * 0.5
                        x: -vent.width * 0.2
                        y: -height / 2
                        onPaint: {
                            const c = getContext("2d");
                            c.reset();
                            c.lineCap = "round";
                            c.strokeStyle = "rgba(60,110,190,0.95)";
                            c.lineWidth = Math.max(1.5, height * 0.35);
                            c.beginPath(); c.moveTo(width * 0.08, height * 0.65); c.quadraticCurveTo(width * 0.5, height * 0.15, width * 0.92, height * 0.55); c.stroke();
                            c.strokeStyle = "rgba(200,235,255,0.7)";
                            c.lineWidth = 1;
                            c.beginPath(); c.moveTo(width * 0.1, height * 0.45); c.quadraticCurveTo(width * 0.5, 0, width * 0.9, height * 0.35); c.stroke();
                        }
                    }

                    // клубочки пари: кожен піднімається, росте й тане, зі зсувом у часі
                    Repeater {
                        model: 3

                        // м'яка пляма пари: світліша в середині, тане до країв
                        Canvas {
                            id: puff
                            required property int index
                            readonly property real size: geysers.vent * 0.9
                            width: size
                            height: size
                            x: vent.width / 2 - size / 2
                            y: -size / 2
                            opacity: 0
                            onPaint: {
                                const c = getContext("2d");
                                c.reset();
                                const r = width / 2;
                                const g = c.createRadialGradient(r, r, 0, r, r, r);
                                g.addColorStop(0, "rgba(235,246,255,0.9)");
                                g.addColorStop(0.45, "rgba(220,238,255,0.45)");
                                g.addColorStop(1, "rgba(220,238,255,0)");
                                c.fillStyle = g;
                                c.fillRect(0, 0, width, height);
                            }

                            // спершу зсув (щоб клубочки йшли рівним потоком), далі безперервно
                            SequentialAnimation {
                                running: geysers.live
                                PauseAnimation { duration: puff.index * 700 + vent.index * 230 }
                                SequentialAnimation {
                                    loops: Animation.Infinite
                                    ParallelAnimation {
                                        NumberAnimation { target: puff; property: "y"; from: -puff.size / 2; to: -root.sky * 0.02; duration: 2100; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: puff; property: "x"; from: vent.width / 2 - puff.size / 2; to: vent.width / 2 - puff.size / 2 + (vent.index % 2 ? 1 : -1) * root.sky * 0.003; duration: 2100 }
                                        NumberAnimation { target: puff; property: "scale"; from: 0.35; to: 1.6; duration: 2100; easing.type: Easing.OutQuad }
                                        SequentialAnimation {
                                            NumberAnimation { target: puff; property: "opacity"; from: 0; to: 0.6; duration: 300 }
                                            NumberAnimation { target: puff; property: "opacity"; to: 0; duration: 1800; easing.type: Easing.InQuad }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Міранда: лінія з уступом, як урвище Верона
        Canvas {
            visible: root.skin === "shards"
            width: parent.width
            height: root.sky * 0.005
            anchors.verticalCenter: parent.verticalCenter
            onWidthChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.strokeStyle = "rgba(190,225,230,0.45)";
                c.lineWidth = 1;
                const w = width, h = height;
                c.beginPath(); c.moveTo(0, 0.5); c.lineTo(w * 0.58, 0.5); c.lineTo(w * 0.62, h - 0.5); c.lineTo(w, h - 0.5); c.stroke();
            }
        }

        // Тритон: обертається назад -- відблиск на лінії тече справа наліво
        Rectangle {
            visible: root.skin === "nitrogen"
            anchors.fill: parent
            color: Qt.rgba(0.92, 0.80, 0.90, 0.25)
            clip: true

            Rectangle {
                width: parent.width * 0.35
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 0.88, 0.97, 0.9) }
                    GradientStop { position: 1; color: "transparent" }
                }
                NumberAnimation on x {
                    running: root.skin === "nitrogen" && root.visible
                    loops: Animation.Infinite
                    from: root.width
                    to: -root.width * 0.35
                    duration: 6000
                }
            }
        }
    }
}
