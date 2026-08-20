# Tasks: Scribble

Review Workload Forecast: ~700-900 LOC QML+JS total; delivery_strategy
`ask-on-risk`, budget 800 lines. Estimated at/near budget → single change,
no PR chain (competition entry is one repo, judged whole).

## Slice A — overlay canvas core (worker: scribble-a)

Owns: `Overlay.qml`, `CanvasSurface.qml`, `AnnotationModel.js`

- [ ] A1. AnnotationModel.js: shape model per design (addShape, undo, redo,
      canUndo, canRedo, serialize/deserialize; pure JS, no QML imports)
- [ ] A2. Overlay.qml: root Item, open/close/toggle, PanelWindow (Overlay
      layer, exclusive keyboard), capture via hyprctl+grim Process, state
      machine (closed/capturing/drawing/textEditing/copied + discardArmed),
      hint bar, export via grabToImage → saveToFile → wl-copy →
      pending.json → toast → close
- [ ] A3. CanvasSurface.qml: canvas replay painting from model, all six
      tools, live drag preview, pixelate getImageData mosaic with dataUrl
      snapshot, inline TextInput for text tool, full keyboard map

## Slice B — manifest, service, bar widget (worker: scribble-b)

Owns: `manifest.json`, `Service.qml`, `History.js`, `BarWidget.qml`,
`Panel.qml`, `README.md`, `LICENSE`

- [ ] B1. manifest.json exactly per design contract
- [ ] B2. History.js: load/append/evict per contract (pure JS)
- [ ] B3. Service.qml: startup load, pending.json mailbox watcher, eviction
      deletes PNGs, public history/removeAt/clear
- [ ] B4. BarWidget.qml + Panel.qml: pencil button, left=summon,
      right=history panel with thumbnails + Enter re-copy + Delete remove
- [ ] B5. README.md (install from host `omarchy plugin --help`, keymap
      table, screenshot placeholder section) + MIT LICENSE

## Integration (orchestrator)

- [ ] I1. Review both slices against spec; reconcile any contract drift
- [ ] I2. `omarchy plugin validate` in repo; `qmllint` all QML files
- [ ] I3. Install into ~/.config/omarchy/plugins/, rescan, live smoke:
      summon → draw every tool → copy → verify clipboard PNG; history panel
      re-copy; Esc discard paths
- [ ] I4. Screenshot for README + marketplace listing
- [ ] I5. Fix-forward anything the smoke test catches

## Key Learnings

(Recorded by phase agents at completion.)
