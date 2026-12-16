# Getting started

Author UI with markup + CSS-like styles, drive it from Goose code. There is no HTML renderer — `.uidoc` / `.uiss` are parsed into a flex tree and drawn each frame.

## Panel lifecycle

1. Load stylesheet + markup once (or when theme changes).
2. Each frame: push binds → `begin_frame` → `instantiate_markup` → `end_frame`.
3. Read `action_fired` / `was_clicked` after the frame.

```goose
uidoc::load_stylesheet_file("ui/menu.uiss");
uidoc::load_markup_file("ui/menu.uidoc");

// per frame
uidoc::bind_set_text("name", player_name);
uidoc::begin_frame(w, h);
uidoc::instantiate_markup();
uidoc::end_frame(ui_ctx);

if uidoc::action_fired("start") {
    // ...
}
```

## Markup

Anything under `<root>` is the panel tree. Common tags:

| Tag | Role |
|-----|------|
| `div` / `row` / `column` | Flex containers |
| `label` | Text |
| `button` / `link` | Clickable |
| `input` | Text field |
| `check` / `radio` | Toggles |
| `select` / `option` | Dropdown |
| `img` | Texture from `src` |
| `bar` | Progress |
| `table` / `tr` / `td` | Columns |

Attributes:

- `id` — find + event target
- `class` — stylesheet selectors
- `text` / `bind:text` — static or bound string
- `bind:value` — numeric bind (checks, bars)
- `on:click` — action name
- `src` — image path (**cwd-relative**, same as `load_*_file` / `<include>`)

## Stylesheets

`.uiss` is a small CSS subset. Selectors are class / id based. Useful properties:

- layout: `direction`, `gap`, `padding`, `width` / `height`, `grow`, `justify-content`, `align-items`
- paint: `background`, `background-gradient`, `color`, `border-width`, `border-color`, `border-radius`
- effects: `box-shadow: offset-x offset-y blur color` (negative offsets = top / left; soft approx, not gaussian)
- selectors: `.class`, `#id`, `tag`, comma lists (`check, .toggle`), `:hover` / `:active` / `:focus` / `:disabled`
- motion: `transition` (seconds) or `transition-ms`

Directional shadows:

```css
.shadow-bottom { box-shadow:  0  8 14 rgba(0, 0, 0, 160); }
.shadow-top    { box-shadow:  0 -8 14 rgba(0, 0, 0, 160); }
.shadow-left   { box-shadow: -8  0 14 rgba(0, 0, 0, 160); }
.shadow-right  { box-shadow:  8  0 14 rgba(0, 0, 0, 160); }
```

## Binds

Push values before instantiate:

```goose
uidoc::bind_set_text("title", "Hello");
uidoc::bind_set_value("hp", 0.8);
```

In markup: `bind:text="title"`, `bind:value="hp"`.

Text fields also use `uidoc::drive_text_field(id, buffer, dt)` for caret / editing.

## Render quality

uidoc draws **vector primitives** (rects, circles, lines) through Nuklear → gfx. There is no Skia/Pathfinder backend: edge AA comes from `ui::ConvertConfig`, and on 1× Windows displays small widgets still look stair-stepped unless you supersample.

Helpers in `uidoc_host`:

```goose
ui::set_scale(ctx, uidoc::suggested_ui_scale());
let cfg = uidoc::default_convert_config(true); // 64 circle/arc segments + line/shape AA
```

For gallery-grade smoothness: keep layout in **screen units**, set `ui::set_scale(ctx, suggested_ui_scale() * 2)`, render into a `COLOR_TARGET` of size `screen * scale` via `uidoc::ss_begin`, then `uidoc::blit_ss_to_screen` with a linear sampler (see `examples/gallery/gallery.goose`). Toggle AA off for a crisp 1× path. Keep the font bake near CSS `font-size` (gallery uses 16px) — a larger bake only widens glyphs while boxes stay the same.

Limits: `box-shadow` stays stepped plates (not gaussian); complex SVG is out of scope; MSAA on `ui::render` is not used.

## Imperative escape hatch

You can still build nodes in code (`uidoc::column()`, `label()`, …) alongside markup — useful for popovers and debug overlays.

## Pseudo-classes

```css
.btn:hover { background: rgb(96, 138, 210); }
.btn:active { background: rgb(50, 90, 155); }
.btn:disabled { background: rgb(55, 60, 72); }
.field:focus { border-color: rgb(120, 170, 255); }
```

Markup: `disabled="true"` on buttons/inputs. Hover works on nodes with a `class` (or button/input/scroll).

## Scroll

```xml
<scroll id="list.scroll" class="list-scroll">...</scroll>
```

```css
.list-scroll { height: 110; overflow: scroll; }
```

Offsets persist by `id` across frames.

## Includes

```xml
<include src="parts/card.uidoc" id-prefix="a."/>
```

Expanded when the host `.uidoc` is loaded (nested includes: one extra pass).

## Panel hash

```goose
if uidoc::panel_begin("hud", uidoc::hash_combine2(hp_i, score)) {
    // rebuild heavy subtree
}
uidoc::panel_end();
```

## Hot-reload

```goose
uidoc::load_stylesheet_file_watched("ui/hud.uiss");
uidoc::load_markup_file_watched("ui/hud.uidoc");
// each frame:
uidoc::reload_if_changed();
```

## Modal

```goose
uidoc::modal_open("Title", 280.0, 180.0);
let card = uidoc::modal_push(w, h);
// ... children ...
uidoc::pop();
uidoc::modal_handle_dim_click();
```

## Gallery

```bash
goose examples/gallery/gallery.goose
```

See `examples/gallery/` for themes, images, shadows, select, table, flex, scroll, include, modal.

## AA / scaling

Gallery enables HiDPI via `ui::set_scale` and `ConvertConfig` (`line_aa` / `shape_aa`). Prefer scale ≥ display density for softer curves; AA toggle is in the gallery header.
