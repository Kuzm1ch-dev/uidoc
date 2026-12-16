// Package entry for uidoc — HTML/CSS-inspired UI for Goose.
//
//   import uidoc from "Kuzm1ch-dev/uidoc@v0.2.1";
//   import uidoc from "..";   // local path to this repo
//
// Frame:
//   uidoc::begin_frame(w, h);
//   ... build tree with column/row/label/button ...
//   uidoc::end_frame(ui_ctx);
//
// Docs: README.md  |  Gallery: goose examples/gallery/gallery.goose

namespace uidoc;

import .uidoc_core;
import .uidoc_layout;
import .uidoc_build;
import .uidoc_draw;
import .uidoc_bind;
import .uidoc_style;
import .uidoc_markup;
import .uidoc_input;
import .uidoc_host;
import .uidoc_hud;
import .uidoc_assets;
import .uidoc_anim;
import .uidoc_select;
import .uidoc_scroll;
import .uidoc_panel;
import .uidoc_reload;
import .uidoc_modal;

fn self_test() {
    begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    let c = column();
    size(c, 200.0, 100.0);
    padding(c, 8.0);
    gap(c, 4.0);
    label("hello uidoc");
    button("ok", "OK");
    pop();
    assert(doc.nodes.len >= 3);
    assert(doc.root >= 0);
    clear();
    print("uidoc: ok — full suite: goose test/uidoc_test.goose");
}
