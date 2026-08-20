# Design: Scribble

Reference implementation to mirror: `~/.local/share/omarchy/shell/plugins/clipboard/Clipboard.qml`
(first-party overlay: root `Item` + `open(payloadJson)`/`close()`/`toggle()` +
`PanelWindow` with `WlrLayershell.layer: WlrLayer.Overlay`,
`keyboardFocus: WlrKeyboardFocus.Exclusive`, `exclusionMode: ExclusionMode.Ignore`).

## File layout

```
~/repos/scribble/
├── manifest.json        # slice B
├── Overlay.qml          # slice A — entry point, window, capture, export
├── AnnotationModel.js   # slice A — shape model + undo/redo
├── CanvasSurface.qml    # slice A — canvas painting + tool interaction
├── Service.qml          # slice B — history persistence
├── History.js           # slice B — history parse/append/evict
├── BarWidget.qml        # slice B — bar icon
├── Panel.qml            # slice B — recent-annotations panel
├── README.md            # slice B
└── LICENSE              # MIT, slice B
```

## Cross-slice contract (BINDING — do not change without orchestrator)

`manifest.json` (owned by slice B, consumed by shell):

```json
{
  "schemaVersion": 1,
  "id": "hendry.scribble",
  "name": "Scribble",
  "version": "1.0.0",
  "author": "hendry",
  "license": "MIT",
  "description": "Native screen annotation: draw arrows, boxes, text and redaction over your screen, copy the result, done.",
  "kinds": ["overlay", "service", "bar-widget"],
  "entryPoints": { "overlay": "Overlay.qml", "service": "Service.qml", "barWidget": "BarWidget.qml" },
  "barWidget": { "displayName": "Scribble", "category": "Productivity", "allowMultiple": false, "defaultSection": "right" }
}
```

Module name everywhere: `hendry.scribble`.

History JSON at `~/.local/state/omarchy/scribble/history.json`:
`[{"file": "<abs path>", "timestamp": <epoch ms>, "width": <px>, "height": <px>}]` — newest first, max 50.

`History.js` API (slice B exports; slice A does NOT import it — Overlay talks
to files/processes only, the service owns the JSON):

- `load(text)` → array (tolerant parse, `[]` on garbage)
- `append(entries, entry, limit)` → new array
- `evict(entries, limit)` → `{keep: [...], removed: [...]}`

Overlay → history handoff: Overlay writes the PNG via `grabToImage`, then runs
`sh -c 'wl-copy -t image/png < file'` and appends its entry by rewriting
`history.json` through a small `sh` heredoc is FORBIDDEN (races with service).
Instead: Overlay asks the service through the shell IPC if available; if no
clean channel exists in Quickshell for plugin-to-plugin calls, Overlay writes
`~/.local/state/omarchy/scribble/pending.json` (single entry) and the service
FileView-watches that file, merges into history.json, and clears it.
Decision: **pending.json mailbox pattern** — simple, no IPC coupling.

`Service.qml` public surface (used by Panel/BarWidget):

- `property var history: []`
- `signal historyChanged()` (or rely on property binding)
- `function removeAt(index)`
- `function clear()`

## Overlay architecture (slice A)

State machine: `closed → capturing → drawing ⇄ textEditing → copied → closed`
plus `discardArmed` (first Esc with shapes).

1. `open(payloadJson)`: run `hyprctl monitors -j` (Quickshell.Io.Process or
   FileView on command output) → find `focused: true` output name →
   `grim -o <name> /tmp/scribble-<epoch>.png` → on exit, set `bgImage.source`,
   `opened = true`, focus key catcher.
2. Window: `PanelWindow`, anchors all true, `screen` bound to the focused
   `Quickshell.screens` entry when resolvable (fallback: default), layer
   `WlrLayer.Overlay`, exclusive keyboard focus, transparent background.
3. Content: `Image` (frozen screenshot, `fill: parent`) → `Rectangle`
   scrim `color: "#000000", opacity: 0.25` → `CanvasSurface` (fills parent,
   receives bg Image reference) → hint bar (bottom-center pill: tool, color
   swatch, width; Color/Style tokens) → inline `TextInput` for text tool.
4. Export: `grabToImage` on a container Item holding Image+scrim? NO — scrim
   must not be in the export. Export container = Item { Image; Canvas } inside
   the window but the scrim/hint bar live OUTSIDE that container (siblings,
   on top via z). `container.grabToImage(cb)` →
   `result.saveToFile(pngPath)` → `Process` `wl-copy -t image/png < pngPath`
   → write pending.json → toast "Copied" (400 ms) → `close()`.

