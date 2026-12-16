// Per-id background color transitions (CSS-like transition).

namespace uidoc;

import std;

struct AnimSlot {
    id_at: i64 = 0,
    id_len: i64 = 0,
    cur: Color = Color {},
    target: Color = Color {},
    has: bool = false,
}

root struct AnimState {
    bytes: u8[>..] = [],
    slots: AnimSlot[>..] = [],
    dt: f32 = 0.016,
}

var anim: AnimState;

fn anim_set_dt(dt: f32) {
    anim.dt = if dt < 0.001 { 0.001 } else if dt > 0.05 { 0.05 } else { dt };
}

fn anim_clear() {
    anim.slots.clear();
    anim.bytes.clear();
}

fn anim_id(s: AnimSlot) -> const u8[:] {
    anim.bytes[s.id_at..s.id_at + s.id_len]
}

fn color_eq(a: Color, b: Color) -> bool {
    a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}

fn anim_find(id: const u8[:]) -> i64 {
    for i in anim.slots.len {
        if anim_id(anim.slots[i]) == id { return i; }
    }
    -1
}

fn anim_ensure(id: const u8[:], target: Color) -> i64 {
    var i = anim_find(id);
    if i >= 0 {
        var s .= anim.slots[i];
        if !color_eq(s.target, target) {
            s.target = target;
        }
        return i;
    }
    let at = anim.bytes.len;
    anim.bytes.append(id);
    anim.slots.push(AnimSlot {
        id_at: at, id_len: id.len,
        cur: target, target: target, has: true
    });
    anim.slots.len - 1
}

fn anim_step_color(cur: Color&, target: Color, dur: f32, dt: f32) {
    if dur <= 0.001 || color_eq(cur, target) {
        cur = target;
        return;
    }
    let t = min(1.0, dt / dur);
    // Cast channels to i64 BEFORE subtract — u8 underflow made colors slam to white.
    let r0 = cur.r as i64; let g0 = cur.g as i64; let b0 = cur.b as i64; let a0 = cur.a as i64;
    let r1 = target.r as i64; let g1 = target.g as i64; let b1 = target.b as i64; let a1 = target.a as i64;
    cur = rgba(
        clamp_u8((r0 + (r1 - r0) * t) as i64),
        clamp_u8((g0 + (g1 - g0) * t) as i64),
        clamp_u8((b0 + (b1 - b0) * t) as i64),
        clamp_u8((a0 + (a1 - a0) * t) as i64)
    );
}

// Apply transitions to nodes that have id + transition + background.
fn anim_apply_tree() {
    for i in doc.nodes.len {
        var n .= doc.nodes[i];
        let id = node_id(i);
        if id.len == 0 { continue; }
        if n.style.transition <= 0.0 { continue; }
        if n.style.background.a == 0 && (n.style.set_flags & SF_BG) == 0 { continue; }
        let si = anim_ensure(id, n.style.background);
        var s .= anim.slots[si];
        anim_step_color(s.cur, s.target, n.style.transition, anim.dt);
        n.style.background = s.cur;
    }
}
