// Draw uidoc nodes through the existing ui (Nuklear) draw list.

namespace uidoc;

import std;
import ui;

fn lerp_color(a: Color, b: Color, t: f32) -> Color {
    let u = 1.0 - t;
    rgb(
        clamp_u8((a.r * u + b.r * t) as i64),
        clamp_u8((a.g * u + b.g * t) as i64),
        clamp_u8((a.b * u + b.b * t) as i64)
    )
}

fn utf8_next(text: const u8[:], i: i64) -> u32, i64 {
    if i >= text.len { return 0, i; }
    let b0 = text[i] as u32;
    if b0 < 0x80 { return b0, i + 1; }
    if (b0 & 0xE0) == 0xC0 && i + 1 < text.len {
        let b1 = text[i + 1] as u32;
        return ((b0 & 0x1F) << 6) | (b1 & 0x3F), i + 2;
    }
    if (b0 & 0xF0) == 0xE0 && i + 2 < text.len {
        let b1 = text[i + 1] as u32;
        let b2 = text[i + 2] as u32;
        return ((b0 & 0x0F) << 12) | ((b1 & 0x3F) << 6) | (b2 & 0x3F), i + 3;
    }
    if (b0 & 0xF8) == 0xF0 && i + 3 < text.len {
        let b1 = text[i + 1] as u32;
        let b2 = text[i + 2] as u32;
        let b3 = text[i + 3] as u32;
        return ((b0 & 0x07) << 18) | ((b1 & 0x3F) << 12) | ((b2 & 0x3F) << 6) | (b3 & 0x3F), i + 4;
    }
    return b0, i + 1;
}

fn measure_drawn_w(ctx: ui::Context, text: const u8[:], fallback_em: f32) -> f32 {
    let font = ui::font(ctx);
    var w: f32 = 0.0;
    var i: i64 = 0;
    while i < text.len {
        let cp, next = utf8_next(text, i);
        i = next;
        let g, ok = ui::find_glyph(font, cp);
        if ok {
            w += g.xadvance;
        } else {
            w += fallback_em * 0.55;
        }
    }
    w
}

fn font_line_h(ctx: ui::Context, fallback: f32) -> f32 {
    let info = ui::info(ui::font(ctx));
    if info.height > 1.0 { return info.height; }
    fallback
}

