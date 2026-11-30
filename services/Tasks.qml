pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Your to-do list. If a Nebula Hub answers on this machine, it is the hub's Kanban (the same
// boards as on the phone): open cards, the ones "in progress" first, then the queue by due date.
// Without a hub it is ~/.config/etea/tasks.json, as before.
Singleton {
    id: root

    // Hub: http://127.0.0.1:8095, owner-only -- it wants the tailnet login of this machine's
    // owner in a header, which we read from tailscale at start (never written into the code)
    readonly property string hubUrl: "http://127.0.0.1:8095"
    property string owner: ""
    property bool hub: false
    property var state: ({ boards: [], cards: [] })
    property var hidden: [] // ticked cards the Logbook was asked to clear: they stay done in the hub
    property var before: ({}) // column a card was ticked from, so unticking puts it back there

    readonly property var items: hub ? hubItems : saved.items
    readonly property var hubItems: {
        const boards = {};
        for (const b of state.boards)
            if (!b.deleted)
                boards[b.id] = b;
        const today = new Date().toISOString().slice(0, 10);
        const recent = Date.now() - 12 * 3600 * 1000;
        const urgency = (a, b) => (a.due || "9999").localeCompare(b.due || "9999") || (b.priority || 0) - (a.priority || 0) || (a.order || 0) - (b.order || 0);
        const live = state.cards.filter(c => !c.deleted && !root.hidden.includes(c.id));
        const open = live.filter(c => c.column !== "done");
        const doing = open.filter(c => c.column === "doing").sort(urgency);
        const queue = open.filter(c => c.column !== "doing").sort(urgency);
        // ticked here a moment ago: stays in the list crossed out until the Logbook clears it
        const done = live.filter(c => c.column === "done" && (c.updated || 0) > recent);
        return doing.concat(queue, done).map(c => ({
            id: c.id,
            text: String(c.text || "").trim().split("\n")[0],
            done: c.column === "done",
            doing: c.column === "doing",
            board: boards[c.board]?.name ?? "",
            due: c.due || "",
            overdue: !!c.due && c.due < today && c.column !== "done",
            priority: c.priority || 0
        }));
    }

    // Для віджета з вибором дошки й списку: усі дошки й усі живі картки з їхньою колонкою
    readonly property var boardList: state.boards.filter(b => !b.deleted).map(b => ({ id: b.id, name: b.name }))
    readonly property var allCards: {
        const today = new Date().toISOString().slice(0, 10);
        const urgency = (a, b) => (a.due || "9999").localeCompare(b.due || "9999") || (b.priority || 0) - (a.priority || 0) || (a.order || 0) - (b.order || 0);
        const rank = { doing: 0, todo: 1 };
        return state.cards.filter(c => !c.deleted).sort((a, b) => (rank[a.column] ?? 2) - (rank[b.column] ?? 2) || urgency(a, b)).map(c => ({
            id: c.id,
            text: String(c.text || "").trim().split("\n")[0],
            done: c.column === "done",
            doing: c.column === "doing",
            column: c.column,
            boardId: c.board,
            due: c.due || "",
            overdue: !!c.due && c.due < today && c.column !== "done",
            priority: c.priority || 0
        }));
    }

    function card(id) {
        return state.cards.find(c => c.id === id);
    }
    function flip(c) {
        if (c.column === "done") {
            const back = before[c.id] ?? "todo";
            delete before[c.id];
            return Object.assign({}, c, { column: back });
        }
        before[c.id] = c.column;
        return Object.assign({}, c, { column: "done" });
    }
    function push(changed) {
        const now = Date.now();
        sync(changed.map(c => Object.assign({}, c, { updated: now })));
    }

    function add(text) {
        if (!text.trim())
            return;
        if (!hub) {
            saved.items = saved.items.concat([{ text: text.trim(), done: false }]);
            return;
        }
        const now = Date.now();
        push([{ id: now.toString(36) + Math.random().toString(36).slice(2, 8), board: "general", column: "todo", text: text.trim(), due: null, priority: 0, checklist: [], order: now, created: now, idea: null, deleted: false }]);
    }

    function toggle(index) {
        if (!hub) {
            saved.items = saved.items.map((task, i) => i === index ? { text: task.text, done: !task.done } : task);
            return;
        }
        const c = card(items[index]?.id);
        if (c)
            push([flip(c)]);
    }

    // Те саме за id картки хабу -- віджет показує не всі рядки, тож номер у списку не годиться
    function toggleCard(id) {
        const c = card(id);
        if (c)
            push([flip(c)]);
    }

    function remove(index) {
        if (!hub) {
            saved.items = saved.items.filter((task, i) => i !== index);
            return;
        }
        const c = card(items[index]?.id);
        if (c)
            push([Object.assign({}, c, { deleted: true })]);
    }

    function clearDone() {
        if (!hub) {
            saved.items = saved.items.filter(task => !task.done);
            return;
        }
        hidden = hidden.concat(items.filter(task => task.done).map(task => task.id));
    }

    // Sends what changed (or nothing) and takes the whole state back
    function sync(cards) {
        if (!owner)
            return;
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (xhr.status === 200) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    root.state = { boards: data.boards ?? [], cards: data.cards ?? [] };
                    root.hub = true;
                    return;
                } catch (e) {}
            }
            root.hub = false;
        };
        xhr.open("POST", hubUrl + "/api/tasks/sync");
        xhr.setRequestHeader("Content-Type", "application/json");
        xhr.setRequestHeader("tailscale-user-login", owner);
        xhr.send(JSON.stringify({ boards: [], cards: cards }));
    }

    Timer {
        interval: 30000
        running: root.owner !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sync([])
    }

    Process {
        running: true
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    root.owner = s.User?.[String(s.Self?.UserID)]?.LoginName ?? "";
                } catch (e) {}
            }
        }
    }

    FileView {
        path: `${Quickshell.env("HOME")}/.config/etea/tasks.json`
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: saved

            property var items: []
        }
    }
}
