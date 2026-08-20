import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import "AnnotationModel.js" as AM

Item {
    id: root
    property bool opened: false
    property string tool: "p"
    property int colorIndex: 0
    property color currentColor: Color.accent
    property int widthIndex: 1
    property int strokeWidth: 4
    property string capturePath: ""
    property string pendingMonitor: ""
    property bool discardArmed: false
    property bool textEditing: false
    property point textPos: Qt.point(0, 0)
    property var pendingEpoch: 0
    property string pendingPngPath: ""
    property int pendingW: 0
    property int pendingH: 0
    property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/scribble"
    property var widths: [2, 4, 8]
    property var colorList: [Color.accent, "#ffffff", "#000000", "#ef4444", "#eab308", "#22c55e", "#3b82f6"]
    property bool toastVisible: false

    onColorIndexChanged: updateColor()
    Component.onCompleted: updateColor()

    function updateColor() {
        var idx = Math.max(0, Math.min(colorIndex, colorList.length - 1))
        if (idx === 0) root.currentColor = Color.accent
        else root.currentColor = colorList[idx]
        if (canvasSurface) canvasSurface.currentColor = root.currentColor
    }

    function pickColorFromScreen() {
        // Sample the frozen screenshot at canvas center (where the loupe would be) via hyprpicker fallback:
        // simplest cross-tool reuse: sample bgImage pixel via Canvas helper already in CanvasSurface.
        // Ponytail: sample from frozen bg at current mouse via CanvasSurface helper, no extra deps.
        if (canvasSurface && canvasSurface.sampleColorAt) {
            var c = canvasSurface.sampleColorAt(canvasSurface.width/2, canvasSurface.height/2)
            if (c) { root.currentColor = c; canvasSurface.currentColor = c }
        }
        // Toggle picker: next click on canvas samples from bg pixel under cursor
        root._pickerArmed = true
        root.toastVisible = true; toastText.text = "click to pick color"; toastTimer.interval = 1200; toastTimer.restart()
        // Keep toast without auto-close of overlay
        toastTimer.onTriggered.connect(function oneOff(){ toastVisible=false; toastText.text="Copied"; toastTimer.interval=400; try{toastTimer.onTriggered.disconnect(oneOff)}catch(e){} })
    }
    property bool _pickerArmed: false

    function updateWidth() {
        root.strokeWidth = widths[widthIndex]
        if (canvasSurface) canvasSurface.strokeWidth = root.strokeWidth
    }

    function open(payloadJson) {
        root.discardArmed = false
        discardTimer.stop()
        toastTimer.stop()
        toastVisible = false
        root.textEditing = false
        textInput.visible = false
        AM.clear()
        if (canvasSurface) canvasSurface.clearAll()
        var epoch = Date.now()
        root.pendingEpoch = epoch
        root.capturePath = "/tmp/scribble-" + epoch + ".png"
        hyprctlProc.running = true
    }

    function close() {
        root.opened = false
        root.discardArmed = false
        discardTimer.stop()
        toastTimer.stop()
        toastVisible = false
        root.textEditing = false
        textInput.visible = false
        if (root.capturePath.length > 0) {
            cleanupProc.command = ["sh", "-c", "rm -f " + shellQuote(root.capturePath)]
            cleanupProc.running = true
        }
        bgImage.source = ""
        root.capturePath = ""
        Qt.callLater(function() { if (canvasSurface) canvasSurface.clearAll() })
    }

    function toggle() {
        if (root.opened) root.close()
        else root.open("{}")
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function doExport() {
        if (root.textEditing) return
        ensureDirProc.running = true
    }

    function performGrab() {
        var epoch = Date.now()
        root.pendingEpoch = epoch
        root.pendingPngPath = root.stateDir + "/" + epoch + ".png"
        root.pendingW = Math.round(exportContainer.width)
        root.pendingH = Math.round(exportContainer.height)
        exportContainer.grabToImage(function(result) {
            var ok = result.saveToFile(root.pendingPngPath)
            if (!ok) {
                console.warn("scribble saveToFile failed: " + root.pendingPngPath)
                return
            }
            wlCopyProc.command = ["sh", "-c", "wl-copy -t image/png < " + shellQuote(root.pendingPngPath)]
            wlCopyProc.running = true
        })
    }

    function writePendingAndFinish() {
        // Derive timestamp from the PNG filename (Date.now() as a QML
        // property loses precision, but the filename was built from the
        // same epoch local var and is exact). Store as STRING: QML
        // `property var history` round-trips Numbers through int32 QVariant
        // and truncates anything > 2^31, corrupting epoch-ms. ponytail:
        // keep the big number as a string until display time.
        var base = root.pendingPngPath.split("/").pop().replace(/\.png$/, "")
        var ts = base
        var obj = { file: root.pendingPngPath, timestamp: ts, width: root.pendingW, height: root.pendingH }
        var json = JSON.stringify(obj)
        pendingWriteProc.command = ["sh", "-c", "printf '%s' " + shellQuote(json) + " > " + shellQuote(root.stateDir + "/pending.json")]
        pendingWriteProc.running = true
    }

    Process {
        id: hyprctlProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var txt = String(text || "")
                var name = ""
                try {
                    var arr = JSON.parse(txt)
                    for (var i = 0; i < arr.length; i++) if (arr[i].focused) { name = arr[i].name; break }
                    if (!name && arr.length > 0) name = arr[0].name
                } catch (e) {}
                if (!name) name = ""
                root.pendingMonitor = name
                if (name) grimProc.command = ["grim", "-o", name, root.capturePath]
                else grimProc.command = ["grim", root.capturePath]
                grimProc.running = true
                try {
                    for (var s = 0; s < Quickshell.screens.length; s++) {
                        if (Quickshell.screens[s].name === name) { panel.screen = Quickshell.screens[s]; break }
                    }
                } catch (e2) {}
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0) {
                grimProc.command = ["grim", root.capturePath]
                grimProc.running = true
            }
        }
    }

    Process {
        id: grimProc
        onExited: function(exitCode) {
            if (exitCode !== 0) {
                console.warn("scribble grim failed code " + exitCode)
                return
            }
            bgImage.source = "file://" + root.capturePath
            root.opened = true
            root.tool = "p"
            root.colorIndex = 0
            root.widthIndex = 1
            root.updateColor()
            root.updateWidth()
            if (canvasSurface) {
                canvasSurface.tool = root.tool
                canvasSurface.currentColor = root.currentColor
                canvasSurface.strokeWidth = root.strokeWidth
                canvasSurface.requestRepaint()
            }
            Qt.callLater(function() { keyCatcher.forceActiveFocus() })
        }
    }

    Process {
        id: ensureDirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: root.performGrab()
    }

    Process {
        id: wlCopyProc
        onExited: root.writePendingAndFinish()
    }

    Process {
        id: pendingWriteProc
        onExited: {
            toastVisible = true
            toastTimer.restart()
        }
    }

    Process { id: cleanupProc }

    Timer {
        id: discardTimer
        interval: 2000
        repeat: false
        onTriggered: root.discardArmed = false
    }

    Timer {
        id: toastTimer
        interval: 400
        repeat: false
        onTriggered: {
            toastVisible = false
            root.close()
        }
    }

    PanelWindow {
        id: panel
        visible: root.opened
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        WlrLayershell.namespace: "omarchy-scribble"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore

        Item {
            id: exportContainer
            anchors.fill: parent
            Image {
                id: bgImage
                anchors.fill: parent
                fillMode: Image.Stretch
                asynchronous: false
                cache: false
            }
            CanvasSurface {
                id: canvasSurface
                anchors.fill: parent
                _pickerArmed: root._pickerArmed
                tool: root.tool
                currentColor: root.currentColor
                strokeWidth: root.strokeWidth
                bgImage: bgImage
                onPickerRequested: function(pos) {
                    // _pickerArmed click: sample bg at pos
                    if (canvasSurface && canvasSurface.sampleColorAt) {
                        var c2 = canvasSurface.sampleColorAt(pos.x, pos.y)
                        if (c2) { root.currentColor = c2; canvasSurface.currentColor = c2; canvasSurface.requestRepaint() }
                    }
                    root._pickerArmed = false
                    root.toastVisible = false
                }
                onTextRequested: function(pos) {
                    root.textPos = pos
                    root.textEditing = true
                    textInput.text = ""
                    textInput.x = pos.x
                    textInput.y = pos.y
                    textInput.visible = true
                    textInput.forceActiveFocus()
                }
            }
        }

        Rectangle {
            id: scrim
            anchors.fill: parent
            color: "#000000"
            opacity: 0.25
            z: -1
        }

        Rectangle {
            id: hintBar
            z: 2
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Style.space(14)
            height: Style.space(32)
            width: hintRow.width + Style.space(20)
            radius: Style.cornerRadius > 0 ? Style.cornerRadius : 10
            color: Color.menu.background
            border.color: Color.menu.border
            border.width: 1
            Row {
                id: hintRow
                anchors.centerIn: parent
                spacing: Style.space(10)
                Text { text: root.tool; color: Color.menu.text; font.family: Style.font.family; font.pixelSize: Style.font.title }
                // color picker: click opens eyedropper (samples pixel under cursor via hyprpicker on next click)
                MouseArea {
                    width: Style.space(14); height: Style.space(14)
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.pickColorFromScreen()
                    Rectangle { anchors.fill: parent; radius: 3; color: root.currentColor; border.color: Color.menu.border; border.width: 1 }
                }
                Text { text: root.strokeWidth + "px"; color: Color.menu.text; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                Text { visible: root.discardArmed; text: "press Esc again to discard"; color: Color.urgent; font.family: Style.font.family; font.pixelSize: Style.font.caption }
            }
        }

        Rectangle {
            id: toast
            z: 3
            visible: root.toastVisible
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Style.space(20)
            width: toastText.width + Style.space(20)
            height: Style.space(28)
            radius: Style.cornerRadius > 0 ? Style.cornerRadius : 8
            color: Color.menu.background
            border.color: Color.menu.border
            border.width: 1
            Text { id: toastText; anchors.centerIn: parent; text: "Copied"; color: Color.menu.text; font.family: Style.font.family; font.pixelSize: Style.font.title }
        }

        Rectangle {
            id: textInputBg
            visible: root.textEditing
            x: textInput.x - Style.space(4)
            y: textInput.y - Style.space(4) - textInput.height + Style.space(6)
            width: Math.max(Style.space(120), textInput.contentWidth + Style.space(16))
            height: textInput.contentHeight + Style.space(12)
            z: 4
            radius: 6
            color: Color.menu.background
            border.color: Color.menu.border
            border.width: 1
        }

        TextInput {
            id: textInput
            visible: false
            z: 5
            width: Math.max(Style.space(120), contentWidth + Style.space(8))
            color: root.currentColor
            font.family: Style.font.family
            font.pixelSize: Math.max(16, root.strokeWidth * 6)
            selectByMouse: true
            onAccepted: {
                var t = String(text).trim()
                if (t.length > 0) {
                    AM.addShape({ tool: "text", color: root.currentColor, at: [root.textPos.x, root.textPos.y], text: t, fontPx: Math.max(16, root.strokeWidth * 6), width: root.strokeWidth })
                    canvasSurface.requestRepaint()
                }
                root.textEditing = false
                visible = false
                text = ""
                keyCatcher.forceActiveFocus()
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    root.textEditing = false
                    textInput.visible = false
                    textInput.text = ""
                    event.accepted = true
                    keyCatcher.forceActiveFocus()
                }
            }
        }

        Item {
            id: keyCatcher
            focus: true
            z: 10
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: function(event) {
                if (root.textEditing) {
                    if (event.key === Qt.Key_Escape) {
                        root.textEditing = false
                        textInput.visible = false
                        textInput.text = ""
                        event.accepted = true
                        keyCatcher.forceActiveFocus()
                    }
                    return
                }
                var ctrl = event.modifiers & Qt.ControlModifier
                var shift = event.modifiers & Qt.ShiftModifier
                if (ctrl && event.key === Qt.Key_Z) {
                    if (shift) canvasSurface.doRedo()
                    else canvasSurface.doUndo()
                    event.accepted = true
                    return
                }
                if (ctrl && event.key === Qt.Key_C) { root.doExport(); event.accepted = true; return }
                if (event.key === Qt.Key_Escape) {
                    if (canvasSurface.hasShapes()) {
                        if (!root.discardArmed) { root.discardArmed = true; discardTimer.restart() }
                        else root.close()
                    } else root.close()
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.doExport(); event.accepted = true; return }
                if (event.text === "y") { root.doExport(); event.accepted = true; return }
                var txt = event.text
                if (txt === "p" || txt === "a" || txt === "r" || txt === "h" || txt === "b" || txt === "t") {
                    root.tool = txt
                    canvasSurface.tool = txt
                    event.accepted = true
                    return
                }
                if (event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                    root.colorIndex = event.key - Qt.Key_1
                    root.updateColor()
                    event.accepted = true
                    return
                }
                if (txt >= "1" && txt <= "7") {
                    root.colorIndex = Number(txt) - 1
                    root.updateColor()
                    event.accepted = true
                    return
                }
                if (txt === "[" || event.key === Qt.Key_BracketLeft) {
                    root.widthIndex = (root.widthIndex - 1 + root.widths.length) % root.widths.length
                    root.updateWidth()
                    event.accepted = true
                    return
                }
                if (txt === "]" || event.key === Qt.Key_BracketRight) {
                    root.widthIndex = (root.widthIndex + 1) % root.widths.length
                    root.updateWidth()
                    event.accepted = true
                    return
                }
            }
        }
    }
}
