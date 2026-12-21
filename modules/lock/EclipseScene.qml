import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config
import qs.modules.bar
import qs.services

// «Затемнення»: планета поточного столу посеред кілець, а все інше обходить її довкола.
// Від центру назовні: планета (тим самим planet.frag, що й на столі, але світло майже спереду,
// щоб диск було видно цілим) → корона її кольору → орбіта-безель із секундним супутником, на
// якій кожна літера пароля запалює зорю (сузір'я росте з верхньої точки в обидва боки) →
// кільце доби (північ унизу, полудень угорі, день -- від сходу до заходу). По кутах дрібно:
// час, погода, музика й те, що далі. Логіка (пароль, PAM, відбиток) -- у Lock.qml.
Item {
    id: root

    required property var lock
    property bool main: false
    property bool preview: false

    // Планета -- та, що на поточному столі (під halley столів нема -- Сонце, як у nebula-lock)
    property string planetId: Planets.forPage(Planet.current)
    readonly property var spec: Planets.find(planetId)
    readonly property color glow: spec.light ?? Theme.lit
    readonly property color accent: Config.accent ? Config.accent : Theme.lit
    readonly property string sans: "Poppins" // свій шрифт ETEA (Theme завантажує його сам)
    readonly property color ink: "#dbe4f0"
    readonly property color dim: "#8796a8"
    readonly property color bad: "#e0716b"
    readonly property string mono: "JetBrainsMono Nerd Font"

    // Кільця живуть у масштабі екрана (як фон), текст -- у звичайних пікселях
    readonly property real s: height / 720
    readonly property real u: Math.max(0.8, Math.min(1.4, height / 1440))
    readonly property real cx: width * 0.55
    readonly property real cy: height * 0.52
    readonly property real r: height * (spec.size ?? 0.28) * 0.8
    readonly property real orbit: r * 1.25
    readonly property real dayRing: Math.min(r * 1.47, cy - 78 * s)

    property real now: Date.now()
    readonly property bool wrong: lock.vanishing

    opacity: lock.leaving ? 0 : 1

    Behavior on opacity {
        NumberAnimation { duration: 260 }
    }

    Timer {
        running: root.visible
        repeat: true
        interval: 1000
        onTriggered: root.now = Date.now()
    }

    // Погоду просимо, лише поки блокування на екрані
    Component.onCompleted: if (main) Weather.listeners += 1
    Component.onDestruction: if (main) Weather.listeners -= 1

    function at(angle, radius) {
        return Qt.point(cx + radius * Math.cos(angle), cy + radius * Math.sin(angle));
    }
    // Година доби -> кут: північ унизу, полудень угорі
    function hourAngle(h) {
        return Math.PI / 2 + h / 24 * Math.PI * 2;
    }
    // Зоря пароля n: перша вгорі, далі по черзі ліворуч і праворуч
    function passStar(n) {
        const k = Math.ceil(n / 2), side = n === 0 ? 0 : (n % 2 ? -1 : 1);
        return at(-Math.PI / 2 + side * k * 0.2, orbit + ((k * 7) % 3 - 1) * 9 * s);
    }
    function moonPhase(ms) {
        const age = (((ms - 947182440000) / 86400000) % 29.530589 + 29.530589) % 29.530589;
        const names = ["молодик", "молодий серп", "перша чверть", "прибуваючий місяць", "повня", "спадний місяць", "остання чверть", "спадний серп"];
        return names[Math.floor((age / 29.530589) * 8 + 0.5) % 8];
    }

    // ---------- небо й планета ----------
    Rectangle {
        anchors.fill: parent
        color: "#020306"
    }

    ShaderEffect {
        id: stars

        anchors.fill: parent
        property vector2d resolution: Qt.vector2d(width, height)
        property vector2d centre: Qt.vector2d(root.cx, root.cy)
        property real radius: root.r
        property real spin: 0
        property real tilt: 0
        property real hasRing: 0
        property real hasClouds: 0
        property real mode: 0
        property real drift: 0
        property real sunLat: 0
        property color rim: root.glow
        property var surface: ringImage
        property var cloudMap: ringImage
        property var ringMap: ringImage
        property real kind: 0
        property real sunTurn: 0
        fragmentShader: Qt.resolvedUrl("../../shaders/planet.frag.qsb")
    }

    // Корона затемнення: сяйво кольору планети одразу за її краєм
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx
                centerY: root.cy
                centerRadius: root.r * 1.5
                focalX: root.cx
                focalY: root.cy
                GradientStop { position: 0.655; color: Qt.alpha(root.glow, 0) }
                GradientStop { position: 0.672; color: Qt.alpha(root.glow, 0.38) }
                GradientStop { position: 0.7; color: Qt.alpha(root.glow, 0.12) }
                GradientStop { position: 0.82; color: Qt.alpha(root.glow, 0) }
            }
            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.r * 1.5
                radiusY: root.r * 1.5
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    ShaderEffect {
        anchors.fill: parent
        property vector2d resolution: Qt.vector2d(width, height)
        property vector2d centre: Qt.vector2d(root.cx, root.cy)
        property real radius: root.r
        property real spin: Planets.spinAt(root.spec.id, root.now)
        property real tilt: root.spec.tilt ?? 0
        property real hasRing: root.spec.ring ? 1 : 0
        property real hasClouds: root.spec.clouds ? 1 : 0
        property real mode: 2
        property real drift: 0
        property real sunLat: 0.24
        property color rim: root.glow
        property var surface: root.spec.texture ? surfaceImage : ringImage
        property var cloudMap: cloudImage
        property var ringMap: ringImage
        property real kind: root.spec.kind ?? 0
        // Світло майже спереду (на столі -- збоку): диск видно цілим, тінь лише по краю
        property real sunTurn: 0.49
        fragmentShader: Qt.resolvedUrl("../../shaders/planet.frag.qsb")
    }

    Image {
        id: surfaceImage
        visible: false
        source: root.spec.texture ? "file://" + Quickshell.shellPath("assets/planets/" + root.spec.texture) : ""
    }
    Image {
        id: cloudImage
        visible: false
        source: "file://" + Quickshell.shellPath("assets/planets/2k_earth_clouds.jpg")
    }
    Image {
        id: ringImage
        visible: false
        source: "file://" + Quickshell.shellPath("assets/planets/2k_saturn_ring_alpha.png")
    }

    // ---------- кільця ----------
    // Орбіта-безель (60 рисок) і кільце доби; перемальовується щохвилини
    Canvas {
        id: rings

        anchors.fill: parent
        property int minute: Math.floor(root.now / 60000)
        property bool wrong: root.wrong
        onMinuteChanged: requestPaint()
        onWrongChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const g = getContext("2d"), s = root.s;
            g.reset();
            g.lineWidth = 1;
            const circle = (radius, color, dash) => {
                g.beginPath();
                g.setLineDash(dash ?? []);
                g.strokeStyle = color;
                g.arc(root.cx, root.cy, radius, 0, Math.PI * 2);
                g.stroke();
            };
            circle(root.orbit, root.wrong ? String(root.bad) : "rgba(219,228,240,0.22)");
            circle(root.r * 1.06, "rgba(219,228,240,0.13)", [1 * s, 5 * s]);
            g.setLineDash([]);
            for (let i = 0; i < 60; i++) {
                const q = i / 60 * Math.PI * 2 - Math.PI / 2, big = i % 5 === 0;
                const a = root.at(q, root.orbit + (big ? 4 : 2) * s), b = root.at(q, root.orbit + (big ? 11 : 6) * s);
                g.strokeStyle = big ? "rgba(219,228,240,0.45)" : "rgba(219,228,240,0.18)";
                g.beginPath();
                g.moveTo(a.x, a.y);
                g.lineTo(b.x, b.y);
                g.stroke();
            }
            // кільце доби: ніч тьмяно, день -- від сходу до заходу
            const hour = date => date.getHours() + date.getMinutes() / 60;
            const rise = hour(Weather.sunrise), set = hour(Weather.sunset);
            const arc = (h1, h2, color, w) => {
                g.beginPath();
                g.lineWidth = w;
                g.strokeStyle = color;
                g.arc(root.cx, root.cy, root.dayRing, root.hourAngle(h1), root.hourAngle(h2));
                g.stroke();
            };
            arc(set, rise + 24, "rgba(111,146,214,0.3)", 1);
            arc(rise, set, "rgba(214,182,111,0.55)", 1.5);
            const nowAt = root.at(root.hourAngle(hour(new Date(root.now))), root.dayRing);
            g.beginPath();
            g.lineWidth = 1.2;
            g.fillStyle = "#0a0e14";
            g.strokeStyle = String(root.ink);
            g.arc(nowAt.x, nowAt.y, 4.5 * s, 0, Math.PI * 2);
            g.fill();
            g.stroke();
        }
    }

    // Секундний супутник із хвостом, що згасає: картинка малюється раз, далі лише обертається
    Item {
        id: satellite

        anchors.fill: parent
        transformOrigin: Item.TopLeft
        transform: Rotation {
            origin.x: root.cx
            origin.y: root.cy
            angle: satellite.turn
        }
        property real turn: 0

        NumberAnimation on turn {
            id: sweep
            running: root.visible
            loops: Animation.Infinite
            duration: 60000
        }
        Component.onCompleted: {
            const now = new Date();
            const from = (now.getSeconds() + now.getMilliseconds() / 1000) * 6;
            sweep.from = from;
            sweep.to = from + 360;
            sweep.restart();
        }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const g = getContext("2d"), s = root.s;
                g.reset();
                g.lineCap = "round";
                for (let k = 0; k < 18; k++) {
                    const a = root.at(-Math.PI / 2 - k * 0.03, root.orbit), b = root.at(-Math.PI / 2 - (k + 1) * 0.03, root.orbit);
                    g.globalAlpha = (1 - k / 18) * 0.9;
                    g.strokeStyle = String(root.accent);
                    g.lineWidth = (2.2 - k * 0.1) * s;
                    g.beginPath();
                    g.moveTo(a.x, a.y);
                    g.lineTo(b.x, b.y);
                    g.stroke();
                }
                const p = root.at(-Math.PI / 2, root.orbit);
                g.globalAlpha = 0.18;
                g.fillStyle = String(root.accent);
                g.beginPath();
                g.arc(p.x, p.y, 9 * s, 0, Math.PI * 2);
                g.fill();
                g.globalAlpha = 1;
                g.fillStyle = "#eaf1ff";
                g.beginPath();
                g.arc(p.x, p.y, 3.6 * s, 0, Math.PI * 2);
                g.fill();
            }
        }
    }

    // ---------- пароль: сузір'я над планетою ----------
    Canvas {
        id: links

        anchors.fill: parent
        visible: root.main
        opacity: root.lock.vanishing ? 0 : 1
        property int count: root.lock.stars
        onCountChanged: requestPaint()

        Behavior on opacity {
            NumberAnimation { duration: 220 }
        }

        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.strokeStyle = "rgba(234,241,255,0.35)";
            g.lineWidth = 1;
            // від центральної зорі в обидва боки
            for (const side of [1, 2]) {
                g.beginPath();
                const first = root.passStar(0);
                g.moveTo(first.x, first.y);
                for (let n = side; n < count; n += 2) {
                    const p = root.passStar(n);
                    g.lineTo(p.x, p.y);
                }
                g.stroke();
            }
        }
    }

    component Sparkle: Item {
        id: sparkle

        property real size: 6
        width: size * 2
        height: size * 2

        // сяйво -- та сама зоря, більша й прозора
        Repeater {
            model: [{ k: 2.2, a: 0.12 }, { k: 1, a: 1 }]

            Shape {
                id: ray

                required property var modelData
                readonly property real c: sparkle.size * modelData.k

                anchors.centerIn: parent
                width: c * 2
                height: width
                opacity: modelData.a
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "transparent"
                    fillColor: "#ffffff"
                    startX: ray.c
                    startY: 0
                    PathQuad { x: 2 * ray.c; y: ray.c; controlX: ray.c; controlY: ray.c }
                    PathQuad { x: ray.c; y: 2 * ray.c; controlX: ray.c; controlY: ray.c }
                    PathQuad { x: 0; y: ray.c; controlX: ray.c; controlY: ray.c }
                    PathQuad { x: ray.c; y: 0; controlX: ray.c; controlY: ray.c }
                }
            }
        }
    }

    Repeater {
        model: root.main ? root.lock.stars : 0

        Sparkle {
            id: passStar

            required property int index
            readonly property point spot: root.passStar(index)
            readonly property bool newest: index === root.lock.stars - 1

            x: spot.x - width / 2
            y: spot.y - height / 2
            size: (newest ? 7 : 5 + (index % 3) * 1.2) * root.s * (root.lock.capsLock ? 1.2 : 1)
            opacity: root.lock.vanishing ? 0 : root.lock.checking ? 0.55 + 0.45 * root.pulse : 1
            scale: root.lock.vanishing ? 0.3 : born

            property real born: 0
            Component.onCompleted: born = 1

            Behavior on born {
                NumberAnimation { duration: 320; easing.type: Easing.OutBack }
            }
            Behavior on opacity {
                NumberAnimation { duration: root.lock.vanishing ? 220 + passStar.index * 30 : 200 }
            }
            Behavior on scale {
                NumberAnimation { duration: 260 }
            }
        }
    }

    // Ім'я й мова -- по центру над кільцями; під ними підказка, стан пальця, Caps Lock
    Column {
        id: who

        visible: root.main
        x: root.cx - width / 2
        y: Math.max(root.cy - root.dayRing - 14 * root.s, 60 * root.u) - height
        spacing: 6 * root.u

        transform: Translate {
            id: shake
            x: 0
        }

        SequentialAnimation {
            running: root.wrong
            NumberAnimation { target: shake; property: "x"; to: -10; duration: 60 }
            NumberAnimation { target: shake; property: "x"; to: 10; duration: 80 }
            NumberAnimation { target: shake; property: "x"; to: -6; duration: 80 }
            NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10 * root.u

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (Quickshell.env("USER") ?? "").toUpperCase()
                color: root.ink
                font.family: root.mono
                font.pixelSize: 13 * root.u
                font.letterSpacing: 4 * root.u
            }

            // Мова: Alt+Shift / Ctrl+Shift перемикають і тут (halley: keyboard-layout.patch)
            Rectangle {
                id: chip

                anchors.verticalCenter: parent.verticalCenter
                width: chipText.width + 16 * root.u
                height: chipText.height + 4 * root.u
                radius: height / 2
                color: flash > 0 ? Qt.alpha(root.accent, flash) : "transparent"
                border.color: root.lock.capsLock ? "#d9a35a" : Qt.alpha(root.accent, 0.6)
                border.width: 1
                property real flash: 0
                property string code: Keyboard.code

                onCodeChanged: flashAnim.restart()
                NumberAnimation on flash {
                    id: flashAnim
                    from: 1
                    to: 0
                    duration: 400
                    running: false
                }

                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: (root.lock.capsLock ? "CAPS · " : "") + (Keyboard.code || "··").toUpperCase()
                    color: root.lock.capsLock ? "#d9a35a" : root.accent
                    font.family: root.mono
                    font.pixelSize: 11 * root.u
                }
            }

            // Відбиток: слухає; чужий палець -- на мить червоний
            Icon {
                id: reader

                property bool missed: false

                visible: root.lock.listening
                anchors.verticalCenter: parent.verticalCenter
                name: "fingerprint"
                size: Math.round(16 * root.u)
                tint: missed ? root.bad : root.dim

                Connections {
                    target: root.lock
                    function onFingerMissesChanged() {
                        reader.missed = true;
                        unmiss.restart();
                    }
                }
                Timer {
                    id: unmiss
                    interval: 900
                    onTriggered: reader.missed = false
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.lock.blocked
                ? `забагато спроб -- зачекай ${Math.max(0, Math.ceil((root.lock.blockedUntil - root.lock.now) / 1000))} с`
                : root.lock.checking ? "перевіряю…" : "друкуй пароль -- кожна літера запалює зорю на орбіті"
            color: root.lock.blocked ? root.bad : root.dim
            opacity: root.lock.stars > 0 && !root.lock.checking && !root.lock.blocked ? 0 : 1
            font.family: root.mono
            font.pixelSize: 12 * root.u

            Behavior on opacity {
                NumberAnimation { duration: 300 }
            }
        }
    }

    // ---------- кути: час і погода вгорі, музика й рядки внизу ----------
    Column {
        visible: root.main
        x: 70 * root.u
        y: 70 * root.u
        spacing: 10 * root.u

        Text {
            text: Config.time(new Date(root.now))
            color: root.ink
            font.family: root.sans
            font.pixelSize: 108 * root.u
            font.weight: Font.Light
            renderType: Text.CurveRendering
        }
        Text {
            text: Qt.locale(Config.locale).toString(new Date(root.now), "dddd, d MMMM") + "  ·  ☾ " + root.moonPhase(root.now)
            color: "#c5d0de"
            font.family: root.sans
            font.pixelSize: 17 * root.u
        }
    }

    Column {
        visible: root.main && Weather.known
        anchors.right: parent.right
        anchors.rightMargin: 74 * root.u
        y: 70 * root.u
        spacing: 4 * root.u

        Text {
            anchors.right: parent.right
            text: "ЗА ВІКНОМ"
            color: root.dim
            font.family: root.mono
            font.pixelSize: 11 * root.u
            font.letterSpacing: 1.5 * root.u
        }
        Text {
            anchors.right: parent.right
            text: Math.round(Weather.temperature) + "°"
            color: root.ink
            font.family: root.sans
            font.pixelSize: 76 * root.u
            font.weight: Font.Light
            renderType: Text.CurveRendering
        }
        Text {
            anchors.right: parent.right
            text: `відчувається ${Math.round(Weather.feels)}° · вітер ${Math.round(Weather.wind / 3.6)} м/с`
            color: "#c5d0de"
            font.family: root.sans
            font.pixelSize: 15 * root.u
        }
    }

    Column {
        id: side

        readonly property var next: Tasks.items.find(t => !t.done && t.due) ?? null
        readonly property var signal: Notifs.log[0] ?? null
        readonly property var player: Music.player

        visible: root.main
        x: 74 * root.u
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 70 * root.u
        spacing: 14 * root.u

        // Музика -- маленька планета з кільцем: обкладинка і прогрес треку
        Row {
            visible: side.player !== null
            spacing: 12 * root.u

            Item {
                width: 56 * root.u
                height: width

                // обкладинка кружечком; без неї -- просто диск кольору акценту
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.6
                    height: width
                    radius: width / 2
                    color: Qt.alpha(root.accent, 0.55)
                }
                Image {
                    id: cover
                    anchors.centerIn: parent
                    width: parent.width * 0.6
                    height: width
                    source: side.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                    layer.enabled: true
                }
                Rectangle {
                    id: coverMask
                    anchors.fill: cover
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: cover
                    source: cover
                    visible: cover.status === Image.Ready
                    maskEnabled: true
                    maskSource: coverMask
                }
                Canvas {
                    anchors.fill: parent
                    property real progress: (side.player?.length ?? 0) > 0 ? (side.player.position / side.player.length) : 0
                    onProgressChanged: requestPaint()
                    onPaint: {
                        const g = getContext("2d"), w = width, c = w / 2, u = root.u;
                        g.reset();
                        g.lineWidth = 2 * u;
                        g.strokeStyle = "rgba(219,228,240,0.12)";
                        g.beginPath();
                        g.arc(c, c, w * 0.42, 0, Math.PI * 2);
                        g.stroke();
                        g.strokeStyle = String(root.accent);
                        g.lineCap = "round";
                        g.beginPath();
                        g.arc(c, c, w * 0.42, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress);
                        g.stroke();
                        // кільце, як у Сатурна
                        g.save();
                        g.translate(c, c);
                        g.rotate(-0.31);
                        g.scale(1, 0.28);
                        g.lineWidth = 1 * u;
                        g.strokeStyle = "rgba(219,228,240,0.35)";
                        g.beginPath();
                        g.arc(0, 0, w * 0.5, 0, Math.PI * 2);
                        g.restore();
                        g.stroke();
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3 * root.u

                Text {
                    text: (side.player?.trackArtist ? side.player.trackArtist + " — " : "") + (side.player?.trackTitle ?? "")
                    color: root.ink
                    font.family: root.sans
                    font.pixelSize: 15 * root.u
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 420 * root.u)
                }
                Text {
                    text: Music.clockTime(side.player?.position ?? 0) + " / " + Music.clockTime(side.player?.length ?? 0)
                    color: root.dim
                    font.family: root.mono
                    font.pixelSize: 11 * root.u
                }
            }

            // Позицію плеєр сам не оновлює -- питаємо щосекунди, поки видно
            Timer {
                running: root.visible && (side.player?.isPlaying ?? false)
                repeat: true
                interval: 1000
                onTriggered: side.player.positionChanged()
            }
        }

        component InfoRow: Row {
            required property string label
            required property string value
            property bool star: false

            spacing: 10 * root.u
            visible: value !== ""

            Text {
                width: 74 * root.u
                text: parent.label
                color: root.dim
                font.family: root.mono
                font.pixelSize: 11 * root.u
                font.letterSpacing: 1.3 * root.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: parent.star
                text: "✦"
                color: root.accent
                font.pixelSize: 13 * root.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: parent.value
                color: "#c5d0de"
                font.family: root.sans
                font.pixelSize: 14 * root.u
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        InfoRow {
            label: "ДАЛІ"
            star: true
            value: side.next ? side.next.text + " · " + side.next.due : ""
        }
        InfoRow {
            label: "СИГНАЛИ"
            value: side.signal ? (side.signal.appName ? side.signal.appName + " · " : "") + (side.signal.summary ?? "") + (Notifs.count > 1 ? `  (+${Notifs.count - 1})` : "") : ""
        }
        InfoRow {
            readonly property var battery: UPower.displayDevice
            label: "ЗАРЯД"
            value: battery?.isLaptopBattery ? Math.round(battery.percentage * 100) + " %" + (UPower.onBattery ? "" : " · заряджається") : ""
        }
    }

    // Сон ліворуч не потрібен: усе внизу праворуч, тихо; перезапуск і вимкнення питають двічі
    Row {
        visible: root.main
        anchors.right: parent.right
        anchors.rightMargin: 60 * root.u
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56 * root.u
        spacing: 10 * root.u

        Repeater {
            model: [
                { icon: "sleep", command: ["systemctl", "suspend"] },
                { icon: "restart", command: ["systemctl", "reboot"], confirm: true },
                { icon: "power", command: ["systemctl", "poweroff"], confirm: true }
            ]

            Item {
                id: action

                required property var modelData
                property bool armed: false

                width: 40 * root.u
                height: width
                opacity: pointer.containsMouse || armed ? 1 : 0.45

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: action.armed ? Qt.alpha(root.bad, 0.35) : pointer.containsMouse ? Qt.alpha(root.ink, 0.12) : "transparent"
                }
                Icon {
                    anchors.centerIn: parent
                    name: action.modelData.icon
                    size: Math.round(20 * root.u)
                    tint: root.ink
                }
                Timer {
                    id: disarm
                    interval: 3000
                    onTriggered: action.armed = false
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: {
                        if (action.modelData.confirm && !action.armed) {
                            action.armed = true;
                            disarm.restart();
                            return;
                        }
                        action.armed = false;
                        if (!root.preview)
                            launcher.exec(action.modelData.command);
                    }
                }
            }
        }
    }

    Process {
        id: launcher
    }

    // Повільне дихання, поки пароль перевіряють
    property real pulse: 0

    SequentialAnimation on pulse {
        running: root.lock.checking
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 420; easing.type: Easing.InOutSine }
    }

    // Клавіатура -- як і в LockScene: Esc виходить із перегляду, на справжньому блокуванні стирає
    Item {
        anchors.fill: parent
        focus: root.main
        Keys.onPressed: event => {
            event.accepted = true;
            if (event.key === Qt.Key_Escape)
                root.preview ? Menus.lockPreview = false : root.lock.back();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                root.lock.submit();
            else if (event.key === Qt.Key_Backspace)
                root.lock.erase();
            else if (event.key === Qt.Key_CapsLock)
                capsCheck.restart();
            else if (event.text.length > 0 && event.text.charCodeAt(0) >= 32)
                root.lock.type(event.text);
        }
        Component.onCompleted: {
            if (root.main)
                forceActiveFocus();
        }
    }

    Timer {
        id: capsCheck
        interval: 60
        onTriggered: root.lock.readCaps()
    }
}
