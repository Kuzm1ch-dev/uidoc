# Getting started

uidoc mirrors the s&box Razor Panels idea: author UI with markup + CSS-like styles, drive it from Goose code. There is no HTML renderer — `.uidoc` / `.uiss` are parsed into a flex tree and drawn each frame.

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
- `src` — image path (cwd-relative)

## Stylesheets

`.uiss` is a small CSS subset. Selectors are class / id based. Useful properties:

- layout: `direction`, `gap`, `padding`, `width` / `height`, `grow`, `justify-content`, `align-items`
- paint: `background`, `background-gradient`, `color`, `border-width`, `border-color`, `border-radius`
- effects: `box-shadow: offset-x offset-y blur color` (negative offsets = top / left)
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

## Imperative escape hatch

You can still build nodes in code (`uidoc::column()`, `label()`, …) alongside markup — useful for popovers and debug overlays.

## Gallery

```bash
goose uidoc_gallery.goose
```

See `examples/gallery/` for a full widget pass (themes, images, shadows, select, table, flex).
