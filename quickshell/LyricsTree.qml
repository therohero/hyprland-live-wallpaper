import QtQuick
import Quickshell.Services.Mpris

// Invisible hover area over one pine. Hover: the previous, current and next line of the
// track's lyrics (lrclib.net) above the tree. Without timed lyrics nothing happens.
// Track and artist are only sent out when the tree is hovered.
Item {
    id: tree
    width: 99
    height: 216

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string key: title && artist ? artist + "\n" + title : ""

    property var cache: ({})        // key -> [{time, text}] or null
    property var pending: ({})
    property var lyrics: null       // lines for the current key, null if none
    property int current: -1        // line being sung, -1 before the first one

    // short delay so a pointer slipping between branches does not make it flicker
    readonly property bool wanted: onTree.hovered
    property bool open: false
    onWantedChanged: {
        if (wanted) {
            closing.stop();
            open = true;
        } else {
            closing.restart();
        }
    }
    Timer {
        id: closing
        interval: 300
        onTriggered: tree.open = false
    }

    onOpenChanged: if (open) load()
    onKeyChanged: {
        lyrics = null;
        if (open)
            load();
    }

    function parse(text) {
        const lines = [];
        for (const raw of text.split("\n")) {
            const m = raw.match(/^\[(\d+):(\d+(?:\.\d+)?)\](.*)$/);
            if (m)
                lines.push({ time: Number(m[1]) * 60 + Number(m[2]), text: m[3].trim() || "♪" });
        }
        return lines.length ? lines : null;
    }

    // first result with timed lyrics and the right length (if the player tells it)
    function pick(results, length) {
        const best = results.find(r => r.syncedLyrics && (length <= 0 || Math.abs(r.duration - length) <= 4));
        return best ? parse(best.syncedLyrics) : null;
    }

    function line(i) {
        if (!lyrics || i >= lyrics.length)
            return "";
        return i < 0 ? "" : lyrics[i].text;
    }

    function load() {
        current = -1;
        const wantedKey = key;
        if (!wantedKey)
            return;
        if (cache[wantedKey] !== undefined) {
            lyrics = cache[wantedKey];
            follow();
            return;
        }
        if (pending[wantedKey])
            return;
        pending[wantedKey] = true;
        const length = player.lengthSupported ? player.length : 0;
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            delete tree.pending[wantedKey];
            if (request.status !== 200)
                return;     // network trouble: try again on the next hover
            let found = null;
            try {
                found = tree.pick(JSON.parse(request.responseText), length);
            } catch (e) {
                return;
            }
            tree.cache[wantedKey] = found;
            if (tree.key === wantedKey) {
                tree.lyrics = found;
                tree.follow();
            }
        };
        request.open("GET", "https://lrclib.net/api/search?track_name=" + encodeURIComponent(title)
            + "&artist_name=" + encodeURIComponent(artist));
        request.send();
    }

    function follow() {
        if (!lyrics || !player)
            return;
        const at = player.position + 0.3;
        let i = -1;
        while (i + 1 < lyrics.length && lyrics[i + 1].time <= at)
            i++;
        current = i;
    }
    Timer {
        interval: 250
        running: tree.open && tree.lyrics !== null
        repeat: true
        onTriggered: tree.follow()
    }

    HoverHandler { id: onTree }

    // one of the three lines
    component Line: Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        textFormat: Text.PlainText
        color: "#8c8c98"
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    Rectangle {
        visible: tree.open && tree.lyrics !== null
        // a little right of the tree's middle, clear of the taller trees on the left
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: 22
        anchors.bottom: parent.top
        anchors.bottomMargin: 8
        width: 270
        height: lines.height + 20
        radius: 16
        color: BarStyle.bg
        border.color: BarStyle.ridge
        border.width: 2

        Column {
            id: lines
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 5

            Line { text: tree.line(tree.current - 1) || " " }
            Line {
                text: tree.current < 0 ? "♪" : tree.line(tree.current)
                color: "#ffffff"
                font.pixelSize: 13
                font.bold: true
            }
            Line { text: tree.line(tree.current + 1) || " " }
        }
    }
}
