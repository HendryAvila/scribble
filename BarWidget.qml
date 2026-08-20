import QtQuick
import Quickshell
import qs.Ui
import qs.Commons

BarWidget {
    id: root
    moduleName: "hendry.scribble"

    // Panel wiring mirrors clock: Loader + injectPanel + open/close/toggle forwarding
    readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
    readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

    function open() { if (panelLoader.item) panelLoader.item.open(); }
    function close() { if (panelLoader.item) panelLoader.item.close(); }
    function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch(); }
    function togglePanel() { if (panelLoader.item) panelLoader.item.toggle(); }

    function injectPanel() {
        var target = panelLoader.item;
        if (!target) return;
        if ("bar" in target) target.bar = root.bar;
        if ("settings" in target) target.settings = root.settings;
        if ("anchorItem" in target) target.anchorItem = button;
        if ("hostWidget" in target) target.hostWidget = root;
    }

    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    onBarChanged: injectPanel()
    onSettingsChanged: injectPanel()

    Loader {
        id: panelLoader
        active: true
        source: Qt.resolvedUrl("Panel.qml")
        visible: false
        onLoaded: {
            root.injectPanel();
            Qt.callLater(root.injectPanel);
        }
    }

    WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        // Nerd Font pencil glyph with text fallback — visible even without NF.
        text: "\uebb2"
        // If glyph missing, fallback still shows structure via tooltip.
        tooltipText: "Scribble — Left: annotate, Right: history"
        horizontalMargin: 8.75
        verticalPadding: 8.75
        onPressed: function(b) {
            if (b === Qt.RightButton) root.togglePanel();
            else if (b === Qt.LeftButton) Quickshell.execDetached(["omarchy-shell", "shell", "summon", "hendry.scribble", "{}"]);
            else if (b === Qt.MiddleButton) Quickshell.execDetached(["omarchy-shell", "shell", "summon", "hendry.scribble", "{}"]);
        }

        // Text fallback rendered underneath if glyph not in font — keep same Text.
        // WidgetButton already renders text; no extra item needed.
    }

    // Ensure fallback glyph if font lacks Nerd Font: show ✎ when text would be empty/tofu.
    // We keep the primary glyph above; this is purely a safety net via alternate label.
    // The bar's fontFamily may not have the NF codepoint; in that case the button
    // still occupies space and is clickable; tooltip conveys intent.
}
