// uidoc widget gallery — styles, themes, text input, color picker, links.
//
//   goose examples/gallery/gallery.goose
//
// Run from the uidoc repo root.
// AA on: 2x supersample + high ConvertConfig; AA off: 1x crisp.

import std;
import gfx;
import ui;
import uidoc from "../..";

let ROBOTO: const u8[:] = embed_file("assets/Roboto-Regular.ttf");

var font_atlas: ui::FontAtlas;

fn open_gallery_ui() -> ui::Context {
    let atlas = ui::create_font_atlas();
    if atlas.id != 0 {
        let ranges: u32[2] = [32, 126];
        // Bake at layout size (CSS font-size ~13). Larger bake only widens glyphs
        // while boxes stay the same — text clips. Sharpness comes from 2× supersample.
        let font = ui::add_font_from_memory(atlas, ROBOTO, 16.0, ui::FontConfig {}, ranges);
        if font.id != 0 && ui::bake(atlas) {
            let ctx = ui::create_context(font);
            if ctx.id != 0 {
                font_atlas = atlas;
                return ctx;
            }
        }
        ui::destroy(atlas);
    }
    let ctx = ui::create(16.0);
    if ctx.id == 0 { abort(str("ui: ", ui::error())); }
    ctx
}

fn close_gallery_ui(ctx: ui::Context) {
    ui::destroy(ctx);
    if ui::is_valid(font_atlas) { ui::destroy(font_atlas); }
}

fn swatch_btn(id: const u8[:], r: u8, g: u8, b: u8) {
    let s = uidoc::button(id, " ");
    uidoc::size(s, 32.0, 28.0);
    {
        var st .= uidoc::doc.nodes[s].style;
        st.background = uidoc::rgb(r, g, b);
        st.radius = 6.0;
        st.set_flags |= uidoc::SF_BG | uidoc::SF_RADIUS;
    }
}

fn set_col(edit_col: i64, col_a: uidoc::Color&, col_b: uidoc::Color&, r: u8, g: u8, b: u8) {
    let c = uidoc::rgb(r, g, b);
    if edit_col == 0 { col_a = c; } else { col_b = c; }
}

