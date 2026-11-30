import QtQuick
import qs.config
import qs.modules.bar
import qs.services

// What you have to do, written on the sky. Each task is a star you can tick, and it
// lights up once it's done, the same list as in the logbook. With a Nebula Hub (services/Tasks)
// it is the hub's Kanban, and the widget keeps one size: two rows you scroll with the wheel or the
// slider on the right, and two switches in the header -- which board (all or one) and which list
// (open, in progress, queue, done). Click a switch to step, the wheel steps both ways; the choice
// is kept in the widget's settings. "▸" in progress, "!" overdue, the due date on the right.
Column {
    id: root

    property real sky: 1080
    property var options: ({})
    readonly property int rows: 2

    // Вибір дошки й списку -- зберігається в налаштуваннях віджета (Desk)
    readonly property var lists: [
        { id: "open", name: "ВІДКРИТІ" },
        { id: "doing", name: "В РОБОТІ" },
        { id: "todo", name: "ЧЕРГА" },
        { id: "done", name: "ГОТОВО" }
    ]
    readonly property var boards: [{ id: "", name: "УСІ" }].concat(Tasks.boardList.map(b => ({ id: b.id, name: b.name.toUpperCase() })))
    readonly property string board: boards.some(b => b.id === options.board) ? options.board : ""
    readonly property string list: lists.some(l => l.id === options.list) ? options.list : "open"

    readonly property var shown: {
        if (!Tasks.hub)
            return Tasks.items;
        return Tasks.allCards.filter(c => (root.board === "" || c.boardId === root.board) && (root.list === "open" ? !c.done : c.column === root.list));
    }

    function step(kind, by) {
        const all = kind === "board" ? boards : lists;
        const at = Math.max(0, all.findIndex(x => x.id === (kind === "board" ? board : list)));
        const next = all[(at + by + all.length) % all.length].id;
        Desk.update("tasks", kind === "board" ? { board: next } : { list: next });
        tasks.contentY = 0;
    }

    readonly property real rowHeight: rowMetrics.height + sky * 0.008
    FontMetrics {
        id: rowMetrics
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0135
    }

    spacing: sky * 0.008
    width: sky * 0.26

    Item {
        width: root.width
        height: header.height

        ObsHeader {
            id: header
            text: (Tasks.hub ? "ЗАДАЧІ" : "ЗАВДАННЯ") + (root.shown.length ? " · " + root.shown.length : "")
            sky: root.sky
        }

        // Перемикачі дошки й списку -- праворуч у рядку заголовка
        Row {
            visible: Tasks.hub
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: root.sky * 0.004

            Repeater {
                model: [
                    { kind: "board", text: (root.boards.find(b => b.id === root.board)?.name ?? "УСІ").slice(0, 12) },
                    { kind: "list", text: root.lists.find(l => l.id === root.list).name }
                ]

                Rectangle {
                    id: chip
                    required property var modelData
                    width: chipText.implicitWidth + root.sky * 0.01
                    height: chipText.implicitHeight + root.sky * 0.002
                    radius: height / 2
                    color: chipMouse.containsMouse ? Qt.alpha(Theme.skyInk, 0.16) : Qt.alpha(Theme.skyInk, 0.07)
                    border.width: 1
                    border.color: Qt.alpha(Theme.link, 0.55)

                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: chip.modelData.text
                        color: Theme.skyInk
                        font.family: Theme.font
                        font.pixelSize: root.sky * 0.0098
                        font.letterSpacing: root.sky * 0.0008
                    }

                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressed: mouse => root.step(chip.modelData.kind, mouse.button === Qt.RightButton ? -1 : 1)
                        onWheel: wheel => root.step(chip.modelData.kind, wheel.angleDelta.y > 0 ? -1 : 1)
                    }
                }
            }
        }
    }

    // Список: рівно два рядки, решта -- прокруткою (коліщатко або повзунок)
    Item {
        width: root.width
        height: root.rowHeight * root.rows

        ListView {
            id: tasks
            anchors.fill: parent
            anchors.rightMargin: slider.visible ? root.sky * 0.012 : 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown
            snapMode: ListView.SnapToItem

            delegate: Item {
                id: task

                required property var modelData
                required property int index

                width: tasks.width
                height: root.rowHeight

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
            }
        }

        // Повзунок: тонка доріжка й бігунок; тягни бігунок або клацни по доріжці
        Item {
            id: slider
            visible: tasks.contentHeight > tasks.height + 1
            anchors.right: parent.right
            width: root.sky * 0.006
            height: parent.height

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 1
                height: parent.height
                color: Qt.alpha(Theme.skyInk, 0.18)
            }

            Rectangle {
                id: thumb
                readonly property real span: parent.height - height
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: Math.max(root.sky * 0.012, parent.height * tasks.height / Math.max(1, tasks.contentHeight))
                radius: width / 2
                y: tasks.contentHeight > tasks.height ? span * tasks.contentY / (tasks.contentHeight - tasks.height) : 0
                color: thumbMouse.pressed || thumbMouse.containsMouse ? Theme.link : Qt.alpha(Theme.skyInk, 0.55)
            }

            MouseArea {
                id: thumbMouse
                anchors.fill: parent
                anchors.margins: -root.sky * 0.004
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function seek(y) {
                    const part = Math.max(0, Math.min(1, (y - thumb.height / 2) / Math.max(1, thumb.span)));
                    tasks.contentY = part * (tasks.contentHeight - tasks.height);
                }
                onPressed: mouse => seek(mouse.y)
                onPositionChanged: mouse => { if (pressed) seek(mouse.y); }
                onReleased: tasks.positionViewAtIndex(Math.round(tasks.contentY / root.rowHeight), ListView.Beginning)
            }
        }

        Text {
            visible: root.shown.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: Tasks.hub ? "тут порожньо" : "порожньо · Super+A"
            color: Qt.alpha(Theme.skyInk, 0.62)
            font.family: Theme.font
            font.pixelSize: root.sky * 0.0125
        }
    }
}
