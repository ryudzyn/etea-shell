pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Таймер і секундомір Пульта. Рахує за мітками часу, а не тиками, тож не відстає, і живе
// тут, а не в самому Пульті: іде й тоді, коли Пульт закритий. Помодоро -- сервіс Focus.
Singleton {
    id: root

    property real now: Date.now()

    // Таймер
    property int length: 300 // секунд
    property bool timerRunning: false
    property real endsAt: 0 // мс, поки йде
    property real leftMs: length * 1000 // поки стоїть
    readonly property real timerLeft: Math.max(0, timerRunning ? endsAt - now : leftMs) / 1000
    readonly property real timerDone: length > 0 ? 1 - timerLeft / length : 0

    // Секундомір
    property bool watchRunning: false
    property real startedAt: 0
    property real banked: 0 // мс до останньої паузи
    property var laps: [] // мс від старту, найновіше перше
    readonly property real elapsed: (banked + (watchRunning ? now - startedAt : 0)) / 1000

    function setLength(seconds) {
        length = Math.max(0, Math.round(seconds));
        timerRunning = false;
        leftMs = length * 1000;
    }

    function toggleTimer() {
        if (timerRunning) {
            leftMs = Math.max(0, endsAt - Date.now());
            timerRunning = false;
        } else if (leftMs > 0) {
            now = Date.now();
            endsAt = now + leftMs;
            timerRunning = true;
        }
    }

    function resetTimer() {
        timerRunning = false;
        leftMs = length * 1000;
    }

    function toggleWatch() {
        if (watchRunning)
            banked += Date.now() - startedAt;
        else
            startedAt = now = Date.now();
        watchRunning = !watchRunning;
    }

    function lap() {
        if (watchRunning)
            laps = [elapsed * 1000].concat(laps).slice(0, 20);
    }

    function resetWatch() {
        watchRunning = false;
        banked = 0;
        laps = [];
    }

    // 4:05, 1:02:03; з десятими -- для секундоміра
    function clock(seconds, tenths) {
        const total = Math.floor(seconds);
        const h = Math.floor(total / 3600), m = Math.floor(total / 60) % 60, s = total % 60;
        const main = (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m).padStart(2, "0")) + ":" + String(s).padStart(2, "0");
        return tenths ? main + "." + Math.floor((seconds - total) * 10) : main;
    }

    function finish() {
        timerRunning = false;
        leftMs = length * 1000;
        announcer.exec(["sh", "-c", "notify-send -a Таймер 'Час вийшов' \"$1\"; pw-play /run/current-system/sw/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga 2>/dev/null", "-", clock(length) + " минуло"]);
    }

    Process {
        id: announcer
    }

    // Часто, лише поки щось іде: секундоміру потрібні десяті
    Timer {
        running: root.timerRunning || root.watchRunning
        repeat: true
        interval: root.watchRunning ? 50 : 250
        onTriggered: {
            root.now = Date.now();
            if (root.timerRunning && root.now >= root.endsAt)
                root.finish();
        }
    }
}
