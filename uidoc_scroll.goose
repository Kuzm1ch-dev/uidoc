// Persistent scroll offsets keyed by node id (survive per-frame clear()).

namespace uidoc;

import std;

root struct ScrollStore {
    // packed: id\0 y_bits\0  (y as f32 bits via i32 cast in bytes — store as decimal string)
    // Simpler: parallel arrays
    ids: u8[>..] = [],   // NUL-separated ids
    vals: f32[>..] = [], // matching scroll_y
}

var scroll_store: ScrollStore;

fn scroll_store_find(id: const u8[:]) -> i64 {
    if id.len == 0 { return -1; }
    var i: i64 = 0;
    var idx: i64 = 0;
    while i < scroll_store.ids.len {
        var j = i;
        while j < scroll_store.ids.len && scroll_store.ids[j] != 0 { j += 1; }
        let kid = scroll_store.ids[i..j];
        if kid == id { return idx; }
        idx += 1;
        i = j + 1;
    }
    -1
}

fn scroll_get(id: const u8[:]) -> f32 {
    let idx = scroll_store_find(id);
    if idx < 0 || idx >= scroll_store.vals.len { return 0.0; }
    scroll_store.vals[idx]
}

fn scroll_set(id: const u8[:], y: f32) {
    if id.len == 0 { return; }
    let idx = scroll_store_find(id);
    if idx >= 0 {
        scroll_store.vals[idx] = y;
        return;
    }
    scroll_store.ids.append(id);
    scroll_store.ids.push(0);
    scroll_store.vals.push(y);
}

fn scroll_restore_node(i: i64) {
    if i < 0 || i >= doc.nodes.len { return; }
    let id = node_id(i);
    if id.len == 0 { return; }
    var n .= doc.nodes[i];
    if n.kind != KIND_SCROLL && n.style.overflow != OVERFLOW_SCROLL { return; }
    if n.kind != KIND_SCROLL && n.style.overflow == OVERFLOW_SCROLL {
        n.kind = KIND_SCROLL;
    }
    n.scroll_y = scroll_get(id);
}

fn scroll_persist_node(i: i64) {
    if i < 0 || i >= doc.nodes.len { return; }
    let n = doc.nodes[i];
    if n.kind != KIND_SCROLL { return; }
    let id = node_id(i);
    if id.len == 0 { return; }
    scroll_set(id, n.scroll_y);
}

fn scroll_persist_all() {
    for i in doc.nodes.len {
        scroll_persist_node(i);
    }
}

fn scroll_clamp_all() {
    for i in doc.nodes.len {
        scroll_clamp_node(i);
    }
}

fn scroll_clamp_node(i: i64) {
    if i < 0 || i >= doc.nodes.len { return; }
    var n .= doc.nodes[i];
    if n.kind != KIND_SCROLL { return; }
    if n.scroll_y < 0.0 { n.scroll_y = 0.0; }
    let inner = max(0.0, n.h - n.style.pad_t - n.style.pad_b);
    let max_scroll = max(0.0, n.content_h - inner);
    if n.scroll_y > max_scroll { n.scroll_y = max_scroll; }
}