recursive fn draw_node(ctx: ui::Context, i: i64, clip_x: f32, clip_y: f32, clip_w: f32, clip_h: f32) {
    if i < 0 || i >= doc.nodes.len { return; }
    let n = doc.nodes[i];
    if n.style.display == DISPLAY_NONE { return; }
    if n.w <= 0.0 || n.h <= 0.0 { return; }

    if n.x + n.w < clip_x || n.y + n.h < clip_y || n.x > clip_x + clip_w || n.y > clip_y + clip_h {
        return;
    }

    let r = ui::rect(n.x, n.y, n.w, n.h);
    let rad = n.style.radius;
    if (n.style.set_flags & SF_SHADOW) != 0 && n.style.shadow.a > 0 {
        let blur = max(0.0, n.style.shadow_blur);
        let sx = n.x + n.style.shadow_x - blur * 0.25;
        let sy = n.y + n.style.shadow_y - blur * 0.25;
        let sw = n.w + blur * 0.5;
        let sh = n.h + blur * 0.5;
        ui::fill_rect(ctx, ui::rect(sx, sy, sw, sh), rad + blur * 0.15, to_ui(n.style.shadow));
    }
    if n.style.background.a > 0 {
        var bg = n.style.background;
        // Gradients: Nuklear multi_color has no radius — blend to one fill when rounded.
        if (n.style.set_flags & SF_GRADIENT) != 0 && n.style.bg2.a > 0 {
            if rad < 0.5 {
                ui::fill_rect_multi_color(ctx, r, to_ui(bg), to_ui(bg), to_ui(n.style.bg2), to_ui(n.style.bg2));
                bg = transparent(); // already painted
            } else {
                bg = lerp_color(bg, n.style.bg2, 0.45);
            }
        }
        if bg.a > 0 {
            ui::fill_rect(ctx, r, rad, to_ui(bg));
        }
    }

    var border_w = n.style.border_w;
    var border_c = n.style.border;
    if border_w > 0.0 && border_c.a > 0 {
        ui::stroke_rect(ctx, r, rad, border_w, to_ui(border_c));
    }

    if n.image >= 0 && (n.kind == KIND_IMAGE || n.kind == KIND_BUTTON) {
        let inset = if n.kind == KIND_IMAGE { 0.0 } else { 3.0 };
        var iw = max(1.0, n.w - inset * 2.0);
        var ih = max(1.0, n.h - inset * 2.0);
        var ix = n.x + inset;
        var iy = n.y + inset;
        // object-fit: without native tex size, contain letterboxes to square-ish content.
        if n.style.object_fit == 1 && iw > 0.0 && ih > 0.0 {
            let side = if iw < ih { iw } else { ih };
            ix = n.x + (n.w - side) * 0.5;
            iy = n.y + (n.h - side) * 0.5;
            iw = side;
            ih = side;
        }
        if n.kind == KIND_BUTTON && n.child >= 0 {
            iw = 28.0; ih = 28.0;
            ix = n.x + (n.w - iw) * 0.5;
            iy = n.y + n.style.pad_t;
        }
        ui::draw_image(ctx, ui::rect(ix, iy, iw, ih), ui::image_id(n.image as u32),
                       ui::Color { 255, 255, 255, 255 });
    }

    let text = node_text(i);
    let th = font_line_h(ctx, measure_text_h(n.style.font_size));
    let content_y = n.y + n.style.pad_t;
    let content_h = max(1.0, n.h - n.style.pad_t - n.style.pad_b);
    // Nuklear centers glyphs in the text rect — match that box exactly for caret.
    let ty = content_y + max(0.0, (content_h - th) * 0.5);
    if (n.kind == KIND_LABEL || n.kind == KIND_BUTTON || n.kind == KIND_INPUT) && text.len > 0 {
        let tx = n.x + n.style.pad_l;
        let blank = ui::Color { 0, 0, 0, 0 };
        let tw = max(1.0, n.w - n.style.pad_l - n.style.pad_r);
        var draw_text = text;
        // Ellipsis: shrink visible prefix (no growable locals — §7.8 with recursive draw).
        var ellip_cut: i64 = -1;
        if n.style.ellipsis && n.kind == KIND_LABEL {
            let full_w = measure_drawn_w(ctx, text, n.style.font_size);
            if full_w > tw {
                var cut = text.len;
                while cut > 0 {
                    // Approximate: 3 dots ~ same width as 3 chars of this font.
                    let prefix_w = measure_drawn_w(ctx, text[0..cut], n.style.font_size);
                    let dots_w = measure_drawn_w(ctx, "...", n.style.font_size);
                    if prefix_w + dots_w <= tw { break; }
                    cut -= 1;
                }
                ellip_cut = cut;
            }
        }
        if ellip_cut >= 0 {
            // Draw prefix then "..." (two draw_text calls).
            if ellip_cut > 0 {
                ui::draw_text(ctx, ui::rect(tx, ty, tw, th),
                              text[0..ellip_cut], ui::font(ctx), blank, to_ui(n.style.color));
            }
            let pw = if ellip_cut > 0 {
                measure_drawn_w(ctx, text[0..ellip_cut], n.style.font_size)
            } else { 0.0 };
            ui::draw_text(ctx, ui::rect(tx + pw, ty, max(1.0, tw - pw), th),
                          "...", ui::font(ctx), blank, to_ui(n.style.color));
        } else {
            if n.kind == KIND_INPUT && has_focus(node_id(i)) && text_select_all() {
                let cw = measure_drawn_w(ctx, draw_text, n.style.font_size);
                ui::fill_rect(ctx, ui::rect(tx, ty, max(2.0, cw), th), 0.0,
                              to_ui(rgba(80, 140, 230, 120)));
            }
            ui::draw_text(ctx, ui::rect(tx, ty, tw, th),
                          draw_text, ui::font(ctx), blank, to_ui(n.style.color));
            if n.kind == KIND_INPUT && has_focus(node_id(i)) && caret_visible() {
                let cw = measure_drawn_w(ctx, draw_text, n.style.font_size);
                let cx = tx + cw + 1.0;
                ui::fill_rect(ctx, ui::rect(cx, ty, 1.5, th), 0.0, to_ui(n.style.color));
            }
        }
    } else if n.kind == KIND_INPUT && has_focus(node_id(i)) && caret_visible() {
        let tx = n.x + n.style.pad_l;
        ui::fill_rect(ctx, ui::rect(tx, ty, 1.5, th), 0.0, to_ui(n.style.color));
    }

    // Clip children to this box so theme/layout glitches can't paint outside cards/page.
    var child_clip_x = n.x;
    var child_clip_y = n.y;
    var child_clip_w = n.w;
    var child_clip_h = n.h;
    // Intersect with incoming clip.
    let ix0 = max(clip_x, child_clip_x);
    let iy0 = max(clip_y, child_clip_y);
    let ix1 = min(clip_x + clip_w, child_clip_x + child_clip_w);
    let iy1 = min(clip_y + clip_h, child_clip_y + child_clip_h);
    child_clip_x = ix0;
    child_clip_y = iy0;
    child_clip_w = max(0.0, ix1 - ix0);
    child_clip_h = max(0.0, iy1 - iy0);
    let clip_here = n.kind == KIND_SCROLL
        || n.style.overflow == OVERFLOW_HIDDEN
        || n.style.overflow == OVERFLOW_SCROLL
        || n.kind == KIND_BOX || n.abs || node_id(i) == "gallery";
    if clip_here && child_clip_w > 0.0 && child_clip_h > 0.0 {
        ui::push_scissor(ctx, ui::rect(child_clip_x, child_clip_y, child_clip_w, child_clip_h));
    }

    var c = n.child;
    while c >= 0 {
        draw_node(ctx, c, child_clip_x, child_clip_y, child_clip_w, child_clip_h);
        c = doc.nodes[c].next;
    }

    if clip_here && child_clip_w > 0.0 && child_clip_h > 0.0 {
        ui::push_scissor(ctx, ui::rect(clip_x, clip_y, clip_w, clip_h));
    }
}

fn draw_all(ctx: ui::Context) {
    var style = ui::style(ctx);
    let saved_bg = style.window.fixed_background;
    let saved_col = style.window.background;
    let saved_border = style.window.border;
    style.window.fixed_background = ui::style_item_hide();
    style.window.background = ui::Color { 0, 0, 0, 0 };
    style.window.border = 0.0;
    ui::set_style(ctx, style);

    let flags = ui::WINDOW_NO_SCROLLBAR | ui::WINDOW_NO_INPUT;
    let bounds = ui::rect(0.0, 0.0, doc.screen_w, doc.screen_h);
    if ui::begin(ctx, "uidoc", bounds, flags) {
        ui::window_set_bounds(ctx, "uidoc", bounds);
        if doc.root >= 0 {
            draw_node(ctx, doc.root, 0.0, 0.0, doc.screen_w, doc.screen_h);
        }
    }
    ui::end(ctx);

    style.window.fixed_background = saved_bg;
    style.window.background = saved_col;
    style.window.border = saved_border;
    ui::set_style(ctx, style);
}
