import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import qs.modules.bar
import qs.services
import qs.config

// «Мережа»: полярне сяйво (шейдер pult-aurora) -- яскраве, коли зв'язок є, і жвавіше, коли
// йдуть дані; назва з'єднання великою, тип, швидкість лінку, адреса, ↓ ↑. Вкладки: «Мережа»
// (дріт, Wi-Fi, якщо є адаптер, VPN NetworkManager) і «Bluetooth» (те саме, що меню бару).
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string tab: "net"
    property real time: 0
    property var links: [] // { device, type, state, name } з nmcli
    property var main: null // головне з'єднання: { device, type, name, address, speed }
    property var vpns: [] // { name, uuid, active }
    property string asking: "" // мережа Wi-Fi, що чекає пароля
    property string wifiError: ""

    readonly property var wifi: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property var networks: (wifi?.networks.values ?? []).slice().sort((a, b) => b.connected - a.connected || b.signalStrength - a.signalStrength).slice(0, 6)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var known: Bluetooth.devices.values.filter(d => d.paired || d.connected).sort((a, b) => b.connected - a.connected).slice(0, 6)
    readonly property var nearby: Bluetooth.devices.values.filter(d => !d.paired && !d.connected && d.name && d.name !== d.address.replace(/:/g, "-")).slice(0, 4)
    readonly property bool online: main !== null
    readonly property real traffic: Math.min(1, (Machine.download + Machine.upload) / (5 * 1048576)) // 5 МБ/с -- уже бурхливо

    Component.onCompleted: {
        if (wifi)
            wifi.scannerEnabled = true;
        reader.running = true;
    }
    Component.onDestruction: {
        if (wifi)
            wifi.scannerEnabled = false;
        if (adapter?.discovering)
            adapter.discovering = false;
    }

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime * (1 + root.traffic * 4)
    }

    // Пристрої, головне з'єднання (за маршрутом за замовчуванням) і VPN -- одним запуском
    Process {
        id: reader

        command: ["sh", "-c", "nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device; echo @@; dev=$(ip route show default 2>/dev/null | awk '{print $5; exit}'); echo \"$dev\"; nmcli -g IP4.ADDRESS device show \"$dev\" 2>/dev/null | head -1; cat /sys/class/net/$dev/speed 2>/dev/null; echo @@; nmcli -t -f NAME,TYPE,ACTIVE,UUID connection show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [devPart, mainPart, conPart] = text.split("@@\n");
                // nmcli -t пише двокрапку в назві як «\:»
                const fields = l => l.replace(/\\:/g, "\u0001").split(":").map(f => f.replace(/\u0001/g, ":"));
                root.links = (devPart ?? "").trim().split("\n").filter(l => l).map(fields).filter(f => ["ethernet", "wifi"].includes(f[1])).map(f => ({ device: f[0], type: f[1], state: f[2], name: f[3] }));
                const [dev, address, speed] = (mainPart ?? "").trim().split("\n");
                const link = root.links.find(l => l.device === dev) ?? null;
                root.main = dev && link ? { device: dev, type: link.type, name: link.name || dev, address: (address ?? "").split("/")[0], speed: Number(speed) > 0 ? Number(speed) : 0 } : null;
                root.vpns = (conPart ?? "").trim().split("\n").map(fields).filter(f => f[1] === "vpn" || f[1] === "wireguard").map(f => ({ name: f[0], active: f[2] === "yes", uuid: f[3] }));
            }
        }
    }

    Timer {
        running: true
        repeat: true
        interval: 5000
        onTriggered: reader.running = true
    }

    Process {
        id: act

        stderr: StdioCollector {
            onStreamFinished: root.wifiError = text.trim().split("\n").pop() ?? ""
        }
        onExited: reader.running = true
    }

    ShaderEffect {
        id: aurora

        x: -120 * root.s
        y: root.height * 0.02
        width: root.width + 240 * root.s
        height: 420 * root.s

        property vector2d resolution: Qt.vector2d(width, height)
        property real time: root.time
        property real alive: root.online ? 1 : 0
        property color tint: root.pult.accent

        Behavior on alive {
            NumberAnimation { duration: 1200; easing.type: Easing.InOutCubic }
        }

        fragmentShader: Qt.resolvedUrl("../../shaders/pult-aurora.frag.qsb")
    }

    Column {
        id: headline

        y: aurora.y + aurora.height * 0.8
        width: root.width
        spacing: 6 * root.s

        GradientText {
            maxWidth: parent.width
            text: root.main?.name ?? "Немає зв'язку"
            tint: root.pult.accent
            font.pixelSize: Math.round(62 * root.s)
        }

        Text {
            text: root.main ? [root.main.type === "wifi" ? "Wi-Fi" : "Дріт", root.main.speed ? (root.main.speed >= 1000 ? root.main.speed / 1000 + " Гб/с" : root.main.speed + " Мб/с") : "", root.main.address].filter(x => x).join(" · ") : "жоден пристрій не під'єднаний"
            color: Qt.alpha(Theme.text, 0.6)
            font.family: "Montserrat"
            font.pixelSize: Math.round(18 * root.s)
        }

        Row {
            spacing: 30 * root.s
            topPadding: 8 * root.s
            visible: root.online

            Text {
                text: "↓ " + Machine.rate(Machine.download)
                color: Theme.text
                font.family: "Montserrat"
                font.pixelSize: Math.round(19 * root.s)
            }

            Text {
                text: "↑ " + Machine.rate(Machine.upload)
                color: Theme.text
                font.family: "Montserrat"
                font.pixelSize: Math.round(19 * root.s)
            }
        }
    }

    // Вкладки
    Row {
        id: tabs

        anchors.top: headline.bottom
        anchors.topMargin: 40 * root.s
        spacing: 30 * root.s

        Repeater {
            model: [{ id: "net", label: "Мережа" }, { id: "bt", label: "Bluetooth" }]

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
                    onClicked: root.tab = parent.modelData.id
                }
            }
        }
    }

    // Перемикач-іскра: Wi-Fi або Bluetooth
    SparkSwitch {
        anchors.right: parent.right
        anchors.verticalCenter: tabs.verticalCenter
        visible: root.tab === "net" ? root.wifi !== null : root.adapter !== null
        on: root.tab === "net" ? Networking.wifiEnabled : (root.adapter?.enabled ?? false)
        label: root.tab === "net" ? "Wi-Fi" : ""
        onToggled: {
            if (root.tab === "net")
                Networking.wifiEnabled = !Networking.wifiEnabled;
            else
                root.adapter.enabled = !root.adapter.enabled;
        }
    }

    // «Мережа»
    Column {
        anchors.top: tabs.bottom
        anchors.topMargin: 20 * root.s
        width: root.width
        spacing: 4 * root.s
        visible: root.tab === "net"

        Repeater {
            model: root.links.filter(l => l.type === "ethernet")

            Row_ {
                required property var modelData
                label: modelData.name || modelData.device
                detail: modelData.state === "connected" ? "під'єднано" : modelData.state === "unavailable" ? "кабель не вставлено" : modelData.state
                lit: modelData.state === "connected"
                icon: "plugs-connected"
            }
        }

        Repeater {
            model: Networking.wifiEnabled ? root.networks : []

            Row_ {
                required property var modelData
                label: modelData.name
                detail: modelData.connected ? "під'єднано" : modelData.known ? "відома" : modelData.security === WifiSecurityType.Open ? "відкрита" : "з паролем"
                lit: modelData.connected
                icon: modelData.signalStrength > 0.66 ? "wifi-high" : modelData.signalStrength > 0.33 ? "wifi-medium" : "wifi-low"
                onPicked: {
                    if (modelData.connected)
                        modelData.disconnect();
                    else if (modelData.known || modelData.security === WifiSecurityType.Open)
                        modelData.connect();
                    else
                        root.asking = modelData.name;
                }
            }
        }

        // Пароль до нової мережі -- просто тут
        Rectangle {
            visible: root.asking !== ""
            width: parent.width
            height: 50 * root.s
            radius: 12 * root.s
            color: Qt.alpha(Theme.text, 0.06)
            border.width: 1
            border.color: root.pult.accent

            TextInput {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 16 * root.s
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: Theme.text
                font.family: "Montserrat"
                font.pixelSize: Math.round(18 * root.s)
                onVisibleChanged: {
                    if (visible) {
                        text = "";
                        forceActiveFocus();
                    }
                }
                Keys.onReturnPressed: {
                    act.command = ["nmcli", "device", "wifi", "connect", root.asking, "password", text];
                    act.running = true;
                    root.asking = "";
                }
                Keys.onEscapePressed: root.asking = ""

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !password.text
                    text: "пароль до «" + root.asking + "», Enter"
                    color: Qt.alpha(Theme.text, 0.35)
                    font: password.font
                }
            }
        }

        Text {
            visible: root.wifiError !== ""
            text: root.wifiError
            color: root.pult.accent
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
        }

        Text {
            visible: root.wifi === null
            topPadding: 6 * root.s
            text: "Wi-Fi адаптера немає"
            color: Qt.alpha(Theme.text, 0.35)
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
        }

        Text {
            visible: root.vpns.length > 0
            topPadding: 18 * root.s
            text: "VPN"
            color: Qt.alpha(Theme.text, 0.45)
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
            font.letterSpacing: 1
        }

        Repeater {
            model: root.vpns

            Row_ {
                required property var modelData
                label: modelData.name
                detail: modelData.active ? "увімкнено" : ""
                lit: modelData.active
                icon: "lock"
                onPicked: {
                    act.command = ["nmcli", "connection", modelData.active ? "down" : "up", "uuid", modelData.uuid];
                    act.running = true;
                }
            }
        }
    }

    // «Bluetooth»
    Column {
        anchors.top: tabs.bottom
        anchors.topMargin: 20 * root.s
        width: root.width
        spacing: 4 * root.s
        visible: root.tab === "bt"

        Text {
            visible: root.adapter === null
            text: "Bluetooth адаптера немає"
            color: Qt.alpha(Theme.text, 0.4)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        Repeater {
            model: root.adapter?.enabled ? root.known : []

            Row_ {
                required property var modelData
                label: modelData.name || modelData.deviceName
                detail: (modelData.connected ? "під'єднано" : "") + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")
                lit: modelData.connected
                icon: modelData.connected ? "bluetooth-connected" : "bluetooth"
                onPicked: modelData.connected ? modelData.disconnect() : modelData.connect()
            }
        }

        Repeater {
            model: root.adapter?.enabled ? root.nearby : []

            Row_ {
                required property var modelData
                label: modelData.name
                detail: modelData.pairing ? "з'єднуємо…" : "новий, клік -- з'єднати"
                icon: "add"
                onPicked: {
                    if (!modelData.pairing)
                        modelData.pair();
                }
            }
        }

        Row_ {
            visible: root.adapter?.enabled ?? false
            label: root.adapter?.discovering ? "Шукаю пристрої…" : "Шукати пристрої"
            icon: "search"
            lit: root.adapter?.discovering ?? false
            onPicked: root.adapter.discovering = !root.adapter.discovering
        }
    }

    // Рядок списку: іскра-маркер, значок, назва, стан
    component Row_: Item {
        id: line

        property string label
        property string detail
        property string icon
        property bool lit: false
        signal picked

        width: parent?.width ?? 0
        height: 46 * root.s

        Rectangle {
            anchors.fill: parent
            radius: 10 * root.s
            color: Qt.alpha(Theme.text, area.containsMouse ? 0.06 : 0)
        }

        Spark {
            x: 6 * root.s
            anchors.verticalCenter: parent.verticalCenter
            size: (line.lit ? 18 : 12) * root.s
            color: line.lit ? root.pult.accent : Qt.alpha(Theme.text, 0.35)
            glow: line.lit ? 0.9 : 0
        }

        Icon {
            x: 40 * root.s
            anchors.verticalCenter: parent.verticalCenter
            name: line.icon
            size: Math.round(22 * root.s)
            tint: line.lit ? Theme.text : Qt.alpha(Theme.text, 0.6)
        }

        Text {
            x: 76 * root.s
            width: parent.width * 0.55
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: line.label
            color: Theme.text
            font.family: "Montserrat"
            font.weight: line.lit ? Font.Medium : Font.Normal
            font.pixelSize: Math.round(18 * root.s)
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10 * root.s
            anchors.verticalCenter: parent.verticalCenter
            text: line.detail
            color: line.lit ? root.pult.accent : Qt.alpha(Theme.text, 0.45)
            font.family: "Montserrat"
            font.pixelSize: Math.round(15 * root.s)
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: line.picked()
        }
    }

    // Повзунок-іскра: ліворуч -- вимкнено, праворуч -- увімкнено
    component SparkSwitch: Row {
        id: toggle

        property bool on
        property string label
        signal toggled

        spacing: 14 * root.s

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: (toggle.label ? toggle.label + " " : "") + (toggle.on ? "увімк." : "вимк.")
            color: Qt.alpha(Theme.text, 0.75)
            font.family: "Montserrat"
            font.pixelSize: Math.round(16 * root.s)
        }

        Item {
            width: 70 * root.s
            height: 30 * root.s

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 2
                color: Qt.alpha(Theme.text, 0.15)

                Rectangle {
                    width: knob.x + knob.width / 2
                    height: 2
                    color: toggle.on ? root.pult.accent : "transparent"
                }
            }

            Spark {
                id: knob
                x: toggle.on ? parent.width - width : 0
                anchors.verticalCenter: parent.verticalCenter
                size: 26 * root.s
                color: toggle.on ? Theme.text : Qt.alpha(Theme.text, 0.5)
                glow: toggle.on ? 1 : 0

                Behavior on x {
                    NumberAnimation { duration: 260; easing.type: Easing.OutBack }
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -8 * root.s
                cursorShape: Qt.PointingHandCursor
                onClicked: toggle.toggled()
            }
        }
    }
}
