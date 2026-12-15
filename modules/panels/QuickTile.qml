import QtQuick
import QtQuick.Layouts
import qs.config
import qs.modules.bar
import qs.modules.pult

// A quick setting. When it's on, its star lights up and the tile fills with colour.
Item {
    id: root

    property string icon: ""
    property string label: ""
    property string detail: ""
    property bool on: false
    property bool available: true
    property color tint: Theme.windowLit

    signal toggled()

    Layout.fillWidth: true
    implicitHeight: 84
    opacity: available ? 1 : 0.4
    scale: pointer.pressed ? 0.94 : 1

    Behavior on scale {
        NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.expressive }
    }

    Entrance {
        item: root
    }

    // Мова Пульта: заокруглене скло; увімкнена -- залита кольором місця згори вниз
    Rectangle {
        anchors.fill: parent
        radius: 16
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.tint, root.on ? 0.32 : pointer.containsMouse ? 0.1 : 0.05) }
            GradientStop { position: 1; color: Qt.alpha(root.tint, root.on ? 0.14 : pointer.containsMouse ? 0.06 : 0.025) }
        }
        border.width: 1
        border.color: Qt.alpha(root.tint, root.on ? 0.6 : 0.12)
    }

    Spark {
        visible: root.on
        x: parent.width - width - 10
        y: 10
        size: 12
        color: root.tint
        glow: 0.9
    }

    StarRipple {
        id: ripple
    }

    Item {
        x: 14
        y: 12
        width: 30
        height: 30

        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 22
        }
    }

    Column {
        x: 14
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        width: parent.width - 28

        Text {
            width: parent.width
            text: root.label
            elide: Text.ElideRight
            color: Theme.text
            font.family: "Montserrat"
            font.pixelSize: 13
            font.weight: Font.Medium
        }

        Text {
            visible: text !== ""
            width: parent.width
            text: root.detail
            elide: Text.ElideRight
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: 11
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        enabled: root.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            ripple.burst(mouse.x, mouse.y);
            root.toggled();
        }
    }
}