### CanvasSurface / AnnotationModel

- Model: JS array of shape objects:
  `{tool:"pen"|"highlighter", color, width, points:[[x,y],...]}`
  `{tool:"arrow"|"rect", color, width, from:[x,y], to:[x,y]}`
  `{tool:"pixelate", from:[x,y], to:[x,y]}` (no color)
  `{tool:"text", color, at:[x,y], text, fontPx}`
- `AnnotationModel.js`: pure JS — `addShape`, `undo`, `redo`, `canUndo`,
  `canRedo`, `serialize`, `deserialize`. No QML imports (testable logic).
- Painting: single `Canvas` item; `onPaint` clears then replays ALL committed
  shapes from the model, then the in-progress drag shape. Model change →
  `requestPaint()`. Repaint-per-frame is fine at these shape counts.
  (ponytail: full-replay repaint; shape count is human-scale, no culling.)
- Arrowhead: compute head angle from last segment, filled triangle sized
  `width * 4`.
- Highlighter: `ctx.globalAlpha = 0.35` during that stroke, restore after.
- Pixelate: on commit (mouse release), `ctx.getImageData(rect)`, box-average
  in 12 px blocks in JS, `putImageData` back, THEN record shape as
  `{tool:"pixelate", ...}` and store the resulting dataURL on the shape so
  replay reproduces it exactly (`{tool:"pixelate", dataUrl, from, to}` —
  replay draws the image, never recomputes).
  (ponytail: getImageData JS mosaic; one-time cost per region, worst case a
  full-screen drag ~2M px ≈ tens of ms. Upgrade path: offscreen canvas
  two-pass if profiling shows pain.)
- Text: overlay TextInput positioned at click; commit → push shape, repaint
  via `ctx.fillText` with `Style.font` family, size = width * 6 (min 16).

### Keyboard map (final)

`p a r h b t` tools · `1..7` colors · `[` `]` width · `Ctrl+Z`/`Ctrl+Shift+Z`
undo/redo · `y`, `Enter`, `Ctrl+C` copy+close · `Esc` cancel-text → arm-discard
→ close. Keys handled in one `Keys.onPressed` on a focus item
(`Keys.priority: Keys.BeforeItem`), like Clipboard.qml.

## Service + bar widget (slice B)

- `Service.qml`: on start, ensure dir + load history.json via FileView;
  FileView `watchChanges` on `pending.json`; on change: read entry, move PNG
  already written by overlay (file is final), `History.append`, evict (delete
  removed PNGs via `Process rm`), save history.json. `retain` patterns: mirror
  how clipboard Service/other services keep singleton — check
  `~/.local/share/omarchy/shell/plugins/services/` for the service skeleton.
- `BarWidget.qml`: WidgetButton with pencil glyph (Nerd Font `\u{ebb2}` or
  text fallback "✎"), `onPressed` LeftButton →
  `Quickshell.execDetached(["omarchy-shell","shell","summon","hendry.scribble","{}"])`;
  RightButton → toggle `Panel.qml`.
- `Panel.qml`: KeyboardPanel anchored to the bar widget (mirror the clock
  panel pattern from the marketplace develop guide): ListView of history with
  160x90 thumbnails (Image source = file), relative time, `Enter` →
  `wl-copy -t image/png < file`, `Delete` → service.removeAt.
- README.md: what/why, install (`omarchy plugin install <git-url>` —
  confirm exact subcommand against `omarchy plugin --help` on the host;
  fallback: git clone into `~/.config/omarchy/plugins/hendry.scribble`),
  suggested Hyprland bind `bind = SUPER SHIFT, A, exec, omarchy-shell shell
  summon hendry.scribble '{}'`, keymap table, screenshots placeholder, MIT.

## Risks

- `grabToImage` on a layer-shell surface: standard QML, works — verify in
  smoke test; fallback: re-render composite offscreen (second hidden Item).
- `wl-copy` needs the PNG file path quoted — always build commands as argv
  arrays except the stdin redirect (single `sh -c` with the path
  single-quoted; paths are plugin-generated, no user input).
- Services mount at startup: keep Service.qml cheap (no timers beyond the
  FileView watcher).
- Exact `omarchy plugin install` UX may differ; README must match the host's
  `omarchy plugin --help`.
