import QtQuick
import qs.config
import qs.modules.bar
import qs.services

// What you have to do, written on the sky. Each task is a star you can tick, and it
// lights up once it's done, the same list as in the logbook. With a Nebula Hub (services/Tasks)
// it is the hub's Kanban: cards "in progress" first (framed in the world's colour, ▸), then the
// queue; "!" for overdue, the due date on the right. Ticking moves the card to Done in the hub.
Column {
    id: root

    property real sky: 1080
    property var options: ({})
    // Місце донизу до сусіда (Widgets.qml); рядків -- скільки влазить, не більше п'яти, решта в "+ ще"
    property real room: Infinity
    readonly property real rowStep: rowMetrics.height + sky * 0.005 + spacing
    readonly property real reserved: sky * 0.05 + rowStep + sky * 0.02 // заголовок, рядок "+ ще", запас картки
    readonly property int most: Tasks.hub ? Math.max(1, Math.min(5, Math.floor((room - reserved) / rowStep))) : 7
    FontMetrics {
        id: rowMetrics
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0135
    }
    // З хабом на небі лише відкриті картки (виконані видно в журналі), і не більше п'яти
    readonly property var shown: Tasks.hub ? Tasks.items.filter(task => !task.done) : Tasks.items

    spacing: sky * 0.008
    width: sky * 0.26

    ObsHeader {
        text: (Tasks.hub ? "ЗАДАЧІ" : "ЗАВДАННЯ") + (Tasks.items.length ? " · " + Tasks.items.filter(task => !task.done).length : "")
        sky: root.sky
    }

    Repeater {
        model: root.shown.slice(0, root.most)

        Item {
            id: task

            required property var modelData
            required property int index

            width: root.width
            height: label.implicitHeight + root.sky * 0.005

            Rectangle {
                id: box
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: root.sky * 0.009
                height: width
                color: task.modelData.done ? Theme.skyInk : "transparent"
                border.width: task.modelData.doing ? 1.5 : 1
                border.color: task.modelData.doing ? Theme.link : Qt.alpha(Theme.skyInk, 0.6)

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -root.sky * 0.004
                    cursorShape: Qt.PointingHandCursor
                    onPressed: Tasks.hub ? Tasks.toggleCard(task.modelData.id) : Tasks.toggle(task.index)
                }
            }

            Text {
                id: due
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !!task.modelData.due && !task.modelData.done
                text: (task.modelData.due ?? "").slice(8, 10) + "." + (task.modelData.due ?? "").slice(5, 7)
                color: task.modelData.overdue ? Theme.link : Qt.alpha(Theme.skyInk, 0.5)
                font.family: Theme.font
                font.pixelSize: root.sky * 0.0115
                font.features: { "tnum": 1 }
            }

            Text {
                id: label

                x: root.sky * 0.018
                width: parent.width - x - (due.visible ? due.width + root.sky * 0.008 : 0)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: (task.modelData.overdue ? "! " : task.modelData.doing ? "▸ " : "") + task.modelData.text
                elide: Text.ElideRight
                font.strikeout: task.modelData.done
                color: task.modelData.done ? Qt.alpha(Theme.skyInk, 0.45) : Theme.skyInk
                font.family: Theme.font
                font.pixelSize: root.sky * 0.0135
            }

            MouseArea {
                anchors.fill: parent
                enabled: !Tasks.hub
                cursorShape: Qt.PointingHandCursor
                onPressed: Tasks.toggle(task.index)
            }
        }
    }

    Text {
        visible: root.shown.length > root.most
        text: Tasks.hub ? `+ ще ${root.shown.length - root.most} у черзі` : `+ ${root.shown.length - root.most}`
        color: Qt.alpha(Theme.skyInk, 0.6)
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0125
    }

    Text {
        visible: Tasks.items.length === 0
        text: "порожньо · Super+A"
        color: Qt.alpha(Theme.skyInk, 0.62)
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0125
    }
}
