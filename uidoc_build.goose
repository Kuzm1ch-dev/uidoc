// Immediate builder API: open/close boxes each frame, then layout+draw.

namespace uidoc;

import std;
import ui;
import gfx;

// Headless/test entry: no gfx dependency. Production begin_frame() wraps this.
fn begin_frame_input(w: f32, h: f32, mx: f32, my: f32, down: bool, wheel: f32) {
    clear();
    doc.screen_w = w;
    doc.screen_h = h;
    doc.mouse_x = mx;
    doc.mouse_y = my;
    doc.mouse_pressed = down && !frame_left_was;
    doc.mouse_released = !down && frame_left_was;
    doc.mouse_down = down;
    frame_left_was = down;
    doc.wheel = wheel;
    doc.open = true;

    let root = alloc(KIND_BOX);
    doc.root = root;
    doc.stack.push(root);
    var s .= doc.nodes[root].style;
    s.direction = FLEX_COLUMN;
    s.width = w;
    s.height = h;
    s.background = transparent();
}

fn begin_frame(w: f32, h: f32) {
    let m = gfx::mouse_pos();
    let down = gfx::mouse_down(gfx::MOUSE_LEFT);
    begin_frame_input(w, h, m.x, m.y, down, gfx::mouse_wheel());
}

// Layout only (no draw / no ui context) — for auto-tests.
fn layout_frame() {
    if doc.stack.len > 1 {
        while doc.stack.len > 1 { doc.stack.pop(); }
    }
    layout_root(doc.screen_w, doc.screen_h);
    // Promote overflow:scroll boxes and restore offsets before input/wheel.
    for i in doc.nodes.len {
        scroll_restore_node(i);
    }
    resolve_input();
    layout_root(doc.screen_w, doc.screen_h);
    scroll_clamp_all();
    scroll_persist_all();
    apply_pseudo_styles();
}

fn current() -> i64 {
    if doc.stack.len == 0 { return doc.root; }
    doc.stack[doc.stack.len - 1]
}

fn push_box() -> i64 {
    let i = alloc(KIND_BOX);
    append_child(current(), i);
    doc.stack.push(i);
    i
}

fn pop() {
    if doc.stack.len > 1 { doc.stack.pop(); }
}

fn row() -> i64 {
    let i = push_box();
    var s .= doc.nodes[i].style;
    s.direction = FLEX_ROW;
    s.align = ALIGN_CENTER;
    i
}

fn column() -> i64 {
    let i = push_box();
    var s .= doc.nodes[i].style;
    s.direction = FLEX_COLUMN;
    i
}

fn grow(i: i64, g: f32) {
    var s .= doc.nodes[i].style;
    s.grow = g;
}

fn size(i: i64, w: f32, h: f32) {
    var s .= doc.nodes[i].style;
    if w >= 0.0 { s.width = w; }
    if h >= 0.0 { s.height = h; }
}

fn bg(i: i64, c: Color) {
    var s .= doc.nodes[i].style;
    s.background = c;
}

fn gap(i: i64, g: f32) {
    var s .= doc.nodes[i].style;
    s.gap = g;
}

fn padding(i: i64, v: f32) {
    style_pad(doc.nodes[i].style, v);
}

fn padding2(i: i64, x: f32, y: f32) {
    style_pad2(doc.nodes[i].style, x, y);
}

fn label(text: const u8[:]) -> i64 {
    let i = alloc(KIND_LABEL);
    set_text(i, text);
    append_child(current(), i);
    i
}

fn button(id: const u8[:], text: const u8[:]) -> i64 {
    let i = alloc(KIND_BUTTON);
    set_id(i, id);
    set_text(i, text);
    var s .= doc.nodes[i].style;
    s.background = rgb(50, 54, 64);
    s.color = rgb(230, 230, 235);
    s.radius = 0.0;
    style_pad2(s, 8.0, 4.0);
    append_child(current(), i);
    i
}

fn text_input(id: const u8[:], text: const u8[:]) -> i64 {
    let i = button(id, text);
    doc.nodes[i].kind = KIND_INPUT;
    var s .= doc.nodes[i].style;
    s.background = rgb(28, 30, 36);
    style_pad2(s, 8.0, 4.0);
    i
}

// Clickable container (whole tile / row hits as one button).
fn button_box(id: const u8[:]) -> i64 {
    let i = push_box();
    set_id(i, id);
    var n .= doc.nodes[i];
    n.kind = KIND_BUTTON;
    var s .= n.style;
    s.direction = FLEX_COLUMN;
    s.background = rgb(44, 46, 54);
    s.align = ALIGN_CENTER;
    i
}

fn icon(tex_id: i64, w: f32, h: f32) -> i64 {
    let i = alloc(KIND_IMAGE);
    var n .= doc.nodes[i];
    n.image = tex_id;
    var s .= n.style;
    s.width = w;
    s.height = h;
    s.min_width = w;
    s.min_height = h;
    append_child(current(), i);
    i
}

fn icon_button(id: const u8[:], tex_id: i64, w: f32, h: f32) -> i64 {
    let i = alloc(KIND_BUTTON);
    set_id(i, id);
    var n .= doc.nodes[i];
    n.image = tex_id;
    var s .= n.style;
    s.width = w;
    s.height = h;
    s.min_width = w;
    s.min_height = h;
    s.background = rgb(40, 44, 52);
    style_pad2(s, 0.0, 0.0);
    append_child(current(), i);
    i
}

