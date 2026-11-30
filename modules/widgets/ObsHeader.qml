import QtQuick
import Quickshell.Hyprland
import qs.config

// Заголовок віджета: дрібний розріджений підпис над тонкою лінією. У "Пейзажах" лінія й
// дрібниці навколо -- у стилі світу (Theme.skin, див. SkinCard).
Column {
    id: root

    property string text: ""
    property real sky: 1080
    // Позивний світу над заголовком (сол марсохода) і мітка сектора -- лише там, де віджет
    // каже, де ти є: годинник і довідка про планету
    property bool badge: false

    readonly property string skin: Theme.skin
    readonly property color accent: Theme.link
    readonly property int page: Hyprland.focusedWorkspace?.id ?? 1

    // Сол Curiosity: від посадки 2012-08-06 05:17:57 UTC, марсіанська доба 88 775.244 с
    property int sol: 0
    function updateSol() {
        sol = Math.floor((Date.now() - Date.UTC(2012, 7, 6, 5, 17, 57)) / 88775244);
    }
    Component.onCompleted: updateSol()
    Timer {
        interval: 600000
        running: root.badge && root.skin === "rover"
        repeat: true
        onTriggered: root.updateSol()
    }

    width: parent.width
    spacing: sky * 0.006

    Text {
        visible: root.badge && root.skin === "rover" && Theme.pageBody === "mars"
        text: "SOL " + root.sol + " · ROVER LINK OK"
        color: root.accent
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0102
        font.letterSpacing: root.sky * 0.0018
    }

    Item {
        width: parent.width
        height: title.implicitHeight

        Row {
            spacing: root.sky * 0.006

            Text {
                visible: root.skin === "sun"
                text: "☉"
                color: root.accent
                font.family: Theme.font
                font.pixelSize: root.sky * 0.011
            }

            Text {
                id: title
                text: root.text
                color: Qt.alpha(Theme.skyInk, 0.62)
                font.family: Theme.font
                font.pixelSize: root.sky * 0.011
                font.letterSpacing: root.sky * 0.0016
            }
        }

        Rectangle {
            visible: root.badge && root.skin === "grid"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: sec.implicitWidth + root.sky * 0.011
            height: sec.implicitHeight + root.sky * 0.002
            color: root.accent

            Text {
                id: sec
                anchors.centerIn: parent
                text: "SEC-" + String(root.page).padStart(2, "0")
                color: "#111111"
                font.family: Theme.font
                font.pixelSize: root.sky * 0.0093
                font.letterSpacing: root.sky * 0.0018
            }
        }
    }

    Item {
        width: parent.width
        height: root.skin === "sun" ? 2 : 1

        // Звичайна тонка лінія
        Rectangle {
            visible: root.skin === ""
            anchors.fill: parent
            color: Qt.alpha(Theme.skyInk, 0.28)
        }

        // Сонце: лінія-жарина зі світінням навколо
        Rectangle {
            visible: root.skin === "sun"
            width: parent.width
            height: root.sky * 0.006
            anchors.verticalCenter: parent.verticalCenter
            opacity: 0.35
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: root.accent }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            visible: root.skin === "sun"
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.25; color: root.accent }
                GradientStop { position: 0.5; color: "#fff3d0" }
                GradientStop { position: 0.75; color: root.accent }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // Лід: лінія, що тане праворуч
        Rectangle {
            visible: root.skin === "ice"
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0.88, 0.94, 1, 0.5) }
                GradientStop { position: 1; color: Qt.rgba(0.88, 0.94, 1, 0.05) }
            }
        }

        // Марсохід -- дрібний пунктир, сітка -- довгі штрихи
        Row {
            visible: root.skin === "rover" || root.skin === "grid"
            readonly property real dash: root.skin === "grid" ? root.sky * 0.0074 : root.sky * 0.0028
            readonly property real gap: root.skin === "grid" ? root.sky * 0.0037 : root.sky * 0.0028
            spacing: gap

            Repeater {
                model: parent.visible ? Math.floor(root.width / (parent.dash + parent.gap)) : 0

                Rectangle {
                    width: parent.dash
                    height: 1
                    color: Qt.alpha(Theme.skyInk, 0.28)
                }
            }
        }
    }
}
