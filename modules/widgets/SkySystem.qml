import QtQuick
import qs.config
import qs.services

// Телеметрія: сегментні шкали й числа, а не метафори.
Column {
    id: root

    property real sky: 1080
    property var options: ({})

    // Числа тримаються нерухомо за вікнами, щоб не будити GPU
    property var snap: ({ cpu: 0, memory: 0, download: 0, upload: 0, temperature: 0 })

    Binding on snap {
        when: Planet.pageEmpty || root.snap.cpu === 0
        value: ({ cpu: Machine.cpu, memory: Machine.memory, download: Machine.download, upload: Machine.upload, temperature: Machine.temperature })
        restoreMode: Binding.RestoreNone
    }

    width: sky * 0.26
    spacing: sky * 0.01

    ObsHeader {
        text: "ТЕЛЕМЕТРІЯ"
        sky: root.sky
    }

    Repeater {
        model: [
            { label: "CPU", part: root.snap.cpu, value: (root.snap.cpu * 100).toFixed(1) + " %" },
            { label: "MEM", part: root.snap.memory, value: (root.snap.memory * 100).toFixed(1) + " %" },
            { label: "TEMP", part: Math.min(1, root.snap.temperature / 100), value: Math.round(root.snap.temperature) + " °C" }
        ]

        Column {
            required property var modelData
            width: parent.width
            spacing: root.sky * 0.004

            ObsRow {
                label: parent.modelData.label
                value: parent.modelData.value
                sky: root.sky
            }

            Row {
                id: cells
                readonly property var reading: parent.modelData
                readonly property real gap: Theme.skin === "rover" ? 3 : 2
                readonly property real cellH: root.sky * 0.0065 // однакова висота в усіх світах
                visible: Theme.skin !== "ice"
                width: parent.width
                height: cellH
                spacing: gap

                Repeater {
                    model: 30
                    Rectangle {
                        id: cell
                        required property int index
                        readonly property bool on: (index + 0.5) / 30 < cells.reading.part
                        // Церера: кожна п'ята поділка вища, як мітка на лінійці
                        readonly property bool tick: Theme.skin === "grid" && index % 5 === 4
                        width: (cells.width - 29 * cells.gap) / 30
                        height: cells.cellH * (tick ? 1.5 : 1)
                        y: tick ? -cells.cellH * 0.5 : 0
                        // колір світу для увімкнених поділок (у решти стилів -- звичайний)
                        color: on ? (({ shield: "#ffb347", haze: "#f2d85a", map: "#cfd9a8", geyser: "#bfe6ff", shards: "#bfe0e4", nitrogen: "#f2c6e6" })[Theme.skin] ?? Theme.skyInk) : Qt.alpha(Theme.skyInk, 0.12)
                        // Сонце: увімкнені поділки -- жарини, від білого до кольору світу
                        gradient: Theme.skin === "sun" && on ? ember : null
                        property Gradient ember: Gradient {
                            GradientStop { position: 0; color: "#fff1c8" }
                            GradientStop { position: 1; color: Theme.link }
                        }
                    }
                }
            }

            // Лід: суцільна тонка шкала замість поділок
            Item {
                visible: Theme.skin === "ice"
                width: parent.width
                height: root.sky * 0.0065

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: root.sky * 0.0046
                    radius: height / 2
                    color: Qt.rgba(0.88, 0.94, 1, 0.12)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, cells.reading.part))
                        height: parent.height
                        radius: parent.radius
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#dfefff" }
                            GradientStop { position: 1; color: "#ffffff" }
                        }
                    }
                }
            }
        }
    }

    ObsRow {
        label: "NET"
        value: "↓ " + Machine.rate(root.snap.download) + "   ↑ " + Machine.rate(root.snap.upload)
        sky: root.sky
    }
}
