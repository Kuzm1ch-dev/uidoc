// Headless uidoc regression suite — no gallery clicking required.
//
//   goose test/uidoc_test.goose
//
// Wired from tools/run_tests.ps1. Every layout/theme/select regression lands here.

import std;
import uidoc from "..";

fn approx(a: f32, b: f32, eps: f32) -> bool {
    let d = if a > b { a - b } else { b - a };
    d <= eps
}

fn assert_msg(ok: bool, msg: const u8[:]) {
    if !ok { abort(msg); }
}

fn node_bg(id: const u8[:]) -> uidoc::Color {
    let i = uidoc::find_by_id(id);
    assert_msg(i >= 0, str("missing node id=", id));
    uidoc::doc.nodes[i].style.background
}

fn node_rect(id: const u8[:]) -> f32, f32, f32, f32 {
    let i = uidoc::find_by_id(id);
    assert_msg(i >= 0, str("missing node id=", id));
    let n = uidoc::doc.nodes[i];
    return n.x, n.y, n.w, n.h
}

fn count_id(id: const u8[:]) -> i64 {
    var n: i64 = 0;
    for i in uidoc::doc.nodes.len {
        if uidoc::node_id(i) == id { n += 1; }
    }
    n
}

fn test_stylesheet_justify_ident() {
    print("test_stylesheet_justify_ident");
    assert_msg(uidoc::load_stylesheet_file("test/justify.uiss"), "load justify.uiss");
    assert_msg(uidoc::sheet.rules.len >= 1, "no rules");
    let st = uidoc::sheet.rules[0].style;
    assert_msg(st.justify == uidoc::JUSTIFY_BETWEEN, "space-between not stored on rule");
    print("  ok");
}

