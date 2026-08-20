import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Panel {
    id: root
    moduleName: "hendry.scribble"
    ipcTarget: "hendry.scribble"
    manageIpc: false

    property var anchorItem: null
    property var hostWidget: null
    readonly property var barIdentity: hostWidget || root

    readonly property var scribbleService: bar && bar.shell ? bar.shell.firstPartyServiceFor("hendry.scribble") : null
    readonly property var history: scribbleService ? scribbleService.history : []

    readonly property color contentForeground: bar ? bar.foreground : Color.foreground
    readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family

    property int selectedIndex: 0

    function open() {
        if (history.length > 0) selectedIndex = 0;
        root.controller.show();
        Qt.callLater(function() {
            if (root.opened) setCenterHoverRevealSuppressed(true);
            if (keyCatcher) keyCatcher.forceActiveFocus();
        });
    }

    function close() {
        setCenterHoverRevealSuppressed(false);
        root.controller.hide();
    }

    function toggle() {
        if (root.opened) root.close();
        else root.open();
    }

    function switchPanel(direction) {
        if (root.bar && typeof root.bar.switchPanelFrom === "function")
            return root.bar.switchPanelFrom(root.barIdentity, direction);
        return false;
    }

    function setCenterHoverRevealSuppressed(value) {
        if (root.bar && "centerHoverRevealSuppressed" in root.bar)
            root.bar.centerHoverRevealSuppressed = value;
    }

    function relativeTime(ts) {
        var now = Date.now();
        var diff = now - Number(ts);
        if (!isFinite(diff) || diff < 0) diff = 0;
        var s = Math.floor(diff / 1000);
        if (s < 60) return "just now";
        var m = Math.floor(s / 60);
        if (m < 60) return m + "m ago";
        var h = Math.floor(m / 60);
        if (h < 24) return h + "h ago";
        var d = Math.floor(h / 24);
        return d + "d ago";
    }

    function copyEntry(entry) {
        if (!entry || !entry.file) return;
        // Shell plumbing: paths are plugin-generated absolute file paths, no user input.
        // Use sh -c with single-quoted path for the stdin redirect.
        var q = Util.shellQuote(String(entry.file));
        Quickshell.execDetached(["sh", "-c", "wl-copy -t image/png < " + q]);
    }

    function activateSelected() {
        if (history.length === 0) return;
        var idx = Math.max(0, Math.min(selectedIndex, history.length - 1));
        copyEntry(history[idx]);
        root.close();
    }

    function deleteSelected() {
        if (history.length === 0 || !scribbleService) return;
        var idx = Math.max(0, Math.min(selectedIndex, history.length - 1));
        scribbleService.removeAt(idx);
        if (selectedIndex >= history.length) selectedIndex = Math.max(0, history.length - 1);
    }

    // Keep selection in bounds when history changes externally
    onHistoryChanged: {
        if (selectedIndex >= history.length) selectedIndex = Math.max(0, history.length - 1);
    }

    KeyboardPanel {
        id: panel
        anchorItem: root.anchorItem
        owner: root.barIdentity
        bar: root.bar
        open: root.opened
        centerOnBar: true
        focusTarget: keyCatcher
        contentWidth: panel.fittedContentWidth(Style.space(520))
        contentHeight: panel.fittedContentHeight(column.implicitHeight)

        PanelKeyCatcher {
            id: keyCatcher
            anchors.fill: parent
            onMoveRequested: function(dx, dy) {
                if (root.history.length === 0) return;
                if (dy !== 0) {
                    root.selectedIndex = (root.selectedIndex + dy + root.history.length) % root.history.length;
                    listView.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                }
            }
            onActivateRequested: root.activateSelected()
            onCloseRequested: root.close()
            onDeleteRequested: root.deleteSelected()
            onTabRequested: function(direction) { root.switchPanel(direction); }

            Column {
                id: column
                width: parent.width
                spacing: Style.space(10)

                PanelHero {
                    width: parent.width
                    title: "Scribble"
                    subtitle: root.history.length === 0 ? "No annotations yet" : root.history.length + " recent"
                    icon: "\uebb2"
                    iconColor: Color.foreground
                }

                ListView {
                    id: listView
                    width: parent.width
                    height: Math.min(contentHeight, Style.space(420))
                    clip: true
                    model: root.history
                    spacing: Style.space(6)
                    currentIndex: root.selectedIndex
                    highlightMoveDuration: 120

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: Style.space(98)
                        radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, 10) : 10
                        color: index === root.selectedIndex ? Color.composed("popups.selectedBackground", "", Color.accent, 0.18) : "transparent"
                        border.width: index === root.selectedIndex ? 1 : 0
                        border.color: Color.composed("popups.border", "", Color.foreground, 0.18)

                        Row {
                            anchors.fill: parent
                            anchors.margins: Style.space(6)
                            spacing: Style.space(10)

                            Image {
                                width: 160
                                height: 90
                                fillMode: Image.PreserveAspectCrop
                                source: modelData && modelData.file ? Util.fileUrl(modelData.file) : ""
                                asynchronous: true
                                cache: true
                                smooth: true
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Style.space(2)
                                width: parent.width - 160 - Style.space(22)

                                Text {
                                    width: parent.width
                                    text: modelData && modelData.file ? String(modelData.file).split("/").pop() : ""
                                    color: root.contentForeground
                                    font.family: root.contentFontFamily
                                    font.pixelSize: Style.font.body
                                    elide: Text.ElideMiddle
                                }
                                Text {
                                    text: modelData && modelData.timestamp ? root.relativeTime(modelData.timestamp) : ""
                                    color: Color.muted
                                    font.family: root.contentFontFamily
                                    font.pixelSize: Style.font.caption
                                }
                                Text {
                                    text: modelData ? ((modelData.width || 0) + "×" + (modelData.height || 0)) : ""
                                    color: Color.muted
                                    font.family: root.contentFontFamily
                                    font.pixelSize: Style.font.caption
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.selectedIndex = index;
                                root.activateSelected();
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.history.length === 0
                        text: "Draw something — press Super+Shift+A"
                        color: Color.muted
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.body
                    }
                }

                Text {
                    width: parent.width
                    visible: root.history.length > 0
                    text: "Enter: copy  •  Delete: remove  •  Esc: close  •  Tab: switch panel"
                    color: Color.muted
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
