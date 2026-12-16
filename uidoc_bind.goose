// Bindings + click actions for markup-driven UI.
// Host sets bind values each frame; after end_frame, poll actions.

namespace uidoc;

import std;

let BIND_TEXT: i64 = 1;
let BIND_WIDTH: i64 = 2;
let BIND_VISIBLE: i64 = 3;
let BIND_VALUE: i64 = 4; // 0..1 for bars / checks

struct BindSlot {
    key_at: i64 = 0,
    key_len: i64 = 0,
    kind: i64 = 0,
    text_at: i64 = 0,
    text_len: i64 = 0,
    number: f32 = 0.0,
    flag: bool = false,
}

struct ActionSlot {
    id_at: i64 = 0,
    id_len: i64 = 0,
    action_at: i64 = 0,
    action_len: i64 = 0,
}

root struct BindState {
    bytes: u8[>..] = [],
    binds: BindSlot[>..] = [],
    actions: ActionSlot[>..] = [], // id -> action name (from markup on:click)
    fired: u8[>..] = [],           // action names fired this frame
    debug: bool = false,
}

var binds: BindState;

fn bind_clear_frame() {
    binds.fired.clear();
}

fn bind_reset() {
    binds.bytes.clear();
    binds.binds.clear();
    binds.actions.clear();
    binds.fired.clear();
}

fn bind_push_bytes(text: const u8[:]) -> i64, i64 {
    let at = binds.bytes.len;
    binds.bytes.append(text);
    return at, text.len;
}

fn bind_key_eq(slot: BindSlot, key: const u8[:]) -> bool {
    if slot.key_len != key.len { return false; }
    binds.bytes[slot.key_at..slot.key_at + slot.key_len] == key
}

fn bind_set_text(key: const u8[:], text: const u8[:]) {
    for i in binds.binds.len {
        var b .= binds.binds[i];
        if b.kind == BIND_TEXT && bind_key_eq(b, key) {
            let at, len = bind_push_bytes(text);
            b.text_at = at;
            b.text_len = len;
            return;
        }
    }
    let kat, klen = bind_push_bytes(key);
    let at, len = bind_push_bytes(text);
    binds.binds.push(BindSlot {
        key_at: kat, key_len: klen, kind: BIND_TEXT,
        text_at: at, text_len: len, ..
    });
}

fn bind_set_number(key: const u8[:], v: f32) {
    for i in binds.binds.len {
        var b .= binds.binds[i];
        if (b.kind == BIND_WIDTH || b.kind == BIND_VALUE) && bind_key_eq(b, key) {
            b.number = v;
            return;
        }
    }
    let kat, klen = bind_push_bytes(key);
    binds.binds.push(BindSlot {
        key_at: kat, key_len: klen, kind: BIND_WIDTH, number: v, ..
    });
}

fn bind_set_value(key: const u8[:], v: f32) {
    for i in binds.binds.len {
        var b .= binds.binds[i];
        if b.kind == BIND_VALUE && bind_key_eq(b, key) {
            b.number = v;
            return;
        }
    }
    let kat, klen = bind_push_bytes(key);
    binds.binds.push(BindSlot {
        key_at: kat, key_len: klen, kind: BIND_VALUE, number: v, ..
    });
}

fn bind_get_text(key: const u8[:]) -> const u8[:] {
    for i in binds.binds.len {
        let b = binds.binds[i];
        if b.kind == BIND_TEXT && bind_key_eq(b, key) {
            if b.text_len <= 0 { return ""; }
            return binds.bytes[b.text_at..b.text_at + b.text_len];
        }
    }
    ""
}

fn bind_get_number(key: const u8[:]) -> f32 {
    for i in binds.binds.len {
        let b = binds.binds[i];
        if (b.kind == BIND_WIDTH || b.kind == BIND_VALUE) && bind_key_eq(b, key) {
            return b.number;
        }
    }
    0.0
}

fn register_click_action(id: const u8[:], action: const u8[:]) {
    let iat, ilen = bind_push_bytes(id);
    let aat, alen = bind_push_bytes(action);
    binds.actions.push(ActionSlot {
        id_at: iat, id_len: ilen, action_at: aat, action_len: alen,
    });
}

fn action_for_id(id: const u8[:]) -> const u8[:] {
    for i in binds.actions.len {
        let a = binds.actions[i];
        if a.id_len == id.len && binds.bytes[a.id_at..a.id_at + a.id_len] == id {
            return binds.bytes[a.action_at..a.action_at + a.action_len];
        }
    }
    ""
}

fn collect_fired_actions() {
    binds.fired.clear();
    for i in doc.nodes.len {
        let n = doc.nodes[i];
        if n.disabled || !n.clicked { continue; }
        let id = node_id(i);
        if id.len == 0 { continue; }
        if binds.debug {
            print("[uidoc] click id=", id, " node=", i);
        }
        let act = action_for_id(id);
        if act.len > 0 {
            binds.fired.append(act);
            binds.fired.push(0); // NUL separator between actions
            if binds.debug { print("[uidoc] action=", act); }
        }
    }
}

fn action_fired(name: const u8[:]) -> bool {
    var i: i64 = 0;
    while i < binds.fired.len {
        var j = i;
        while j < binds.fired.len && binds.fired[j] != 0 { j += 1; }
        if j > i && binds.fired[i..j] == name { return true; }
        i = j + 1;
    }
    false
}

fn set_debug(on: bool) {
    binds.debug = on;
}

fn debug_enabled() -> bool { binds.debug }

fn debug_log(msg: const u8[:]) {
    if binds.debug { print("[uidoc] ", msg); }
}
