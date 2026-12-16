# uidoc

[![CI](https://github.com/Kuzm1ch-dev/uidoc/actions/workflows/ci.yml/badge.svg)](https://github.com/Kuzm1ch-dev/uidoc/actions/workflows/ci.yml)

Declarative UI for [Goose](https://github.com/aardappel/goose) — markup (`.uidoc`) + stylesheets (`.uiss`).

UI is **not** a browser. Files look like HTML/CSS for convenience; the tree is laid out and drawn by uidoc on top of the engine’s Nuklear `ui` backend.

## Quick start

```goose
import uidoc from "Kuzm1ch-dev/uidoc@v0.2.1";
// or: import uidoc from "github.com/Kuzm1ch-dev/uidoc@v0.2.1";

fn draw_hud(ctx: ui::Context, w: f32, h: f32) {
    uidoc::load_stylesheet_file("ui/hud.uiss");
    uidoc::load_markup_file("ui/hud.uidoc");
    uidoc::bind_set_text("title", "Drift");
    uidoc::begin_frame(w, h);
    uidoc::instantiate_markup();
    uidoc::end_frame(ctx);
}
```

Goose fetches the package into `~/.goose/pkg` on first use (`goose fetch` if you want it offline later). Prefer a **tag** pin (`@v0.2.1`); bump when you want a newer release.

All `load_*_file`, `<include src>`, and `<img src>` paths are **cwd-relative** (usually the repo / game root).

While developing uidoc itself, use a path instead:

```goose
import uidoc from "../uidoc";   // directory that contains uidoc.goose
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
| `uidoc.goose` | Package entry (`namespace uidoc`) |
| `uidoc_*.goose` | Package modules |
| `examples/gallery/` | Interactive widget gallery |
| `test/` | Headless fixtures + test runner |
| `docs/` | Guides |

## Examples

From the **repo root** (Goose with `gfx` / `ui`):

```bash
goose examples/gallery/gallery.goose
```

Loads `examples/gallery/gallery.uidoc` + dark/light `.uiss`, icons, shadows, scroll, themes, AA toggle.

## Tests

```bash
goose test/uidoc_test.goose
```

Headless layout/style/widget regressions (no window). CI runs the same command.

```bash
goose check uidoc.goose   # typecheck the package
```

## Features

- Flex layout (`row` / `column`, grow, space-between, stretch)
- Widgets: label, button, link, input, check, radio, select, bar, table, list, img, scroll
- `.uiss`: colors, padding, radius, border, gradient, box-shadow, transition, overflow, comma selectors
- Pseudo-classes: `:hover` / `:active` / `:focus` / `:disabled`
- `<include src>` fragments with `id-prefix`
- Panel `build_hash` helpers, hot-reload, modal overlay
- Images: png/bmp (+ jpeg where gfx allows); simple svg (`rect`/`circle`)
- Soft AA check/radio mark textures; scrollbar thumb
- Quality helpers: `suggested_ui_scale`, `default_convert_config`, 2× supersample blit
- `text-overflow: ellipsis`, `object-fit`
- Two-way binds: `bind:text`, `bind:value`
- Actions: `on:click="..."` + `uidoc::action_fired`

Latest release: see [CHANGELOG.md](CHANGELOG.md) (`v0.2.1`).

## Use from another project

**GitHub (usual):**

```goose
import uidoc from "Kuzm1ch-dev/uidoc@v0.2.1";
```

**Git submodule** (path import of a local checkout):

```bash
git submodule add https://github.com/Kuzm1ch-dev/uidoc.git uidoc
git submodule update --init --recursive
```

```goose
import uidoc from "./uidoc";
```

Point `load_*_file` paths at your game’s UI folder (cwd-relative).

## CI

GitHub Actions installs Goose `v2026.6` and runs:

```bash
goose check uidoc.goose
goose test/uidoc_test.goose
```

## Docs

- [Getting started](docs/getting-started.md) — panel lifecycle, binds, rebuilds
- [Gallery](examples/gallery/) — living reference for widgets & styles

## License

MIT — see [LICENSE](LICENSE).
