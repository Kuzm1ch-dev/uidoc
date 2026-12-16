# Changelog

## v0.2.0 — 2026-12-16

### Added
- Pseudo-classes in `.uiss`: `:hover`, `:active`, `:focus`, `:disabled`
- Persistent scroll offsets (`scroll_by_id`) across per-frame rebuilds
- `overflow: hidden | scroll` stylesheet property
- `<include src="..." id-prefix="..."/>` (expanded at load time)
- Panel helpers: `panel_begin` / `panel_end` / `hash_combine*` (BuildHash-like)
- Hot-reload: `load_*_watched` + `reload_if_changed`
- Modal overlay: `modal_open` / `modal_push` / `modal_handle_dim_click`
- `text-overflow: ellipsis` and `object-fit: contain|cover|fill`
- Gallery demos for shadows, scroll list, disabled button, include, modal picker
- Headless tests for pseudo, scroll persistence, include, panel hash

### Changed
- Button hover/active styling moved from hardcoded draw brighten to stylesheets
- Goose-engine vendors this repo as a git submodule