fn abs_at(i: i64, x: f32, y: f32, w: f32, h: f32) {
    var n .= doc.nodes[i];
    n.abs = true;
    n.x = x;
    n.y = y;
    n.w = w;
    n.h = h;
    var s .= n.style;
    s.width = w;
    s.height = h;
}

fn stretch(i: i64) {
    var s .= doc.nodes[i].style;
    s.align = ALIGN_STRETCH;
}

fn wants_mouse() -> bool {
    doc.hover >= 0
}

fn scroll_box(id: const u8[:]) -> i64 {
    let i = push_box();
    set_id(i, id);
    var n .= doc.nodes[i];
    n.kind = KIND_SCROLL;
    n.hoverable = true;
    var s .= n.style;
    s.direction = FLEX_COLUMN;
    s.grow = 1.0;
    s.overflow = OVERFLOW_SCROLL;
    s.set_flags |= SF_OVERFLOW;
    scroll_restore_node(i);
    i
}

fn spacer_flex() -> i64 {
    let i = alloc(KIND_BOX);
    var s .= doc.nodes[i].style;
    s.grow = 1.0;
    append_child(current(), i);
    i
}

fn hline() -> i64 {
    let i = alloc(KIND_BOX);
    var s .= doc.nodes[i].style;
    s.height = 1.0;
    s.grow = 1.0;
    s.background = rgb(48, 52, 60);
    append_child(current(), i);
    i
}

recursive fn hit_walk(i: i64) {
    if i < 0 || doc.hover >= 0 { return; }
    let n = doc.nodes[i];
    if n.style.display == DISPLAY_NONE { return; }
    // Clip: do not hit-test children outside scroll/hidden overflow boxes.
    let clips = n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL
        || n.style.overflow == OVERFLOW_HIDDEN;
    if clips && !hit(i, doc.mouse_x, doc.mouse_y) { return; }
    // Walk last sibling first without a growable buffer (recursion rules).
    var last = -1;
    var t = n.child;
    while t >= 0 {
        last = t;
        t = doc.nodes[t].next;
    }
    while last >= 0 {
        let cur = last;
        // find previous sibling
        var prev = -1;
        t = n.child;
        while t >= 0 && t != cur {
            prev = t;
            t = doc.nodes[t].next;
        }
        hit_walk(cur);
        last = prev;
    }
    if doc.hover < 0 && hit(i, doc.mouse_x, doc.mouse_y) {
        if n.hoverable || n.kind == KIND_BUTTON || n.kind == KIND_INPUT || n.kind == KIND_SCROLL
            || n.kind == KIND_CHECK || n.kind == KIND_RADIO {
            doc.hover = i;
        }
    }
}

fn find_scroll_ancestor(i: i64) -> i64 {
    var t = i;
    while t >= 0 {
        let n = doc.nodes[t];
        if n.kind == KIND_SCROLL || n.style.overflow == OVERFLOW_SCROLL { return t; }
        t = n.parent;
    }
    -1
}

fn resolve_input() {
    doc.hover = -1;
    hit_walk(doc.root);

    var clicked_input = false;
    for i in doc.nodes.len {
        var n .= doc.nodes[i];
        n.hovered = i == doc.hover;
        n.clicked = false;
        if !n.disabled && (n.kind == KIND_BUTTON || n.kind == KIND_INPUT
            || n.kind == KIND_CHECK || n.kind == KIND_RADIO) && n.hovered && doc.mouse_pressed {
            n.clicked = true;
            doc.active = i;
            if n.kind == KIND_INPUT {
                let id = node_id(i);
                if id.len > 0 {
                    focus_set(id);
                    clicked_input = true;
                }
            }
        }
    }
    // Wheel over any descendant of a scroller (buttons/list rows steal hover).
    if doc.wheel != 0.0 && doc.hover >= 0 {
        let si = find_scroll_ancestor(doc.hover);
        if si >= 0 {
            var sn .= doc.nodes[si];
            sn.scroll_y -= doc.wheel * 24.0;
            scroll_clamp_node(si);
            scroll_persist_node(si);
        }
    }
    // Click empty space clears text focus.
    if doc.mouse_pressed && !clicked_input {
        if doc.hover < 0 || doc.nodes[doc.hover].kind != KIND_INPUT {
            // Keep focus if clicking a button that isn't an input — still clear
            // unless we clicked the focused field (handled above).
            if doc.hover < 0 || doc.nodes[doc.hover].kind != KIND_BUTTON {
                focus_clear();
            }
        }
    }
}

fn end_frame(ctx: ui::Context) {
    if doc.stack.len > 1 {
        // auto-close stray opens
        while doc.stack.len > 1 { doc.stack.pop(); }
    }
    ui::input_from_gfx(ctx);
    layout_root(doc.screen_w, doc.screen_h);
    for i in doc.nodes.len {
        scroll_restore_node(i);
    }
    resolve_input();
    select_close_if_outside();
    // Re-layout scroll children after scroll changes, then clamp to fresh content_h.
    layout_root(doc.screen_w, doc.screen_h);
    scroll_clamp_all();
    scroll_persist_all();
    let oid = select_open_id();
    if oid.len > 0 { select_remember_face(oid); }
    apply_pseudo_styles();
    anim_apply_tree();
    draw_all(ctx);
    collect_fired_actions();
    select_handle_face_clicks();
    if binds.debug && doc.hover >= 0 {
        let hid = node_id(doc.hover);
        if hid.len > 0 { print("[uidoc] hover=", hid); }
    }
    doc.open = false;
}
