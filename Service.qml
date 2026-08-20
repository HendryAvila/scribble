import QtQuick
import Quickshell
import Quickshell.Io
import "History.js" as History

Item {
    id: root

    property var history: []
    property string home: Quickshell.env("HOME")
    property string stateDir: home + "/.local/state/omarchy/scribble"
    property string historyPath: stateDir + "/history.json"
    property string pendingPath: stateDir + "/pending.json"
    property int historyLimit: 50
    property var checkPendingEntry: null

    function removeAt(index) {
        var i = Number(index);
        if (!isFinite(i) || i < 0 || i >= root.history.length) return;
        var entry = root.history[i];
        var next = root.history.slice();
        next.splice(i, 1);
        root.history = next;
        saveHistory();
        if (entry && entry.file) deletePng(entry.file);
    }

    function clear() {
        var removed = root.history.slice();
        root.history = [];
        saveHistory();
        for (var k = 0; k < removed.length; k++) {
            if (removed[k] && removed[k].file) deletePng(removed[k].file);
        }
    }

    function saveHistory() {
        historyFile.setText(JSON.stringify(root.history, null, 2) + "\n");
    }

    function deletePng(filePath) {
        if (!filePath) return;
        Quickshell.execDetached(["rm", "-f", String(filePath)]);
    }

    function ensureDir() {
        ensureDirProc.command = ["mkdir", "-p", root.stateDir];
        ensureDirProc.running = true;
    }

    function handlePending(text) {
        var raw = String(text || "").trim();
        if (!raw) return;
        var entry;
        try { entry = JSON.parse(raw); } catch (e) { clearPending(); return; }
        if (!entry || typeof entry !== "object" || !entry.file) { clearPending(); return; }
        checkPendingEntry = entry;
        checkFileProc.command = ["test", "-f", String(entry.file)];
        checkFileProc.running = true;
    }

    function commitPendingEntry() {
        var entry = checkPendingEntry;
        checkPendingEntry = null;
        if (!entry) return;
        var next = History.append(root.history, entry, root.historyLimit);
        var ev = History.evict(next, root.historyLimit);
        root.history = ev.keep;
        for (var j = 0; j < ev.removed.length; j++) {
            if (ev.removed[j] && ev.removed[j].file) deletePng(ev.removed[j].file);
        }
        saveHistory();
        clearPending();
    }

    function clearPending() {
        pendingFile.setText("");
    }

    Component.onCompleted: ensureDir()

    Process {
        id: ensureDirProc
        onExited: {
            historyFile.reload();
            pendingFile.reload();
        }
    }

    Process {
        id: checkFileProc
        onExited: function(exitCode) {
            if (exitCode === 0) root.commitPendingEntry();
            else { root.checkPendingEntry = null; root.clearPending(); }
        }
    }

    FileView {
        id: historyFile
        path: root.historyPath
        watchChanges: false
        printErrors: false
        atomicWrites: true
        onLoaded: root.history = History.load(text())
        onLoadFailed: root.history = []
    }

    FileView {
        id: pendingFile
        path: root.pendingPath
        watchChanges: true
        printErrors: false
        onLoaded: {
            var t = text();
            if (String(t || "").trim().length > 0) root.handlePending(t);
        }
        onLoadFailed: {}
        onFileChanged: pendingFile.reload()
    }
}
