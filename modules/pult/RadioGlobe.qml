import QtQuick
import QtQuick.Window
import Quickshell
import qs.services
import qs.config

// «Радіо»: жива Земля, на ній -- точки міст, де є радіостанції (radio-browser.info через
// Radio). Тягни -- крутиться в будь-який бік, коліщатко -- ближче, клік по точці -- грає
// її найпопулярніша станція, решта -- у списку. День і ніч на глобусі -- як зараз.
// Планета -- у порожній правій частині Пульта на всю висоту екрана; вкладка лишається
// списку станцій. Якщо праворуч тісно (вузький екран) -- глобус угорі вкладки, як раніше.
Item {
    id: root

    required property real s
    required property color accent

    Component.onCompleted: Radio.load()

    // Куди дивимось: широта й довгота центру, радіани; наближення
    property real lat0: (Radio.place?.lat ?? 50) * Math.PI / 180
    property real lon0: (Radio.place?.lon ?? 12) * Math.PI / 180
    property real zoom: 1
    property var shown: Radio.place // місто, чий список праворуч
    property var hovered: null

    // Де вкладка на екрані: від цього -- місце праворуч від неї
    property point origin: Qt.point(0, 0)
    function measure() {
        origin = root.mapToItem(null, 0, 0);
    }
    onWidthChanged: measure()
    Timer {
        // Пульт з'являється з невеликим зсувом -- міряємо, коли він став на місце
        interval: 450
        running: true
        onTriggered: root.measure()
    }
    readonly property real gap: 24 * s
    readonly property real roomW: Window.width - origin.x - root.width - gap
    readonly property bool outside: roomW > 420 * s

    // Праворуч глобус малюється на всю ширину екрана, а місце для нього (і для миші) --
    // праворуч від колонки; лівіше він м'яко тане за колонкою, а не обрізається
    readonly property real roomX: outside ? origin.x + width + gap : 0 // у координатах globe
    readonly property real roomWidth: outside ? roomW : width
    // Праворуч планета більша за місце й заходить за край екрана -- дзеркало планети Пульта зліва
    readonly property real side: outside ? Math.min(roomW * 1.2, globe.height * 0.9) : Math.min(globe.width, globe.height)
    // лівий край планети з запасом на сяйво атмосфери, правий -- за краєм екрана
    readonly property real cx: outside ? roomX + Math.max(side / 2 * 0.98 + 70 * s, roomW / 2) : globe.width / 2
    readonly property real cy: globe.height / 2
    readonly property real radius: side / 2 * 0.98 * zoom

    // ---- геометрія, та сама, що в shaders/radio-globe.frag ----
    function world(lat, lon) {
        const a = lat * Math.PI / 180, o = lon * Math.PI / 180;
        return [Math.cos(a) * Math.sin(o), Math.sin(a), Math.cos(a) * Math.cos(o)];
    }

    // Точка світу → екран: { x, y, z }, z > 0 -- з нашого боку
    function project(w) {
        const co = Math.cos(lon0), so = Math.sin(lon0), cl = Math.cos(lat0), sl = Math.sin(lat0);
        const tx = w[0] * co - w[2] * so, ty = w[1], tz = w[0] * so + w[2] * co;
        const ny = ty * cl - tz * sl, nz = ty * sl + tz * cl;
        return { x: cx + radius * tx, y: cy - radius * ny, z: nz };
    }

    // Найближче місто до точки екрана, не далі за кілька пікселів
    function pick(x, y) {
        let best = null, bestD = 16 * s;
        for (const place of Radio.places) {
            const p = project(place.w);
            if (p.z <= 0.05)
                continue;
            const d = Math.hypot(p.x - x, p.y - y);
            if (d < bestD) {
                best = place;
                bestD = d;
            }
        }
        return best;
    }

    // Плавно повернути глобус до міста (довгота -- коротшим шляхом)
    function fly(place) {
        let lon = place.lon * Math.PI / 180;
        while (lon - lon0 > Math.PI)
            lon -= 2 * Math.PI;
        while (lon - lon0 < -Math.PI)
            lon += 2 * Math.PI;
        flyLat.to = Math.max(-1.3, Math.min(1.3, place.lat * Math.PI / 180));
        flyLon.to = lon;
        flight.restart();
    }

    ParallelAnimation {
        id: flight

        NumberAnimation { id: flyLat; target: root; property: "lat0"; duration: 900; easing.type: Easing.InOutCubic }
        NumberAnimation { id: flyLon; target: root; property: "lon0"; duration: 900; easing.type: Easing.InOutCubic }
    }

    function tune(place) {
        root.shown = place;
        Radio.play(place, place.stations[0]);
    }

    // Сонце: над якою точкою воно в зеніті зараз (пори року й година)
    property var now: new Date()
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        onTriggered: root.now = new Date()
    }
    readonly property vector3d sun: {
        const start = Date.UTC(now.getUTCFullYear(), 0, 0);
        const day = (now.getTime() - start) / 86400000;
        const dec = -23.44 * Math.cos(2 * Math.PI / 365 * (day + 10));
        const lon = -(now.getUTCHours() + now.getUTCMinutes() / 60 - 12) * 15;
        const w = world(dec, lon);
        return Qt.vector3d(w[0], w[1], w[2]);
    }

    // Коліщатко над вкладкою -- її (список, глобус), а не Пульта: інакше в кінці списку
    // воно проскакує в Пульт і той перемикає розділ
    MouseArea {
        anchors.fill: parent
        onWheel: wheel => wheel.accepted = true
    }

    // ---- глобус ----
    Item {
        id: globe

        x: root.outside ? -root.origin.x : 0
        y: root.outside ? -root.origin.y : 0
        width: root.outside ? Window.width : root.width
        height: root.outside ? Window.height : Math.min(root.width, root.height * 0.76)
        clip: !root.outside

        // Планета випливає, коли відкриваєш вкладку
        property real shown: 0
        opacity: shown
        scale: 0.94 + 0.06 * shown
        Component.onCompleted: shown = 1
        Behavior on shown {
            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
        }

        // Чиста денна Земля без хмар: міста й узбережжя видно, а жива текстура з хмарами
        // (шпалери) ховає під ними пів Європи
        Image {
            id: earth

            visible: false
            source: "file://" + Quickshell.shellPath("assets/planets/2k_earth_daymap.jpg")
        }

        ShaderEffect {
            anchors.fill: parent

            property vector2d resolution: Qt.vector2d(width, height)
            property vector2d centre: Qt.vector2d(root.cx, root.cy)
            property real radius: root.radius
            property real lat0: root.lat0
            property real lon0: root.lon0
            property vector3d sun: root.sun
            property color rim: root.accent
            property var surface: earth
            // Де тане: зовсім прозоро -- повністю видно, у пікселях по x (вкладка внизу -- без танення)
            property vector2d fade: root.outside ? Qt.vector2d(root.roomX - 150 * root.s, root.roomX + 40 * root.s) : Qt.vector2d(-2, -1)

            fragmentShader: Qt.resolvedUrl("../../shaders/radio-globe.frag.qsb")
        }

        // Точки міст: одним шляхом, щоб і дві тисячі малювались швидко
        Canvas {
            id: dots

            anchors.fill: parent
            property real lat0: root.lat0
            property real lon0: root.lon0
            property real radius: root.radius
            property var places: Radio.places
            property var playing: Radio.place
            property var shown: root.shown
            property var hovered: root.hovered
            onLat0Changed: requestPaint()
            onLon0Changed: requestPaint()
            onRadiusChanged: requestPaint()
            onPlacesChanged: requestPaint()
            onPlayingChanged: requestPaint()
            onShownChanged: requestPaint()
            onHoveredChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const dot = Math.max(1.4, 1.7 * root.s * Math.sqrt(root.zoom));
                const front = [], edges = [];
                // Лівіше за місце глобуса точки тануть разом із ним (див. fade у шейдера)
                const left = root.outside ? root.roomX : -1e9;
                for (const place of places) {
                    const p = root.project(place.w);
                    if (p.z <= 0 || p.x < left - 60 * root.s || p.y < -dot || p.x > width + dot || p.y > height + dot)
                        continue;
                    (p.z > 0.3 && p.x > left ? front : edges).push(p);
                }
                // Кожна точка -- світлячок: м'яке сяйво кольору місця і світле ядро
                const draw = (list, r) => {
                    ctx.beginPath();
                    for (const p of list) {
                        ctx.moveTo(p.x + r, p.y);
                        ctx.arc(p.x, p.y, r, 0, 2 * Math.PI);
                    }
                    ctx.fill();
                };
                ctx.fillStyle = Qt.alpha(root.accent, 0.22);
                draw(front, dot * 2.6);
                ctx.fillStyle = Qt.rgba(root.accent.r * 0.3 + 0.7, root.accent.g * 0.3 + 0.7, root.accent.b * 0.3 + 0.7, 0.95);
                draw(front, dot);
                // Біля краю -- тьмяніше, точки ніби пірнають за обрій
                ctx.globalAlpha = 0.35;
                draw(edges, dot);
                ctx.globalAlpha = 1;

                // Те, що грає, -- з кільцем; вибране й під мишею -- більші
                for (const [place, ring] of [[hovered, false], [shown, false], [playing, true]]) {
                    if (!place)
                        continue;
                    const p = root.project(place.w);
                    if (p.z <= 0 || p.x < left)
                        continue;
                    ctx.beginPath();
                    ctx.arc(p.x, p.y, dot * 1.9, 0, 2 * Math.PI);
                    ctx.fillStyle = root.accent;
                    ctx.fill();
                    if (ring) {
                        ctx.beginPath();
                        ctx.arc(p.x, p.y, dot * 5, 0, 2 * Math.PI);
                        ctx.lineWidth = 1.5 * root.s;
                        ctx.strokeStyle = root.accent;
                        ctx.stroke();
                    }
                }
            }
        }

        // Назва міста під мишею
        Rectangle {
            readonly property var at: root.hovered ? root.project(root.hovered.w) : null
            visible: at !== null && at.z > 0
            x: Math.min(globe.width - width - 4, (at?.x ?? 0) + 12 * root.s)
            y: (at?.y ?? 0) - height - 8 * root.s
            width: hoverName.width + 16 * root.s
            height: hoverName.height + 8 * root.s
            radius: height / 2
            color: Qt.alpha(Theme.bg, 0.85)

            Text {
                id: hoverName
                anchors.centerIn: parent
                text: root.hovered ? `${root.hovered.name} · ${root.hovered.stations.length}` : ""
                color: Theme.text
                font.family: "Montserrat"
                font.pixelSize: Math.round(14 * root.s)
            }
        }

        MouseArea {
            id: hand

            x: root.roomX
            width: root.roomWidth
            height: parent.height
            hoverEnabled: true
            cursorShape: root.hovered ? Qt.PointingHandCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property real lastX: 0
            property real lastY: 0
            property real moved: 0

            onPressed: mouse => {
                flight.stop();
                lastX = mouse.x;
                lastY = mouse.y;
                moved = 0;
            }
            onPositionChanged: mouse => {
                if (pressed) {
                    const dx = mouse.x - lastX, dy = mouse.y - lastY;
                    moved += Math.abs(dx) + Math.abs(dy);
                    root.lon0 -= dx / root.radius;
                    root.lat0 = Math.max(-1.4, Math.min(1.4, root.lat0 + dy / root.radius));
                    lastX = mouse.x;
                    lastY = mouse.y;
                    root.hovered = null;
                } else {
                    root.hovered = root.pick(mouse.x + x, mouse.y);
                }
            }
            onExited: root.hovered = null
            onClicked: mouse => {
                if (moved > 6 * root.s)
                    return;
                const place = root.pick(mouse.x + hand.x, mouse.y);
                if (place)
                    root.tune(place);
            }
            onWheel: wheel => {
                root.zoom = Math.max(1, Math.min(8, root.zoom * Math.pow(1.0015, wheel.angleDelta.y)));
            }
        }

        Text {
            x: root.cx - width / 2
            y: root.cy - height / 2
            visible: Radio.lookup !== "found"
            text: Radio.lookup === "offline" ? "немає мережі" : "шукаю станції…"
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(17 * root.s)
        }
    }

    // ---- праворуч: місто, його станції, кнопки ----
    Item {
        id: info

        anchors.top: root.outside ? parent.top : globe.bottom
        anchors.topMargin: root.outside ? 0 : 14 * root.s
        anchors.bottom: parent.bottom
        width: parent.width

        Column {
            id: head

            width: parent.width - buttons.width - 16 * root.s
            spacing: 4 * root.s

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.shown?.name ?? "Радіо світу"
                color: Theme.text
                font.family: "Montserrat"
                font.weight: Font.Medium
                font.pixelSize: Math.round(24 * root.s)
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.shown ? `${root.shown.country} · ${root.shown.stations.length} ст.` : `${Radio.places.length} міст · тягни глобус, клікни точку`
                color: Qt.alpha(Theme.text, 0.55)
                font.family: "Montserrat"
                font.pixelSize: Math.round(15 * root.s)
            }
        }

        Row {
            id: buttons

            anchors.right: parent.right
            anchors.verticalCenter: head.verticalCenter
            spacing: 10 * root.s

            Repeater {
                model: [
                    { id: "wander", label: "🎲 Будь-де", on: Radio.lookup === "found" },
                    { id: "stop", label: "■ Стоп", on: Radio.playing }
                ]

                Rectangle {
                    required property var modelData
                    width: label.width + 26 * root.s
                    height: label.height + 14 * root.s
                    radius: height / 2
                    color: Qt.alpha(root.accent, area.containsMouse ? 0.28 : 0.14)
                    opacity: modelData.on ? 1 : 0.35

                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: parent.modelData.label
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(15 * root.s)
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.modelData.on
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (parent.modelData.id === "stop") {
                                Radio.stop();
                            } else {
                                const place = Radio.wander();
                                if (place) {
                                    root.shown = place;
                                    root.fly(place);
                                }
                            }
                        }
                    }
                }
            }
        }

        ListView {
            id: list

            anchors.top: head.bottom
            anchors.topMargin: 12 * root.s
            anchors.bottom: parent.bottom
            width: parent.width
            clip: true
            spacing: 2 * root.s
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown?.stations ?? []

            delegate: Rectangle {
                id: entry

                required property var modelData
                readonly property bool on: Radio.station?.url === modelData.url
                width: list.width
                height: 44 * root.s
                radius: 10 * root.s
                color: on ? Qt.alpha(root.accent, 0.2) : hover.containsMouse ? Qt.alpha(Theme.text, 0.06) : "transparent"

                Text {
                    id: mark
                    x: 12 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18 * root.s
                    text: entry.on ? "▶" : ""
                    color: root.accent
                    font.pixelSize: Math.round(13 * root.s)
                }

                Column {
                    anchors.left: mark.right
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * root.s
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: entry.modelData.name
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(16 * root.s)
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: text !== ""
                        text: [entry.modelData.tags, entry.modelData.bitrate ? entry.modelData.bitrate + " kbps" : ""].filter(t => t).join(" · ")
                        color: Qt.alpha(Theme.text, 0.45)
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(12 * root.s)
                    }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Radio.play(root.shown, entry.modelData)
                }
            }
        }
    }
}
