import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Pipewire
import qs.modules.bar
import qs.modules.widgets
import qs.services
import qs.config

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

    property string tab: "volume"
    // Куди може грати (виходи) і хто зараз грає (потоки програм)
    readonly property var outputs: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream && node.audio)
    readonly property var streams: Pipewire.nodes.values.filter(node => node.isSink && node.isStream && node.audio)

    Component.onCompleted: {
        Beat.join();
        Lyrics.join();
    }
    Component.onDestruction: {
        Beat.leave();
        Lyrics.leave();
    }

    PwObjectTracker {
        objects: [root.sink].concat(root.outputs, root.streams).filter(node => node)
    }

    function nodeName(node) {
        const name = node.properties?.["application.name"] || node.description || node.nickname || node.name || "?";
        // «com.github.th-ch.youtube-music» → «Youtube music»
        const tail = /^[a-z0-9]+(\.[a-z0-9_-]+){2,}$/i.test(name) ? name.split(".").pop().replace(/[-_]/g, " ") : name;
        return tail.charAt(0).toUpperCase() + tail.slice(1);
    }

    PinButton {
        anchors.right: parent.right
        y: root.height * 0.045
        z: 3
        pult: root.pult
        s: root.s
        item: "music"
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
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        Text {
            anchors.right: parent.right
            text: Music.clockTime(root.player?.length ?? 0)
            color: Qt.alpha(Theme.text, 0.6)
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
            text: root.player ? (Radio.artist(root.player) || root.player.identity || "") : "нічого не грає"
            color: Qt.alpha(Theme.text, 0.7)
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
            color: Qt.alpha(Theme.text, 0.1)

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

    // Вкладки
    Row {
        id: tabs

        anchors.top: header.bottom
        anchors.topMargin: 26 * root.s
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "volume", label: "Гучність" }, { id: "lyrics", label: "Текст" }, { id: "sound", label: "Звук" }, { id: "radio", label: "Радіо" }]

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
                    font.pixelSize: Math.round(17 * root.s)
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

    // Текст: рядок, що співається, -- караоке; попередній і наступний тьмяніше
    Column {
        anchors.top: tabs.bottom
        anchors.topMargin: 30 * root.s
        width: header.width
        spacing: 14 * root.s
        visible: root.tab === "lyrics"

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: Lyrics.line(-1)
            color: Qt.alpha(Theme.text, 0.35)
            font.family: "Montserrat"
            font.pixelSize: Math.round(19 * root.s)
        }

        KaraokeLine {
            width: parent.width
            visible: Lyrics.lookup === "found"
            text: Lyrics.line(0)
            progress: Lyrics.progress
            resting: Lyrics.index < 0 || !Lyrics.line(0)
            ink: Theme.text
            light: root.pult.accent
            size: Math.round(34 * root.s)
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: Lyrics.lookup !== "found"
            text: !root.player ? "нічого не грає" : Lyrics.lookup === "loading" ? "шукаю слова…" : Lyrics.lookup === "offline" ? "немає мережі" : "слів до цієї пісні не знайшлось"
            color: Qt.alpha(Theme.text, 0.45)
            font.family: "Montserrat"
            font.pixelSize: Math.round(19 * root.s)
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: Lyrics.line(1)
            color: Qt.alpha(Theme.text, 0.5)
            font.family: "Montserrat"
            font.pixelSize: Math.round(21 * root.s)
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: Lyrics.line(2)
            color: Qt.alpha(Theme.text, 0.3)
            font.family: "Montserrat"
            font.pixelSize: Math.round(19 * root.s)
        }
    }

    // Звук: куди грає (клік -- туди) і хто грає (гучність кожної програми)
    Row {
        id: soundLists

        anchors.top: tabs.bottom
        anchors.topMargin: 26 * root.s
        width: header.width
        spacing: 30 * root.s
        visible: root.tab === "sound"

        Column {
            width: (parent.width - parent.spacing) / 2
            spacing: 6 * root.s

            Text {
                text: "Грає на"
                color: Qt.alpha(Theme.text, 0.45)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }

            Repeater {
                model: root.outputs

                Item {
                    id: out

                    required property var modelData
                    readonly property bool on: root.sink === modelData
                    width: parent.width
                    height: 36 * root.s

                    Spark {
                        anchors.verticalCenter: parent.verticalCenter
                        size: (out.on ? 16 : 11) * root.s
                        color: out.on ? root.pult.accent : Qt.alpha(Theme.text, 0.35)
                        glow: out.on ? 0.9 : 0
                    }

                    Text {
                        x: 28 * root.s
                        width: parent.width - x
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: out.modelData.description || out.modelData.nickname || out.modelData.name
                        color: Qt.alpha(Theme.text, out.on ? 1 : 0.7)
                        font.family: "Montserrat"
                        font.weight: out.on ? Font.Medium : Font.Normal
                        font.pixelSize: Math.round(16 * root.s)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Pipewire.preferredDefaultAudioSink = out.modelData
                    }
                }
            }
        }

        Column {
            width: (parent.width - parent.spacing) / 2
            spacing: 6 * root.s

            Text {
                text: root.streams.length ? "Звідки" : "Програми мовчать"
                color: Qt.alpha(Theme.text, 0.45)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }

            Repeater {
                model: root.streams

                Item {
                    id: app

                    required property var modelData
                    readonly property real level: modelData.audio?.volume ?? 0
                    width: parent.width
                    height: 44 * root.s

                    Text {
                        width: parent.width - 50 * root.s
                        elide: Text.ElideRight
                        text: root.nodeName(app.modelData)
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(15 * root.s)
                    }

                    Text {
                        anchors.right: parent.right
                        text: Math.round(app.level * 100)
                        color: Qt.alpha(Theme.text, 0.55)
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(14 * root.s)
                    }

                    Rectangle {
                        id: track
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6 * root.s
                        width: parent.width
                        height: 2
                        color: Qt.alpha(Theme.text, 0.12)

                        Rectangle {
                            width: parent.width * Math.min(1, app.level)
                            height: 2
                            color: root.pult.accent
                        }

                        Spark {
                            x: parent.width * Math.min(1, app.level) - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            size: 14 * root.s
                        }
                    }

                    MouseArea {
                        anchors.fill: track
                        anchors.margins: -10 * root.s
                        cursorShape: Qt.PointingHandCursor
                        function set(x) {
                            if (app.modelData.audio)
                                app.modelData.audio.volume = Math.max(0, Math.min(1, x / track.width));
                        }
                        onPressed: mouse => set(mouse.x)
                        onPositionChanged: mouse => set(mouse.x)
                    }
                }
            }
        }
    }

    // Під списками «Звуку» -- текст пісні, що друкується як код
    LyricsCode {
        anchors.top: soundLists.bottom
        anchors.topMargin: 22 * root.s
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24 * root.s
        width: header.width
        visible: root.tab === "sound"
        s: root.s
        accent: root.pult.accent
    }

    // Радіо: глобус з живими станціями світу (вантажиться лише тут)
    Loader {
        z: -1 // глобус, що тане ліворуч, -- під назвою й кнопками, не поверх
        anchors.top: tabs.bottom
        anchors.topMargin: 22 * root.s
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 190 * root.s // над обрієм Пульта
        width: header.width
        active: root.tab === "radio"
        visible: active

        sourceComponent: RadioGlobe {
            s: root.s
            accent: root.pult.accent
        }
    }

    // Гучність: дуга, ручка-іскра, велике число
    Item {
        id: volumeArc

        anchors.top: tabs.bottom
        anchors.topMargin: 30 * root.s
        width: header.width
        height: 150 * root.s
        enabled: root.sink !== null
        visible: root.tab === "volume"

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
                g.strokeStyle = Qt.alpha(Theme.text, 0.12);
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
                color: Theme.text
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
                g.strokeStyle = Qt.tint(tint, Qt.alpha(Theme.text, 0.2 + v * 0.6));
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
        color: big ? Theme.text : area.containsMouse ? Qt.alpha(Theme.text, 0.12) : "transparent"

        Icon {
            anchors.centerIn: parent
            name: button.icon
            size: Math.round((button.big ? 30 : 26) * root.s)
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
