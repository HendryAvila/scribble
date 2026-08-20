# Spec: scribble

Capability `scribble` of plugin `hendry.scribble`.

## ADDED Requirements

### REQ-1: Summon and dismiss

The plugin SHALL register kinds `overlay`, `service`, and `bar-widget` in one
`manifest.json` (schemaVersion 1, id `hendry.scribble`).

The overlay SHALL expose `open(payloadJson)`, `close()`, and `toggle()` on its
root item, summonable via `omarchy-shell shell summon hendry.scribble '{}'`.

#### Scenario: summon captures focused monitor

- WHEN the user runs `omarchy-shell shell summon hendry.scribble '{}'`
- THEN the overlay captures the currently focused monitor with grim to a temp
  PNG and shows a fullscreen surface on that monitor: the frozen screenshot,
  dimmed, with a drawing surface on top.

#### Scenario: dismiss discards

- WHEN the user presses `Esc` with no committed shapes, THEN the overlay
  closes and nothing is saved.
- WHEN the user presses `Esc` with committed shapes, THEN the first `Esc`
  shows an inline "press Esc again to discard" hint and only the second
  `Esc` (within 2 s) closes without saving.

### REQ-2: Drawing tools

The overlay SHALL provide tools: pen (`p`), arrow (`a`), rectangle (`r`),
highlighter (`h`), pixelate (`b`), text (`t`).

- Pen/highlighter: freehand stroke; highlighter renders at ~35% opacity.
- Arrow: drag from tail to head; head rendered as a filled triangle.
- Rectangle: drag corner to corner; outline only, no fill.
- Pixelate: drag a region; on release the region of the composited image is
  replaced by a mosaic (box size ~12 px).
- Text: click places an inline text input at the cursor; `Enter` commits the
  text as a shape, `Esc` cancels the input without committing.

#### Scenario: drawing a shape

- WHEN a tool other than text is active and the user drags on the surface
- THEN a live preview follows the pointer, and the shape commits on release
  and remains visible until the overlay closes or it is undone.

### REQ-3: Style controls

- Colors on `1..7`: 1 = theme accent (`Color.accent` or equivalent singleton),
  then white, black, red, yellow, green, blue. Active color shown in a minimal
  on-screen hint bar.
- Stroke width on `[` / `]` cycling 2, 4, 8 px.

### REQ-4: Undo/redo

`Ctrl+Z` SHALL remove the last committed shape; `Ctrl+Shift+Z` SHALL re-apply
it. History depth: 50 shapes.

### REQ-5: Export

- WHEN the user presses `y`, `Enter`, or `Ctrl+C`
- THEN the composited image (screenshot + all shapes) SHALL be written as PNG
  to `~/.local/state/omarchy/scribble/<epoch>.png`, copied to the Wayland
  clipboard via `wl-copy -t image/png`, recorded in history, a short "Copied"
  confirmation SHALL be shown, and the overlay SHALL close.

### REQ-6: History service and bar widget

- The `service` entry SHALL own persistence: it loads and saves
  `~/.local/state/omarchy/scribble/history.json` (newest first, limit 50
  entries: `{file, timestamp, width, height}`) and deletes PNGs evicted from
  the limit.
- The `bar-widget` SHALL show a pencil icon. Left click summons the overlay.
  Right click opens a panel listing recent annotations (thumbnail, relative
  time); `Enter` on an entry re-copies that PNG to the clipboard.

### REQ-7: Theming and input

- All chrome (hint bar, text input, history panel) SHALL use Color/Style
  singletons like first-party plugins. Annotation color 1 SHALL follow the
  theme accent.
- Every action SHALL be reachable from the keyboard; the overlay SHALL take
  exclusive keyboard focus while open.
