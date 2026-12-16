// uidoc — retained-style UI for Goose (S&box/Unity-like).
// Build a node tree each frame (or keep it), flex-layout, draw via ui.

namespace uidoc;

import std;
import vec;
import ui;
import gfx;

let DISPLAY_NONE: i64 = 0;
let DISPLAY_FLEX: i64 = 1;
let FLEX_ROW: i64 = 0;
let FLEX_COLUMN: i64 = 1;
let ALIGN_START: i64 = 0;
let ALIGN_CENTER: i64 = 1;
let ALIGN_END: i64 = 2;
let ALIGN_STRETCH: i64 = 3;
let JUSTIFY_START: i64 = 0;
let JUSTIFY_CENTER: i64 = 1;
let JUSTIFY_END: i64 = 2;
let JUSTIFY_BETWEEN: i64 = 3;

let KIND_BOX: i64 = 0;
let KIND_LABEL: i64 = 1;
let KIND_BUTTON: i64 = 2;
let KIND_INPUT: i64 = 3;
let KIND_IMAGE: i64 = 4;
let KIND_SCROLL: i64 = 5;
let KIND_CHECK: i64 = 6;
let KIND_RADIO: i64 = 7;

struct Color {
    r: u8 = 0,
    g: u8 = 0,
    b: u8 = 0,
    a: u8 = 255,
}

fn rgb(r: u8, g: u8, b: u8) -> Color { Color { r: r, g: g, b: b, a: 255 } }
fn rgba(r: u8, g: u8, b: u8, a: u8) -> Color { Color { r: r, g: g, b: b, a: a } }
fn transparent() -> Color { Color { r: 0, g: 0, b: 0, a: 0 } }

fn clamp_u8(v: i64) -> u8 {
    if v < 0 { return 0; }
    if v > 255 { return 255; }
    v as u8
}

fn to_ui(c: Color) -> ui::Color { ui::Color { c.r, c.g, c.b, c.a } }

// Which Style fields were set by a stylesheet rule (so 0 radius / padding stick).
let SF_BG: i64 = 1;
let SF_COLOR: i64 = 2;
let SF_WIDTH: i64 = 4;
let SF_HEIGHT: i64 = 8;
let SF_PAD: i64 = 16;
let SF_MARGIN: i64 = 32;
let SF_GAP: i64 = 64;
let SF_GROW: i64 = 128;
let SF_RADIUS: i64 = 256;
let SF_BORDER: i64 = 512;
let SF_FONT: i64 = 1024;
let SF_DIR: i64 = 2048;
let SF_ALIGN: i64 = 4096;
let SF_JUSTIFY: i64 = 8192;
let SF_GRADIENT: i64 = 16384;
let SF_SHADOW: i64 = 32768;
let SF_TRANSITION: i64 = 65536;
let SF_OVERFLOW: i64 = 131072;
let SF_ELLIPSIS: i64 = 262144;
let SF_OBJECT_FIT: i64 = 524288;
let SF_SHRINK: i64 = 1048576;

let PSEUDO_NONE: i64 = 0;
let PSEUDO_HOVER: i64 = 1;
let PSEUDO_ACTIVE: i64 = 2;
let PSEUDO_FOCUS: i64 = 3;
let PSEUDO_DISABLED: i64 = 4;

let OVERFLOW_VISIBLE: i64 = 0;
let OVERFLOW_HIDDEN: i64 = 1;
let OVERFLOW_SCROLL: i64 = 2;

struct Style {
    display: i64 = 1,
    direction: i64 = 1,
    grow: f32 = 0.0,
    shrink: f32 = 1.0,
    basis: f32 = -1.0,
    width: f32 = -1.0,
    height: f32 = -1.0,
    min_width: f32 = 0.0,
    min_height: f32 = 0.0,
    max_width: f32 = 1.0e9,
    max_height: f32 = 1.0e9,
    pad_l: f32 = 0.0,
    pad_t: f32 = 0.0,
    pad_r: f32 = 0.0,
    pad_b: f32 = 0.0,
    margin_l: f32 = 0.0,
    margin_t: f32 = 0.0,
    margin_r: f32 = 0.0,
    margin_b: f32 = 0.0,
    gap: f32 = 0.0,
    align: i64 = 0,
    justify: i64 = 0,
    background: Color = Color { r: 0, g: 0, b: 0, a: 0 },
    color: Color = Color { r: 220, g: 220, b: 225, a: 255 },
    border: Color = Color { r: 0, g: 0, b: 0, a: 0 },
    border_w: f32 = 0.0,
    radius: f32 = 0.0,
    font_size: f32 = 13.0,
    text_align: i64 = 0,
    // Optional vertical gradient (drawn when SF_GRADIENT set).
    bg2: Color = Color { r: 0, g: 0, b: 0, a: 0 },
    // box-shadow: offset + soft plate (blur approximated)
    shadow_x: f32 = 0.0,
    shadow_y: f32 = 0.0,
    shadow_blur: f32 = 0.0,
    shadow: Color = Color { r: 0, g: 0, b: 0, a: 0 },
    // background color transition duration in seconds
    transition: f32 = 0.0,
    overflow: i64 = 0, // OVERFLOW_*
    ellipsis: bool = false,
    object_fit: i64 = 0, // 0=fill, 1=contain, 2=cover
    set_flags: i64 = 0,
}

fn style_default() -> Style { Style {} }

fn style_pad(s: Style&, v: f32) {
    s.pad_l = v; s.pad_t = v; s.pad_r = v; s.pad_b = v;
}

