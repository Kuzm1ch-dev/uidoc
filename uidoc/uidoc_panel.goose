// Panel helpers — skip rebuild when build_hash is unchanged (s&box BuildHash-like).

namespace uidoc;

import std;

struct PanelSlot {
    name_at: i64 = 0,
    name_len: i64 = 0,
    hash: i64 = 0,
    skip: bool = false,
}

root struct PanelCtl {
    bytes: u8[>..] = [],
    slots: PanelSlot[>..] = [],
    // Active panel name while building (empty = none)
    cur: u8[>..] = [],
    cur_skip: bool = false,
}

var panel_ctl: PanelCtl;

fn panel_name_eq(a: PanelSlot, name: const u8[:]) -> bool {
    a.name_len == name.len && panel_ctl.bytes[a.name_at..a.name_at + a.name_len] == name
}

fn panel_find(name: const u8[:]) -> i64 {
    for i in panel_ctl.slots.len {
        if panel_name_eq(panel_ctl.slots[i], name) { return i; }
    }
    -1
}

// Returns true if the panel body should be rebuilt this frame.
fn panel_begin(name: const u8[:], hash: i64) -> bool {
    panel_ctl.cur.clear();
    panel_ctl.cur.append(name);
    let idx = panel_find(name);
    if idx >= 0 && panel_ctl.slots[idx].hash == hash {
        panel_ctl.cur_skip = true;
        panel_ctl.slots[idx].skip = true;
        return false; // unchanged — host may skip instantiate for this region
    }
    panel_ctl.cur_skip = false;
    if idx >= 0 {
        panel_ctl.slots[idx].hash = hash;
        panel_ctl.slots[idx].skip = false;
    } else {
        let at = panel_ctl.bytes.len;
        panel_ctl.bytes.append(name);
        panel_ctl.slots.push(PanelSlot {
            name_at: at, name_len: name.len, hash: hash, skip: false,
        });
    }
    true
}

fn panel_end() {
    panel_ctl.cur.clear();
    panel_ctl.cur_skip = false;
}

fn panel_should_skip(name: const u8[:]) -> bool {
    let idx = panel_find(name);
    if idx < 0 { return false; }
    panel_ctl.slots[idx].skip
}

fn panel_invalidate(name: const u8[:]) {
    let idx = panel_find(name);
    if idx >= 0 { panel_ctl.slots[idx].hash = hash_mix(panel_ctl.slots[idx].hash, 0x9e3779b9); }
}

fn hash_mix(a: i64, b: i64) -> i64 {
    // Simple combine for BuildHash-style helpers.
    a * 1315423911 + b + (a << 6) + (a >> 2)
}

fn hash_i64(v: i64) -> i64 { v }
fn hash_f32(v: f32) -> i64 { (v * 1000.0) as i64 }
fn hash_bool(v: bool) -> i64 { if v { 1 } else { 0 } }

fn hash_combine2(a: i64, b: i64) -> i64 { hash_mix(a, b) }
fn hash_combine3(a: i64, b: i64, c: i64) -> i64 { hash_mix(hash_mix(a, b), c) }
