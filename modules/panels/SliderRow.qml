import QtQuick
import QtQuick.Layouts
import qs.config
import qs.modules.bar
import qs.modules.bar.menus
import qs.modules.pult

// An icon, a thick track and the value beside it.
RowLayout {
    id: root

    property string icon: ""
    property real value: 0
    property real maximum: 1
    property color tint: Theme.windowLit

    signal moved(real value)
    signal iconPressed()

    spacing: 12
    Layout.fillWidth: true

    Icon {
        name: root.icon
        size: 22

        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            onPressed: root.iconPressed()
        }
    }

    // Мова Пульта: тонка лінія, заповнена кольором місця, і іскра-ручка
    Item {
        id: track

        Layout.fillWidth: true
        Layout.preferredHeight: 26

        readonly property real part: Math.max(0, Math.min(1, root.value / root.maximum))

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 2
            radius: 1
            color: Qt.alpha(Theme.text, 0.14)

            Rectangle {
                width: parent.width * track.part
                height: 2
                radius: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(root.tint, 0.3) }
                    GradientStop { position: 1; color: root.tint }
                }
            }
        }

        Spark {
            x: track.width * track.part - width / 2
            anchors.verticalCenter: parent.verticalCenter
            size: drag.pressed ? 24 : 20
            glow: 0.9
        }

        MouseArea {
            id: drag

            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            function set(x) {
                root.moved(Math.max(0, Math.min(1, x / track.width)) * root.maximum);
            }
            onPressed: mouse => set(mouse.x - 6)
            onPositionChanged: mouse => set(mouse.x - 6)
            onWheel: wheel => root.moved(Math.max(0, Math.min(root.maximum, root.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05) * root.maximum)))
        }
    }

    Text {
        Layout.preferredWidth: 34
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100)
        color: Theme.text
        font.family: "Montserrat"
        font.pixelSize: 13
        font.weight: Font.Medium
    }
}