fn style_pad2(s: Style&, x: f32, y: f32) {
    s.pad_l = x; s.pad_r = x; s.pad_t = y; s.pad_b = y;
}

fn style_margin(s: Style&, v: f32) {
    s.margin_l = v; s.margin_t = v; s.margin_r = v; s.margin_b = v;
}

struct Node {
    kind: i64 = 0,
    style: Style = Style {},
    // Layout result
    x: f32 = 0.0,
    y: f32 = 0.0,
    w: f32 = 0.0,
    h: f32 = 0.0,
    // If true, x/y/w/h are fixed (dock panels) — flex parent won't move them.
    abs: bool = false,
    // Tree
    child: i64 = -1,
    next: i64 = -1,
    parent: i64 = -1,
    // Widget state
    clicked: bool = false,
    hovered: bool = false,
    hoverable: bool = false,
    disabled: bool = false,
    checked: bool = false,
    scroll_y: f32 = 0.0,
    scroll_x: f32 = 0.0,
    content_h: f32 = 0.0,
    content_w: f32 = 0.0,
    // gfx texture id for icon buttons/images (0 = none)
    image: i64 = -1,
    id_at: i64 = 0,
    id_len: i64 = 0,
    text_at: i64 = 0,
    text_len: i64 = 0,
    class_at: i64 = 0,
    class_len: i64 = 0,
    tag_at: i64 = 0,
    tag_len: i64 = 0,
}

root struct Doc {
    nodes: Node[>..] = [],
    bytes: u8[>..] = [],
    root: i64 = -1,
    hover: i64 = -1,
    active: i64 = -1,
    focus: i64 = -1,
    screen_w: f32 = 0.0,
    screen_h: f32 = 0.0,
    mouse_x: f32 = 0.0,
    mouse_y: f32 = 0.0,
    mouse_down: bool = false,
    mouse_pressed: bool = false,
    mouse_released: bool = false,
    wheel: f32 = 0.0,
    // Builder stack
    stack: i64[>..] = [],
    open: bool = false,
}

var doc: Doc;
var frame_left_was = false;

fn clear() {
    doc.nodes.clear();
    doc.bytes.clear();
    doc.stack.clear();
    doc.root = -1;
    doc.hover = -1;
    doc.active = -1;
    doc.open = false;
}

fn alloc(kind: i64) -> i64 {
    let i = doc.nodes.len;
    doc.nodes.push(Node { kind: kind });
    i
}

fn push_bytes(text: const u8[:]) -> i64, i64 {
    let at = doc.bytes.len;
    doc.bytes.append(text);
    return at, text.len;
}

fn node_id(i: i64) -> const u8[:] {
    if i < 0 || i >= doc.nodes.len { return ""; }
    let n = doc.nodes[i];
    if n.id_len <= 0 { return ""; }
    doc.bytes[n.id_at..n.id_at + n.id_len]
}

fn node_text(i: i64) -> const u8[:] {
    if i < 0 || i >= doc.nodes.len { return ""; }
    let n = doc.nodes[i];
    if n.text_len <= 0 { return ""; }
    doc.bytes[n.text_at..n.text_at + n.text_len]
}

fn set_id(i: i64, name: const u8[:]) {
    if i < 0 || i >= doc.nodes.len { return; }
    let at, len = push_bytes(name);
    var n .= doc.nodes[i];
    n.id_at = at;
    n.id_len = len;
}

fn set_text(i: i64, text: const u8[:]) {
    if i < 0 || i >= doc.nodes.len { return; }
    let at, len = push_bytes(text);
    var n .= doc.nodes[i];
    n.text_at = at;
    n.text_len = len;
}

fn node_class(i: i64) -> const u8[:] {
    if i < 0 || i >= doc.nodes.len { return ""; }
    let n = doc.nodes[i];
    if n.class_len <= 0 { return ""; }
    doc.bytes[n.class_at..n.class_at + n.class_len]
}

fn node_tag(i: i64) -> const u8[:] {
    if i < 0 || i >= doc.nodes.len { return ""; }
    let n = doc.nodes[i];
    if n.tag_len <= 0 { return ""; }
    doc.bytes[n.tag_at..n.tag_at + n.tag_len]
}

fn set_class(i: i64, name: const u8[:]) {
    if i < 0 || i >= doc.nodes.len { return; }
    let at, len = push_bytes(name);
    var n .= doc.nodes[i];
    n.class_at = at;
    n.class_len = len;
}

fn set_tag(i: i64, name: const u8[:]) {
    if i < 0 || i >= doc.nodes.len { return; }
    let at, len = push_bytes(name);
    var n .= doc.nodes[i];
    n.tag_at = at;
    n.tag_len = len;
}

fn append_child(parent: i64, child: i64) {
    if parent < 0 || child < 0 { return; }
    var c .= doc.nodes[child];
    c.parent = parent;
    var p .= doc.nodes[parent];
    if p.child < 0 {
        p.child = child;
        return;
    }
    var t = p.child;
    while doc.nodes[t].next >= 0 { t = doc.nodes[t].next; }
    var last .= doc.nodes[t];
    last.next = child;
}

fn hit(i: i64, x: f32, y: f32) -> bool {
    if i < 0 || i >= doc.nodes.len { return false; }
    let n = doc.nodes[i];
    x >= n.x && y >= n.y && x < n.x + n.w && y < n.y + n.h
}

fn find_by_id(name: const u8[:]) -> i64 {
    for i in doc.nodes.len {
        if node_id(i) == name { return i; }
    }
    -1
}

fn was_clicked(id: const u8[:]) -> bool {
    let i = find_by_id(id);
    if i < 0 { return false; }
    doc.nodes[i].clicked
}
