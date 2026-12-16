// Flex layout for uidoc nodes.

namespace uidoc;

import std;
import math;

fn measure_text_w(text: const u8[:], font_size: f32) -> f32 {
    text.len * font_size * 0.55
}

fn measure_text_h(font_size: f32) -> f32 {
    font_size * 1.25
}

fn clamp_size(v: f32, lo: f32, hi: f32) -> f32 {
    if v < lo { return lo; }
    if v > hi { return hi; }
    v
}

fn child_base_main(parent_dir: i64, c: Node) -> f32 {
    if parent_dir == FLEX_ROW {
        if c.style.width >= 0.0 { return c.style.width; }
        return c.w;
    }
    if c.style.height >= 0.0 { return c.style.height; }
    c.h
}

fn child_margin_main(parent_dir: i64, c: Node) -> f32 {
    if parent_dir == FLEX_ROW { return c.style.margin_l + c.style.margin_r; }
    c.style.margin_t + c.style.margin_b
}

fn child_margin_cross(parent_dir: i64, c: Node) -> f32 {
    if parent_dir == FLEX_ROW { return c.style.margin_t + c.style.margin_b; }
    c.style.margin_l + c.style.margin_r
}

recursive fn first_pass(i: i64) {
    if i < 0 || i >= doc.nodes.len { return; }
    var n .= doc.nodes[i];
    if n.style.display == DISPLAY_NONE {
        n.w = 0.0;
        n.h = 0.0;
        return;
    }
    var c = n.child;
    while c >= 0 {
        first_pass(c);
        c = doc.nodes[c].next;
    }

    let pad_x = n.style.pad_l + n.style.pad_r;
    let pad_y = n.style.pad_t + n.style.pad_b;
    var content_w: f32 = 0.0;
    var content_h: f32 = 0.0;

    if n.kind == KIND_LABEL || n.kind == KIND_BUTTON || n.kind == KIND_INPUT {
        content_w = measure_text_w(node_text(i), n.style.font_size);
        content_h = measure_text_h(n.style.font_size);
        if n.kind == KIND_BUTTON {
            content_w += 4.0;
            content_h = max(content_h, 18.0);
        }
        // Inputs often grow in a row — never let typed text drive preferred width
        // (that made search fields expand while typing).
        if n.kind == KIND_INPUT {
            content_w = if n.style.min_width > 1.0 { n.style.min_width } else { 64.0 };
            content_h = max(content_h, 18.0);
        }
    }
    if n.kind == KIND_CHECK || n.kind == KIND_RADIO {
        content_w = if n.style.width >= 0.0 { n.style.width } else { 20.0 };
        content_h = if n.style.height >= 0.0 { n.style.height } else { 20.0 };
    }
    if n.kind == KIND_IMAGE {
        content_w = if n.style.width >= 0.0 { n.style.width } else { 16.0 };
        content_h = if n.style.height >= 0.0 { n.style.height } else { 16.0 };
    }

    if n.child >= 0 {
        var cw: f32 = 0.0;
        var ch: f32 = 0.0;
        var count: i64 = 0;
        var kid = n.child;
        while kid >= 0 {
            let k = doc.nodes[kid];
            if !k.abs {
                let mw = k.w + k.style.margin_l + k.style.margin_r;
                let mh = k.h + k.style.margin_t + k.style.margin_b;
                if n.style.direction == FLEX_ROW {
                    cw += mw;
                    if count > 0 { cw += n.style.gap; }
                    ch = max(ch, mh);
                } else {
                    ch += mh;
                    if count > 0 { ch += n.style.gap; }
                    cw = max(cw, mw);
                }
                count += 1;
            }
            kid = k.next;
        }
        content_w = max(content_w, cw);
        content_h = max(content_h, ch);
        n.content_h = content_h;
        n.content_w = content_w;
    }

    // width/height 0 means "auto" (call sites use size(id, 0, h) to set height only).
    var w = if n.style.width > 0.0 { n.style.width } else { content_w + pad_x };
    var h = if n.style.height > 0.0 { n.style.height } else { content_h + pad_y };
    w = clamp_size(w, n.style.min_width, n.style.max_width);
    h = clamp_size(h, n.style.min_height, n.style.max_height);
    n.w = w;
    n.h = h;
}

