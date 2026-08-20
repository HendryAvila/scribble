# Task B — Scribble manifest, history service, bar widget, docs

Implement slice B of the Scribble Omarchy plugin (this repo): manifest, history service, bar widget, panel, docs.

You own EXACTLY these files: `manifest.json`, `Service.qml`, `History.js`, `BarWidget.qml`, `Panel.qml`, `README.md`, `LICENSE`

## Spec

Read these first, they are the binding plan:
- `openspec/changes/scribble-plugin/specs/scribble/spec.md` (REQ-1 manifest, REQ-6 history/bar, REQ-7 theming)
- `openspec/changes/scribble-plugin/design.md` — the Cross-slice contract is BINDING: exact manifest content, History.js API, pending.json mailbox pattern, Service.qml public surface

References to mirror (read them):
- First-party bar widgets: `~/.local/share/omarchy/shell/plugins/panels/clock/` (`BarWidget.qml`, `Panel.qml`) for the widget+panel wiring (Loader + injectPanel + open/close/toggle forwarding)
- A first-party service skeleton: `~/.local/share/omarchy/shell/plugins/services/` (e.g. battery or idle `Service.qml` + manifest)
- Theme singletons: `qs.Ui` / `qs.Commons` (Color, Style, Border)

Hard contract points:
- `manifest.json`: copy the JSON in design.md verbatim (id `hendry.scribble`, kinds `[overlay, service, bar-widget]`, entryPoints overlay/service/barWidget)
- `History.js` pure JS (no QML imports): `load(text)` tolerant → `[]`, `append(entries, entry, limit)`, `evict(entries, limit)` → `{keep, removed}`
- `Service.qml`: on start ensure `~/.local/state/omarchy/scribble/` exists, load `history.json` (FileView), watch `pending.json` (FileView watchChanges); on pending change: parse entry, confirm the PNG file exists, History.append, evict (delete removed PNGs via Process `rm`), save history.json, clear pending.json. Public: `property var history`, `function removeAt(index)`, `function clear()`
- `BarWidget.qml`: pencil icon button (Nerd Font glyph with text fallback), LeftButton → `Quickshell.execDetached(["omarchy-shell","shell","summon","hendry.scribble","{}"])`, RightButton → toggle Panel.qml
- `Panel.qml`: KeyboardPanel anchored to the bar widget; ListView of service history, 160x90 thumbnails (Image from file path), relative time; Enter → `wl-copy -t image/png < file` via `sh -c` single-quoted; Delete → `service.removeAt`. Escape closes, Tab switches panel (mirror clock panel)
- `README.md`: what/why, install instructions — first run `omarchy plugin --help` on this machine to get the exact install subcommand and use it (fallback: git clone into `~/.config/omarchy/plugins/hendry.scribble`), suggested Hyprland bind: `bind = SUPER SHIFT, A, exec, omarchy-shell shell summon hendry.scribble '{}'`, full keymap table (p a r h b t, 1-7, [ ], Ctrl+Z / Ctrl+Shift+Z, y/Enter/Ctrl+C, Esc), Screenshots section with placeholder, marketplace notes
- `LICENSE`: MIT, copyright hendry 2026

## Boundaries

- Do NOT touch: `Overlay.qml`, `CanvasSurface.qml`, `AnnotationModel.js`, `openspec/`, `docs/` (another worker owns those)
- No commits, no git push, no formatters, no project-wide test suites
- Do not redesign the contract; if something in the design is unimplementable as written, implement the closest working approach and record the deviation explicitly in your final report

## Acceptance

- The seven files exist; manifest matches the contract exactly
- `qmllint` passes on your QML files (cwd `/home/hendry/repos/scribble`; if it needs import paths: `qmllint -I ~/.local/share/omarchy/shell -I ~/.local/share/omarchy/shell/plugins ...`)
- You do NOT install the plugin or summon it; the orchestrator does integration smoke tests

## Output

Final reply: concise report — files written, deviations from design (if any), qmllint result, exact install command found, anything the orchestrator must wire at integration. If you make important discoveries or fix bugs, save them to Engram via the memory save tool with project: `scribble` before returning.
