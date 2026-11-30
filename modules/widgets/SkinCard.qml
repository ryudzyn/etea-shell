import QtQuick
import qs.config

// Підкладка під віджетом у стилі світу (Theme.skin). Лежить під вмістом віджета, тож
// нічого не перекриває; у звичайному вигляді її немає.
Item {
    id: root

    property real sky: 1080
    readonly property string skin: Theme.skin
    readonly property color accent: Theme.link

    visible: skin !== ""

    // Сонце: тепле темне скло з ледь світною облямівкою
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "sun"
        radius: 3
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.16, 0.04, 0, 0.55) }
            GradientStop { position: 1; color: Qt.rgba(0.10, 0.02, 0, 0.35) }
        }
        border.width: 1
        border.color: Qt.rgba(1, 0.59, 0.24, 0.18)
    }

    // Марсохід: кутові скоби замість рамки
    Repeater {
        model: root.skin === "rover" ? [[0, 0], [1, 1]] : []

        Item {
            required property var modelData
            readonly property real len: root.sky * 0.013
            readonly property real w: Math.max(1, root.sky * 0.0014)
            x: modelData[0] * (root.width - len)
            y: modelData[1] * (root.height - len)
            width: len
            height: len

            Rectangle { width: parent.len; height: parent.w; y: parent.modelData[1] * (parent.len - parent.w); color: root.accent }
            Rectangle { width: parent.w; height: parent.len; x: parent.modelData[0] * (parent.len - parent.w); color: root.accent }
        }
    }

    // Лід: холодне матове скло і морозний візерунок у куті
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "ice"
        radius: root.sky * 0.0055
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(0.82, 0.90, 1, 0.13) }
            GradientStop { position: 1; color: Qt.rgba(0.59, 0.71, 0.86, 0.05) }
        }
        border.width: 1
        border.color: Qt.rgba(0.88, 0.94, 1, 0.28)
    }
    Canvas {
        visible: root.skin === "ice"
        anchors.right: parent.right
        anchors.top: parent.top
        width: root.sky * 0.06
        height: width
        opacity: 0.55
        onWidthChanged: requestPaint()
        onVisibleChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            const s = width;
            c.reset();
            c.strokeStyle = "rgba(235,245,255,0.9)";
            c.lineWidth = Math.max(1, s / 64);
            // гілки інею з кута, кожна з кількома відгалуженнями
            const branch = (x, y, a, len, depth) => {
                const x2 = x + Math.cos(a) * len, y2 = y + Math.sin(a) * len;
                c.beginPath(); c.moveTo(x, y); c.lineTo(x2, y2); c.stroke();
                if (depth > 0) {
                    branch(x + (x2 - x) * 0.55, y + (y2 - y) * 0.55, a + 0.7, len * 0.45, depth - 1);
                    branch(x + (x2 - x) * 0.55, y + (y2 - y) * 0.55, a - 0.7, len * 0.45, depth - 1);
                }
            };
            for (const a of [2.2, 2.55, 2.95])
                branch(s, 0, a, s * 0.75, 2);
        }
    }

    // Сітка: темна підкладка в клітинку і світла смуга зліва
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "grid"
        color: Qt.rgba(0.04, 0.04, 0.04, 0.35)
    }
    Canvas {
        anchors.fill: parent
        visible: root.skin === "grid"
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.fillStyle = "rgba(255,255,255,0.035)";
            const step = Math.max(6, root.sky * 0.011);
            for (let x = 0; x < width; x += step)
                c.fillRect(Math.round(x), 0, 1, height);
            for (let y = 0; y < height; y += step)
                c.fillRect(0, Math.round(y), width, 1);
        }
    }
    Rectangle {
        visible: root.skin === "grid"
        width: Math.max(2, root.sky * 0.0028)
        height: parent.height
        color: root.accent
    }
}
