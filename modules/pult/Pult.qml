import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.modules.bar
import qs.services

// Пульт: велика планета врізана в лівий край екрана, по дузі її лімба -- колесо пунктів,
// а посередині кожен пункт показує свого «небесного» героя. Ліва частина екрана темніє,
// праворуч лишаються шпалера й вікна. Колір і планета -- місця, де ти зараз: під halley --
// зоряної системи камери (~/.cache/nebula/fly-current), під Hyprland -- планети сторінки.
// Відкривається `etea-ipc pult toggle` (Super+I в обох WM). ↑↓, коліщатко або клік крутять
// колесо, цифри 1-9 -- одразу до пункту, Esc закриває.
Scope {
    id: root

    property bool open: false
    property real index: 0 // куди крутимо, без обмежень: пункт -- index за модулем
    property real pos: 0 // де колесо зараз (плавно доганяє index)
    property int current: 1 // система halley
    property real uptime: 0 // секунди
    property string link: "" // назва з'єднання, яким іде інтернет ("" -- немає)
    property string launcherSeed: "" // надруковане на іншому пункті: «Запуск» підхопить
    property string calcText: "" // «Калькулятор»: вираз і журнал переживають перемикання пунктів
    property var calcLog: []
    property string previewWhat: "" // перегляд утримання: яка дія ("" -- немає)
    property real previewAmount: 0

    readonly property bool halley: Quickshell.env("XDG_CURRENT_DESKTOP") === "Halley"
    // Кольори систем -- ті самі, що в modules/halley/Orbit.qml (масив systems)
    readonly property var tints: ["#ffd27a", "#ff6a4a", "#ffb066", "#fff0c8", "#9ecbff", "#c8b4ff", "#6fe0d0", "#ff9a5a", "#ffc870", "#ff5a3a"]
    readonly property string body: halley ? Planets.pages[(current - 1) % Planets.pages.length] : Theme.pageBody
    readonly property var spec: Planets.find(body)
    property color accent: Config.accent ? Config.accent : halley ? tints[current - 1] : Theme.planet.light
    Behavior on accent {
        ColorAnimation { duration: 900; easing.type: Easing.InOutQuad }
    }

    // Усі пункти; які з них і в якому порядку -- Налаштування → Пульт (Config.pultItems)
    readonly property var allItems: [
        { id: "user", icon: "fingerprint", label: "Я", sub: () => "працюю " + root.span(root.uptime) },
        { id: "system", icon: "cpu", label: "Система", sub: () => Math.round(Machine.cpu * 100) + "%" + (Machine.temperature > 0 ? ", " + Math.round(Machine.temperature) + " °C" : "") },
        { id: "music", icon: "music", label: "Музика", sub: () => Music.player?.trackTitle || "тиша" },
        { id: "weather", icon: "cloud-sun", label: "Погода", sub: () => Weather.known ? Math.round(Weather.temperature) + "°" : "—" },
        { id: "network", icon: "wifi-high", label: "Мережа", sub: () => root.link || "немає зв'язку" },
        { id: "launcher", icon: "apps", label: "Запуск", sub: () => "відкрити будь-що" },
        { id: "palette", icon: "picker", label: "Палітра", sub: () => Config.schemeName || (Config.accent ? (root.paletteName(Config.accent) || "своя") : "колір місця") },
        { id: "timer", icon: "timer", label: "Таймер", sub: () => Chrono.timerRunning ? "лишилось " + Chrono.clock(Math.ceil(Chrono.timerLeft)) : Focus.running ? (Focus.mode === "focus" ? "фокус " : "перерва ") + Chrono.clock(Focus.left) : Chrono.watchRunning ? "секундомір " + Chrono.clock(Chrono.elapsed) : Chrono.clock(Chrono.length) },
        { id: "calculator", icon: "keyboard", label: "Калькулятор", sub: () => root.calcLog.length ? "= " + root.calcLog[0].result : "порахувати" }
    ]
    readonly property var items: {
        const chosen = (Config.pultItems ?? []).map(id => allItems.find(item => item.id === id)).filter(item => item);
        return chosen.length ? chosen : allItems;
    }
    readonly property int count: items.length

    // Палітри: один колір на весь ETEA (Config.accent); "" -- колір місця
    readonly property var palettes: [
        { name: "Марс", color: "#ff4a3a" },
        { name: "Венера", color: "#e8c27a" },
        { name: "Сонце", color: "#ffb060" },
        { name: "Туманність", color: "#e07ab8" },
        { name: "Галактика", color: "#b7a6e8" },
        { name: "Нептун", color: "#6f92d6" },
        { name: "Пульсар", color: "#8fc7e8" },
        { name: "Аврора", color: "#6fe0c0" },
        { name: "Енцелад", color: "#d2e8ff" },
        { name: "Місяць", color: "#e6e1d8" }
    ]

    // Винести пункт на екран (картка поверх усього, PultFloat) або прибрати назад
    function isPinned(id) {
        return (Config.pultPinned ?? []).some(p => p.id === id);
    }

    function pin(id) {
        if (isPinned(id))
            Config.pultPinned = Config.pultPinned.filter(p => p.id !== id);
        else
            Config.pultPinned = (Config.pultPinned ?? []).concat([{ id: id, x: 60, y: 120 + (Config.pultPinned ?? []).length * 180 }]);
    }

    // Фон halley у тон палітри: halley.rune підключає ~/.config/etea/halley-palette.rune
    // (gather без псевдоніма -- значення звідти перекривають блок background:, а без файлу
    // лишається як у halley.rune). Коли палітра вляглась -- 16 дрібних кроків від старого кольору
    // до нового, кожен -- запис файлу і `halleyctl reload`, щоб фон перетікав, а не стрибав.
    readonly property color halleyDefault: "#8fa8d8" // accent-colour у halley.rune
    property color halleyShown: halleyDefault // що зараз на фоні
    property color halleyFrom: halleyDefault
    property color halleyTo: halleyDefault
    property int halleyStep: 0
    readonly property int halleySteps: 16

    function halleyPalette() {
        if (!halley)
            return;
        halleyFrom = halleyShown;
        halleyTo = Config.accent ? Config.accent : halleyDefault;
        halleyStep = 0;
        halleyTick.restart();
    }

    function writeHalley(accent, plain) {
        const lines = ["# Пише ETEA (Пульт → Палітра). Руками не правити: перезапишеться."];
        if (plain) {
            lines.push("# Колір місця: фон halley такий, як у halley.rune.");
        } else {
            const a = Qt.color(accent), deep = Qt.color(Config.schemeBg || "#05060a");
            const hex = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
            const mix = (x, y) => x * 0.93 + y * 0.07; // тло -- ледь підфарбоване палітрою
            lines.push("background:", `  accent-colour "#${hex(a.r)}${hex(a.g)}${hex(a.b)}"`, `  colour "#${hex(mix(deep.r, a.r))}${hex(mix(deep.g, a.g))}${hex(mix(deep.b, a.b))}"`, "end");
        }
        paletteWriter.command = ["sh", "-c", 'f="$HOME/.config/etea/halley-palette.rune"; mkdir -p "${f%/*}"; [ "$(cat "$f" 2>/dev/null)" = "$1" ] && exit 0; printf "%s\n" "$1" > "$f" && halleyctl reload >/dev/null 2>&1', "-", lines.join("\n")];
        paletteWriter.running = true;
    }

    Timer {
        id: halleyTick

        interval: 70
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (paletteWriter.running)
                return; // попередній крок ще пишеться
            root.halleyStep += 1;
            const k = root.halleyStep / root.halleySteps;
            const c = Qt.rgba(root.halleyFrom.r + (root.halleyTo.r - root.halleyFrom.r) * k, root.halleyFrom.g + (root.halleyTo.g - root.halleyFrom.g) * k, root.halleyFrom.b + (root.halleyTo.b - root.halleyFrom.b) * k, 1);
            root.halleyShown = c;
            const last = root.halleyStep >= root.halleySteps;
            root.writeHalley(c, last && !Config.accent);
            if (last)
                stop();
        }
    }

    Process {
        id: paletteWriter
    }

    Timer {
        id: paletteSettle
        interval: 600
        onTriggered: root.halleyPalette()
    }

    Connections {
        target: Config

        function onAccentChanged() {
            paletteSettle.restart();
        }
    }

    // На старті -- одразу потрібний стан, без переходу
    Component.onCompleted: {
        halleyShown = Config.accent ? Config.accent : halleyDefault;
        if (halley)
            writeHalley(halleyShown, !Config.accent);
    }

    Instantiator {
        model: Config.pultPinned ?? []

        PultFloat {
            required property var modelData
            pin: modelData
            pult: root
        }
    }

    function paletteName(hex) {
        return palettes.find(p => p.color.toLowerCase() === String(hex).toLowerCase())?.name ?? "";
    }
    readonly property int selected: ((Math.round(index) % count) + count) % count

    // Шрифт з кирилицею (Poppins її не має)
    Instantiator {
        model: ["Light", "Regular", "Medium", "SemiBold"]

        FontLoader {
            required property string modelData

            source: "file://" + Quickshell.shellPath(`assets/fonts/Montserrat-${modelData}.ttf`)
        }
    }

    function toggle() {
        open = !open;
    }

    // Звуки (Налаштування → Пульт → Звуки)
    function sound(name) {
        if (Config.pultSounds)
            sounds.item?.play(name);
    }

    function silence(name) {
        sounds.item?.stop(name);
    }

    Loader {
        id: sounds
        active: Config.pultSounds
        source: "PultSounds.qml"
    }

    // «Запуск» і «Калькулятор» забирають клавіатуру собі (поле пошуку); пішли з нього -- клавіші знову колесу
    onSelectedChanged: {
        sound("tick");
        if (!["launcher", "calculator"].includes(items[selected].id))
            keys.forceActiveFocus();
    }

    function turn(steps) {
        index = Math.round(index) + steps;
    }

    // До пункту i найкоротшим шляхом по колу
    function go(i) {
        const now = ((Math.round(index) % count) + count) % count;
        let d = i - now;
        if (d > count / 2)
            d -= count;
        if (d < -count / 2)
            d += count;
        turn(d);
    }

    function span(seconds) {
        const m = Math.floor(seconds / 60) % 60, h = Math.floor(seconds / 3600);
        return h > 0 ? `${h} г ${m} хв` : `${m} хв`;
    }

    // Команди сесії: halley і Hyprland виходять і блокуються по-різному
    function session(what) {
        const commands = {
            lock: halley ? ["nebula-lock"] : ["etea-ipc", "lock", "lock"],
            logout: halley ? ["halleyctl", "quit"] : ["hyprctl", "dispatch", "hl.dsp.exit()"],
            suspend: ["systemctl", "suspend"],
            reboot: ["systemctl", "reboot"],
            poweroff: ["systemctl", "poweroff"]
        };
        open = false;
        Quickshell.execDetached(commands[what]);
    }

    function run(command) {
        open = false;
        Quickshell.execDetached(command);
    }

    onOpenChanged: {
        sound(open ? "open" : "close");
        if (open) {
            pos = Math.round(index);
            facts.running = true;
            Weather.listeners += 1;
        } else {
            Weather.listeners = Math.max(0, Weather.listeners - 1);
        }
    }

    Connections {
        target: Menus

        function onPultToggle() {
            root.toggle();
        }
    }

    IpcHandler {
        target: "pult"

        function toggle(): void {
            root.toggle();
        }
        // `etea-ipc pult go system` -- одразу до пункту
        function go(item: string): void {
            const i = root.items.findIndex(it => it.id === item);
            if (i >= 0)
                root.go(i);
            root.open = true;
        }
        // `etea-ipc pult preview poweroff 0.6` -- показати діру на цьому етапі утримання.
        // Лише малює: для скриншотів і налаштування вигляду, нічого не виконує. "" -- прибрати.
        function preview(what: string, amount: real): void {
            root.previewWhat = what;
            root.previewAmount = Math.max(0, Math.min(0.99, amount));
        }
    }

    // Аптайм і система halley одним запуском, щоразу як відкриваємо
    Process {
        id: facts

        command: ["sh", "-c", "cut -d' ' -f1 /proc/uptime; cat \"$HOME/.cache/nebula/fly-current\" 2>/dev/null || echo 1; dev=$(ip route show default 2>/dev/null | awk '{print $5; exit}'); [ -n \"$dev\" ] && nmcli -g GENERAL.CONNECTION device show \"$dev\" 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [up, sys, link] = text.trim().split("\n");
                root.link = link ?? "";
                root.uptime = Number(up) || 0;
                const n = parseInt(sys);
                if (n >= 1 && n <= 10)
                    root.current = n;
            }
        }
    }

    Timer {
        running: root.open
        repeat: true
        interval: 30000
        onTriggered: facts.running = true
    }

    PanelWindow {
        id: panel

        property real shown: root.open ? 1 : 0
        readonly property real s: height / 1440 // масштаб: макет на 1440 рядків
        // Планета: центр ліворуч за екраном, видно лише її правий край
        readonly property real big: height * 0.8
        readonly property real cx: -big * 0.6
        readonly property real cy: height * 0.47
        // Колесо: дуга, концентрична лімбу
        readonly property real wheelR: big + 150 * s
        readonly property real stepAngle: 112 * s / wheelR
        // Герої: праворуч від колеса
        readonly property real heroX: cx + wheelR + 360 * s
        readonly property real heroW: Math.min(820 * s, width * 0.62 - heroX)

        visible: shown > 0.01
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        // З розмиттям -- інше ім'я шару: halley.rune і hyprland.lua вмикають blur саме для нього
        WlrLayershell.namespace: Config.pultBlur ? "etea:pult-blur" : "etea:pult"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Behavior on shown {
            NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
        }

        onVisibleChanged: {
            if (visible)
                keys.forceActiveFocus();
        }

        // Колесо доганяє index кожен кадр: м'яко, як важкий диск
        FrameAnimation {
            running: panel.visible && Math.abs(root.pos - root.index) > 0.0005
            onTriggered: {
                const k = 1 - Math.pow(1 - 0.16, Math.min(frameTime, 0.1) / 0.016);
                root.pos += (root.index - root.pos) * k;
                if (Math.abs(root.pos - root.index) < 0.001)
                    root.pos = root.index;
            }
        }

        Item {
            id: keys

            focus: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    root.open = false;
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
                    root.turn(1);
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
                    root.turn(-1);
                else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                    root.go(event.key - Qt.Key_1);
                // Друкуєш на будь-якому пункті -- одразу в «Запуск», з тим, що надрукував
                else if (event.text && /^[^\s\d]$/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && root.items.some(item => item.id === "launcher")) {
                    root.launcherSeed += event.text;
                    root.go(root.items.findIndex(item => item.id === "launcher"));
                }
                else
                    return;
                event.accepted = true;
            }
        }

        Item {
            id: scene

            anchors.fill: parent
            opacity: panel.shown

            // Клік у порожнечу праворуч закриває
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => {
                    if (mouse.x > panel.width * 0.66)
                        root.open = false;
                }
                onWheel: wheel => root.turn(wheel.angleDelta.y > 0 ? -1 : 1)
            }

            // Планета (дзеркально: у planet.frag сонце ліворуч, а нам треба освітлений правий край)
            ShaderEffect {
                id: planet

                readonly property real side: panel.big * 4 // корона Сонця сягає далеко, край квадрата не має бути видно
                width: side
                height: side
                x: panel.cx - side / 2
                y: panel.cy - side / 2
                transform: Scale { origin.x: planet.side / 2; xScale: -1 }

                property vector2d resolution: Qt.vector2d(width, height)
                property vector2d centre: Qt.vector2d(width / 2, height / 2)
                property real radius: panel.big
                property real spin: 0
                property real sunLat: 0.15
                property real tilt: root.spec.tilt ?? 0
                property real hasRing: 0
                property real hasClouds: root.spec.clouds ? 1 : 0
                property real mode: 2
                property real drift: 0
                property color rim: root.accent
                property var surface: root.spec.texture ? surfaceImage : ringImage
                property var cloudMap: cloudImage
                property var ringMap: ringImage
                property real kind: root.spec.kind ?? 0

                fragmentShader: Qt.resolvedUrl("../../shaders/planet.frag.qsb")

                NumberAnimation on spin {
                    running: panel.visible
                    from: 0
                    to: Math.PI * 2
                    duration: 900000
                    loops: Animation.Infinite
                }
            }

            // Ніч усередині планети: світиться лише край
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: panel.cx
                        centerY: panel.cy
                        centerRadius: panel.big
                        focalX: panel.cx
                        focalY: panel.cy
                        GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.5) }
                        GradientStop { position: 0.9; color: Qt.rgba(0, 0, 0, 0.18) }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
                    }
                    PathAngleArc {
                        centerX: panel.cx
                        centerY: panel.cy
                        radiusX: panel.big + 1
                        radiusY: panel.big + 1
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }

            // Темрява зліва, що сходить нанівець праворуч; планету лише притінює
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    // Наскільки темно -- Налаштування → Пульт (Config.pultShade)
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.2 * Config.pultShade) }
                    GradientStop { position: 0.15; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.45 * Config.pultShade) }
                    GradientStop { position: 0.3; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.97 * Config.pultShade) }
                    GradientStop { position: 0.55; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.95 * Config.pultShade) }
                    GradientStop { position: 0.72; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.7 * Config.pultShade) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.45 * Config.pultShade) }
                }
            }

            // Сяйво атмосфери навколо лімба
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: panel.cx
                        centerY: panel.cy
                        centerRadius: panel.big * 1.25 // лімб на 0.8
                        focalX: panel.cx
                        focalY: panel.cy
                        GradientStop { position: 0.72; color: "transparent" }
                        GradientStop { position: 0.792; color: Qt.alpha(root.accent, 0.3) }
                        GradientStop { position: 0.802; color: Qt.alpha(root.accent, 0.7) }
                        GradientStop { position: 0.83; color: Qt.alpha(root.accent, 0.22) }
                        GradientStop { position: 0.92; color: Qt.alpha(root.accent, 0.05) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                    startX: 0
                    startY: 0
                    PathLine { x: panel.width * 0.6; y: 0 }
                    PathLine { x: panel.width * 0.6; y: panel.height }
                    PathLine { x: 0; y: panel.height }
                    PathLine { x: 0; y: 0 }
                }
            }

            Image {
                id: surfaceImage
                visible: false
                mipmap: true
                source: root.spec.texture ? "file://" + Quickshell.shellPath("assets/planets/" + root.spec.texture) : ""
            }

            Image {
                id: ringImage
                visible: false
                source: "file://" + Quickshell.shellPath("assets/planets/2k_saturn_ring_alpha.png")
            }

            Image {
                id: cloudImage
                visible: false
                mipmap: true
                source: "file://" + Quickshell.shellPath("assets/planets/2k_earth_clouds.jpg")
            }

            // Обрій унизу: гребінь гір і колір місця над ним
            Canvas {
                id: horizon

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 200 * panel.s
                property color tint: root.accent
                property color ground: Theme.bg
                onTintChanged: requestPaint()
                onGroundChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d");
                    g.reset();
                    const w = width, h = height, reach = w * 0.72;
                    const ridge = x => h * 0.62 - Math.sin(x * 0.004) * h * 0.08 - Math.sin(x * 0.011 + 1.3) * h * 0.05 - Math.sin(x * 0.037) * h * 0.02 + Math.max(0, x - reach * 0.6) / reach * h * 0.5;
                    const glow = g.createLinearGradient(0, 0, 0, h);
                    glow.addColorStop(0, "transparent");
                    glow.addColorStop(0.6, Qt.alpha(tint, 0.22));
                    glow.addColorStop(1, Qt.alpha(tint, 0.05));
                    g.fillStyle = glow;
                    g.fillRect(0, 0, reach, h);
                    g.beginPath();
                    g.moveTo(0, h);
                    for (let x = 0; x <= reach; x += 6)
                        g.lineTo(x, ridge(x));
                    g.lineTo(reach, h);
                    g.closePath();
                    g.fillStyle = ground;
                    g.fill();
                    g.strokeStyle = Qt.alpha(tint, 0.5);
                    g.lineWidth = 1.5;
                    g.beginPath();
                    for (let x = 0; x <= reach; x += 6)
                        x === 0 ? g.moveTo(x, ridge(x)) : g.lineTo(x, ridge(x));
                    g.stroke();
                    // Обрій тане праворуч
                    g.globalCompositeOperation = "destination-out";
                    const fade = g.createLinearGradient(reach * 0.55, 0, reach, 0);
                    fade.addColorStop(0, "transparent");
                    fade.addColorStop(1, "black");
                    g.fillStyle = fade;
                    g.fillRect(reach * 0.55, 0, reach * 0.45 + 2, h);
                }
            }

            // Колесо
            Repeater {
                model: root.count * 2 + 1 // видимі місця навколо вершини дуги

                Item {
                    id: slot

                    required property int index
                    readonly property int offset: index - root.count // -count..count
                    readonly property int step: Math.round(root.pos) + offset
                    readonly property int item: ((step % root.count) + root.count) % root.count
                    readonly property real rel: step - root.pos
                    readonly property real angle: rel * panel.stepAngle
                    readonly property real near: Math.max(0, 1 - Math.abs(rel) / (root.count / 2 + 0.3)) // кожен пункт видно лише раз
                    readonly property bool chosen: item === root.selected && Math.abs(rel) < 0.5
                    readonly property var entry: root.items[item]

                    visible: near > 0.01 && Math.abs(angle) < 1.3
                    x: panel.cx + panel.wheelR * Math.cos(angle)
                    y: panel.cy + panel.wheelR * Math.sin(angle) - height / 2
                    width: row.width
                    height: row.height
                    opacity: Math.pow(near, 1.2)

                    Row {
                        id: row

                        spacing: 16 * panel.s
                        scale: 0.82 + 0.18 * Math.max(0, 1 - Math.abs(slot.rel))
                        transformOrigin: Item.Left

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: slot.entry.icon
                            size: Math.round(26 * panel.s)
                            tint: slot.chosen ? Theme.text : Qt.alpha(Theme.text, 0.7)
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: slot.entry.label
                                color: Theme.text
                                font.family: "Montserrat"
                                font.weight: slot.chosen ? Font.DemiBold : Font.Normal
                                font.pixelSize: Math.round(25 * panel.s)
                            }

                            Text {
                                width: Math.min(implicitWidth, 260 * panel.s)
                                elide: Text.ElideRight
                                text: slot.entry.sub()
                                color: Qt.alpha(Theme.text, slot.chosen ? 0.75 : 0.5)
                                font.family: "Montserrat"
                                font.pixelSize: Math.round(17 * panel.s)
                            }
                        }
                    }

                    // Вибраний пункт позначає іскра біля значка
                    Spark {
                        x: -26 * panel.s
                        anchors.verticalCenter: row.verticalCenter
                        size: 12 * panel.s
                        color: root.accent
                        opacity: Math.max(0, 1 - Math.abs(slot.rel) * 2)
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -10 * panel.s
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.turn(slot.step - Math.round(root.index))
                    }
                }
            }

            // Герої: кожен пункт -- свій, вибраний проступає, решта гасне
            Repeater {
                model: root.items

                Loader {
                    id: hero

                    required property var modelData
                    required property int index
                    readonly property bool on: root.selected === index
                    property real shown: on && root.open ? 1 : 0

                    x: panel.heroX
                    y: 0
                    width: panel.heroW
                    height: panel.height
                    active: shown > 0.01
                    opacity: shown
                    enabled: on

                    Behavior on shown {
                        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                    }

                    transform: Translate { y: (1 - hero.shown) * (hero.on ? 24 : -24) * panel.s }

                    sourceComponent: ({ user: userHero, system: systemHero, music: musicHero, weather: weatherHero, timer: timerHero, launcher: launcherHero, calculator: calcHero, network: networkHero, palette: paletteHero })[modelData.id] ?? soonHero
                    onLoaded: item.entry = modelData
                }
            }
        }

        Component {
            id: userHero
            PultUser { pult: root; s: panel.s }
        }

        Component {
            id: systemHero
            PultSystem { pult: root; s: panel.s }
        }

        Component {
            id: musicHero
            PultMusic { pult: root; s: panel.s }
        }

        Component {
            id: weatherHero
            PultWeather { pult: root; s: panel.s }
        }

        Component {
            id: timerHero
            PultTimer { pult: root; s: panel.s }
        }

        Component {
            id: launcherHero
            PultLauncher { pult: root; s: panel.s }
        }

        Component {
            id: calcHero
            PultCalc { pult: root; s: panel.s }
        }

        Component {
            id: networkHero
            PultNetwork { pult: root; s: panel.s }
        }

        Component {
            id: paletteHero
            PultPalette { pult: root; s: panel.s }
        }

        Component {
            id: soonHero
            PultSoon { pult: root; s: panel.s }
        }
    }
}
