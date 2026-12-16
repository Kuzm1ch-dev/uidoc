# uidoc

[![CI](https://github.com/Kuzm1ch-dev/uidoc/actions/workflows/ci.yml/badge.svg)](https://github.com/Kuzm1ch-dev/uidoc/actions/workflows/ci.yml)

Declarative UI for [Goose](https://github.com/aardappel/goose) — markup (`.uidoc`) + stylesheets (`.uiss`), inspired by [s&box Razor Panels](https://sbox.game/dev/doc/ui/razor-panels/).

UI is **not** a browser. Files look like HTML/CSS for convenience; the tree is laid out and drawn by uidoc on top of the engine’s Nuklear `ui` backend.

## Quick start

```goose
import uidoc from "../uidoc/uidoc";   // path to this package

fn draw_hud(ctx: ui::Context, w: f32, h: f32) {
    uidoc::load_stylesheet_file("ui/hud.uiss");
    uidoc::load_markup_file("ui/hud.uidoc");
    uidoc::bind_set_text("title", "Drift");
    uidoc::begin_frame(w, h);
    uidoc::instantiate_markup();
    uidoc::end_frame(ctx);
}
```

### Markup (`.uidoc`)

```xml
<root id="hud" class="page">
  <label class="title" bind:text="title"/>
  <button id="btn.go" class="btn" on:click="go" text="Go"/>
</root>
```

### Stylesheet (`.uiss`)

```css
.page {
  direction: column;
  gap: 8;
  padding: 16;
  background: rgb(20, 22, 28);
}

.btn {
  background: rgb(70, 140, 220);
  border-radius: 8;
  padding: 8;
  box-shadow: 0 4 12 rgba(0, 0, 0, 120);
}
```

## Layout

| Path | Purpose |
|------|---------|
| `uidoc/` | Library package (`import uidoc from "./uidoc"`) |
| `examples/gallery/` | Widget gallery markup + themes + assets |
| `test/` | Headless layout/style fixtures |
| `docs/` | Guides |

## Run examples & tests

From this repo root (Goose + gfx/ui available):

```bash
goose uidoc_gallery.goose   # interactive widget gallery
goose uidoc_test.goose      # headless regressions
```

Gallery covers buttons, inputs, checks/radios, select, tables, flex, **images**, directional **box-shadows**, themes, and AA toggle.

## Features

- Flex layout (`row` / `column`, grow, space-between, stretch)
- Widgets: label, button, link, input, check, radio, select, bar, table, list, img, scroll
- `.uiss`: colors, padding, radius, border, gradient, box-shadow, transition, overflow
- Pseudo-classes: `:hover` / `:active` / `:focus` / `:disabled`
- `<include src>` fragments with `id-prefix`
- Panel `build_hash` helpers, hot-reload, modal overlay
- `text-overflow: ellipsis`, `object-fit`
- Two-way binds: `bind:text`, `bind:value`
- Actions: `on:click="..."` + `uidoc::action_fired`

Latest release: see [CHANGELOG.md](CHANGELOG.md) (`v0.2.0`).

## Use from another project

### Git submodule (recommended)

```bash
git submodule add https://github.com/Kuzm1ch-dev/uidoc.git uidoc
git submodule update --init --recursive
```

```goose
import uidoc from "./uidoc/uidoc";
```

### Sibling checkout

```
Projects/
  uidoc/           ← this repo
  goose-engine/
  Drift/
```

```goose
import uidoc from "../uidoc/uidoc";
```

Point `load_*_file` paths at your game’s UI folder (cwd-relative).

## CI

GitHub Actions installs Goose `v2026.6` and runs:

```bash
goose check uidoc/uidoc.goose
goose uidoc_test.goose
```

## Docs

- [Getting started](docs/getting-started.md) — panel lifecycle, binds, rebuilds
- [Gallery](examples/gallery/) — living reference for widgets & styles

## License

Same terms as your Goose / engine project unless otherwise noted.
