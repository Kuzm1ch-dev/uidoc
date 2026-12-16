// Image cache for <img src="..."> — png/jpeg via gfx::load_texture.
// SVG is not decoded by goose gfx; those paths resolve to -1 (placeholder).

namespace uidoc;

import std;
import gfx;

struct ImgEntry {
    path_at: i64 = 0,
    path_len: i64 = 0,
    tex: i64 = -1, // gfx texture id, or -1 if missing
}

root struct ImgCache {
    bytes: u8[>..] = [],
    entries: ImgEntry[>..] = [],
}

var images: ImgCache;

fn ends_with_ci(path: const u8[:], ext: const u8[:]) -> bool {
    if path.len < ext.len { return false; }
    let a = path[path.len - ext.len..];
    for i in ext.len {
        var ca = a[i];
        var cb = ext[i];
        if ca >= 'A' && ca <= 'Z' { ca = ca + 32; }
        if cb >= 'A' && cb <= 'Z' { cb = cb + 32; }
        if ca != cb { return false; }
    }
    true
}

fn is_svg(path: const u8[:]) -> bool {
    ends_with_ci(path, ".svg")
}

fn cache_path(e: ImgEntry) -> const u8[:] {
    images.bytes[e.path_at..e.path_at + e.path_len]
}

fn image_load(path: const u8[:]) -> i64 {
    if path.len == 0 { return -1; }
    for i in images.entries.len {
        if cache_path(images.entries[i]) == path {
            return images.entries[i].tex;
        }
    }
    var tex_id: i64 = -1;
    if is_svg(path) {
        print("[uidoc] svg not supported by gfx loader: ", path);
    } else if gfx::open_count() == 0 {
        // Auto-tests run without a window — skip GPU upload.
    } else {
        let t = gfx::load_texture(path, 0);
        if t.id != 0 { tex_id = t.id; }
        else { print("[uidoc] image load fail: ", path); }
    }
    let at = images.bytes.len;
    images.bytes.append(path);
    images.entries.push(ImgEntry { path_at: at, path_len: path.len, tex: tex_id });
    tex_id
}

fn image_ok(tex_id: i64) -> bool { tex_id > 0 }
