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

    // Канва, що перемальовується, коли міняється розмір чи стиль
    component Painter: Canvas {
        property string forSkin: ""
        visible: root.skin === forSkin
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
    }

    // Меркурій: термощит -- темні керамічні плитки, край з боку Сонця обпалений
    Painter {
        forSkin: "shield"
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const t = Math.max(10, root.sky * 0.024);
            for (let y = 0, r = 0; y < height; y += t, r++)
                for (let x = (r % 2) * -t / 2, k = 0; x < width; x += t, k++) {
                    const h = Math.abs(Math.sin(r * 12.9898 + k * 78.233) * 43758.5453) % 1;
                    c.fillStyle = "rgba(" + Math.round(22 + h * 10) + "," + Math.round(20 + h * 8) + "," + Math.round(18 + h * 6) + ",0.62)";
                    c.fillRect(Math.max(0, x) + 1, y + 1, Math.min(t, width - x) - 2, Math.min(t, height - y) - 2);
                }
            const g = c.createLinearGradient(0, 0, width * 0.35, 0);
            g.addColorStop(0, "rgba(255,140,40,0.22)");
            g.addColorStop(1, "rgba(255,140,40,0)");
            c.fillStyle = g;
            c.fillRect(0, 0, width, height);
        }
    }

    // Венера: сірчаний туман -- каламутна жовта картка з розмитими краями
    Repeater {
        model: root.skin === "haze" ? 4 : 0

        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: (index - 3) * root.sky * 0.004
            radius: root.sky * 0.012 + (3 - index) * root.sky * 0.004
            color: index === 3 ? Qt.rgba(0.55, 0.45, 0.12, 0.20) : Qt.rgba(0.75, 0.62, 0.20, 0.035)
        }
    }

    // Земля: туристична мапа -- папір, горизонталі рельєфу, роза вітрів на верхньому краї
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "map"
        color: Qt.rgba(0.92, 0.86, 0.74, 0.07)
        border.width: 1
        border.color: Qt.rgba(0.92, 0.86, 0.74, 0.22)
    }
    Painter {
        forSkin: "map"
        // трохи вище картки: роза вітрів сидить на її верхньому краї, як прикраса на куті мапи
        readonly property real rise: root.sky * 0.02
        x: 0
        y: -rise
        width: parent.width
        height: parent.height + rise
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.strokeStyle = "rgba(235,220,190,0.13)";
            c.lineWidth = 1;
            // горизонталі двох пагорбів: криві кільця з повільною хвилею
            c.save(); c.beginPath(); c.rect(0, rise, width, height - rise); c.clip();
            for (const [cx, cy, n] of [[width * 0.78, height * 0.72, 7], [width * 0.18, height * 0.25 + rise, 5]])
                for (let i = 1; i <= n; i++) {
                    const r = i * root.sky * 0.016;
                    c.beginPath();
                    for (let a = 0; a <= 6.3; a += 0.15) {
                        const w = r * (1 + 0.18 * Math.sin(a * 3 + i * 0.7) + 0.08 * Math.sin(a * 5 - i));
                        const x = cx + Math.cos(a) * w * 1.4, y = cy + Math.sin(a) * w;
                        if (a === 0) c.moveTo(x, y); else c.lineTo(x, y);
                    }
                    c.closePath();
                    c.stroke();
                }
            c.restore();
            // роза вітрів
            const s = root.sky * 0.016, x0 = width - s * 1.6, y0 = rise;
            c.strokeStyle = "rgba(235,220,190,0.5)";
            c.beginPath(); c.moveTo(x0, y0 - s); c.lineTo(x0, y0 + s); c.moveTo(x0 - s, y0); c.lineTo(x0 + s, y0); c.stroke();
            c.fillStyle = "rgba(235,220,190,0.8)";
            c.beginPath(); c.moveTo(x0, y0 - s * 1.2); c.lineTo(x0 - s * 0.25, y0); c.lineTo(x0 + s * 0.25, y0); c.closePath(); c.fill();
        }
    }

    // Енцелад: блакитне скло, чотири "тигрові смуги" на верхньому краї й пара над карткою
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "geyser"
        radius: root.sky * 0.004
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.80, 0.92, 1, 0.12) }
            GradientStop { position: 1; color: Qt.rgba(0.55, 0.75, 0.95, 0.05) }
        }
        border.width: 1
        border.color: Qt.rgba(0.80, 0.92, 1, 0.22)
    }
    Painter {
        forSkin: "geyser"
        // ширша догори: пара здіймається над карткою, а не над текстом
        readonly property real rise: root.sky * 0.09
        x: 0
        y: -rise
        width: parent.width
        height: parent.height + rise
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const s = root.sky * 0.01;
            for (let i = 0; i < 4; i++) {
                const x = width - s * (8 - i * 1.6), y = rise + s * 0.2;
                // струмінь пари: тане вгору
                const g = c.createLinearGradient(0, y, 0, y - s * 9);
                g.addColorStop(0, "rgba(220,240,255,0.22)");
                g.addColorStop(1, "rgba(220,240,255,0)");
                c.fillStyle = g;
                c.beginPath(); c.moveTo(x - s * 0.25, y); c.lineTo(x - s * 0.9, y - s * 9); c.lineTo(x + s * 0.9, y - s * 9); c.lineTo(x + s * 0.25, y); c.closePath(); c.fill();
                c.strokeStyle = "rgba(140,200,255,0.75)";
                c.lineWidth = Math.max(1, s * 0.22);
                c.beginPath(); c.moveTo(x - s * 1.6, y + s * 0.3); c.quadraticCurveTo(x, y - s * 0.4, x + s * 1.6, y + s * 0.2); c.stroke();
            }
        }
    }

    // Міранда: розколота кора -- зрізані кути, клаптики різних відтінків
    Painter {
        forSkin: "shards"
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const k = root.sky * 0.022, w = width, h = height;
            const outline = [[k, 0], [w * 0.62, 0], [w * 0.66, k * 0.35], [w, k * 0.35], [w, h - k], [w - k, h], [w * 0.3, h], [w * 0.26, h - k * 0.35], [0, h - k * 0.35], [0, k]];
            const path = pts => { c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])); c.closePath(); };
            path(outline);
            c.fillStyle = "rgba(150,190,195,0.07)";
            c.fill();
            c.save(); path(outline); c.clip();
            // клаптики рельєфу: кілька темніших і світліших багатокутників
            const patches = [[[0, h * 0.55], [w * 0.4, h * 0.42], [w * 0.55, h], [0, h]], [[w * 0.55, 0], [w, 0], [w, h * 0.38], [w * 0.7, h * 0.3]], [[w * 0.4, h * 0.42], [w * 0.7, h * 0.3], [w, h * 0.38], [w, h], [w * 0.55, h]]];
            const tones = ["rgba(20,30,32,0.28)", "rgba(190,220,225,0.06)", "rgba(10,18,20,0.18)"];
            patches.forEach((p, i) => { path(p); c.fillStyle = tones[i]; c.fill(); });
            c.restore();
            path(outline);
            c.strokeStyle = "rgba(190,225,230,0.30)";
            c.lineWidth = 1;
            c.stroke();
        }
    }

    // Тритон: рожево-фіолетовий азотний іній і косі темні смуги від струменів
    Rectangle {
        anchors.fill: parent
        visible: root.skin === "nitrogen"
        radius: root.sky * 0.004
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(0.90, 0.75, 0.86, 0.12) }
            GradientStop { position: 1; color: Qt.rgba(0.58, 0.52, 0.80, 0.06) }
        }
        border.width: 1
        border.color: Qt.rgba(0.92, 0.80, 0.90, 0.22)
    }
    Painter {
        forSkin: "nitrogen"
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const s = root.sky * 0.01;
            for (let i = 0; i < 6; i++) {
                const x = width * (0.45 + i * 0.1), y = height * (0.15 + (i % 3) * 0.08);
                const g = c.createLinearGradient(x, y, x + s * 7, y + s * 4);
                g.addColorStop(0, "rgba(40,20,40,0.55)");
                g.addColorStop(1, "rgba(40,20,40,0)");
                c.strokeStyle = g;
                c.lineWidth = Math.max(1.5, s * 0.55);
                c.beginPath(); c.moveTo(x, y); c.lineTo(x + s * 7, y + s * 4); c.stroke();
            }
        }
    }
}
