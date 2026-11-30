import QtQuick
import qs.config
import qs.services

// Рядок "назва -- значення" рівними колонками
Item {
    id: root

    property string label: ""
    property string value: ""
    property real sky: 1080
    // Бортовий комп'ютер: поки планета летить між столами, символи значення перебираються, а
    // коли вона зупинилась -- фіксуються зліва направо. Лише там, де значення міняється разом
    // зі столом (довідка про планету); рядки, що оновлюються щосекунди, лишають це вимкненим.
    property bool scramble: false

    readonly property bool moving: Planet.distance !== 0
    property string shown: value
    property int locked: value.length
    property real holdUntil: 0

    function start() {
        if (!scramble || !visible)
            return;
        locked = 0;
        holdUntil = Date.now() + 450;
        tick.restart();
    }
    function noise(ch) {
        const digits = "0123456789";
        const ua = "абвгдеєжзиіїйклмнопрстуфхцчшщьюя";
        const lat = "abcdefghijklmnopqrstuvwxyz";
        const pick = set => set[Math.floor(Math.random() * set.length)];
        if (digits.includes(ch))
            return pick(digits);
        for (const set of [ua, lat]) {
            if (set.includes(ch))
                return pick(set);
            if (set.toUpperCase().includes(ch))
                return pick(set).toUpperCase();
        }
        return ch;
    }

    onValueChanged: {
        start();
        if (!tick.running)
            shown = value;
    }
    onMovingChanged: if (moving) start()

    Timer {
        id: tick
        interval: 45
        repeat: true
        onTriggered: {
            const v = root.value;
            if (!root.moving && Date.now() > root.holdUntil)
                root.locked += Math.max(1, Math.ceil(v.length / 8));
            if (root.locked >= v.length) {
                root.locked = v.length;
                root.shown = v;
                stop();
                return;
            }
            let s = v.slice(0, root.locked);
            for (let i = root.locked; i < v.length; i++)
                s += root.noise(v[i]);
            root.shown = s;
        }
    }

    width: parent.width
    height: name.implicitHeight

    Text {
        id: name
        text: root.label
        color: Qt.alpha(Theme.skyInk, 0.62)
        font.family: Theme.font
        font.pixelSize: root.sky * 0.0125
    }

    Row {
        anchors.right: parent.right

        // HUD марсохода: стрілка перед кожним значенням
        Text {
            visible: Theme.skin === "rover"
            text: "› "
            color: Qt.alpha(Theme.skyInk, 0.62)
            font.family: Theme.font
            font.pixelSize: root.sky * 0.0125
        }

        Text {
            text: root.scramble ? root.shown : root.value
            color: Theme.skyInk
            font.family: Theme.font
            font.pixelSize: root.sky * 0.0125
            font.features: { "tnum": 1 }
        }
    }
}
