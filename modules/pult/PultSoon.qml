import QtQuick
import qs.modules.bar
import qs.config

// Пункт, чий герой ще в дорозі: заголовок і чесне «незабаром».
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    Column {
        y: root.height * 0.36
        spacing: 18 * root.s

        Icon {
            name: root.entry?.icon ?? ""
            size: Math.round(64 * root.s)
            tint: root.pult.accent
        }

        GradientText {
            text: root.entry?.label ?? ""
            tint: root.pult.accent
            font.pixelSize: Math.round(84 * root.s)
        }

        Text {
            text: "Цей герой ще летить сюди."
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(20 * root.s)
        }
    }
}
