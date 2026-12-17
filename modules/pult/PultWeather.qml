import QtQuick
import qs.config
import qs.modules.bar
import qs.services

// «Погода»: клапоть неба, яке зараз над тобою (шейдер pult-sky), велика температура,
// дуга дня від сходу до заходу з іскрою-сонцем, погодинно, а нижче -- тиждень або календар.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property real time: 0
    property string tab: "week"
    property string chosen: "" // додаткове місто, яке дивимось ("" -- головне, з віджета столу)
    property bool adding: false
    readonly property var w: chosen ? other : Weather

    WeatherPlace {
        id: other
        city: root.chosen
    }
    property real nowMs: Date.now() // для дуги дня, щохвилини

    Timer {
        running: true
        repeat: true
        interval: 60000
        onTriggered: root.nowMs = Date.now()
    }

    readonly property var locale: Qt.locale("uk_UA")
    readonly property var now: Weather.look(root.w.code, root.w.day)
    readonly property int code: root.w.code
    // Що малювати на небі за кодом погоди (WMO)
    readonly property real cloud: code === 0 ? 0.05 : code <= 2 ? 0.4 : code === 3 ? 0.85 : code === 45 || code === 48 ? 0.6 : 0.9
    readonly property real rain: (code >= 61 && code <= 67) || (code >= 80 && code <= 82) || code >= 95 ? 1 : code >= 51 && code <= 57 ? 0.45 : 0
    readonly property real snow: (code >= 71 && code <= 77) || code === 85 || code === 86 ? 1 : 0
    readonly property real storm: code >= 95 ? 1 : 0
    readonly property real fog: code === 45 || code === 48 ? 1 : 0

    Component.onCompleted: Weather.join()
    Component.onDestruction: Weather.leave()

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime
    }

    function clock(date) {
        return Qt.formatTime(date, "HH:mm");
    }

    // Міста: головне і додані; «+» -- додати, × на вибраному -- прибрати
    Row {
        id: cities

        y: root.height * 0.035
        spacing: 10 * root.s
        z: 2

        Repeater {
            model: [""].concat(Config.weatherCities ?? [])

            Rectangle {
                id: chip

                required property string modelData
                readonly property bool on: root.chosen === modelData
                width: chipLabel.width + (on && modelData ? 56 : 30) * root.s
                height: 36 * root.s
                radius: height / 2
                color: on ? Qt.alpha(root.pult.accent, 0.2) : Qt.alpha(Theme.text, chipArea.containsMouse ? 0.08 : 0.03)
                border.width: 1
                border.color: on ? root.pult.accent : Qt.alpha(Theme.text, 0.15)

                Text {
                    id: chipLabel
                    x: 15 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.modelData || (Weather.place || "тут")
                    color: Theme.text
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(15 * root.s)
                }

                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen = chip.modelData
                }

                Text {
                    visible: chip.on && chip.modelData !== ""
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: Qt.alpha(Theme.text, removeArea.containsMouse ? 1 : 0.5)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(18 * root.s)

                    MouseArea {
                        id: removeArea
                        anchors.fill: parent
                        anchors.margins: -6 * root.s
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Config.weatherCities = (Config.weatherCities ?? []).filter(c => c !== chip.modelData);
                            root.chosen = "";
                        }
                    }
                }
            }
        }

        Rectangle {
            width: root.adding ? 220 * root.s : 36 * root.s
            height: 36 * root.s
            radius: height / 2
            color: Qt.alpha(Theme.text, 0.03)
            border.width: 1
            border.color: root.adding ? root.pult.accent : Qt.alpha(Theme.text, 0.15)

            Behavior on width {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            Text {
                visible: !root.adding
                anchors.centerIn: parent
                text: "+"
                color: Theme.text
                font.family: "Montserrat"
                font.pixelSize: Math.round(20 * root.s)
            }

            TextInput {
                id: newCity
                visible: root.adding
                anchors.fill: parent
                anchors.leftMargin: 15 * root.s
                anchors.rightMargin: 15 * root.s
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                clip: true
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
                Keys.onReturnPressed: {
                    const name = text.trim();
                    if (name && !(Config.weatherCities ?? []).includes(name))
                        Config.weatherCities = (Config.weatherCities ?? []).concat([name]);
                    root.adding = false;
                    if (name)
                        root.chosen = name;
                }
                Keys.onEscapePressed: root.adding = false

                Text {
                    visible: !newCity.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: "місто, Enter"
                    color: Qt.alpha(Theme.text, 0.35)
                    font: newCity.font
                }
            }

            MouseArea {
                anchors.fill: parent
                visible: !root.adding
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.adding = true;
                    newCity.text = "";
                    newCity.forceActiveFocus();
                }
            }
        }
    }

    ShaderEffect {
        id: sky

        x: -90 * root.s
        y: root.height * 0.05
        width: root.width + 180 * root.s
        height: 560 * root.s

        property vector2d resolution: Qt.vector2d(width, height)
        property real time: root.time
        property real day: root.w.day ? 1 : 0
        property real cloud: root.w.known ? root.cloud : 0.3
        property real rain: root.w.known ? root.rain : 0
        property real snow: root.w.known ? root.snow : 0
        property real storm: root.w.known ? root.storm : 0
        property real fog: root.w.known ? root.fog : 0
        property color tint: root.pult.accent

        fragmentShader: Qt.resolvedUrl("../../shaders/pult-sky.frag.qsb")
    }

    Column {
        id: headline

        anchors.horizontalCenter: parent.horizontalCenter
        y: sky.y + sky.height * 0.36
        spacing: 4 * root.s

        GradientText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.w.known ? Math.round(root.w.temperature) + "°" : "…"
            tint: root.pult.accent
            font.pixelSize: Math.round(150 * root.s)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.w.known ? root.now.label + (root.w.place ? " · " + root.w.place : "") : (root.w.failed || "дивлюсь на небо…")
            color: Theme.text
            font.family: "Montserrat"
            font.weight: Font.Medium
            font.pixelSize: Math.round(22 * root.s)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.w.known
            text: `відчувається як ${Math.round(root.w.feels)}° · вітер ${Math.round(root.w.wind / 3.6)} м/с · вологість ${root.w.humidity}%`
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(17 * root.s)
        }
    }

    // Дуга дня: схід ліворуч, захід праворуч, іскра -- де сонце зараз
    Item {
        id: dayArc

        anchors.top: headline.bottom
        anchors.topMargin: 30 * root.s
        width: root.width
        height: 70 * root.s

        readonly property real span: Math.max(1, root.w.sunset.getTime() - root.w.sunrise.getTime())
        readonly property real along: Math.max(0, Math.min(1, (root.nowMs - root.w.sunrise.getTime()) / span))
        readonly property bool up: root.nowMs > root.w.sunrise.getTime() && root.nowMs < root.w.sunset.getTime()
        readonly property real inset: 150 * root.s

        Canvas {
            id: arcPaint

            anchors.fill: parent
            property color tint: root.pult.accent
            property real along: dayArc.along
            onTintChanged: requestPaint()
            onAlongChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                const x0 = dayArc.inset, x1 = width - dayArc.inset, base = height - 4, top = 8;
                const at = t => ({ x: x0 + (x1 - x0) * t, y: base - Math.sin(Math.PI * t) * (base - top) });
                g.lineWidth = 1.5;
                g.strokeStyle = Qt.alpha(Theme.text, 0.14);
                g.beginPath();
                for (let i = 0; i <= 60; i++) {
                    const p = at(i / 60);
                    i === 0 ? g.moveTo(p.x, p.y) : g.lineTo(p.x, p.y);
                }
                g.stroke();
                g.strokeStyle = tint;
                g.beginPath();
                for (let i = 0; i <= 60 * along; i++) {
                    const p = at(i / 60);
                    i === 0 ? g.moveTo(p.x, p.y) : g.lineTo(p.x, p.y);
                }
                g.stroke();
            }
        }

        Spark {
            visible: dayArc.up
            readonly property real t: dayArc.along
            x: dayArc.inset + (dayArc.width - dayArc.inset * 2) * t - width / 2
            y: dayArc.height - 4 - Math.sin(Math.PI * t) * (dayArc.height - 12) - height / 2
            size: 22 * root.s
            glow: 0.9
            color: "#fff4dc"
        }

        Text {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            text: "схід " + root.clock(root.w.sunrise)
            color: Qt.alpha(Theme.text, 0.7)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        Text {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "захід " + root.clock(root.w.sunset)
            color: Qt.alpha(Theme.text, 0.7)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }
    }

    // Погодинно
    Row {
        id: hours

        anchors.top: dayArc.bottom
        anchors.topMargin: 34 * root.s
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: (root.width - 6 * 80 * root.s) / 5

        Repeater {
            model: root.w.hours.slice(0, 6)

            Column {
                required property var modelData
                readonly property var look: Weather.look(modelData.code, modelData.day)
                width: 80 * root.s
                spacing: 8 * root.s

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.clock(modelData.time)
                    color: Qt.alpha(Theme.text, 0.55)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(15 * root.s)
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: look.icon
                    size: Math.round(28 * root.s)
                    tint: Theme.text
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(modelData.temperature) + "°"
                    color: Theme.text
                    font.family: "Montserrat"
                    font.weight: Font.Medium
                    font.pixelSize: Math.round(18 * root.s)
                }
            }
        }
    }

    // Вкладки
    Row {
        id: tabs

        anchors.top: hours.bottom
        anchors.topMargin: 44 * root.s
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "week", label: "Тиждень" }, { id: "calendar", label: "Календар" }]

            Item {
                required property var modelData
                readonly property bool on: root.tab === modelData.id
                width: label.width
                height: label.height + 10 * root.s

                Text {
                    id: label
                    text: modelData.label
                    color: Qt.alpha(Theme.text, parent.on ? 1 : 0.55)
                    font.family: "Montserrat"
                    font.weight: parent.on ? Font.Medium : Font.Normal
                    font.pixelSize: Math.round(18 * root.s)
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: root.pult.accent
                    opacity: parent.on ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: 200 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8 * root.s
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tab = modelData.id
                }
            }
        }
    }

    // Тиждень: діапазон кожного дня на спільній шкалі тижня
    Column {
        id: week

        anchors.top: tabs.bottom
        anchors.topMargin: 22 * root.s
        width: root.width
        spacing: 14 * root.s
        visible: root.tab === "week"

        readonly property real coldest: Math.min(...root.w.days.map(d => d.low), 0)
        readonly property real warmest: Math.max(...root.w.days.map(d => d.high), 1)

        Repeater {
            model: root.w.days

            Item {
                id: dayRow

                required property var modelData
                required property int index
                width: week.width
                height: 30 * root.s

                readonly property real a: (modelData.low - week.coldest) / Math.max(1, week.warmest - week.coldest)
                readonly property real b: (modelData.high - week.coldest) / Math.max(1, week.warmest - week.coldest)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 150 * root.s
                    text: dayRow.index === 0 ? "Сьогодні" : dayRow.index === 1 ? "Завтра" : root.locale.standaloneDayName(dayRow.modelData.date.getDay(), Locale.LongFormat).replace(/^./, c => c.toUpperCase())
                    color: dayRow.index === 0 ? Theme.text : Qt.alpha(Theme.text, 0.8)
                    font.family: "Montserrat"
                    font.weight: dayRow.index === 0 ? Font.Medium : Font.Normal
                    font.pixelSize: Math.round(17 * root.s)
                }

                Icon {
                    x: 170 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    name: Weather.look(dayRow.modelData.code, true).icon
                    size: Math.round(24 * root.s)
                    tint: Theme.text
                }

                Text {
                    x: 220 * root.s
                    width: 50 * root.s
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(dayRow.modelData.low) + "°"
                    color: Qt.alpha(Theme.text, 0.6)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }

                Rectangle {
                    id: track

                    x: 290 * root.s
                    width: dayRow.width - x - 70 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    height: 2
                    color: Qt.alpha(Theme.text, 0.1)

                    Rectangle {
                        x: track.width * dayRow.a
                        width: Math.max(4, track.width * (dayRow.b - dayRow.a))
                        height: 3
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 1.5
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.alpha(root.pult.accent, 0.35) }
                            GradientStop { position: 1; color: root.pult.accent }
                        }
                    }

                    // Сьогодні: іскра там, де температура зараз
                    Spark {
                        visible: dayRow.index === 0 && root.w.known
                        x: track.width * Math.max(0, Math.min(1, (root.w.temperature - week.coldest) / Math.max(1, week.warmest - week.coldest))) - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        size: 16 * root.s
                        glow: 0.9
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(dayRow.modelData.high) + "°"
                    color: Theme.text
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(16 * root.s)
                }
            }
        }
    }

    // Календар: цей місяць, сьогодні -- кольором місця й іскрою
    Item {
        id: calendar

        anchors.top: tabs.bottom
        anchors.topMargin: 22 * root.s
        width: root.width
        height: dayTasks.y + dayTasks.height
        visible: root.tab === "calendar"

        property int picked: today.getDate() // вибраний день цього місяця
        // «2026-12-15» для числа цього місяця -- так задачі хабу пишуть термін
        function key(number) {
            return `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, "0")}-${String(number).padStart(2, "0")}`;
        }
        // Невиконані задачі з терміном на цей день (Tasks, ті самі, що в журналі)
        function tasksOn(number) {
            const day = key(number);
            return Tasks.allCards.filter(card => card.due === day && !card.done);
        }

        readonly property date today: new Date()
        readonly property date first: new Date(today.getFullYear(), today.getMonth(), 1)
        readonly property int lead: (first.getDay() + 6) % 7 // понеділок перший
        readonly property int length: new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate()
        readonly property real cell: width / 7

        Text {
            id: monthTitle
            text: root.locale.standaloneMonthName(calendar.today.getMonth(), Locale.LongFormat).replace(/^./, c => c.toUpperCase()) + " " + calendar.today.getFullYear()
            color: Theme.text
            font.family: "Montserrat"
            font.weight: Font.Medium
            font.pixelSize: Math.round(19 * root.s)
        }

        Row {
            id: weekdays
            anchors.top: monthTitle.bottom
            anchors.topMargin: 14 * root.s

            Repeater {
                model: ["пн", "вт", "ср", "чт", "пт", "сб", "нд"]

                Text {
                    required property string modelData
                    required property int index
                    width: calendar.cell
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index >= 5 ? Qt.alpha(root.pult.accent, 0.8) : Qt.alpha(Theme.text, 0.45)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(14 * root.s)
                }
            }
        }

        Grid {
            id: grid
            anchors.top: weekdays.bottom
            anchors.topMargin: 8 * root.s
            columns: 7

            Repeater {
                model: calendar.lead + calendar.length

                Item {
                    required property int index
                    readonly property int number: index - calendar.lead + 1
                    readonly property bool isToday: number === calendar.today.getDate()
                    readonly property bool isPicked: number === calendar.picked && !isToday
                    readonly property int busy: number >= 1 ? calendar.tasksOn(number).length : 0
                    width: calendar.cell
                    height: 40 * root.s

                    Rectangle {
                        anchors.centerIn: parent
                        visible: parent.isPicked
                        width: 36 * root.s
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(Theme.text, 0.35)
                    }

                    // Крапка: на цей день є задачі
                    Rectangle {
                        visible: parent.busy > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        width: 5 * root.s
                        height: width
                        radius: width / 2
                        color: root.pult.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: parent.number >= 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calendar.picked = parent.number
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        visible: parent.isToday
                        width: 36 * root.s
                        height: width
                        radius: width / 2
                        color: Qt.alpha(root.pult.accent, 0.22)
                        border.width: 1
                        border.color: root.pult.accent
                    }

                    Spark {
                        visible: parent.isToday
                        x: parent.width / 2 + 14 * root.s
                        y: 0
                        size: 12 * root.s
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: parent.number >= 1
                        text: parent.number
                        color: parent.isToday ? Theme.text : Qt.alpha(Theme.text, (parent.index % 7) >= 5 ? 0.55 : 0.8)
                        font.family: "Montserrat"
                        font.weight: parent.isToday ? Font.DemiBold : Font.Normal
                        font.pixelSize: Math.round(16 * root.s)
                    }
                }
            }
        }

        // Задачі вибраного дня
        Column {
            id: dayTasks

            anchors.top: grid.bottom
            anchors.topMargin: 16 * root.s
            width: parent.width
            spacing: 8 * root.s

            readonly property var list: calendar.tasksOn(calendar.picked)

            Text {
                text: (calendar.picked === calendar.today.getDate() ? "Сьогодні" : calendar.picked + " " + root.locale.monthName(calendar.today.getMonth(), Locale.LongFormat)) + (dayTasks.list.length ? "" : " -- задач із терміном немає")
                color: Qt.alpha(Theme.text, 0.55)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }

            Repeater {
                model: dayTasks.list.slice(0, 4)

                Row {
                    required property var modelData
                    spacing: 12 * root.s

                    Spark {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 12 * root.s
                        color: modelData.doing ? root.pult.accent : Qt.alpha(Theme.text, 0.5)
                    }

                    Text {
                        width: dayTasks.width - 30 * root.s
                        elide: Text.ElideRight
                        text: modelData.text
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(16 * root.s)
                    }
                }
            }
        }
    }
}
