import QtQuick
import Quickshell
import qs.config
import qs.modules.bar
import qs.services

// «Запуск»: програми -- зорі в сузір'ях (родини з services/Apps), з'єднані тонкими лініями
// найкоротшого дерева. Друкуєш -- зорі стають знайденим (там і обчислення, і вікна);
// ← → вибирають зорю, Enter запускає, коліщатко чи крапки гортають сузір'я, ↑ ↓ -- колесо.
// Вкладка «Емодзі»: клік копіює. Сам запуск -- Apps.run, тож лічба вподобань спільна з лончером.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string tab: "apps"
    property int page: 0
    property int chosen: 0
    readonly property int perPage: 14

    // Сторінки: кожне сузір'я, поділене по perPage зір
    readonly property var pages: {
        const out = [];
        for (const family of Apps.map())
            for (let i = 0; i < family.stars.length; i += perPage)
                out.push({ name: family.name, stars: family.stars.slice(i, i + perPage) });
        return out;
    }
    readonly property string query: field.text
    readonly property var stars: tab === "emoji" ? Apps.findEmoji(query || " ").slice(0, 24) : query ? Apps.search(query).slice(0, perPage) : pages[Math.min(page, pages.length - 1)]?.stars ?? []
    readonly property var current: stars[Math.min(chosen, stars.length - 1)] ?? null

    onStarsChanged: chosen = 0
    onTabChanged: field.text = ""

    function turnPage(step) {
        if (!query && tab === "apps" && pages.length)
            page = (page + step + pages.length) % pages.length;
    }

    function launch(star) {
        if (!star)
            return;
        Apps.run(star);
        root.pult.open = false;
    }

    // Місця зір: рівномірно-випадково, але щоразу однаково для того самого набору
    function seed(text) {
        let h = 2166136261;
        for (let i = 0; i < text.length; i++)
            h = Math.imul(h ^ text.charCodeAt(i), 16777619);
        return () => {
            h = Math.imul(h ^ (h >>> 15), 2246822507);
            h = Math.imul(h ^ (h >>> 13), 3266489909);
            return ((h ^= h >>> 16) >>> 0) / 4294967296;
        };
    }

    readonly property var spots: {
        const n = stars.length, random = seed(stars.map(st => st.label).join("|")), out = [];
        // Кандидати навмання, беремо найдальший від уже поставлених -- зорі не злипаються
        for (let i = 0; i < n; i++) {
            let best = null, bestGap = -1;
            for (let k = 0; k < 18; k++) {
                const p = { x: 0.07 + random() * 0.86, y: 0.1 + random() * 0.78 };
                const gap = out.reduce((m, q) => Math.min(m, Math.hypot((p.x - q.x) * 1.6, p.y - q.y)), 9);
                if (gap > bestGap) {
                    bestGap = gap;
                    best = p;
                }
            }
            out.push(best);
        }
        return out;
    }

    // Лінії: мінімальне кістякове дерево (Прім) -- так з'єднують зорі на мапах неба
    readonly property var links: {
        const n = spots.length, inTree = [0], out = [];
        if (n < 2)
            return out;
        const used = new Array(n).fill(false);
        used[0] = true;
        while (inTree.length < n) {
            let best = null;
            for (const a of inTree)
                for (let b = 0; b < n; b++)
                    if (!used[b]) {
                        const d = Math.hypot((spots[a].x - spots[b].x) * 1.6, spots[a].y - spots[b].y);
                        if (!best || d < best.d)
                            best = { a: a, b: b, d: d };
                    }
            used[best.b] = true;
            inTree.push(best.b);
            out.push(best);
        }
        return out;
    }

    Component.onCompleted: {
        // Почали друкувати на іншому пункті: ті літери -- початок пошуку
        if (root.pult.launcherSeed) {
            field.text = root.pult.launcherSeed;
            root.pult.launcherSeed = "";
        }
        field.forceActiveFocus();
    }

    GradientText {
        id: title

        y: root.height * 0.08
        text: "Відкрити будь-що"
        tint: root.pult.accent
        font.pixelSize: Math.round(60 * root.s)
    }

    // Пошук
    Item {
        id: searchBox

        anchors.top: title.bottom
        anchors.topMargin: 22 * root.s
        width: root.width
        height: 52 * root.s

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "search"
            size: Math.round(24 * root.s)
            tint: Qt.alpha(Theme.text, 0.6)
        }

        TextInput {
            id: field

            x: 40 * root.s
            width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            selectionColor: Qt.alpha(root.pult.accent, 0.5)
            font.family: "Montserrat"
            font.pixelSize: Math.round(24 * root.s)
            focus: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    root.pult.open = false;
                else if (event.key === Qt.Key_Up)
                    root.pult.turn(-1);
                else if (event.key === Qt.Key_Down)
                    root.pult.turn(1);
                else if (event.key === Qt.Key_Right && (event.modifiers & Qt.ControlModifier || !text))
                    root.chosen = (root.chosen + 1) % Math.max(1, root.stars.length);
                else if (event.key === Qt.Key_Left && (event.modifiers & Qt.ControlModifier || !text))
                    root.chosen = (root.chosen - 1 + root.stars.length) % Math.max(1, root.stars.length);
                else if (event.key === Qt.Key_Tab)
                    root.chosen = (root.chosen + 1) % Math.max(1, root.stars.length);
                else if (event.key === Qt.Key_PageDown)
                    root.turnPage(1);
                else if (event.key === Qt.Key_PageUp)
                    root.turnPage(-1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    root.launch(root.current);
                else
                    return;
                event.accepted = true;
            }

            Text {
                visible: !field.text
                text: root.tab === "emoji" ? "емодзі: серце, вогонь, кіт…" : "програма, 2+2, >команда, ?пошук"
                color: Qt.alpha(Theme.text, 0.35)
                font: field.font
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Qt.alpha(Theme.text, 0.15)
        }
    }

    // Вкладки
    Row {
        id: tabs

        anchors.top: searchBox.bottom
        anchors.topMargin: 22 * root.s
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "apps", label: "Програми" }, { id: "emoji", label: "Емодзі" }]

            Item {
                required property var modelData
                readonly property bool on: root.tab === modelData.id
                width: tabLabel.width
                height: tabLabel.height + 10 * root.s

                Text {
                    id: tabLabel
                    text: parent.modelData.label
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
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8 * root.s
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.tab = parent.modelData.id;
                        field.forceActiveFocus();
                    }
                }
            }
        }
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: tabs.verticalCenter
        visible: root.tab === "apps" && !root.query
        text: root.pages[root.page]?.name ?? ""
        color: Qt.alpha(root.pult.accent, 0.9)
        font.family: "Montserrat"
        font.pixelSize: Math.round(16 * root.s)
        font.letterSpacing: 1
    }

    // Небо з сузір'ям
    Item {
        id: sky

        anchors.top: tabs.bottom
        anchors.topMargin: 20 * root.s
        width: root.width
        height: 470 * root.s
        visible: root.tab === "apps"

        Canvas {
            id: lines

            anchors.fill: parent
            property var links: root.links
            property int chosen: root.chosen
            property color tint: root.pult.accent
            onLinksChanged: requestPaint()
            onChosenChanged: requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                for (const link of links) {
                    const a = root.spots[link.a], b = root.spots[link.b];
                    const touches = link.a === chosen || link.b === chosen;
                    g.strokeStyle = touches ? Qt.alpha(tint, 0.7) : Qt.alpha(Theme.text, 0.16);
                    g.lineWidth = touches ? 1.5 : 1;
                    g.beginPath();
                    g.moveTo(a.x * width, a.y * height);
                    g.lineTo(b.x * width, b.y * height);
                    g.stroke();
                }
            }
        }

        Repeater {
            model: root.stars

            Item {
                id: star

                required property var modelData
                required property int index
                readonly property bool on: root.chosen === index
                readonly property var spot: root.spots[index] ?? { x: 0.5, y: 0.5 }

                width: 120 * root.s
                height: 96 * root.s
                x: spot.x * sky.width - width / 2
                y: spot.y * sky.height - 28 * root.s

                Image {
                    id: icon
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: (star.on ? 60 : 48) * root.s
                    height: width
                    sourceSize: Qt.size(128, 128)
                    source: star.modelData.icon ?? ""
                    visible: status === Image.Ready
                    smooth: true

                    Behavior on width {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }
                }

                // Без значка -- сама зоря
                Spark {
                    visible: icon.status !== Image.Ready
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12 * root.s
                    size: (star.on ? 34 : 24) * root.s
                    color: star.on ? Theme.text : root.pult.accent
                }

                Spark {
                    visible: star.on && icon.status === Image.Ready
                    x: icon.x + icon.width - width * 0.4
                    y: -width * 0.3
                    size: 18 * root.s
                    glow: 1
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 66 * root.s
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: star.modelData.label
                    color: Qt.alpha(Theme.text, star.on ? 1 : 0.65)
                    font.family: "Montserrat"
                    font.pixelSize: Math.round(14 * root.s)
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.chosen = star.index
                    onClicked: root.launch(star.modelData)
                }
            }
        }

        MouseArea {
            z: -1
            anchors.fill: parent
            onWheel: wheel => root.turnPage(wheel.angleDelta.y > 0 ? -1 : 1)
        }
    }

    // Вибрана зоря -- великою
    Column {
        id: picked

        anchors.top: sky.bottom
        anchors.topMargin: 10 * root.s
        width: root.width - dots.width - 20 * root.s
        visible: root.tab === "apps"
        spacing: 6 * root.s

        GradientText {
            maxWidth: picked.width
            text: root.current?.label ?? (root.query ? "нічого не знайшлось" : "")
            tint: root.pult.accent
            font.pixelSize: Math.round(48 * root.s)
        }

        Text {
            width: picked.width
            elide: Text.ElideRight
            text: root.current?.app ? (root.current.app.comment || root.current.app.genericName || "") : root.current?.kind === "sum" ? "Enter -- скопіювати" : ""
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(18 * root.s)
        }
    }

    // Крапки сторінок
    Row {
        id: dots

        anchors.right: parent.right
        anchors.verticalCenter: picked.verticalCenter
        visible: root.tab === "apps" && !root.query
        spacing: 9 * root.s

        Repeater {
            model: root.pages.length

            Rectangle {
                required property int index
                width: (index === root.page ? 9 : 6) * root.s
                height: width
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: index === root.page ? root.pult.accent : Qt.alpha(Theme.text, 0.3)

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6 * root.s
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.page = parent.index
                }
            }
        }
    }

    // Емодзі
    Grid {
        anchors.top: tabs.bottom
        anchors.topMargin: 26 * root.s
        visible: root.tab === "emoji"
        columns: 8
        spacing: 10 * root.s

        Repeater {
            model: root.tab === "emoji" ? root.stars : []

            Rectangle {
                required property var modelData
                required property int index
                width: (root.width - 70 * root.s) / 8
                height: width
                radius: 14 * root.s
                color: index === root.chosen || emojiArea.containsMouse ? Qt.alpha(Theme.text, 0.1) : "transparent"
                border.width: index === root.chosen ? 1 : 0
                border.color: root.pult.accent

                Text {
                    anchors.centerIn: parent
                    text: parent.modelData.glyph
                    font.pixelSize: Math.round(44 * root.s)
                }

                MouseArea {
                    id: emojiArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.chosen = parent.index
                    onClicked: root.launch(parent.modelData)
                }
            }
        }
    }
}
