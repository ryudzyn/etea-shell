import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Pipewire
import qs.modules.bar
import qs.services

// «Музика»: обкладинка -- куля-планета, а її кільце -- спектр того, що грає (cava через
// Beat). Назва градієнтом, час, кнопки, і гучність дугою з іскрою-ручкою.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    readonly property var player: Music.player
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0

    Component.onCompleted: Beat.join()
    Component.onDestruction: Beat.leave()

    PwObjectTracker {
        objects: [root.sink].filter(node => node)
    }

    // Куля з кільцем
    Item {
        id: globe

        readonly property real r: 130 * root.s
        readonly property real ringR: r * 1.55
        readonly property real squash: 0.26
        readonly property real tilt: -12
        width: ringR * 2 + 120 * root.s
        height: r * 2 + 120 * root.s
        x: 0
        y: root.height * 0.1

        // Задня половина кільця -- за кулею
        RingBars {
            front: false
            z: 0
        }

        Item {
            id: ball

            z: 1
            anchors.centerIn: parent
            width: globe.r * 2
            height: width

            Image {
                id: cover

                anchors.fill: parent
                visible: false
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(width * 2, height * 2)
                source: root.player?.trackArtUrl ?? ""
                layer.enabled: true
            }

            Rectangle {
                id: round

                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }

            // Без обкладинки -- темна куля кольору місця
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                visible: cover.status !== Image.Ready
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.darker(root.pult.accent, 1.8) }
                    GradientStop { position: 1; color: "#060606" }
                }
            }

            MultiEffect {
                anchors.fill: parent
                visible: cover.status === Image.Ready
                source: cover
                maskEnabled: true
                maskSource: round
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            // Об'єм: відблиск угорі ліворуч, тінь по краю
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: ball.width * 0.5
                        centerY: ball.height * 0.5
                        centerRadius: ball.width * 0.5
                        focalX: ball.width * 0.36
                        focalY: ball.height * 0.32
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.22) }
                        GradientStop { position: 0.45; color: "transparent" }
                        GradientStop { position: 0.85; color: Qt.rgba(0, 0, 0, 0.45) }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.85) }
                    }
                    PathAngleArc {
                        centerX: ball.width / 2
                        centerY: ball.height / 2
                        radiusX: ball.width / 2
                        radiusY: ball.height / 2
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }
        }

        // Передня половина -- поверх кулі
        RingBars {
            front: true
            z: 2
        }
    }

    Item {
        id: header

        anchors.top: globe.bottom
        anchors.topMargin: 20 * root.s
        width: Math.min(root.width, 660 * root.s)
        height: 150 * root.s

        Text {
            text: Music.clockTime(root.player?.position ?? 0)
            color: Qt.alpha("#ffffff", 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        Text {
            anchors.right: parent.right
            text: Music.clockTime(root.player?.length ?? 0)
            color: Qt.alpha("#ffffff", 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        GradientText {
            id: title

            y: 28 * root.s
            maxWidth: header.width - controls.width - 30 * root.s
            text: root.player?.trackTitle || "Тиша"
            tint: root.pult.accent
            font.pixelSize: Math.round(52 * root.s)
        }

        Text {
            anchors.top: title.bottom
            width: title.maxWidth
            elide: Text.ElideRight
            text: root.player ? (root.player.trackArtist || root.player.identity || "") : "нічого не грає"
            color: Qt.alpha("#ffffff", 0.7)
            font.family: "Montserrat"
            font.pixelSize: Math.round(20 * root.s)
        }

        Row {
            id: controls

            anchors.right: parent.right
            y: 34 * root.s
            spacing: 22 * root.s
            enabled: root.player !== null
            opacity: enabled ? 1 : 0.4

            RoundButton {
                icon: "skip-back"
                onClicked: root.player.previous()
            }

            RoundButton {
                icon: root.player?.isPlaying ? "pause" : "play"
                big: true
                onClicked: root.player.togglePlaying()
            }

            RoundButton {
                icon: "skip-forward"
                onClicked: root.player.next()
            }
        }

        // Тонка смужка поступу
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            color: Qt.alpha("#ffffff", 0.1)

            Rectangle {
                id: progress
                width: parent.width * Math.min(1, (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 0))
                height: 2
                color: root.pult.accent
            }

            Spark {
                visible: root.player !== null
                x: progress.width - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: 14 * root.s
            }
        }
    }

    // Гучність: дуга, ручка-іскра, велике число
    Item {
        id: volumeArc

        anchors.top: header.bottom
        anchors.topMargin: 44 * root.s
        width: header.width
        height: 150 * root.s
        enabled: root.sink !== null

        readonly property real cx: width / 2
        readonly property real rr: width * 0.75
        readonly property real cy: height * 0.15 + rr
        readonly property real spread: Math.asin(width / 2 / rr) // половина розмаху дуги
        readonly property real knob: -Math.PI / 2 - spread + root.volume * spread * 2

        Canvas {
            id: arcPaint

            anchors.fill: parent
            property real v: root.volume
            property color tint: root.pult.accent
            onVChanged: requestPaint()
            onTintChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                const a0 = -Math.PI / 2 - volumeArc.spread, a1 = -Math.PI / 2 + volumeArc.spread;
                g.lineWidth = 2;
                g.strokeStyle = Qt.alpha("#ffffff", 0.12);
                g.beginPath();
                g.arc(volumeArc.cx, volumeArc.cy, volumeArc.rr, a0, a1);
                g.stroke();
                g.strokeStyle = tint;
                g.beginPath();
                g.arc(volumeArc.cx, volumeArc.cy, volumeArc.rr, a0, volumeArc.knob);
                g.stroke();
            }
        }

        Spark {
            x: volumeArc.cx + Math.cos(volumeArc.knob) * volumeArc.rr - width / 2
            y: volumeArc.cy + Math.sin(volumeArc.knob) * volumeArc.rr - height / 2
            size: 26 * root.s
            glow: 0.9
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.32
            spacing: 14 * root.s

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.sink?.audio?.muted ? "speaker-x" : "speaker-high"
                size: Math.round(30 * root.s)
                tint: root.pult.accent
            }

            Text {
                text: Math.round(root.volume * 100)
                color: "#ffffff"
                font.family: "Montserrat"
                font.weight: Font.Medium
                font.pixelSize: Math.round(60 * root.s)
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function set(mx, my) {
                const a = Math.atan2(my - volumeArc.cy, mx - volumeArc.cx);
                const v = (a + Math.PI / 2 + volumeArc.spread) / (volumeArc.spread * 2);
                if (root.sink?.audio)
                    root.sink.audio.volume = Math.max(0, Math.min(1, v));
            }
            onPressed: mouse => set(mouse.x, mouse.y)
            onPositionChanged: mouse => set(mouse.x, mouse.y)
            onWheel: wheel => {
                if (root.sink?.audio)
                    root.sink.audio.volume = Math.max(0, Math.min(1, root.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
            }
        }
    }

    // Стовпчики по нахиленому еліпсу навколо кулі: одна половина за нею, друга попереду
    component RingBars: Canvas {
        id: bars

        required property bool front

        anchors.fill: parent
        property var levels: Beat.shown
        property color tint: root.pult.accent
        onLevelsChanged: requestPaint()
        onTintChanged: requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.translate(width / 2, height / 2);
            g.rotate(globe.tilt * Math.PI / 180);
            const n = 96, R = globe.ringR, k = globe.squash;
            const lv = bars.levels;
            g.lineWidth = Math.max(1.5, 2.4 * root.s);
            g.lineCap = "round";
            // Тонка основа кільця
            g.strokeStyle = Qt.alpha(tint, 0.55);
            g.beginPath();
            const from = bars.front ? 0 : Math.PI;
            for (let i = 0; i <= 48; i++) {
                const a = from + i / 48 * Math.PI;
                i === 0 ? g.moveTo(Math.cos(a) * R, Math.sin(a) * R * k) : g.lineTo(Math.cos(a) * R, Math.sin(a) * R * k);
            }
            g.stroke();
            for (let i = 0; i < n; i++) {
                const a = i / n * Math.PI * 2;
                const isFront = Math.sin(a) > 0;
                if (isFront !== bars.front)
                    continue;
                // Спектр дзеркалимо, щоб кільце було симетричне
                const j = lv.length ? Math.floor((i < n / 2 ? i : n - 1 - i) / (n / 2) * lv.length) : 0;
                const v = lv.length ? Math.min(1, lv[j] ?? 0) : 0.04;
                const len = (6 + v * 70) * root.s;
                const x = Math.cos(a) * R, y = Math.sin(a) * R * k;
                const nx = Math.cos(a), ny = Math.sin(a) * k, nl = Math.hypot(nx, ny);
                g.strokeStyle = Qt.tint(tint, Qt.alpha("#ffffff", 0.2 + v * 0.6));
                g.globalAlpha = bars.front ? 1 : 0.55;
                g.beginPath();
                g.moveTo(x, y);
                g.lineTo(x + nx / nl * len, y + ny / nl * len);
                g.stroke();
            }
        }
    }

    component RoundButton: Rectangle {
        id: button

        property string icon
        property bool big: false
        signal clicked

        width: (big ? 74 : 52) * root.s
        height: width
        radius: width / 2
        color: big ? "#ffffff" : area.containsMouse ? Qt.alpha("#ffffff", 0.12) : "transparent"

        Icon {
            anchors.centerIn: parent
            name: button.icon
            size: Math.round((button.big ? 30 : 26) * root.s)
            tint: button.big ? "#050505" : "#ffffff"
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