fn test_space_between() {
    print("test_space_between");
    assert_msg(uidoc::load_stylesheet_file("test/space_between.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/space_between.uidoc"), "uidoc");
    uidoc::begin_frame_input(400.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let ax, ay, aw, ah = node_rect("a");
    let bx, by, bw, bh = node_rect("b");
    let cx, cy, cw, ch = node_rect("c");
    let ri = uidoc::find_by_id("r");
    assert_msg(uidoc::doc.nodes[ri].style.justify == uidoc::JUSTIFY_BETWEEN,
               "justify not applied as space-between");
    assert_msg(cx + cw <= 301.0, "last chip overflows box");
    assert_msg(ax < 20.0, "first chip should start near left");
    assert_msg(cx > 200.0, str("space-between failed: c.x=", cx, " (chips packed?)"));
    assert_msg(cx - (ax + aw) > aw + bw, "chips too close for space-between");
    print("  ok a.x=", ax, " b.x=", bx, " c.x=", cx);
}

fn test_align_stretch_columns() {
    print("test_align_stretch_columns");
    assert_msg(uidoc::load_stylesheet_file("test/stretch_cols.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/stretch_cols.uidoc"), "uidoc");
    uidoc::begin_frame_input(320.0, 220.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let x0, y0, w0, h0 = node_rect("c0");
    let x1, y1, w1, h1 = node_rect("c1");
    assert_msg(approx(h0, h1, 1.0), str("cols not equal height: ", h0, " vs ", h1));
    assert_msg(h0 >= 190.0, str("stretch col too short: ", h0));
    print("  ok col h=", h0);
}

fn test_select_closed_hides_options() {
    print("test_select_closed_hides_options");
    uidoc::select_close();
    assert_msg(uidoc::load_stylesheet_file("test/select.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/select.uidoc"), "uidoc");
    uidoc::begin_frame_input(400.0, 200.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    assert_msg(count_id("sel") == 1, "select face missing");
    assert_msg(count_id("opt.a") == 0, "option A visible while select closed");
    assert_msg(count_id("opt.b") == 0, "option B visible while select closed");
    assert_msg(count_id("__select_popup") == 0, "popup exists while closed");
    print("  ok closed");
}

fn test_select_open_shows_options() {
    print("test_select_open_shows_options");
    uidoc::select_close();
    uidoc::select_toggle("sel");
    assert_msg(uidoc::load_stylesheet_file("test/select.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/select.uidoc"), "uidoc");
    uidoc::select_ctl.face_x = 40.0;
    uidoc::select_ctl.face_y = 40.0;
    uidoc::select_ctl.face_w = 200.0;
    uidoc::select_ctl.face_h = 28.0;
    uidoc::begin_frame_input(400.0, 300.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    assert_msg(count_id("opt.a") == 1, "option A missing while open");
    assert_msg(count_id("opt.b") == 1, "option B missing while open");
    assert_msg(count_id("__select_popup") == 1, "popup missing while open");
    let px, py, pw, ph = node_rect("__select_popup");
    assert_msg(py >= 40.0, str("popup y too small: ", py));
    assert_msg(uidoc::doc.nodes[uidoc::find_by_id("__select_popup")].abs, "popup must be abs");
    uidoc::select_close();
    print("  ok open popup y=", py, " h=", ph);
}

fn test_light_theme_check_not_dark() {
    print("test_light_theme_check_not_dark");
    assert_msg(uidoc::load_stylesheet_file("examples/gallery/gallery_light.uiss"), "load light uiss");
    assert_msg(uidoc::load_markup_file("test/check_light.uidoc"), "markup");
    uidoc::bind_set_value("chk_a", 1.0);
    uidoc::bind_set_value("rad1", 1.0);
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let bg = node_bg("chk.a");
    assert_msg(bg.r > 180 && bg.g > 180 && bg.b > 180,
               str("check still dark in light theme: rgb(", bg.r, ",", bg.g, ",", bg.b, ")"));
    let rb = node_bg("rad.1");
    assert_msg(rb.r > 180 && rb.g > 180 && rb.b > 180,
               str("radio still dark in light theme: rgb(", rb.r, ",", rb.g, ",", rb.b, ")"));
    print("  ok check rgb=", bg.r, ",", bg.g, ",", bg.b);
}

fn test_dark_theme_check_not_white() {
    print("test_dark_theme_check_not_dark");
    assert_msg(uidoc::load_stylesheet_file("examples/gallery/gallery.uiss"), "load dark uiss");
    assert_msg(uidoc::load_markup_file("test/check_dark.uidoc"), "markup");
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let bg = node_bg("chk.a");
    assert_msg(bg.r < 120 && bg.g < 120 && bg.b < 120,
               str("check not dark-themed: rgb(", bg.r, ",", bg.g, ",", bg.b, ")"));
    print("  ok dark check rgb=", bg.r, ",", bg.g, ",", bg.b);
}

fn test_box_shadow_and_transition_parsed() {
    print("test_box_shadow_and_transition_parsed");
    assert_msg(uidoc::load_stylesheet_file("test/card.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/card.uidoc"), "uidoc");
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let i = uidoc::find_by_id("card");
    let s = uidoc::doc.nodes[i].style;
    assert_msg((s.set_flags & uidoc::SF_SHADOW) != 0, "SF_SHADOW not set");
    assert_msg(approx(s.shadow_y, 4.0, 0.01), str("shadow_y=", s.shadow_y));
    assert_msg(approx(s.transition, 0.2, 0.001), str("transition=", s.transition));
    print("  ok shadow/transition");
}

fn assert_no_overflow_outside_page(tol: f32) {
    let page = uidoc::find_by_id("gallery");
    assert_msg(page >= 0, "gallery missing");
    let p = uidoc::doc.nodes[page];
    let left = p.x - tol;
    let top = p.y - tol;
    let right = p.x + p.w + tol;
    let bottom = p.y + p.h + tol;
    for i in uidoc::doc.nodes.len {
        let n = uidoc::doc.nodes[i];
        if n.abs { continue; }
        if n.w <= 0.0 || n.h <= 0.0 { continue; }
        // Skip the fullscreen frame root.
        if i == uidoc::doc.root { continue; }
        assert_msg(n.x >= left - 0.5, str("overflow left id=", uidoc::node_id(i), " x=", n.x));
        assert_msg(n.y >= top - 0.5, str("overflow top id=", uidoc::node_id(i), " y=", n.y));
        assert_msg(n.x + n.w <= right + 0.5,
                   str("overflow right id=", uidoc::node_id(i), " r=", n.x + n.w, " page=", right));
        assert_msg(n.y + n.h <= bottom + 0.5,
                   str("overflow bottom id=", uidoc::node_id(i), " b=", n.y + n.h));
    }
}

fn build_gallery_frame(theme_light: bool, vw: f32, vh: f32) {
    uidoc::select_close();
    let sheet = if theme_light { "examples/gallery/gallery_light.uiss" } else { "examples/gallery/gallery.uiss" };
    assert_msg(uidoc::load_stylesheet_file(sheet), sheet);
    assert_msg(uidoc::load_markup_file("examples/gallery/gallery.uidoc"), "gallery uidoc");
    uidoc::bind_set_text("name", "Player");
    uidoc::bind_set_text("search", "filter");
    uidoc::bind_set_text("status", "ready");
    uidoc::bind_set_text("last", if theme_light { "theme: light" } else { "theme: dark" });
    uidoc::bind_set_value("chk_a", 1.0);
    uidoc::bind_set_value("chk_b", 0.0);
    uidoc::bind_set_value("rad1", 1.0);
    uidoc::bind_set_value("rad2", 0.0);
    uidoc::bind_set_value("hp", 0.7);
    uidoc::select_set_label("sel.quality", "Quality: Medium");
    uidoc::begin_frame_input(vw, vh, 0.0, 0.0, false, 0.0);
    if uidoc::doc.root >= 0 {
        var s .= uidoc::doc.nodes[uidoc::doc.root].style;
        s.align = uidoc::ALIGN_CENTER;
        s.justify = uidoc::JUSTIFY_CENTER;
    }
    uidoc::instantiate_markup();
    uidoc::layout_frame();
}

fn test_gallery_fits_and_no_option_leak() {
    print("test_gallery_fits_and_no_option_leak");
    let vw = 1100.0;
    let vh = 820.0;
    build_gallery_frame(true, vw, vh);

    assert_msg(count_id("opt.low") == 0, "gallery: opt.low leaked while select closed");
    assert_msg(count_id("opt.med") == 0, "gallery: opt.med leaked while select closed");
    assert_msg(count_id("opt.high") == 0, "gallery: opt.high leaked while select closed");
    assert_msg(count_id("__select_popup") == 0, "gallery: popup while closed");

    let page = uidoc::find_by_id("gallery");
    let p = uidoc::doc.nodes[page];
    assert_msg(p.w <= vw + 1.0, str("page wider than viewport: ", p.w));
    assert_msg(p.h <= vh + 1.0, str("page taller than viewport: ", p.h));
    assert_msg(p.x + p.w <= vw + 1.0, "page clipped horizontally");
    assert_msg(p.y + p.h <= vh + 1.0, "page clipped vertically");
    assert_msg(p.w >= 800.0, str("page too narrow: ", p.w));

    assert_no_overflow_outside_page(2.0);

    let flex = uidoc::find_by_id("flex.demo");
    assert_msg(flex >= 0, "flex.demo id missing");
    let f = uidoc::doc.nodes[flex];
    assert_msg(f.w >= 120.0, str("flex.demo too narrow: ", f.w));
    assert_msg(f.style.justify == uidoc::JUSTIFY_BETWEEN, "flex.demo justify not space-between");
    let fax, fay, faw, fah = node_rect("flex.a");
    let fcx, fcy, fcw, fch = node_rect("flex.c");
    assert_msg(fcx > fax + faw + 20.0,
               str("gallery flex chips packed: a.x=", fax, " c.x=", fcx));

    let chk = node_bg("chk.a");
    assert_msg(chk.r > 180, str("gallery check not light: ", chk.r));

    print("  ok page ", p.w, "x", p.h, " flex.w=", f.w);
}

fn test_table_columns_aligned() {
    print("test_table_columns_aligned");
    assert_msg(uidoc::load_stylesheet_file("test/table.uiss"), "table uiss");
    assert_msg(uidoc::load_markup_file("test/table.uidoc"), "table uidoc");
    uidoc::begin_frame_input(400.0, 200.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let x00, y00, w00, h00 = node_rect("c00");
    let x01, y01, w01, h01 = node_rect("c01");
    let x02, y02, w02, h02 = node_rect("c02");
    let x10, y10, w10, h10 = node_rect("c10");
    let x11, y11, w11, h11 = node_rect("c11");
    let x12, y12, w12, h12 = node_rect("c12");
    assert_msg(approx(w00, w01, 2.0) && approx(w01, w02, 2.0),
               str("header cols unequal: ", w00, ",", w01, ",", w02));
    assert_msg(approx(x00, x10, 1.0), str("col0 x drift: ", x00, " vs ", x10));
    assert_msg(approx(x01, x11, 1.0), str("col1 x drift: ", x01, " vs ", x11));
    assert_msg(approx(x02, x12, 1.0), str("col2 x drift: ", x02, " vs ", x12));
    assert_msg(approx(w00, w10, 2.0), str("col0 width drift: ", w00, " vs ", w10));
    print("  ok cols w=", w00, " aligned");
}

fn test_select_options_stretch() {
    print("test_select_options_stretch");
    uidoc::select_close();
    uidoc::select_toggle("sel");
    assert_msg(uidoc::load_stylesheet_file("test/select.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/select.uidoc"), "uidoc");
    uidoc::select_ctl.face_x = 40.0;
    uidoc::select_ctl.face_y = 40.0;
    uidoc::select_ctl.face_w = 220.0;
    uidoc::select_ctl.face_h = 28.0;
    uidoc::begin_frame_input(400.0, 300.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let px, py, pw, ph = node_rect("__select_popup");
    let ox, oy, ow, oh = node_rect("opt.a");
    // option should nearly fill popup inner width (padding 4*2)
    assert_msg(ow >= pw - 16.0, str("option not stretched: ow=", ow, " pw=", pw));
    uidoc::select_close();
    print("  ok option w=", ow, " popup w=", pw);
}

fn test_anim_lerp_darkens_without_u8_wrap() {
    print("test_anim_lerp_darkens_without_u8_wrap");
    assert_msg(uidoc::load_stylesheet_file("test/pseudo.uiss"), "uiss");
    assert_msg(uidoc::load_markup_file("test/pseudo.uidoc"), "uidoc");
    uidoc::anim_clear();
    uidoc::anim_set_dt(0.05);
    // Hover frame
    uidoc::begin_frame_input(400.0, 200.0, 399.0, 199.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let bx, by, bw, bh = node_rect("b1");
    let mx = bx + bw * 0.5;
    let my = by + bh * 0.5;
    uidoc::begin_frame_input(400.0, 200.0, mx, my, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    // Drive anim as end_frame would
    uidoc::anim_apply_tree();
    let hovered = node_bg("b1");
    assert_msg(hovered.r > 100, str("expected hover bright, got ", hovered.r));
    // Leave hover and step anim several times toward base
    for _ in 12 {
        uidoc::begin_frame_input(400.0, 200.0, 399.0, 199.0, false, 0.0);
        uidoc::instantiate_markup();
        uidoc::layout_frame();
        uidoc::anim_apply_tree();
    }
    let back = node_bg("b1");
    assert_msg(back.r < 80, str("anim stuck bright: r=", back.r, " g=", back.g, " b=", back.b));
    assert_msg(back.r < hovered.r, "should darken after unhover");
    print("  ok anim r ", hovered.r, " -> ", back.r);
}

fn test_panel_build_hash() {
    print("test_panel_build_hash");
    assert_msg(uidoc::panel_begin("hud", 1), "first build should run");
    uidoc::panel_end();
    assert_msg(!uidoc::panel_begin("hud", 1), "same hash skips");
    uidoc::panel_end();
    assert_msg(uidoc::panel_begin("hud", 2), "new hash rebuilds");
    uidoc::panel_end();
    let h = uidoc::hash_combine3(uidoc::hash_i64(1), uidoc::hash_f32(0.5), uidoc::hash_bool(true));
    assert_msg(h != 0, "hash_combine3");
    print("  ok panel hash");
}

fn test_include_fragment() {
    print("test_include_fragment");
    assert_msg(uidoc::load_stylesheet_file("test/include_host.uiss"), "include uiss");
    assert_msg(uidoc::load_markup_file("test/include_host.uidoc"), "include host");
    uidoc::begin_frame_input(300.0, 200.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    assert_msg(uidoc::find_by_id("p.frag.lab") >= 0, "prefixed label missing");
    assert_msg(uidoc::find_by_id("p.frag.btn") >= 0, "prefixed button missing");
    assert_msg(uidoc::find_by_id("frag.lab") < 0, "unprefixed id should not exist");
    print("  ok include + id-prefix");
}

fn test_scroll_persists_across_frames() {
    print("test_scroll_persists_across_frames");
    assert_msg(uidoc::load_stylesheet_file("test/scroll.uiss"), "scroll uiss");
    assert_msg(uidoc::load_markup_file("test/scroll.uidoc"), "scroll uidoc");

    // Layout once to get scroller rect
    uidoc::begin_frame_input(200.0, 200.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let sx, sy, sw, sh = node_rect("sc1");
    assert_msg(sh <= 61.0, str("scroller height=", sh));
    let ax, ay, aw, ah = node_rect("it0");
    // Overflow must not flex-shrink rows into the viewport (gallery list bug).
    assert_msg(approx(ah, 24.0, 0.5), str("item height shrunk=", ah));
    assert_msg(aw > 50.0, str("item should stretch width=", aw));

    // Wheel while hovering a child row (gallery: buttons steal hover from scroll).
    let ix, iy, iw, ih = node_rect("it0");
    let mx = ix + iw * 0.5;
    let my = iy + ih * 0.5;
    uidoc::begin_frame_input(200.0, 200.0, mx, my, false, -3.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    assert_msg(uidoc::doc.hover == uidoc::find_by_id("it0"), "hover should be child row");
    let sc = uidoc::doc.nodes[uidoc::find_by_id("sc1")];
    assert_msg(sc.scroll_y > 1.0, str("scroll_y after wheel on child=", sc.scroll_y));
    let bx, by, bw, bh = node_rect("it0");
    assert_msg(by < ay, str("item0 y before=", ay, " after=", by));

    // Next frame, no wheel — offset must persist
    uidoc::begin_frame_input(200.0, 200.0, mx, my, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let sc2 = uidoc::doc.nodes[uidoc::find_by_id("sc1")];
    assert_msg(approx(sc2.scroll_y, sc.scroll_y, 0.01),
               str("scroll lost: ", sc.scroll_y, " -> ", sc2.scroll_y));
    print("  ok scroll_y=", sc2.scroll_y);
}

fn test_pseudo_hover_active_disabled() {
    print("test_pseudo_hover_active_disabled");
    assert_msg(uidoc::load_stylesheet_file("test/pseudo.uiss"), "pseudo uiss");
    assert_msg(uidoc::load_markup_file("test/pseudo.uidoc"), "pseudo uidoc");

    // Locate button, then sample with cursor away / over it.
    uidoc::begin_frame_input(400.0, 200.0, 399.0, 199.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let bx, by, bw, bh = node_rect("b1");
    let base = node_bg("b1");
    assert_msg(base.r == 50 && base.g == 50, str("base bg=", base.r, " at ", bx, ",", by));
    let off = node_bg("b2");
    assert_msg(off.r == 120, str("disabled bg=", off.r));

    let mx = bx + bw * 0.5;
    let my = by + bh * 0.5;
    uidoc::begin_frame_input(400.0, 200.0, mx, my, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let hov = node_bg("b1");
    assert_msg(hov.r == 200 && hov.g == 100, str("hover bg=", hov.r, ",", hov.g));

    // Active (mouse down on b1)
    uidoc::begin_frame_input(400.0, 200.0, mx, my, true, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let act = node_bg("b1");
    assert_msg(act.g == 200, str("active bg g=", act.g));

    print("  ok hover/active/disabled");
}

fn test_directional_shadows() {
    print("test_directional_shadows");
    assert_msg(uidoc::load_stylesheet_file("test/shadows.uiss"), "shadows uiss");
    assert_msg(uidoc::load_markup_file("test/shadows.uidoc"), "shadows uidoc");
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let b = uidoc::doc.nodes[uidoc::find_by_id("sh.bottom")].style;
    let t = uidoc::doc.nodes[uidoc::find_by_id("sh.top")].style;
    let l = uidoc::doc.nodes[uidoc::find_by_id("sh.left")].style;
    let r = uidoc::doc.nodes[uidoc::find_by_id("sh.right")].style;
    assert_msg(approx(b.shadow_x, 0.0, 0.01) && approx(b.shadow_y, 8.0, 0.01), "bottom shadow");
    assert_msg(approx(t.shadow_x, 0.0, 0.01) && approx(t.shadow_y, -8.0, 0.01), "top shadow");
    assert_msg(approx(l.shadow_x, -8.0, 0.01) && approx(l.shadow_y, 0.0, 0.01), "left shadow");
    assert_msg(approx(r.shadow_x, 8.0, 0.01) && approx(r.shadow_y, 0.0, 0.01), "right shadow");
    print("  ok directional shadows");
}

fn test_multi_class_selectors() {
    print("test_multi_class_selectors");
    assert_msg(uidoc::load_stylesheet_file("test/multiclass.uiss"), "multiclass uiss");
    assert_msg(uidoc::load_markup_file("test/multiclass.uidoc"), "multiclass uidoc");
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let i = uidoc::find_by_id("card");
    assert_msg(i >= 0, "card missing");
    let n = uidoc::doc.nodes[i];
    assert_msg(approx(n.w, 40.0, 0.5), str("width from .shadow-card=", n.w));
    assert_msg(approx(n.h, 30.0, 0.5), str("height from .shadow-card=", n.h));
    assert_msg(n.style.background.r == 200, "bg from .shadow-card");
    assert_msg((n.style.set_flags & uidoc::SF_SHADOW) != 0, "SF_SHADOW from .shadow-bottom");
    assert_msg(approx(n.style.shadow_y, 8.0, 0.01), "shadow_y from .shadow-bottom");
    print("  ok multi-class");
}

fn test_comma_selectors() {
    print("test_comma_selectors");
    assert_msg(uidoc::load_stylesheet_file("test/comma.uiss"), "comma uiss");
    assert_msg(uidoc::load_markup_file("test/check_dark.uidoc"), "check markup");
    uidoc::begin_frame_input(200.0, 100.0, 0.0, 0.0, false, 0.0);
    uidoc::instantiate_markup();
    uidoc::layout_frame();
    let bg = node_bg("chk.a");
    assert_msg(bg.r == 10 && bg.g == 20 && bg.b == 30, str("comma rule bg=", bg.r, ",", bg.g, ",", bg.b));
    print("  ok comma selectors");
}

fn test_theme_switch_no_overflow() {
    print("test_theme_switch_no_overflow");
    let vw = 1100.0;
    let vh = 820.0;
    build_gallery_frame(false, vw, vh);
    assert_no_overflow_outside_page(2.0);
    let dark_chk = node_bg("chk.a");
    assert_msg(dark_chk.r < 120, str("dark check not dark: ", dark_chk.r));

    // Simulate clicking Light then Dark again — the screenshot bug.
    build_gallery_frame(true, vw, vh);
    assert_no_overflow_outside_page(2.0);
    let light_chk = node_bg("chk.a");
    assert_msg(light_chk.r > 180, str("light check after switch: ", light_chk.r));

    build_gallery_frame(false, vw, vh);
    assert_no_overflow_outside_page(2.0);

    // Columns must sit inside page after switches.
    let page = uidoc::find_by_id("gallery");
    let p = uidoc::doc.nodes[page];
    // Find widest non-abs child extent
    var max_r: f32 = p.x;
    for i in uidoc::doc.nodes.len {
        let n = uidoc::doc.nodes[i];
        if n.abs || i == uidoc::doc.root { continue; }
        if n.x + n.w > max_r { max_r = n.x + n.w; }
    }
    assert_msg(max_r <= p.x + p.w + 2.0, str("after theme switch content r=", max_r, " page=", p.x + p.w));
    print("  ok theme switch containment");
}

fn main() {
    print("== uidoc auto-tests ==");
    test_stylesheet_justify_ident();
    test_space_between();
    test_align_stretch_columns();
    test_select_closed_hides_options();
    test_select_open_shows_options();
    test_light_theme_check_not_dark();
    test_dark_theme_check_not_white();
    test_box_shadow_and_transition_parsed();
    test_pseudo_hover_active_disabled();
    test_anim_lerp_darkens_without_u8_wrap();
    test_panel_build_hash();
    test_include_fragment();
    test_scroll_persists_across_frames();
    test_directional_shadows();
    test_multi_class_selectors();
    test_comma_selectors();
    test_table_columns_aligned();
    test_select_options_stretch();
    test_gallery_fits_and_no_option_leak();
    test_theme_switch_no_overflow();
    print("ALL UIDOCTESTS OK");
}
