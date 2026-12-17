import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.bar
import qs.services
import qs.config

// «Калькулятор»: рахує qalc (libqalculate: одиниці, валюти, функції), а без нього -- простий
// обчислювач із services/Apps. Друкуєш одразу з клавіатури або тиснеш клавіші; Enter кладе
// приклад у журнал. Праворуч -- журнал або перетворення поточного числа (км, кг, °C, валюти).
// Вираз і журнал живуть у Пульті (calcText, calcLog), тож не губляться між пунктами.
Item {
    id: root

    required property var pult
    required property real s
    property var entry

    property string tab: "log"
    property string result: ""
    property var converted: [] // { label, value }
    property bool hasQalc: true

    // По чотири в ряд
    readonly property var keys: ["C", "(", ")", "⌫", "√", "^", "π", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ".", "%", "="]
    readonly property var conversions: [
        { label: "км → милі", expr: n => `${n} km / mi`, unit: "mi" },
        { label: "милі → км", expr: n => `${n} mi / km`, unit: "км" },
        { label: "кг → фунти", expr: n => `${n} kg / lb`, unit: "lb" },
        { label: "°C → °F", expr: n => `${n} °C to °F`, unit: "" },
        { label: "°F → °C", expr: n => `${n} °F to °C`, unit: "" },
        { label: "USD → ₴", expr: n => `${n} USD to UAH`, unit: "" },
        { label: "EUR → ₴", expr: n => `${n} EUR to UAH`, unit: "" },
        { label: "₴ → USD", expr: n => `${n} UAH to USD`, unit: "" }
    ]

    // Як показуємо -- як рахуємо
    function plain(text) {
        return text.replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/√/g, "sqrt").replace(/π/g, "pi").replace(/,/g, ".");
    }

    function press(key) {
        const t = root.pult.calcText;
        if (key === "C")
            root.pult.calcText = "";
        else if (key === "⌫")
            root.pult.calcText = t.slice(0, -1);
        else if (key === "=")
            commit();
        else if (key === "√")
            root.pult.calcText = t + "√(";
        else
            root.pult.calcText = t + key;
        field.forceActiveFocus();
    }

    function commit() {
        if (!result || !root.pult.calcText.trim())
            return;
        root.pult.calcLog = [{ expr: root.pult.calcText, result: result }].concat(root.pult.calcLog).slice(0, 30);
        root.pult.calcText = result.replace(/[^\d.eE+\-]/g, "") || root.pult.calcText;
    }

    // Число з відповіді qalc: «₴4541.4667» → 4541.47, «68 °F» лишаємо як є
    function tidy(text) {
        const number = Number(text.replace(/[^\d.eE+\-]/g, ""));
        if (/^[^\d\-]*-?[\d.]+(e[+\-]?\d+)?[^\d]*$/i.test(text) && Number.isFinite(number) && /[₴$€]/.test(text))
            return text.replace(/-?[\d.]+(e[+\-]?\d+)?/i, String(Math.round(number * 100) / 100));
        return text;
    }

    onVisibleChanged: field.forceActiveFocus()
    Component.onCompleted: {
        field.forceActiveFocus();
        evaluate.restart();
    }

    Connections {
        target: root.pult

        function onCalcTextChanged() {
            evaluate.restart();
        }
    }

    Timer {
        id: evaluate

        interval: 120
        onTriggered: {
            const text = root.plain(root.pult.calcText.trim());
            if (!text) {
                root.result = "";
                root.converted = [];
                return;
            }
            if (!root.hasQalc) {
                const value = Apps.sum(text + "+0");
                root.result = value === null ? "" : String(value);
                return;
            }
            // Сам вираз, а далі -- перетворення його значення; кожне окремим qalc
            const exprs = [text].concat(root.conversions.map(c => c.expr(`(${text})`)));
            qalc.command = ["sh", "-c", 'for e in "$@"; do LC_ALL=C qalc -t -s "precision 6" "$e" 2>/dev/null | tail -n 1; echo "@@"; done', "-"].concat(exprs);
            qalc.running = true;
        }
    }

    Process {
        id: qalc

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("@@\n").map(part => part.trim());
                const value = parts[0] ?? "";
                // qalc повертає сам вираз, коли рахувати нічого: «2+» → «2»
                const asked = root.plain(root.pult.calcText.trim());
                root.result = value && (value !== asked || /^-?[\d.]+$/.test(asked)) ? value : "";
                root.converted = root.conversions.map((c, i) => ({ label: c.label, value: root.tidy(parts[i + 1] ?? "") + (c.unit && parts[i + 1] ? " " + c.unit : "") })).filter(c => c.value && !/[a-z]{3,}/i.test(c.value.replace(/\b(mi|lb|km)\b/g, "")));
            }
        }
        onExited: code => {
            if (code === 127)
                root.hasQalc = false;
        }
    }

    // Перевірка, чи qalc є (до sysup його може не бути)
    Process {
        running: true
        command: ["sh", "-c", "command -v qalc"]
        onExited: code => {
            root.hasQalc = code === 0;
            evaluate.restart();
        }
    }

    // Вираз і відповідь
    Column {
        id: screen

        y: root.height * 0.1
        width: root.width
        spacing: 8 * root.s

        TextInput {
            id: field

            width: parent.width
            horizontalAlignment: Text.AlignRight
            text: root.pult.calcText
            onTextEdited: root.pult.calcText = text
            color: Qt.alpha(Theme.text, 0.7)
            selectionColor: Qt.alpha(root.pult.accent, 0.5)
            font.family: "Montserrat"
            font.pixelSize: Math.round(30 * root.s)
            clip: true
            focus: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    root.pult.open = false;
                else if (event.key === Qt.Key_Up)
                    root.pult.turn(-1);
                else if (event.key === Qt.Key_Down)
                    root.pult.turn(1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Equal)
                    root.commit();
                else
                    return;
                event.accepted = true;
            }

            Text {
                anchors.right: parent.right
                visible: !field.text
                text: root.hasQalc ? "друкуй: 2^10, sqrt(2), 5 km to mi, 100 USD to UAH" : "друкуй приклад"
                color: Qt.alpha(Theme.text, 0.3)
                font.family: "Montserrat"
                font.pixelSize: Math.round(20 * root.s)
            }
        }

        GradientText {
            anchors.right: parent.right
            maxWidth: parent.width
            horizontalAlignment: Text.AlignRight
            text: root.result || "0"
            tint: root.pult.accent
            font.pixelSize: Math.round((root.result.length > 12 ? 64 : 104) * root.s)
            opacity: root.result ? 1 : 0.35

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["wl-copy", root.result])
            }
        }

        Text {
            anchors.right: parent.right
            text: root.result ? "клік по числу -- скопіювати" : ""
            color: Qt.alpha(Theme.text, 0.35)
            font.family: "Montserrat"
            font.pixelSize: Math.round(14 * root.s)
        }
    }

    // Клавіші
    Grid {
        id: pad

        anchors.top: screen.bottom
        anchors.topMargin: 30 * root.s
        columns: 4
        spacing: 10 * root.s

        Repeater {
            model: root.keys

            Rectangle {
                id: key

                required property string modelData
                readonly property bool op: "÷×−+^%".includes(modelData)
                readonly property bool equals: modelData === "="

                width: 76 * root.s
                height: 66 * root.s
                radius: 18 * root.s
                color: equals ? root.pult.accent : area.pressed ? Qt.alpha(Theme.text, 0.2) : area.containsMouse ? Qt.alpha(Theme.text, 0.1) : Qt.alpha(Theme.text, 0.04)
                border.width: equals ? 0 : 1
                border.color: Qt.alpha(Theme.text, 0.08)

                Text {
                    anchors.centerIn: parent
                    text: key.modelData
                    color: key.equals ? "#050505" : key.op ? root.pult.accent : Theme.text
                    font.family: "Montserrat"
                    font.weight: key.op || key.equals ? Font.DemiBold : Font.Normal
                    font.pixelSize: Math.round(26 * root.s)
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.press(key.modelData)
                }
            }
        }
    }

    // Праворуч: журнал або перетворення
    Item {
        id: side

        anchors.left: pad.right
        anchors.leftMargin: 36 * root.s
        anchors.right: parent.right
        anchors.top: pad.top
        height: pad.height

        Row {
            id: tabs
            spacing: 20 * root.s

            Repeater {
                model: [{ id: "log", label: "Журнал" }, { id: "convert", label: "Перетворення" }]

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
                        font.pixelSize: Math.round(17 * root.s)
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

        Column {
            anchors.top: tabs.bottom
            anchors.topMargin: 20 * root.s
            width: side.width
            spacing: 14 * root.s
            visible: root.tab === "log"

            Text {
                visible: root.pult.calcLog.length === 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Тут з'являться приклади, щойно натиснеш Enter або =."
                color: Qt.alpha(Theme.text, 0.4)
                font.family: "Montserrat"
                font.pixelSize: Math.round(16 * root.s)
            }

            Repeater {
                model: root.pult.calcLog.slice(0, 8)

                Item {
                    required property var modelData
                    width: parent.width
                    height: 50 * root.s

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                        text: modelData.expr
                        color: Qt.alpha(Theme.text, 0.5)
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(15 * root.s)
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                        text: "= " + modelData.result
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(19 * root.s)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.pult.calcText = modelData.expr;
                            field.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Column {
            anchors.top: tabs.bottom
            anchors.topMargin: 20 * root.s
            width: side.width
            spacing: 14 * root.s
            visible: root.tab === "convert"

            Text {
                visible: root.converted.length === 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.hasQalc ? "Набери число -- тут буде воно в милях, фунтах, °F і гривнях." : "Перетворення вміє лише qalc (libqalculate)."
                color: Qt.alpha(Theme.text, 0.4)
                font.family: "Montserrat"
                font.pixelSize: Math.round(16 * root.s)
            }

            Repeater {
                model: root.converted

                Item {
                    required property var modelData
                    width: parent.width
                    height: 30 * root.s

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: Qt.alpha(Theme.text, 0.55)
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(15 * root.s)
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.value
                        color: Theme.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.round(17 * root.s)
                    }
                }
            }
        }
    }
}
