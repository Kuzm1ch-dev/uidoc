# Changelog

## v0.2.4 — 2026-12-16

### Fixed
- Restore Nuklear window padding/spacing after `draw_all` (`saved_pad` / `saved_spacing` dropped in a merge)

## v0.2.1 — 2026-12-16

### Added
- Geometric `check` / `radio` widgets (no `[x]` / `(*)` text)
- Soft coverage-AA mark textures for check/radio
- Visible scrollbar thumb on overflowing `scroll` / `overflow: scroll`
- Comma-separated `.uiss` selectors (`check, .toggle { ... }`)
- Simple SVG loader (`rect` / `circle` + `#rrggbb` fills → RGBA texture)
- Multi-class selectors (`class="a b"`)
- Wheel scroll when hovering scroll children (buttons/list rows)
- Quality helpers: `suggested_ui_scale`, `default_convert_config`, `ss_begin` / `blit_ss_to_screen` (2× supersample)
- Gallery AA path: 2× offscreen render + linear blit; font bake stays 16px (matches layout); 64 circle segments

### Fixed
- Flex shrink no longer crushes scroll content into the viewport
- `box-shadow` no longer expands past rounded corners (bleeding plates)
- Package layout flattened to repo root (`import … from "Kuzm1ch-dev/uidoc@…"`)
- Gallery / tests live under `examples/gallery/` and `test/`

### Changed
- Shadow soft approx uses more steps from `blur` (still not a real gaussian — Nuklear limitation)

## v0.2.0 — 2026-12-16

### Added
- Pseudo-classes in `.uiss`: `:hover`, `:active`, `:focus`, `:disabled`
- Persistent scroll offsets (`scroll_by_id`) across per-frame rebuilds
- `overflow: hidden | scroll` stylesheet property
- `<include src="..." id-prefix="..."/>` (expanded at load time)
- Panel helpers: `panel_begin` / `panel_end` / `hash_combine*`
- Hot-reload: `load_*_watched` + `reload_if_changed`
- Modal overlay: `modal_open` / `modal_push` / `modal_handle_dim_click`
- `text-overflow: ellipsis` and `object-fit: contain|cover|fill`
- Gallery demos for shadows, scroll list, disabled button, include, modal picker
- Headless tests for pseudo, scroll persistence, include, panel hash

### Changed
- Button hover/active styling moved from hardcoded draw brighten to stylesheets
- Goose-engine imports this repo as a sibling checkout or GitHub package
