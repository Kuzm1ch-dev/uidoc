// Game HUD built with uidoc.

namespace uidoc;

import std;
import ui;

fn hud_clamp01(v: f32) -> f32 {
    if v < 0.0 { return 0.0; }
    if v > 1.0 { return 1.0; }
    v
}

fn hud_frame(ctx: ui::Context, w: f32, h: f32,
             line1: const u8[:], line2: const u8[:], line3: const u8[:],
             integrity: f32) {
    begin_frame(w, h);
    if doc.root >= 0 {
        var s .= doc.nodes[doc.root].style;
        s.background = transparent();
        s.direction = FLEX_COLUMN;
        s.align = ALIGN_START;
    }
    let box = column();
    size(box, 300.0, 130.0);
    bg(box, rgba(16, 18, 24, 200));
    padding(box, 14.0);
    gap(box, 6.0);
    {
        var s .= doc.nodes[box].style;
        s.margin_l = 16.0;
        s.margin_t = 16.0;
    }
    {
        let t = label(line1);
        var s .= doc.nodes[t].style;
        s.color = rgb(255, 210, 120);
        s.font_size = 16.0;
    }
    label(line2);
    label(line3);
    let track = row();
    size(track, 240.0, 12.0);
    bg(track, rgb(45, 48, 56));
    {
        var s .= doc.nodes[track].style;
        s.margin_t = 6.0;
    }
    let fill = row();
    let fw = 240.0 * hud_clamp01(integrity);
    size(fill, fw, 12.0);
    bg(fill, rgb(220, 85, 70));
    pop(); // track
    pop(); // box
    end_frame(ctx);
}
