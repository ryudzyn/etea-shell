import QtQuick
import qs.services
import qs.config

// Текст пісні як код (ідея з «Music in Code», lyrics.env): кожен рядок -- виклик, що
// друкується в такт співу. Перетворення -- правилами, без моделі, тож миттєво й для
// будь-якої пісні: «Hope runs dry» → hope.runsDry(); «I'm alive» → this.isAlive();
// «Don't let go» → !let.go(); питання → if (…) {}. Слова й час -- з Lyrics (LRCLIB).
Item {
    id: root

    required property real s
    required property color accent

    clip: true

    // Поверх вікон час потрібен щокадру, інакше слова друкуються ривками (Lyrics.hurry)
    property bool hurrying: false
    function watch() {
        if (visible !== hurrying) {
            hurrying = visible;
            hurrying ? Lyrics.hurry() : Lyrics.relax();
        }
    }
    onVisibleChanged: watch()
    Component.onCompleted: watch()
    Component.onDestruction: {
        if (hurrying)
            Lyrics.relax();
    }

    readonly property color ink: Theme.text
    readonly property color dim: Qt.tint(Theme.bg, Qt.alpha(Theme.text, 0.38))
    readonly property color punct: Qt.tint(Theme.bg, Qt.alpha(Theme.text, 0.55))
    readonly property color word: Theme.second
    readonly property int px: Math.round(15 * s)
    readonly property real rowH: Math.round(px * 1.75)

    // ---- рядок пісні → рядок коду ----
    readonly property var keywords: ["if", "while", "for", "return", "await", "let", "this", "new", "true", "false", "null", "repeat"]
    readonly property var nope: ["dont", "never", "no", "not", "cant", "wont", "не", "ніколи", "ні"]
    readonly property var glue: ["and", "but", "so", "then", "oh", "і", "й", "а", "та", "але", "о"]
    readonly property var mine: ["my", "your", "his", "her", "our", "their", "its", "мій", "моя", "моє", "мої", "твій", "твоя", "твоє", "твої", "наш", "наша", "ваш", "ваша"]
    readonly property var waits: ["wait", "waiting", "slowly", "someday", "forever", "tomorrow", "чекаю", "колись", "завтра", "повільно"]

    function words(text) {
        return text.toLowerCase().replace(/['’`]/g, "").match(/[a-z0-9À-ɏЀ-ӿ]+/g) || [];
    }

    function cap(w) {
        return w.charAt(0).toUpperCase() + w.slice(1);
    }

    function camel(ws) {
        return ws.map((w, i) => i ? cap(w) : w).join("");
    }

    function call(ws) {
        if (!ws.length)
            return "";
        let obj = ws[0];
        if (/^\d/.test(obj) || root.keywords.includes(obj))
            obj = "_" + obj;
        let rest = ws.slice(1);
        // «your soul goes cold» → your.soul.goesCold()
        if (root.mine.includes(ws[0]) && rest.length > 1) {
            obj += "." + rest[0];
            rest = rest.slice(1);
        }
        if (!rest.length)
            return obj + "()";
        // довгий рядок -- глибший шлях: you.know.whatYouDid()
        return rest.length > 4 ? `${obj}.${rest[0]}.${root.camel(rest.slice(1))}()` : `${obj}.${root.camel(rest)}()`;
    }

    function code(text, prev) {
        const t = (text || "").trim();
        if (!t || /^[\s♪♫.…·-]*$/.test(t))
            return "// ♪";
        if (prev && t.toLowerCase() === prev.trim().toLowerCase())
            return "repeat(); // ще раз";
        let ws = root.words(t);
        while (ws.length > 1 && root.glue.includes(ws[0]))
            ws = ws.slice(1);
        if (!ws.length)
            return "// " + t;
        const wait = ws.some(w => root.waits.includes(w));
        const neg = root.nope.includes(ws[0]);
        if (neg)
            ws = ws.slice(1);
        let expr;
        if (["i", "я"].includes(ws[0]))
            expr = ws.length > 1 ? "this." + root.camel(ws.slice(1)) + "()" : "this";
        else if (ws[0] === "im")
            expr = "this.is" + (ws.length > 1 ? root.cap(root.camel(ws.slice(1))) : "") + "()";
        else
            expr = root.call(ws) || "null";
        expr = (wait ? "await " : "") + (neg ? "!" : "") + expr;
        return /\?\s*$/.test(t) ? `if (${expr}) {}` : expr + ";";
    }

    // Увесь «файл» одразу: рахується раз на пісню, далі лише друк
    readonly property var codes: Lyrics.lines.map((l, i) => root.code(l.text, Lyrics.lines[i - 1]?.text))
    readonly property string title: Lyrics.player ? `// ${Lyrics.player.trackArtist || "?"} — ${Lyrics.player.trackTitle || "?"}` : "// тиша"
    readonly property string file: {
        const name = root.words(Lyrics.player?.trackTitle ?? "").slice(0, 4);
        return (name.length ? root.camel(name) : "silence") + ".js";
    }

    // ---- підсвітка ----
    function esc(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    function paint(c) {
        const span = (color, text, extra) => `<span style="color:${color};${extra || ""}">${text}</span>`;
        const re = /(\/\/.*$)|([A-Za-z_0-9À-ɏЀ-ӿ]+)|(\s+)|(.)/g;
        let out = "", m;
        while ((m = re.exec(c)) !== null) {
            if (m[1])
                out += span(root.dim, root.esc(m[1]), "font-style:italic");
            else if (m[2])
                out += span(root.keywords.includes(m[2]) ? root.word : c.charAt(re.lastIndex) === "(" ? root.accent : root.ink, m[2]);
            else if (m[3])
                out += m[3].replace(/ /g, "&nbsp;");
            else
                out += span(m[4] === "!" ? root.word : root.punct, root.esc(m[4]));
        }
        return out;
    }

    // Курсор блимає, лише коли не друкує
    property bool blink: true
    Timer {
        interval: 530
        running: root.visible
        repeat: true
        onTriggered: root.blink = !root.blink
    }

    // Скільки триває спів рядка: склади ÷ темп пісні. Темп -- медіана «складів за секунду»
    // по рядках без довгих пауз; рядок перед програшем так не розтягується на всю паузу,
    // а швидкий -- не випереджає спів. Не довше 90% часу до наступного рядка.
    function syllables(text) {
        return Math.max(1, (text.toLowerCase().match(/[aeiouyаеєиіїоуюяё]+/g) || []).length);
    }
    readonly property var paces: {
        const lines = Lyrics.lines;
        const gaps = lines.map((l, i) => (lines[i + 1]?.time ?? l.time + 4) - l.time);
        const syl = lines.map(l => root.syllables(l.text));
        const rates = gaps.map((g, i) => g >= 1 && g <= 8 ? syl[i] / g : 0).filter(r => r > 0).sort((a, b) => a - b);
        const rate = rates.length ? rates[Math.floor(rates.length / 2)] * 1.1 : 3;
        return gaps.map((g, i) => Math.max(0.4, Math.min(g * 0.9, syl[i] / rate)));
    }
    readonly property real typed: {
        if (Lyrics.lookup !== "found" || Lyrics.index < 0)
            return 1;
        const start = Lyrics.lines[Lyrics.index]?.time ?? 0;
        return Math.max(0, Math.min(1, (Lyrics.now + 0.15 - start) / (root.paces[Lyrics.index] || 1)));
    }
    readonly property bool typing: Lyrics.index >= 0 && root.typed < 1
    readonly property string current: {
        if (Lyrics.lookup !== "found" || Lyrics.index < 0)
            return "";
        const c = root.codes[Lyrics.index] ?? "";
        return c.slice(0, Math.ceil(c.length * root.typed));
    }

    // Вкладка файлу
    Item {
        id: tab

        width: fileName.width + 24 * root.s
        height: fileName.height + 12 * root.s

        Text {
            id: fileName
            anchors.centerIn: parent
            text: "♪ " + root.file
            color: Qt.alpha(Theme.text, 0.75)
            font.family: Theme.font
            font.pixelSize: Math.round(13 * root.s)
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            color: root.accent
        }
    }

    Rectangle {
        anchors.top: tab.bottom
        width: parent.width
        height: 1
        color: Qt.alpha(Theme.text, 0.1)
    }

    // Рядки: заголовок-коментар (рядок 1), далі код; видно останні, що влізли
    Column {
        id: rows

        anchors.top: tab.bottom
        anchors.topMargin: 10 * root.s
        width: parent.width

        readonly property int fit: Math.max(2, Math.floor((root.height - tab.height - 10 * root.s) / root.rowH))
        readonly property int last: Lyrics.lookup === "found" ? Lyrics.index + 1 : 1 // рядок файлу з курсором (0 -- заголовок)
        readonly property int first: Math.max(0, last - fit + 1)

        Repeater {
            model: Math.min(rows.fit, rows.last - rows.first + 1)

            Item {
                id: row

                required property int index
                readonly property int n: rows.first + index // номер у файлі, від 0
                readonly property bool here: n === rows.last
                width: rows.width
                height: root.rowH

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(root.accent, 0.08)
                    visible: row.here
                }

                Text {
                    width: 30 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: row.n + 1
                    color: row.here ? root.accent : root.dim
                    font.family: Theme.font
                    font.pixelSize: Math.round(12 * root.s)
                }

                Text {
                    x: 44 * root.s
                    width: parent.width - x - 8 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    textFormat: Text.RichText
                    font.family: Theme.font
                    font.pixelSize: root.px
                    text: {
                        let c;
                        if (row.n === 0)
                            c = Lyrics.lookup === "found" || !Lyrics.player ? root.title
                              : Lyrics.lookup === "loading" ? "// шукаю слова…"
                              : Lyrics.lookup === "offline" ? "// немає мережі" : "// слів до цієї пісні не знайшлось";
                        else
                            c = row.here ? root.current : root.codes[row.n - 1] ?? "";
                        const cursor = row.here && (root.typing || root.blink) ? `<span style="color:${root.accent}">▍</span>` : "";
                        return root.paint(c) + cursor;
                    }
                }
            }
        }
    }
}
