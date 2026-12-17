import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.modules.bar
import qs.modules.stage
import qs.services

// A side panel, opened like the bar menus: the card unfolds through a star from its top
// corner, and folds back into it when it closes.
Scope {
    id: root

    required property string side // "left" or "right"
    required property bool open
    property color tint: Theme.windowLit
    property Component content

    signal closeRequested()

    PanelWindow {
        id: window

        property real reveal: 0
        // Room around the card for the stars and ink that spill past its edge
        readonly property int room: 16

        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: root.open || reveal > 0
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: Theme.panelWidth + Theme.barSide + room
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: `etea:panel-${root.side}`
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        margins.top: Theme.barOnTop ? Theme.barReserve + 6 : 6
        margins.bottom: Theme.barOnTop ? 0 : Theme.barReserve

        anchors {
            top: true
            bottom: true
            left: root.side === "left"
            right: root.side === "right"
        }

        mask: Region {
            item: card
        }

        HyprlandFocusGrab {
            windows: [window]
            active: root.open
            onCleared: root.closeRequested()
        }

        NumberAnimation {
            id: unfold

            target: window
            property: "reveal"
            to: 1
            duration: Theme.cardOpen
            easing.type: Easing.OutCubic
        }

        // Closing is the same star, folding back into the corner
        NumberAnimation {
            id: fold

            target: window
            property: "reveal"
            to: 0
            // The star covers the whole card for a while, so it has to start shrinking right away
            duration: Theme.cardOpen * 0.8
            easing.type: Easing.OutQuad
        }

        Connections {
            target: root

            function onOpenChanged() {
                (root.open ? fold : unfold).stop();
                (root.open ? unfold : fold).restart();
            }
        }

        Item {
            id: card

            x: root.side === "left" ? Theme.barSide : window.room
            y: 8
            width: Theme.panelWidth
            height: parent.height - y - 14
            layer.enabled: window.reveal < 1
            layer.effect: StarMask {
                center: Qt.point(root.side === "left" ? 0 : card.width, Theme.barOnTop ? 0 : card.height)
                reach: fullReach * window.reveal
                shine: (1 - window.reveal) * 0.9
                tint: root.tint
            }

            // Темне скло в мові Пульта (за ним розмиття: правило шару etea:panel-* у halley.rune
            // і hyprland.lua) і сяючий хвилястий край з іскрами з того боку, що дивиться в екран
            Rectangle {
                anchors.fill: parent
                radius: 22
                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.88) // фон гами
                border.width: 1
                border.color: Qt.alpha(root.tint, 0.16)
            }

            ShaderEffect {
                id: edge

                property real time: 0
                property vector2d resolution: Qt.vector2d(width, height)
                property color tint: root.tint
                property color second: Theme.second

                x: root.side === "right" ? -width / 2 : card.width - width / 2
                y: 18
                width: 40
                height: card.height - 36
                fragmentShader: Qt.resolvedUrl("../../shaders/pult-edge.frag.qsb")

                FrameAnimation {
                    running: window.visible
                    onTriggered: edge.time += frameTime
                }
            }

            // The clipping edge sits a little outside the content, so the stars and ink
            // around the cards inside have room and don't get sliced off
            Flickable {
                id: scroller

                readonly property int room: 14

                x: 22 - room
                y: 24 - room
                width: parent.width - 44 + room * 2
                height: parent.height - 48 + room * 2
                contentHeight: (page.item?.implicitHeight ?? 0) + room * 2
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                focus: true
                Keys.onEscapePressed: root.closeRequested()

                Loader {
                    id: page

                    x: scroller.room
                    y: scroller.room
                    width: scroller.width - scroller.room * 2
                    active: window.visible
                    sourceComponent: root.content
                }
            }
        }
    }
}
