import QtQuick
import QtQuick.Layouts
import qs.config

// Пульт (Super + I): як темно за ним, чи розмивати фон, звуки, які пункти на колесі і в
// якому порядку, міста погоди і палітра.
ColumnLayout {
    id: root

    spacing: 18

    // Усі пункти колеса; порядок і вибір -- Config.pultItems
    readonly property var all: [
        { id: "user", label: "Я" },
        { id: "system", label: "Система" },
        { id: "music", label: "Музика" },
        { id: "weather", label: "Погода" },
        { id: "network", label: "Мережа" },
        { id: "launcher", label: "Запуск" },
        { id: "palette", label: "Палітра" },
        { id: "timer", label: "Таймер" },
        { id: "calculator", label: "Калькулятор" }
    ]
    // Спершу вибрані в їхньому порядку, потім вимкнені
    readonly property var rows: {
        const on = (Config.pultItems ?? []).filter(id => all.some(item => item.id === id));
        return on.map(id => ({ id: id, on: true })).concat(all.filter(item => !on.includes(item.id)).map(item => ({ id: item.id, on: false })));
    }

    function labelOf(id) {
        return all.find(item => item.id === id)?.label ?? id;
    }

    function toggle(id) {
        const list = (Config.pultItems ?? []).slice();
        Config.pultItems = list.includes(id) ? list.filter(x => x !== id) : list.concat([id]);
    }

    function move(id, step) {
        const list = (Config.pultItems ?? []).slice(), i = list.indexOf(id), j = i + step;
        if (i < 0 || j < 0 || j >= list.length)
            return;
        [list[i], list[j]] = [list[j], list[i]];
        Config.pultItems = list;
    }

    Text {
        text: "Пульт"
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: 20
    }

    Text {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Super + I відкриває Пульт: планета, колесо пунктів по її краю, герой кожного пункту посередині."
        color: Qt.alpha(Theme.text, 0.65)
        font.family: Theme.font
        font.pixelSize: 13
    }

    SettingSlider {
        label: "Темрява фону"
        value: Config.pultShade
        minimum: 0.4
        maximum: 1
        shownAs: 100
        unit: " %"
        onMoved: value => Config.pultShade = Math.round(value * 100) / 100
    }

    SettingSwitch {
        label: "Розмиття за Пультом"
        hint: "Вікна позаду розмиваються. Діє з наступного відкриття."
        on: Config.pultBlur
        onToggled: Config.pultBlur = !Config.pultBlur
    }

    SettingSwitch {
        label: "Звуки"
        hint: "Тихі клацання колеса, відкриття, заряд утримання."
        on: Config.pultSounds
        onToggled: Config.pultSounds = !Config.pultSounds
    }

    SettingSection {
        text: "Пункти колеса"
    }

    Repeater {
        model: root.rows

        RowLayout {
            id: row

            required property var modelData
            required property int index
            Layout.fillWidth: true
            spacing: 10

            SettingSwitch {
                Layout.fillWidth: true
                label: root.labelOf(row.modelData.id)
                on: row.modelData.on
                onToggled: root.toggle(row.modelData.id)
            }

            SettingButton {
                visible: row.modelData.on
                label: "↑"
                quiet: true
                onPicked: root.move(row.modelData.id, -1)
            }

            SettingButton {
                visible: row.modelData.on
                label: "↓"
                quiet: true
                onPicked: root.move(row.modelData.id, 1)
            }
        }
    }

    SettingSection {
        text: "Міста погоди"
    }

    Text {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Головне місто -- те, що у віджеті погоди. Тут -- додаткові; у Пульті між ними перемикаєшся чипами (там же «+»)."
        color: Qt.alpha(Theme.text, 0.65)
        font.family: Theme.font
        font.pixelSize: 13
    }

    Repeater {
        model: Config.weatherCities ?? []

        RowLayout {
            required property string modelData
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: parent.modelData
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 14
            }

            SettingButton {
                label: "Прибрати"
                quiet: true
                onPicked: Config.weatherCities = (Config.weatherCities ?? []).filter(c => c !== parent.modelData)
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(Theme.text, 0.2)

        TextInput {
            id: city
            anchors.fill: parent
            anchors.leftMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 14
            Keys.onReturnPressed: {
                const name = text.trim();
                if (name && !(Config.weatherCities ?? []).includes(name))
                    Config.weatherCities = (Config.weatherCities ?? []).concat([name]);
                text = "";
            }

            Text {
                visible: !city.text
                anchors.verticalCenter: parent.verticalCenter
                text: "Додати місто, Enter"
                color: Qt.alpha(Theme.text, 0.4)
                font: city.font
            }
        }
    }

    SettingSection {
        text: "Палітра"
    }

    RowLayout {
        Layout.fillWidth: true

        Rectangle {
            width: 22
            height: 22
            radius: 11
            color: Theme.windowLit
        }

        Text {
            Layout.fillWidth: true
            text: Config.accent ? "Один колір на весь ETEA: " + Config.accent : "Колір місця: система halley чи планета сторінки"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 14
        }

        SettingButton {
            visible: Config.accent !== ""
            label: "Колір місця"
            quiet: true
            onPicked: Config.accent = ""
        }
    }
}