recursive fn layout_children(i: i64) {
    if i < 0 || i >= doc.nodes.len { return; }
    var n .= doc.nodes[i];
    if n.style.display == DISPLAY_NONE || n.child < 0 { return; }

    let inner_x = n.x + n.style.pad_l;
    let inner_y = n.y + n.style.pad_t;
    // Reserve a right gutter when this box scrolls vertically.
    var scroll_gutter: f32 = 0.0;
    if n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL {
        let ih = max(0.0, n.h - n.style.pad_t - n.style.pad_b);
        if n.content_h > ih + 1.0 { scroll_gutter = 12.0; }
    }
    let inner_w = max(0.0, n.w - n.style.pad_l - n.style.pad_r - scroll_gutter);
    let inner_h = max(0.0, n.h - n.style.pad_t - n.style.pad_b);
    let dir = n.style.direction;
    let main_size = if dir == FLEX_ROW { inner_w } else { inner_h };
    let cross_size = if dir == FLEX_ROW { inner_h } else { inner_w };

    var child_n: i64 = 0;
    var total_base: f32 = 0.0;
    var total_grow: f32 = 0.0;
    var total_shrink: f32 = 0.0;
    var kid = n.child;
    while kid >= 0 {
        let c = doc.nodes[kid];
        if !c.abs {
            child_n += 1;
            total_base += child_base_main(dir, c) + child_margin_main(dir, c);
            if c.style.grow > 0.0 { total_grow += c.style.grow; }
            // shrink 0 = do not shrink (CSS flex). Default style.shrink is 1.
            if c.style.shrink > 0.0 { total_shrink += c.style.shrink; }
        }
        kid = c.next;
    }
    let gaps = max(0, child_n - 1) * n.style.gap;
    var free = main_size - total_base - gaps;
    // Scroll viewports must not flex-shrink content into the clip rect —
    // overflow is intentional and driven by scroll_y.
    if (n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL) && free < 0.0 {
        free = 0.0;
    }

    var cursor = if dir == FLEX_ROW { inner_x } else { inner_y };
    if n.style.justify == JUSTIFY_CENTER && free > 0.0 && total_grow <= 0.0 {
        cursor += free * 0.5;
    } else if n.style.justify == JUSTIFY_END && free > 0.0 && total_grow <= 0.0 {
        cursor += free;
    }
    var between_extra: f32 = 0.0;
    if n.style.justify == JUSTIFY_BETWEEN && child_n > 1 && free > 0.0 && total_grow <= 0.0 {
        between_extra = free / (child_n - 1);
    }

    let scroll = if n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL {
        n.scroll_y
    } else {
        0.0
    };

    kid = n.child;
    var kid_i: i64 = 0;
    while kid >= 0 {
        let next = doc.nodes[kid].next;
        if doc.nodes[kid].abs {
            layout_children(kid);
            kid = next;
            continue;
        }
        {
            var c .= doc.nodes[kid];
            var main = child_base_main(dir, c);
            if free > 0.0 && c.style.grow > 0.0 && total_grow > 0.0 {
                main += free * (c.style.grow / total_grow);
            } else if free < 0.0 && c.style.shrink > 0.0 && total_shrink > 0.0 {
                main += free * (c.style.shrink / total_shrink);
                if main < 0.0 { main = 0.0; }
            }
            let min_main = if dir == FLEX_ROW { c.style.min_width } else { c.style.min_height };
            let max_main = if dir == FLEX_ROW { c.style.max_width } else { c.style.max_height };
            main = clamp_size(main, min_main, max_main);

            let mcross = child_margin_cross(dir, c);
            var cross = if dir == FLEX_ROW { c.h } else { c.w };
            if n.style.align == ALIGN_STRETCH {
                cross = max(0.0, cross_size - mcross);
            } else if cross + mcross > cross_size {
                cross = max(0.0, cross_size - mcross);
            }
            // Fixed cross size still clamped into parent.
            if dir == FLEX_ROW && c.style.height >= 0.0 && n.style.align != ALIGN_STRETCH {
                cross = min(c.style.height, max(0.0, cross_size - mcross));
            }
            if dir != FLEX_ROW && c.style.width >= 0.0 && n.style.align != ALIGN_STRETCH {
                cross = min(c.style.width, max(0.0, cross_size - mcross));
            }

            if dir == FLEX_ROW {
                c.w = main;
                c.h = cross;
                c.x = cursor + c.style.margin_l;
                var cy = inner_y + c.style.margin_t;
                if n.style.align == ALIGN_CENTER {
                    cy = inner_y + (inner_h - c.h) * 0.5;
                } else if n.style.align == ALIGN_END {
                    cy = inner_y + inner_h - c.h - c.style.margin_b;
                }
                c.y = cy - scroll;
                cursor += main + c.style.margin_l + c.style.margin_r + n.style.gap;
            } else {
                c.h = main;
                c.w = cross;
                c.y = cursor + c.style.margin_t - scroll;
                var cx = inner_x + c.style.margin_l;
                if n.style.align == ALIGN_CENTER {
                    cx = inner_x + (inner_w - c.w) * 0.5;
                } else if n.style.align == ALIGN_END {
                    cx = inner_x + inner_w - c.w - c.style.margin_r;
                }
                c.x = cx;
                cursor += main + c.style.margin_t + c.style.margin_b + n.style.gap;
            }
            if kid_i + 1 < child_n { cursor += between_extra; }
        }
        layout_children(kid);
        kid = next;
        kid_i += 1;
    }

    // Actual content extent after positions (first_pass can under-count).
    if n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL {
        var extent: f32 = 0.0;
        var sk = n.child;
        while sk >= 0 {
            let c = doc.nodes[sk];
            if !c.abs {
                let bottom = if dir == FLEX_ROW {
                    (c.x - inner_x + scroll) + c.w + c.style.margin_r
                } else {
                    (c.y - inner_y + scroll) + c.h + c.style.margin_b
                };
                if bottom > extent { extent = bottom; }
            }
            sk = c.next;
        }
        var sn .= doc.nodes[i];
        sn.content_h = extent;
        if dir == FLEX_ROW { sn.content_w = extent; }
    }
}

fn layout_root(w: f32, h: f32) {
    if doc.root < 0 { return; }
    first_pass(doc.root);
    var r .= doc.nodes[doc.root];
    r.x = 0.0;
    r.y = 0.0;
    r.w = w;
    r.h = h;
    layout_children(doc.root);
}
