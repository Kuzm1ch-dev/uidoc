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
        // Soft approx: same-size plates stepped along offset. Blur only adds
        // more steps (no size grow — that peeked past rounded corners).
        let col = n.style.shadow;
        var steps = 3 + (max(0.0, n.style.shadow_blur) / 4.0) as i64;
        if steps < 3 { steps = 3; }
        if steps > 10 { steps = 10; }
        var s: i64 = 1;
        while s <= steps {
            let t = s / steps;
            let a = clamp_u8((col.a * (12 + s * (70 / steps))) / 100);
            let sx = n.x + n.style.shadow_x * t;
            let sy = n.y + n.style.shadow_y * t;
            ui::fill_rect(ctx, ui::rect(sx, sy, n.w, n.h), rad,
                          to_ui(rgba(col.r, col.g, col.b, a)));
            s += 1;
        }
    }
    // Radio uses fill_circle/stroke_circle below — skip box fill/stroke.
    if n.kind != KIND_RADIO && n.style.background.a > 0 {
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
    if n.kind != KIND_RADIO && border_w > 0.0 && border_c.a > 0 {
        ui::stroke_rect(ctx, r, rad, border_w, to_ui(border_c));
    }

    // Checkbox / radio — soft coverage-AA mark textures + circle ring.
    if n.kind == KIND_CHECK {
        let accent = rgb(70, 130, 210);
        if n.checked {
            ui::fill_rect(ctx, r, rad, to_ui(accent));
            let mid = mark_check_id();
            if mid > 0 {
                let mark = if n.style.color.a > 0 { n.style.color } else { rgb(255, 255, 255) };
                let inset = n.w * 0.12;
                ui::draw_image(ctx,
                    ui::rect(n.x + inset, n.y + inset, n.w - inset * 2.0, n.h - inset * 2.0),
                    ui::image_id(mid as u32), to_ui(mark));
            }
        }
    } else if n.kind == KIND_RADIO {
        let side = if n.w < n.h { n.w } else { n.h };
        let cx = n.x + (n.w - side) * 0.5;
        let cy = n.y + (n.h - side) * 0.5;
        let cr = ui::rect(cx, cy, side, side);
        if n.style.background.a > 0 {
            ui::fill_circle(ctx, cr, to_ui(n.style.background));
        }
        let bw = if border_w > 0.0 { border_w } else { 1.5 };
        let bc = if border_c.a > 0 { border_c } else { rgb(110, 120, 140) };
        ui::stroke_circle(ctx, cr, bw, to_ui(bc));
        if n.checked {
            let mid = mark_radio_id();
            let accent = if n.style.color.a > 0 { n.style.color } else { rgb(70, 130, 210) };
            if mid > 0 {
                let m = side * 0.62;
                let ix = n.x + (n.w - m) * 0.5;
                let iy = n.y + (n.h - m) * 0.5;
                ui::draw_image(ctx, ui::rect(ix, iy, m, m),
                               ui::image_id(mid as u32), to_ui(accent));
            } else {
                let m = side * 0.50;
                let ix = n.x + (n.w - m) * 0.5;
                let iy = n.y + (n.h - m) * 0.5;
                ui::fill_circle(ctx, ui::rect(ix, iy, m, m), to_ui(accent));
            }
        }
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
    // Nuklear draw_text top-aligns inside the rect — place a th-tall box ourselves.
    let text_y = content_y + max(0.0, (content_h - th) * 0.5);
    let text_h = th;
    let ty = text_y;
    if (n.kind == KIND_LABEL || n.kind == KIND_BUTTON || n.kind == KIND_INPUT) && text.len > 0 {
        var tx = n.x + n.style.pad_l;
        let blank = ui::Color { 0, 0, 0, 0 };
        let tw = max(1.0, n.w - n.style.pad_l - n.style.pad_r);
        // Compact controls (+/- / x): center the glyph. Wide buttons stay left-padded.
        if n.kind == KIND_BUTTON && n.w <= 28.0 {
            let mw = measure_drawn_w(ctx, text, n.style.font_size);
            if mw < tw { tx = n.x + (n.w - mw) * 0.5; }
        }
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
                ui::draw_text(ctx, ui::rect(tx, text_y, tw, text_h),
                              text[0..ellip_cut], ui::font(ctx), blank, to_ui(n.style.color));
            }
            let pw = if ellip_cut > 0 {
                measure_drawn_w(ctx, text[0..ellip_cut], n.style.font_size)
            } else { 0.0 };
            ui::draw_text(ctx, ui::rect(tx + pw, text_y, max(1.0, tw - pw), text_h),
                          "...", ui::font(ctx), blank, to_ui(n.style.color));
        } else {
            if n.kind == KIND_INPUT && has_focus(node_id(i)) && text_select_all() {
                let cw = measure_drawn_w(ctx, draw_text, n.style.font_size);
                ui::fill_rect(ctx, ui::rect(tx, ty, max(2.0, cw), th), 0.0,
                              to_ui(rgba(80, 140, 230, 120)));
            }
            ui::draw_text(ctx, ui::rect(tx, text_y, tw, text_h),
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

    // Scrollbar in the reserved gutter (after child scissor restore).
    if n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL {
        let inner = max(1.0, n.h - n.style.pad_t - n.style.pad_b);
        if n.content_h > inner + 1.0 {
            // Snap to pixels — subpixel + large radius on a thin rect → crooked AA.
            let track_w = 8.0;
            let track_x: f32 = (n.x + n.w - track_w - 2.0) as i64;
            let track_y: f32 = (n.y + n.style.pad_t + 2.0) as i64;
            let track_h = max(8.0, ((inner - 4.0) as i64) as f32);
            let max_scroll = max(1.0, n.content_h - inner);
            var thumb_h = max(24.0, track_h * (inner / n.content_h));
            if thumb_h > track_h { thumb_h = track_h; }
            var thumb_y: f32 = (track_y + (track_h - thumb_h) * (n.scroll_y / max_scroll)) as i64;
            if thumb_y < track_y { thumb_y = track_y; }
            if thumb_y + thumb_h > track_y + track_h { thumb_y = track_y + track_h - thumb_h; }
            // Inset thumb; radius must stay ≤ half the smaller side or Nuklear warps it.
            let thumb_w = 6.0;
            let thumb_x = track_x + 1.0;
            let track_rad = 4.0;
            let thumb_rad = 3.0;
            let luma = (n.style.background.r as i64) * 30
                + (n.style.background.g as i64) * 59
                + (n.style.background.b as i64) * 11;
            let light = luma > 14000;
            let track_col = if light {
                rgba(160, 170, 185, 200)
            } else {
                rgba(50, 56, 70, 160)
            };
            let thumb_col = if light {
                rgba(70, 82, 104, 255)
            } else {
                rgba(170, 180, 200, 235)
            };
            ui::fill_rect(ctx, ui::rect(track_x, track_y, track_w, track_h), track_rad,
                          to_ui(track_col));
            ui::fill_rect(ctx, ui::rect(thumb_x, thumb_y, thumb_w, thumb_h), thumb_rad,
                          to_ui(thumb_col));
        }
    }
}

fn draw_all(ctx: ui::Context) {
    var style = ui::style(ctx);
    let saved_bg = style.window.fixed_background;
    let saved_col = style.window.background;
    let saved_border = style.window.border;
    let saved_pad = style.window.padding;
    let saved_spacing = style.window.spacing;
    // Layout/hit-test use raw screen pixels. Nuklear window padding would clip
    // left/top edges and desync clicks from visuals.
    style.window.fixed_background = ui::style_item_hide();
    style.window.background = ui::Color { 0, 0, 0, 0 };
    style.window.border = 0.0;
    style.window.padding = float2 { 0.0, 0.0 };
    style.window.spacing = float2 { 0.0, 0.0 };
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
    style.window.padding = saved_pad;
    style.window.spacing = saved_spacing;
    ui::set_style(ctx, style);
}
