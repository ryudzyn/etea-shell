import QtQuick
import qs.config

// A quiet card for the logbook: rounded glass, in the Pult's language.
Rectangle {
    radius: 16
    color: Qt.alpha(Theme.windowLit, 0.05)
    border.width: 1
    border.color: Qt.alpha(Theme.windowLit, 0.14)
}
