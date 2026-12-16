// Dropdown <select> state: closed face + absolute popup of <option>s.

namespace uidoc;

import std;

root struct SelectCtl {
    open_id: u8[>..] = [],
    // Last laid-out face rect (for popup placement next frame)
    face_x: f32 = 0.0,
    face_y: f32 = 0.0,
    face_w: f32 = 200.0,
    face_h: f32 = 28.0,
    // Current labels keyed by select id (packed: id\0label\0…)
    vals: u8[>..] = [],
    // Face ids registered this frame (NUL-separated)
    faces: u8[>..] = [],
}

var select_ctl: SelectCtl;

fn select_begin_frame() {
    select_ctl.faces.clear();
}

fn select_register_face(id: const u8[:]) {
    if id.len == 0 { return; }
    select_ctl.faces.append(id);
    select_ctl.faces.push(0);
}

fn select_handle_face_clicks() {
    var i: i64 = 0;
    while i < select_ctl.faces.len {
        var j = i;
        while j < select_ctl.faces.len && select_ctl.faces[j] != 0 { j += 1; }
        let id = select_ctl.faces[i..j];
        if id.len > 0 && was_clicked(id) {
            select_toggle(id);
        }
        i = j + 1;
    }
}

fn select_is_open(id: const u8[:]) -> bool {
    select_ctl.open_id.len > 0 && select_ctl.open_id == id
}

fn select_toggle(id: const u8[:]) {
    if select_is_open(id) {
        select_ctl.open_id.clear();
    } else {
        select_ctl.open_id.clear();
        select_ctl.open_id.append(id);
    }
}

fn select_close() {
    select_ctl.open_id.clear();
}

fn select_open_id() -> const u8[:] {
    if select_ctl.open_id.len == 0 { return ""; }
    select_ctl.open_id
}

fn select_set_label(id: const u8[:], label: const u8[:]) {
    // Rebuild vals without this id, then append.
    var next: u8[>..] = [];
    var i: i64 = 0;
    while i < select_ctl.vals.len {
        var j = i;
        while j < select_ctl.vals.len && select_ctl.vals[j] != 0 { j += 1; }
        let kid = select_ctl.vals[i..j];
        j += 1;
        var k = j;
        while k < select_ctl.vals.len && select_ctl.vals[k] != 0 { k += 1; }
        let lab = select_ctl.vals[j..k];
        if kid != id {
            next.append(kid); next.push(0);
            next.append(lab); next.push(0);
        }
        i = k + 1;
    }
    next.append(id); next.push(0);
    next.append(label); next.push(0);
    select_ctl.vals.clear();
    select_ctl.vals.append(next);
}

fn select_get_label(id: const u8[:]) -> const u8[:] {
    var i: i64 = 0;
    while i < select_ctl.vals.len {
        var j = i;
        while j < select_ctl.vals.len && select_ctl.vals[j] != 0 { j += 1; }
        let kid = select_ctl.vals[i..j];
        j += 1;
        var k = j;
        while k < select_ctl.vals.len && select_ctl.vals[k] != 0 { k += 1; }
        let lab = select_ctl.vals[j..k];
        if kid == id { return lab; }
        i = k + 1;
    }
    ""
}

fn select_remember_face(id: const u8[:]) {
    let i = find_by_id(id);
    if i < 0 { return; }
    let n = doc.nodes[i];
    select_ctl.face_x = n.x;
    select_ctl.face_y = n.y;
    select_ctl.face_w = n.w;
    select_ctl.face_h = n.h;
}

fn select_close_if_outside() {
    if select_ctl.open_id.len == 0 { return; }
    if !doc.mouse_pressed { return; }
    let id = select_ctl.open_id;
    let face = find_by_id(id);
    if face >= 0 && hit(face, doc.mouse_x, doc.mouse_y) { return; }
    let pop = find_by_id("__select_popup");
    if pop >= 0 && hit(pop, doc.mouse_x, doc.mouse_y) { return; }
    // Also keep open if clicking an option (options are children of popup)
    if doc.hover >= 0 {
        var t = doc.hover;
        while t >= 0 {
            if node_id(t) == "__select_popup" { return; }
            t = doc.nodes[t].parent;
        }
    }
    select_close();
}
