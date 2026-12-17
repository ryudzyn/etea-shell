import QtQuick
import QtQuick.Effects
import qs.config

// Великий заголовок градієнтом: згори біле, донизу -- колір місця.
Item {
    id: root

    property alias text: label.text
    property alias font: label.font
    property alias horizontalAlignment: label.horizontalAlignment
    property alias lineHeight: label.lineHeight
    property real maxWidth: 0
    property color glare: Theme.text
    property color tint: "#ff6a4a"

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    width: maxWidth > 0 ? Math.min(implicitWidth, maxWidth) : implicitWidth
    height: label.height

    Text {
        id: label

        width: root.width
        visible: false
        layer.enabled: true
        color: "white"
        elide: Text.ElideRight
        font.family: "Montserrat"
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: paint

        anchors.fill: label
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop { position: 0.25; color: root.glare }
            GradientStop { position: 1.0; color: root.tint }
        }
    }

    MultiEffect {
        anchors.fill: label
        source: paint
        maskEnabled: true
        maskSource: label
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
