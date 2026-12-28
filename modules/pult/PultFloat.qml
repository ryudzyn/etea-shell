import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.modules.bar
import qs.services

// Пункт Пульта, винесений на екран: маленька картка поверх усього (шар Overlay), її можна
// тягнути. Що і де -- Config.pultPinned [{ id, x, y }]; × прибирає. Поки що таймер і музика.
PanelWindow {
    id: root

    required property var pin // { id, x, y }
    required property var pult

    readonly property real s: (screen?.height ?? 1440) / 1440
    readonly property var player: Music.player
    // Музика на екрані тягне за собою і текст пісні (як код, LyricsCode) -- коли він є
    readonly property bool words: pin.id === "music" && Lyrics.lookup === "found"

    Component.onCompleted: {
        if (pin.id === "music")
            Lyrics.join();
    }
    Component.onDestruction: {
        if (pin.id === "music")
            Lyrics.leave();
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "etea:pult-float"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Поки тягнемо, вікно на весь екран: тоді координати миші -- екранні, а не відносно
    // картки, що сама їде (інакше зсув накопичується і картка вилітає за край)
    anchors {
        top: true
        left: true
        right: drag.active
        bottom: drag.active
    }
    margins {
        left: drag.active ? 0 : Math.round(drag.x)
        top: drag.active ? 0 : Math.round(drag.y)
    }
    implicitWidth: card.width
    implicitHeight: card.height

    QtObject {
        id: drag
        property bool active: false
        property real x: Math.max(0, Math.min((root.screen?.width ?? 2560) - card.width, root.pin.x ?? 60))
        property real y: Math.max(0, Math.min((root.screen?.height ?? 1440) - card.height, root.pin.y ?? 120))
        property point grab // де в картці взялись
    }

    function save() {
        Config.pultPinned = (Config.pultPinned ?? []).map(p => p.id === root.pin.id ? { id: p.id, x: Math.round(drag.x), y: Math.round(drag.y) } : p);
    }

    function unpin() {
        Config.pultPinned = (Config.pultPinned ?? []).filter(p => p.id !== root.pin.id);
    }

    Rectangle {
        id: card

        x: drag.active ? drag.x : 0
        y: drag.active ? drag.y : 0

        width: (root.pin.id === "music" ? 420 : 300) * root.s
        height: (root.pin.id === "music" ? (root.words ? 280 : 120) : 150) * root.s
        Behavior on height {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
        radius: 22 * root.s
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.9)
        border.width: 1
        border.color: Qt.alpha(root.pult.accent, 0.55)

        // Тягнути за будь-яке порожнє місце
        MouseArea {
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => {
                drag.grab = Qt.point(mouse.x, mouse.y);
                drag.active = true;
            }
            onPositionChanged: mouse => {
                if (!drag.active)
                    return;
                // mouse -- у координатах картки; картка стоїть на drag.x/y у вікні на весь екран
                const sx = card.x + mouse.x, sy = card.y + mouse.y;
                drag.x = Math.max(0, Math.min(root.width - card.width, sx - drag.grab.x));
                drag.y = Math.max(0, Math.min(root.height - card.height, sy - drag.grab.y));
            }
            onReleased: {
                drag.active = false;
                root.save();
            }
        }

        Text {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 14 * root.s
            anchors.topMargin: 8 * root.s
            text: "×"
            color: Qt.alpha(Theme.text, closeArea.containsMouse ? 1 : 0.45)
            font.family: "Montserrat"
            font.pixelSize: Math.round(22 * root.s)

            MouseArea {
                id: closeArea
                anchors.fill: parent
                anchors.margins: -8 * root.s
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.unpin()
            }
        }

        // ── Таймер ── (що йде: помодоро, секундомір чи таймер)
        Item {
            id: clock

            anchors.fill: parent
            visible: root.pin.id === "timer"

            readonly property string mode: Focus.running ? "focus" : Chrono.watchRunning || (!Chrono.timerRunning && Chrono.elapsed > 0) ? "watch" : "timer"
            readonly property string digits: mode === "focus" ? Chrono.clock(Focus.left) : mode === "watch" ? Chrono.clock(Chrono.elapsed) : Chrono.clock(Math.ceil(Chrono.timerLeft - 0.001))
            readonly property real done: mode === "focus" ? Focus.done : mode === "watch" ? (Chrono.elapsed % 60) / 60 : Chrono.timerDone
            readonly property bool going: mode === "focus" ? Focus.running : mode === "watch" ? Chrono.watchRunning : Chrono.timerRunning
            readonly property string what: mode === "focus" ? (Focus.mode === "focus" ? "фокус" : "перерва") : mode === "watch" ? "секундомір" : "таймер"

            Text {
                x: 22 * root.s
                y: 14 * root.s
                text: clock.what
                color: root.pult.accent
                font.family: "Montserrat"
                font.pixelSize: Math.round(14 * root.s)
                font.letterSpacing: 1
            }

            GradientText {
                x: 20 * root.s
                y: 34 * root.s
                text: clock.digits
                tint: root.pult.accent
                font.pixelSize: Math.round(56 * root.s)
            }

            Rectangle {
                x: 22 * root.s
                y: parent.height - 22 * root.s
                width: parent.width - 44 * root.s
                height: 2
                color: Qt.alpha(Theme.text, 0.12)

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, clock.done))
                    height: 2
                    color: root.pult.accent

                    Spark {
                        x: parent.width - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        size: 14 * root.s
                        glow: 1
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 22 * root.s
                y: 50 * root.s
                width: 52 * root.s
                height: width
                radius: width / 2
                color: Theme.text

                Icon {
                    anchors.centerIn: parent
                    name: clock.going ? "pause" : "play"
                    size: Math.round(24 * root.s)
                    tint: "#050505"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: clock.mode === "focus" ? Focus.toggle() : clock.mode === "watch" ? Chrono.toggleWatch() : Chrono.toggleTimer()
                }
            }
        }

        // ── Музика ──
        Item {
            anchors.fill: parent
            visible: root.pin.id === "music"

            // Текст пісні, що друкується як код -- під обкладинкою й кнопками
            LyricsCode {
                x: 22 * root.s
                y: 118 * root.s
                width: parent.width - 44 * root.s
                height: parent.height - y - 14 * root.s
                visible: root.words && height > 40 * root.s
                s: root.s * 0.9
                accent: root.pult.accent
            }

            // Обкладинка кулею
            Item {
                id: art
                x: 16 * root.s
                y: 16 * root.s // угорі: під картою ще може бути текст пісні
                width: 88 * root.s
                height: width

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.darker(root.pult.accent, 2)
                }

                Image {
                    id: cover
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: root.player?.trackArtUrl ?? ""
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    id: round
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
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
            }

            Column {
                x: art.x + art.width + 16 * root.s
                y: 20 * root.s
                width: parent.width - x - 40 * root.s
                spacing: 2 * root.s

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.player?.trackTitle || "Тиша"
                    color: Theme.text
                    font.family: "Montserrat"
                    font.weight: Font.DemiBold
                    font.pixelSize: Math.round(19 * root.s)
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.player?.trackArtist ?? ""
                    color: Qt.alpha(Theme.text, 0.6)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(14 * root.s)
                }

                Row {
                    topPadding: 8 * root.s
                    spacing: 18 * root.s
                    enabled: root.player !== null

                    Repeater {
                        model: [{ icon: "skip-back", act: "previous" }, { icon: root.player?.isPlaying ? "pause" : "play", act: "togglePlaying" }, { icon: "skip-forward", act: "next" }]

                        Icon {
                            required property var modelData
                            name: modelData.icon
                            size: Math.round(24 * root.s)
                            tint: Theme.text

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -8 * root.s
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.player[parent.modelData.act]()
                            }
                        }
                    }
                }
            }
        }
    }
}
