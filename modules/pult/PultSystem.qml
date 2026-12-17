import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.config

// «Система»: процесор -- зоря, ядра кружляють навколо неї (чим зайнятіше ядро, тим
// швидше й яскравіше), велике число навантаження, тонкі лінії пам'яті й диска з іскрою
// на кінці, і хто зараз їсть процесор.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property real time: 0
    property real disk: 0
    property var hogs: [] // { name, cpu }
    property var angles: [] // кут кожного ядра на орбіті

    FrameAnimation {
        running: true
        onTriggered: {
            const dt = Math.min(frameTime, 0.1);
            root.time += dt;
            const cores = Machine.cores;
            const next = [];
            for (let i = 0; i < cores.length; i++)
                next.push((root.angles[i] ?? i * 2.39996) + dt * (0.12 + cores[i] * 1.6) / (1 + (i % 4) * 0.35));
            root.angles = next;
        }
    }

    Process {
        id: reader

        running: true
        command: ["sh", "-c", "df --output=pcent / | tail -1; echo @; ps -eo comm=,%cpu= --sort=-%cpu | head -5"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [diskPart, psPart] = text.split("@\n");
                root.disk = (parseInt(diskPart) || 0) / 100;
                root.hogs = (psPart ?? "").trim().split("\n").filter(l => l.trim()).map(l => {
                    const parts = l.trim().split(/\s+/);
                    // ".halley-wrapped" -- обгортка nix, людям цікаве ім'я всередині
                    const name = parts.slice(0, -1).join(" ").replace(/^\./, "").replace(/-wrap[a-z]*$/, "");
                    return { name: name, cpu: Number(parts[parts.length - 1]) || 0 };
                });
            }
        }
    }

    Timer {
        running: true
        repeat: true
        interval: 3000
        onTriggered: reader.running = true
    }

    // Зоря-процесор з орбітами ядер
    Item {
        id: star

        readonly property real r: 105 * root.s
        width: r * 6
        height: r * 3.6
        x: -40 * root.s
        y: root.height * 0.08

        Canvas {
            anchors.fill: parent
            onPaint: {
                const g = getContext("2d");
                g.reset();
                g.strokeStyle = Qt.alpha(Theme.text, 0.12);
                g.lineWidth = 1;
                for (let k = 0; k < 4; k++) {
                    const rx = star.r * (1.5 + k * 0.42), ry = rx * 0.32;
                    g.beginPath();
                    g.ellipse(width / 2 - rx, height / 2 - ry, rx * 2, ry * 2);
                    g.stroke();
                }
            }
        }

        // Ядра за зорею (верхня половина орбіти)
        Repeater {
            model: Machine.cores.length

            Rectangle {
                required property int index
                readonly property real a: root.angles[index] ?? 0
                readonly property real rx: star.r * (1.5 + (index % 4) * 0.42)
                readonly property real load: Machine.cores[index] ?? 0
                z: Math.sin(a) < 0 ? -1 : 2
                width: (5 + load * 7) * root.s
                height: width
                radius: width / 2
                x: star.width / 2 + Math.cos(a) * rx - width / 2
                y: star.height / 2 + Math.sin(a) * rx * 0.32 - height / 2
                color: Qt.tint(root.pult.accent, Qt.alpha(Theme.text, 0.3 + load * 0.7))
                opacity: (0.35 + load * 0.65) * (Math.sin(a) < 0 ? 0.6 : 1)
            }
        }

        ShaderEffect {
            z: 1
            readonly property real side: star.r * 7 // з короною: край квадрата не має бути видно
            width: side
            height: side
            x: star.width / 2 - side / 2
            y: star.height / 2 - side / 2
            // Що більше навантаження, то більша й гарячіша зоря
            scale: 0.85 + Machine.cpu * 0.3

            Behavior on scale {
                NumberAnimation { duration: 1500; easing.type: Easing.OutCubic }
            }

            property vector2d resolution: Qt.vector2d(width, height)
            property vector2d centre: Qt.vector2d(width / 2, height / 2)
            property real radius: star.r
            property real spin: root.time * 0.05
            property real sunLat: 0
            property real tilt: 0.1
            property real hasRing: 0
            property real hasClouds: 0
            property real mode: 2
            property real drift: 0
            property color rim: root.pult.accent
            property var surface: dummy
            property var cloudMap: dummy
            property var ringMap: dummy
            property real kind: 1

            fragmentShader: Qt.resolvedUrl("../../shaders/planet.frag.qsb")
        }

        Image {
            id: dummy
            visible: false
            source: "file://" + Quickshell.shellPath("assets/planets/2k_saturn_ring_alpha.png")
        }
    }

    Row {
        id: headline

        anchors.top: star.bottom
        anchors.topMargin: 10 * root.s
        spacing: 22 * root.s

        GradientText {
            text: Math.round(Machine.cpu * 100) + "%"
            tint: root.pult.accent
            font.pixelSize: Math.round(118 * root.s)
        }

        Column {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 26 * root.s

            Text {
                text: "Процесор"
                color: Theme.text
                font.family: "Montserrat"
                font.weight: Font.Medium
                font.pixelSize: Math.round(24 * root.s)
            }

            Text {
                text: Machine.cores.length + " ядер" + (Machine.temperature > 0 ? " · " + Math.round(Machine.temperature) + " °C" : "")
                color: Qt.alpha(Theme.text, 0.55)
                font.family: "Montserrat"
                font.pixelSize: Math.round(18 * root.s)
            }
        }
    }

    Column {
        id: meters

        anchors.top: headline.bottom
        anchors.topMargin: 26 * root.s
        width: Math.min(root.width, 640 * root.s)
        spacing: 22 * root.s

        Meter { label: "Пам'ять"; value: Machine.memory }
        Meter { label: "Диск"; value: root.disk }
        Meter { label: "Мережа"; value: -1; note: "↓ " + Machine.rate(Machine.download) + "   ↑ " + Machine.rate(Machine.upload) }
    }

    Text {
        id: topTitle

        anchors.top: meters.bottom
        anchors.topMargin: 40 * root.s
        text: "Найзайнятіші"
        color: Qt.alpha(Theme.text, 0.5)
        font.family: "Montserrat"
        font.pixelSize: Math.round(16 * root.s)
        font.letterSpacing: 1
    }

    Column {
        anchors.top: topTitle.bottom
        anchors.topMargin: 12 * root.s
        width: meters.width
        spacing: 10 * root.s

        Repeater {
            model: root.hogs

            Item {
                required property var modelData
                width: parent.width
                height: 26 * root.s

                Text {
                    width: parent.width * 0.4
                    elide: Text.ElideRight
                    text: modelData.name
                    color: Theme.text
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(17 * root.s)
                }

                Rectangle {
                    x: parent.width * 0.42
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * 0.46
                    height: 2
                    color: Qt.alpha(Theme.text, 0.1)

                    Rectangle {
                        width: parent.width * Math.min(1, modelData.cpu / 100 / Math.max(1, Machine.cores.length) * 4)
                        height: parent.height
                        color: root.pult.accent
                    }
                }

                Text {
                    anchors.right: parent.right
                    text: modelData.cpu.toFixed(1) + "%"
                    color: Qt.alpha(Theme.text, 0.6)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }
            }
        }
    }

    // Тонка лінія з іскрою на кінці; value < 0 -- лише підпис
    component Meter: Item {
        id: meter

        required property string label
        required property real value
        property string note: Math.round(value * 100) + "%"

        width: meters.width
        height: 44 * root.s

        Text {
            text: meter.label
            color: Theme.text
            font.family: "Montserrat"
            font.pixelSize: Math.round(19 * root.s)
        }

        Text {
            anchors.right: parent.right
            text: meter.note
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(17 * root.s)
        }

        Rectangle {
            visible: meter.value >= 0
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            color: Qt.alpha(Theme.text, 0.1)

            Rectangle {
                id: fill
                width: parent.width * Math.max(0, Math.min(1, meter.value))
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(root.pult.accent, 0.2) }
                    GradientStop { position: 1; color: root.pult.accent }
                }

                Behavior on width {
                    NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
                }
            }

            Spark {
                x: fill.width - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: 16 * root.s
                glow: 0.8
            }
        }
    }
}
