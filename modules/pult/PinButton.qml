import QtQuick
import qs.config

// «На екран»: винести пункт Пульта карткою поверх усього (PultFloat), ще раз -- прибрати.
Rectangle {
    id: root

    required property var pult
    required property real s
    required property string item

    readonly property bool on: pult.isPinned(item)

    width: label.width + 50 * s
    height: 34 * s
    radius: height / 2
    color: on ? Qt.alpha(pult.accent, 0.2) : Qt.alpha(Theme.text, area.containsMouse ? 0.1 : 0.03)
    border.width: 1
    border.color: on ? pult.accent : Qt.alpha(Theme.text, 0.18)

    Spark {
        x: 14 * root.s
        anchors.verticalCenter: parent.verticalCenter
        size: 12 * root.s
        color: root.on ? root.pult.accent : Theme.text
    }

    Text {
        id: label
        x: 34 * root.s
        anchors.verticalCenter: parent.verticalCenter
        text: root.on ? "на екрані" : "на екран"
        color: Theme.text
        font.family: "Montserrat"
        font.pixelSize: Math.round(14 * root.s)
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.pult.sound("click");
            root.pult.pin(root.item);
        }
    }
}
