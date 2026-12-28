pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live radio from all over the world, for the Pult's radio globe. The stations come from
// radio-browser.info through scripts/radio.sh, gathered into places (a dot on the globe each),
// and play in mpv. With the MPRIS script mpv shows up as a player like any other, so the
// Pult's Music and its card on screen show what the station is playing.
Singleton {
    id: root

    // nebula-config fills these in at build; as they are, plain mpv from PATH and no MPRIS
    readonly property string mpv: "@mpv@".startsWith("@") ? "mpv" : "@mpv@"
    readonly property string mprisScript: "@mprisScript@"

    property var places: [] // { lat, lon, name, country, stations: [{ name, url, tags, bitrate }] }
    property string lookup: "idle" // "loading", "found" or "offline"
    property var station: null // what is playing: a station and its place
    property var place: null
    readonly property bool playing: player.running

    // Asked for only when someone opens the globe
    function load() {
        if (lookup === "found" || lookup === "loading")
            return;
        lookup = "loading";
        fetcher.running = true;
    }

    // Stations half a degree apart or less share one dot: one city, mostly
    function gather(list) {
        const byCell = {};
        const found = [];
        for (const [name, url, lat, lon, country, state, tags, bitrate] of list) {
            const key = Math.round(lat * 2) + "," + Math.round(lon * 2);
            let place = byCell[key];
            if (!place) {
                place = byCell[key] = { lat: 0, lon: 0, name: "", country: country, stations: [], states: {} };
                found.push(place);
            }
            place.lat += lat;
            place.lon += lon;
            if (state)
                place.states[state] = (place.states[state] ?? 0) + 1;
            place.stations.push({ name: name.trim(), url: url, tags: tags, bitrate: bitrate });
        }
        for (const place of found) {
            place.lat /= place.stations.length;
            place.lon /= place.stations.length;
            const states = Object.keys(place.states).sort((a, b) => place.states[b] - place.states[a]);
            place.name = states[0] ?? place.country;
            // Where it is in space, for the globe: the same axes as shaders/radio-globe.frag
            const a = place.lat * Math.PI / 180, o = place.lon * Math.PI / 180;
            place.w = [Math.cos(a) * Math.sin(o), Math.sin(a), Math.cos(a) * Math.cos(o)];
            delete place.states;
        }
        return found;
    }

    Process {
        id: fetcher

        command: ["bash", Quickshell.shellPath("scripts/radio.sh")]
        stdout: StdioCollector {
            id: answer
        }
        onExited: code => {
            try {
                root.places = code === 0 ? root.gather(JSON.parse(answer.text)) : [];
            } catch (e) {
                root.places = [];
            }
            root.lookup = root.places.length ? "found" : "offline";
            if (root.lookup === "offline")
                retry.restart();
        }
    }

    Timer {
        id: retry

        interval: 60000
        onTriggered: root.load()
    }

    property var next: null // the command to start once the old station has quit

    function play(place, station) {
        root.place = place;
        root.station = station;
        const args = [root.mpv, "--no-video", "--no-terminal", "--force-media-title=" + station.name, "--script=" + Quickshell.shellPath("scripts/radio-title.lua")];
        if (!root.mprisScript.startsWith("@"))
            args.push("--script=" + root.mprisScript);
        args.push("--", station.url);
        if (player.running) {
            root.next = args;
            player.running = false;
        } else {
            player.command = args;
            player.running = true;
        }
    }

    // Stations rarely say who sings: where the artist goes, the station and its place
    function artist(player) {
        if (station && player?.metadata?.["xesam:url"] === station.url)
            return `📻 ${station.name} · ${place?.name ?? ""}`;
        return player?.trackArtist ?? "";
    }

    // Somewhere new: a random place, its most listened station
    function wander() {
        if (!places.length)
            return null;
        const place = places[Math.floor(Math.random() * places.length)];
        play(place, place.stations[0]);
        return place;
    }

    function stop() {
        root.next = null;
        player.running = false;
        station = null;
        place = null;
    }

    Process {
        id: player

        onExited: {
            if (root.next) {
                player.command = root.next;
                root.next = null;
                player.running = true;
            } else {
                // A station that won't play ends mpv at once
                root.station = null;
                root.place = null;
            }
        }
    }
}
