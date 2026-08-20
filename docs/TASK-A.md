# Task A — Scribble overlay canvas core

Implement slice A of the Scribble Omarchy plugin (this repo): the fullscreen annotation overlay core.

You own EXACTLY these files: `Overlay.qml`, `CanvasSurface.qml`, `AnnotationModel.js`

## Spec

Read these first, they are the binding plan:
- `openspec/changes/scribble-plugin/specs/scribble/spec.md` (REQ-1..REQ-5, REQ-7)
- `openspec/changes/scribble-plugin/design.md` (architecture + Cross-slice contract)

Reference pattern to mirror for the overlay window and key handling:
`~/.local/share/omarchy/shell/plugins/clipboard/Clipboard.qml` (read it).
Theme singletons come from `qs.Ui` / `qs.Commons` (Color, Style, Border) as in that file.

Hard contract points:
- module naming: `hendry.scribble`
- Overlay root Item exposes `open(payloadJson)`, `close()`, `toggle()`
- Capture: `hyprctl monitors -j` → focused output → `grim -o <name> /tmp/scribble-<epoch>.png`
- Export: `grabToImage` on a container holding ONLY Image+Canvas (scrim and hint bar are siblings, NOT inside the export container); `saveToFile` `~/.local/state/omarchy/scribble/<epoch>.png` (create dir first), then `wl-copy -t image/png` via `sh -c` with single-quoted path, then write `~/.local/state/omarchy/scribble/pending.json` `{"file","timestamp","width","height"}`, toast "Copied" 400ms, close
- Tools `p/a/r/h/b/t`, colors `1..7` (1=theme accent), width `[` `]` cycle 2/4/8, `Ctrl+Z` / `Ctrl+Shift+Z`, `y|Enter|Ctrl+C` export, `Esc`: cancel text input → arm discard (hint, 2s) → close
- AnnotationModel.js is pure JS (no QML imports): addShape/undo/redo/canUndo/canRedo/serialize/deserialize, depth 50
- Pixelate: getImageData box mosaic 12px on commit; store dataUrl on the shape so replay is exact

## Boundaries

- Do NOT touch: `manifest.json`, `Service.qml`, `History.js`, `BarWidget.qml`, `Panel.qml`, `README.md`, `LICENSE`, `openspec/`, `docs/` (another worker owns those)
- No commits, no git push, no formatters, no project-wide test suites
- Do not redesign the contract; if something in the design is unimplementable as written, implement the closest working approach and record the deviation explicitly in your final report

## Acceptance

- The three files exist and implement REQ-1..REQ-5 and REQ-7 keyboard/theming rules
- `qmllint` passes on your files (cwd `/home/hendry/repos/scribble`; if it needs import paths: `qmllint -I ~/.local/share/omarchy/shell -I ~/.local/share/omarchy/shell/plugins ...`)
- You do NOT install the plugin or summon it; the orchestrator does integration smoke tests

## Output

Final reply: concise report — files written, deviations from design (if any), qmllint result, anything the orchestrator must wire at integration. If you make important discoveries or fix bugs, save them to Engram via the memory save tool with project: `scribble` before returning.