fn main() {
    guard gfx::open("uidoc gallery", 1100, 820, gfx::WINDOW_RESIZABLE) else {
        write_stderr(str("gfx: ", gfx::error(), "\n"));
        return;
    }
    defer gfx::close();
    let ctx = open_gallery_ui();
    defer close_gallery_ui(ctx);
    var style = ui::style(ctx);
    style.window.fixed_background = ui::style_item_hide();
    style.window.background = ui::Color { 0, 0, 0, 0 };
    style.window.border = 0.0;
    ui::set_style(ctx, style);

    uidoc::set_debug(false);
    var theme_light = false;
    var smooth = true; // 2x supersample + Nuklear AA
    if !uidoc::load_stylesheet_file_watched("examples/gallery/gallery.uiss") {
        abort("missing examples/gallery/gallery.uiss");
    }
    if !uidoc::load_markup_file_watched("examples/gallery/gallery.uidoc") {
        abort("missing examples/gallery/gallery.uidoc");
    }

    var name: u8[>..] = [];
    name.append("Player");
    var search: u8[>..] = [];
    search.append("filter");
    var status: u8[>..] = [];
    status.append("ready");
    var last: u8[>..] = [];
    last.append("last action: -");
    var chk_a: f32 = 1.0;
    var chk_b: f32 = 0.0;
    var rad1: f32 = 1.0;
    var rad2: f32 = 0.0;
    var hp: f32 = 0.72;
    var picker = false;
    var col_a = uidoc::rgb(220, 85, 70);
    var col_b = uidoc::rgb(70, 140, 220);
    var edit_col = 0;
    uidoc::select_set_label("sel.quality", "Quality: Medium");

    while gfx::frame() {
        if gfx::key_pressed("Escape") && uidoc::focused_id().len == 0 && !picker {
            if uidoc::select_open_id().len > 0 { uidoc::select_close(); }
            else { break; }
        }
        let px = gfx::screen_size();
        if px.x < 2 || px.y < 2 { continue; }
        var dt = gfx::delta_time() as f32;
        if dt > 0.05 { dt = 0.05; }
        uidoc::anim_set_dt(dt);
        if uidoc::reload_if_changed() {
            last.clear();
            last.append("hot-reload: uidoc/uiss");
        }

        // Layout in screen units; set_scale multiplies convert() pixels.
        // AA on → suggested_scale * 2 (supersample), then blit with LINEAR.
        var sc = if smooth { uidoc::suggested_ui_scale() * 2.0 } else { 1.0 };
        if sc > 6.0 { sc = 6.0; }
        ui::set_scale(ctx, sc);

        // Text fields use the previous frame's nodes — before begin_frame clears.
        uidoc::drive_text_field("in.name", name, dt);
        uidoc::drive_text_field("in.search", search, dt);

        var aa_label: u8[>..] = [];
        aa_label.append(if smooth { "AA: on" } else { "AA: off" });
        uidoc::bind_set_text("name", name);
        uidoc::bind_set_text("search", search);
        uidoc::bind_set_text("status", status);
        uidoc::bind_set_text("last", last);
        uidoc::bind_set_text("aa_label", aa_label);
        uidoc::bind_set_value("chk_a", chk_a);
        uidoc::bind_set_value("chk_b", chk_b);
        uidoc::bind_set_value("rad1", rad1);
        uidoc::bind_set_value("rad2", rad2);
        uidoc::bind_set_value("hp", hp);

        uidoc::begin_frame(px.x, px.y);

        if uidoc::doc.root >= 0 {
            var s .= uidoc::doc.nodes[uidoc::doc.root].style;
            s.background = if theme_light {
                uidoc::rgb(210, 215, 228)
            } else {
                uidoc::rgb(16, 18, 24)
            };
            s.align = uidoc::ALIGN_CENTER;
            s.justify = uidoc::JUSTIFY_CENTER;
        }
        uidoc::instantiate_markup();

        let ca = uidoc::find_by_id("col.a");
        if ca >= 0 {
            var s .= uidoc::doc.nodes[ca].style;
            s.background = col_a;
            s.radius = 6.0;
            s.set_flags |= uidoc::SF_BG | uidoc::SF_RADIUS;
        }
        let cb = uidoc::find_by_id("col.b");
        if cb >= 0 {
            var s .= uidoc::doc.nodes[cb].style;
            s.background = col_b;
            s.radius = 6.0;
            s.set_flags |= uidoc::SF_BG | uidoc::SF_RADIUS;
        }

        if picker {
            if !uidoc::modal_is_open() {
                uidoc::modal_open("Pick a color", 220.0, 160.0);
            }
            let card = uidoc::modal_push(px.x, px.y);
            if card >= 0 {
                let row1 = uidoc::row();
                uidoc::gap(row1, 8.0);
                swatch_btn("pick.red", 220, 85, 70);
                swatch_btn("pick.green", 70, 180, 100);
                swatch_btn("pick.blue", 70, 140, 220);
                swatch_btn("pick.gold", 240, 200, 80);
                uidoc::pop();
                let row2 = uidoc::row();
                uidoc::gap(row2, 8.0);
                swatch_btn("pick.purple", 180, 100, 220);
                swatch_btn("pick.dark", 40, 44, 52);
                swatch_btn("pick.light", 240, 240, 245);
                swatch_btn("pick.black", 20, 22, 28);
                uidoc::pop();
                uidoc::button("pick.close", "Close");
                uidoc::pop();
            }
        } else if uidoc::modal_is_open() {
            uidoc::modal_close();
        }

        uidoc::end_frame(ctx);
        let bg = if theme_light {
            float4 { 0.82, 0.84, 0.89, 1.0 }
        } else {
            float4 { 0.06, 0.07, 0.09, 1.0 }
        };
        let cfg = uidoc::default_convert_config(smooth);
        if smooth {
            let hi = uidoc::ss_begin(bg, sc);
            ui::render(ctx, hi, cfg);
            uidoc::blit_ss_to_screen(hi, bg);
        } else {
            if gfx::begin_pass(gfx::screen(), gfx::Texture { 0 }, bg) {
                gfx::end_pass();
            }
            ui::render(ctx, gfx::screen(), cfg);
        }

        if uidoc::action_fired("toggle_aa") || uidoc::was_clicked("aa.toggle") {
            smooth = !smooth;
            last.clear();
            last.append(if smooth { "AA: on (2x supersample)" } else { "AA: off (1x crisp)" });
        }
        uidoc::modal_handle_dim_click();
        if !uidoc::modal_is_open() && picker { picker = false; }

        if uidoc::action_fired("theme_dark") {
            theme_light = false;
            uidoc::load_stylesheet_file_watched("examples/gallery/gallery.uiss");
            last.clear(); last.append("theme: dark");
        }
        if uidoc::action_fired("theme_light") {
            theme_light = true;
            uidoc::load_stylesheet_file_watched("examples/gallery/gallery_light.uiss");
            last.clear(); last.append("theme: light");
        }
        if uidoc::action_fired("ping_primary") {
            last.clear(); last.append("last action: primary");
            hp = min(1.0, hp + 0.05);
        }
        if uidoc::action_fired("ping_ghost") {
            last.clear(); last.append("last action: ghost");
        }
        if uidoc::action_fired("ping_link") {
            last.clear(); last.append("opening browser");
            uidoc::open_url("https://github.com/Immediate-Mode-UI/Nuklear");
        }
        if uidoc::action_fired("toggle_a") { chk_a = if chk_a > 0.5 { 0.0 } else { 1.0 }; }
        if uidoc::action_fired("toggle_b") { chk_b = if chk_b > 0.5 { 0.0 } else { 1.0 }; }
        if uidoc::action_fired("rad_1") { rad1 = 1.0; rad2 = 0.0; }
        if uidoc::action_fired("rad_2") { rad1 = 0.0; rad2 = 1.0; }
        if uidoc::action_fired("opt_low") {
            status.clear(); status.append("quality=low");
            uidoc::select_set_label("sel.quality", "Quality: Low");
            uidoc::select_close();
        }
        if uidoc::action_fired("opt_med") {
            status.clear(); status.append("quality=medium");
            uidoc::select_set_label("sel.quality", "Quality: Medium");
            uidoc::select_close();
        }
        if uidoc::action_fired("opt_high") {
            status.clear(); status.append("quality=high");
            uidoc::select_set_label("sel.quality", "Quality: High");
            uidoc::select_close();
        }
        if uidoc::action_fired("li0") || uidoc::action_fired("li1") || uidoc::action_fired("li2") {
            last.clear(); last.append("last action: list item");
        }
        if uidoc::action_fired("col_a") || uidoc::was_clicked("col.a") { picker = true; edit_col = 0; }
        if uidoc::action_fired("col_b") || uidoc::was_clicked("col.b") { picker = true; edit_col = 1; }
        if uidoc::was_clicked("pick.close") {
            picker = false;
            uidoc::modal_close();
        }

        if uidoc::was_clicked("pick.red") {
            set_col(edit_col, col_a, col_b, 220, 85, 70);
            last.clear(); last.append("color: red"); picker = false;
        }
        if uidoc::was_clicked("pick.green") {
            set_col(edit_col, col_a, col_b, 70, 180, 100);
            last.clear(); last.append("color: green"); picker = false;
        }
        if uidoc::was_clicked("pick.blue") {
            set_col(edit_col, col_a, col_b, 70, 140, 220);
            last.clear(); last.append("color: blue"); picker = false;
        }
        if uidoc::was_clicked("pick.gold") {
            set_col(edit_col, col_a, col_b, 240, 200, 80);
            last.clear(); last.append("color: gold"); picker = false;
        }
        if uidoc::was_clicked("pick.purple") {
            set_col(edit_col, col_a, col_b, 180, 100, 220);
            last.clear(); last.append("color: purple"); picker = false;
        }
        if uidoc::was_clicked("pick.dark") {
            set_col(edit_col, col_a, col_b, 40, 44, 52);
            last.clear(); last.append("color: dark"); picker = false;
        }
        if uidoc::was_clicked("pick.light") {
            set_col(edit_col, col_a, col_b, 240, 240, 245);
            last.clear(); last.append("color: light"); picker = false;
        }
        if uidoc::was_clicked("pick.black") {
            set_col(edit_col, col_a, col_b, 20, 22, 28);
            last.clear(); last.append("color: black"); picker = false;
        }
    }
    uidoc::focus_clear();
}
