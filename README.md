# Scribble

Native screen annotation for Omarchy — capture your screen, draw arrows, boxes, text and redaction, copy the result, done. No external app, no window juggling. Trigger it from the bar or a keybind, dismiss with `Esc`, copy with `Enter` — like screenshot, but you get to scribble first.

## Install

Use the shell's plugin helper (verified on this machine):

```sh
omarchy plugin --help
# Plugin commands — Omarchy shell plugin and bar widget management:
#   omarchy plugin add [git-url] [--enable] [--yes]  Add a shell plugin from git

omarchy plugin add https://github.com/HendryAvila/scribble --enable
```

Fallback (no helper or offline):

```sh
git clone https://github.com/HendryAvila/scribble ~/.config/omarchy/plugins/hendry.scribble
```

Then enable it from the bar settings or `omarchy plugin enable hendry.scribble`.

### Suggested Hyprland bind

Add to `~/.config/hypr/hyprland.conf`:

```conf
bind = SUPER SHIFT, A, exec, omarchy-shell shell summon hendry.scribble '{}'
```

## Usage

- Click the pencil icon in the bar to summon. Right-click the icon to open recent annotations.
- Summon via command: `omarchy-shell shell summon hendry.scribble '{}'`.

## Keymap

| Key | Action |
|-----|--------|
| `p` | Pen |
| `a` | Arrow |
| `r` | Rectangle |
| `h` | Highlighter (35% opacity) |
| `b` | Pixelate / redact |
| `t` | Text — click to place, `Enter` commits, `Esc` cancels |
| `1`–`7` | Colors: 1 = theme accent, 2 white, 3 black, 4 red, 5 yellow, 6 green, 7 blue |
| `[` / `]` | Stroke width (2 / 4 / 8 px) |
| `Ctrl+Z` | Undo |
| `Ctrl+Shift+Z` | Redo |
| `y` / `Enter` / `Ctrl+C` | Copy composited PNG to `~/.local/state/omarchy/scribble/<epoch>.png`, copy to clipboard, close |
| `Esc` | Cancel text input → first press arms "press Esc again to discard" when shapes exist → second press (within 2 s) discards |

History lives in `~/.local/state/omarchy/scribble/history.json` (newest first, max 50). The bar's history panel shows 160×90 thumbnails with relative time; `Enter` re-copies, `Delete` removes. `Tab` / `Shift+Tab` switch panels.

## Screenshots

> Placeholder — add screenshots here.

![Scribble overlay](docs/screenshot-overlay.png)
![History panel](docs/screenshot-panel.png)

## Notes for the marketplace

- `id` is `hendry.scribble` — summon with `omarchy-shell shell summon hendry.scribble '{}'`.
- `kinds`: `overlay`, `service`, `bar-widget` (one manifest, three entry points).
- Theming follows `Color` / `Style` singletons; color `1` tracks `Color.accent`.

## License

MIT — see [LICENSE](LICENSE).
