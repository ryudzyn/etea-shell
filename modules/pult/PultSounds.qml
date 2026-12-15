import QtQuick
import Quickshell
import Quickshell.Io

// Звуки Пульта (assets/sounds/pult-*.wav, синтез scripts/pult-sounds.sh), через pw-play.
// Не QtMultimedia: її SoundEffect будить FFmpeg з апаратним декодуванням через Vulkan, а з
// MANGOHUD=1 у середовищі (так у Nebula) шар MangoHud роняє весь Quickshell (2026-12-15).
// Короткі звуки -- окремим процесом і забули; гул заряду -- свій процес, бо його зупиняють.
Item {
    id: root

    function file(name) {
        return Quickshell.shellPath(`assets/sounds/pult-${name}.wav`);
    }

    function play(name) {
        if (name === "charge") {
            charge.running = false;
            restart.restart();
            return;
        }
        Quickshell.execDetached(["pw-play", "--volume", name === "tick" ? "0.45" : "0.6", file(name)]);
    }

    function stop(name) {
        if (name === "charge") {
            restart.stop();
            charge.running = false;
        }
    }

    Process {
        id: charge
        command: ["pw-play", "--volume", "0.7", root.file("charge")]
    }

    // Попередній гул має встигнути закінчитись, перш ніж почати новий
    Timer {
        id: restart
        interval: 30
        onTriggered: charge.running = true
    }
}
