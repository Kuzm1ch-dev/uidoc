# Widget gallery

Living reference for uidoc widgets and styles (dark / light themes).

```bash
# from uidoc repo root
goose examples/gallery/gallery.goose
```

Includes buttons, inputs, checks/radios, select, progress, color swatches, flex, table, list, **images** (png/jpeg/simple svg), scroll thumb, and **box-shadow** directions.

**AA: on** (default) renders the UI at **2×** and downscales with a linear blit (plus high Nuklear `ConvertConfig` segments). **AA: off** is crisp 1×.

Paths in markup (`src`, `<include>`) are cwd-relative — run from the **uidoc repo root**.
