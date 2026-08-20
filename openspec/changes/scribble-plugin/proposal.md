# Proposal: Scribble — native screen annotation for Omarchy

## Why

Annotating the screen on Wayland has no good native answer: gromit-mpx is
X11-only, flameshot is a separate heavy app, and nothing integrates with the
Omarchy shell. The Omarchy community records demos, reports bugs, and pairs
constantly — every one of those flows needs arrows, boxes, and text on screen.
Of 575 marketplace plugins, zero do screen annotation.

## What

Scribble is a fullscreen `overlay` plugin plus a `service` (history) and a
`bar-widget` (toggle + recent annotations):

1. Summon (keybind or bar click) → Scribble freezes the focused monitor
   (grim), dims it, and gives a keyboard-first drawing surface.
2. Tools: pen, arrow, rectangle, highlighter, pixelate (redaction), text.
   Colors on `1..7`, width on `[`/`]`, undo `Ctrl+Z`, redo `Ctrl+Shift+Z`.
3. `y`/`Enter` → composite (screenshot + annotations) is saved as PNG,
   copied to the clipboard (wl-copy), added to history, overlay closes.
   `Esc` discards (double-Esc confirms when shapes exist).
4. History service keeps the last 50 PNGs under
   `~/.local/state/omarchy/scribble/`; bar widget right-click opens a panel
   to re-copy a past annotation.

## Non-goals (v1)

- No region-crop selection (fullscreen composite only).
- No multi-monitor spanning; focused monitor only.
- No editing/reopening a past annotation (history is copy-only).
- No OCR, no video, no upload integrations.

## Success criteria

- `omarchy plugin validate` passes; `qmllint` clean on all QML files.
- Live smoke: summon → draw one shape per tool → copy → paste into another
  app shows the composite; history panel re-copies.
- Every action keyboard-reachable; overlay uses theme Color/Style tokens.
- Marketplace-ready: manifest.json, README with screenshots, MIT license,
  safe install/removal (plugin lives in ~/.config/omarchy/plugins/).
