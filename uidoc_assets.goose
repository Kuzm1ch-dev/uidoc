// Image cache for <img src="..."> — png/bmp via gfx::load_texture.
// Simple SVG (rect/circle + fill) is software-rasterized into an RGBA8 texture.
// Paths are cwd-relative (same as load_markup_file / include).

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

fn hex_nibble(c: u8) -> i64 {
    if c >= '0' && c <= '9' { return c - '0'; }
    if c >= 'a' && c <= 'f' { return c - 'a' + 10; }
    if c >= 'A' && c <= 'F' { return c - 'A' + 10; }
    -1
}

fn parse_hex_color(s: const u8[:]) -> Color {
    if s.len >= 7 && s[0] == '#' {
        let r = hex_nibble(s[1]) * 16 + hex_nibble(s[2]);
        let g = hex_nibble(s[3]) * 16 + hex_nibble(s[4]);
        let b = hex_nibble(s[5]) * 16 + hex_nibble(s[6]);
        if r >= 0 && g >= 0 && b >= 0 {
            return rgb(r as u8, g as u8, b as u8);
        }
    }
    if s.len >= 4 && s[0] == '#' {
        let r = hex_nibble(s[1]);
        let g = hex_nibble(s[2]);
        let b = hex_nibble(s[3]);
        if r >= 0 && g >= 0 && b >= 0 {
            return rgb((r * 17) as u8, (g * 17) as u8, (b * 17) as u8);
        }
    }
    rgb(200, 200, 200)
}

fn svg_attr(tag: const u8[:], name: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    var needle: u8[>..] = [];
    needle.append(name);
    needle.append("=\"");
    var i: i64 = 0;
    while i + needle.len < tag.len {
        var ok = true;
        for j in needle.len {
            if tag[i + j] != needle[j] { ok = false; break; }
        }
        if ok {
            i += needle.len;
            while i < tag.len && tag[i] != '"' {
                out.push(tag[i]);
                i += 1;
            }
            return out;
        }
        i += 1;
    }
    out
}

fn svg_attr_f(tag: const u8[:], name: const u8[:], def: f32) -> f32 {
    let v = svg_attr(tag, name);
    if v.len == 0 { return def; }
    var i: i64 = 0;
    var sign: f32 = 1.0;
    if i < v.len && v[i] == '-' { sign = -1.0; i += 1; }
    var n: f32 = 0.0;
    var any = false;
    while i < v.len && v[i] >= '0' && v[i] <= '9' {
        any = true;
        n = n * 10.0 + (v[i] - '0');
        i += 1;
    }
    if i < v.len && v[i] == '.' {
        i += 1;
        var place: f32 = 0.1;
        while i < v.len && v[i] >= '0' && v[i] <= '9' {
            any = true;
            n += (v[i] - '0') * place;
            place *= 0.1;
            i += 1;
        }
    }
    if !any { return def; }
    n * sign
}

fn svg_put(px: u8[>..]&, w: i64, h: i64, x: i64, y: i64, c: Color) {
    if x < 0 || y < 0 || x >= w || y >= h { return; }
    let i = (y * w + x) * 4;
    // Source-over onto transparent / existing.
    let da = px[i + 3];
    if da == 0 {
        px[i] = c.r; px[i + 1] = c.g; px[i + 2] = c.b; px[i + 3] = c.a;
        return;
    }
    let sa = c.a;
    let inv = 255 - sa;
    px[i] = (c.r * sa + px[i] * inv) / 255;
    px[i + 1] = (c.g * sa + px[i + 1] * inv) / 255;
    px[i + 2] = (c.b * sa + px[i + 2] * inv) / 255;
    px[i + 3] = sa + (da * inv) / 255;
}

fn svg_fill_rect(px: u8[>..]&, w: i64, h: i64, x0: i64, y0: i64, rw: i64, rh: i64, rx: i64, c: Color) {
    let x1 = x0 + rw;
    let y1 = y0 + rh;
    var y = y0;
    while y < y1 {
        var x = x0;
        while x < x1 {
            var inside = true;
            if rx > 0 {
                let dx = if x < x0 + rx { x0 + rx - x } else if x >= x1 - rx { x - (x1 - rx - 1) } else { 0 };
                let dy = if y < y0 + rx { y0 + rx - y } else if y >= y1 - rx { y - (y1 - rx - 1) } else { 0 };
                if dx > 0 && dy > 0 && dx * dx + dy * dy > rx * rx { inside = false; }
            }
            if inside { svg_put(px, w, h, x, y, c); }
            x += 1;
        }
        y += 1;
    }
}

fn svg_fill_circle(px: u8[>..]&, w: i64, h: i64, cx: i64, cy: i64, r: i64, c: Color) {
    let r2 = r * r;
    var y = cy - r;
    while y <= cy + r {
        var x = cx - r;
        while x <= cx + r {
            let dx = x - cx;
            let dy = y - cy;
            if dx * dx + dy * dy <= r2 { svg_put(px, w, h, x, y, c); }
            x += 1;
        }
        y += 1;
    }
}

// Minimal SVG: <svg width height> with <rect> / <circle> and fill="#rrggbb".
fn image_load_svg(path: const u8[:]) -> i64 {
    var data: u8[>..] = [];
    if !read_file(path, data) {
        print("[uidoc] svg missing: ", path);
        return -1;
    }
    var w: i64 = 32;
    var h: i64 = 32;
    // Find <svg ...>
    var i: i64 = 0;
    while i < data.len {
        if data[i] == '<' {
            var j = i + 1;
            while j < data.len && data[j] != '>' && data[j] != ' ' { j += 1; }
            let name = data[i + 1..j];
            var end = j;
            while end < data.len && data[end] != '>' { end += 1; }
            if end >= data.len { break; }
            let tag = data[i..end + 1];
            if name == "svg" {
                let aw = svg_attr_f(tag, "width", 32.0);
                let ah = svg_attr_f(tag, "height", 32.0);
                w = aw as i64;
                h = ah as i64;
                if w < 1 { w = 32; }
                if h < 1 { h = 32; }
                if w > 256 { w = 256; }
                if h > 256 { h = 256; }
            }
            i = end + 1;
            continue;
        }
        i += 1;
    }
    var px: u8[>..] = [];
    for _ in w * h * 4 { px.push(0); }

    i = 0;
    while i < data.len {
        if data[i] == '<' {
            var j = i + 1;
            while j < data.len && data[j] != '>' && data[j] != ' ' && data[j] != '/' { j += 1; }
            let name = data[i + 1..j];
            var end = j;
            while end < data.len && data[end] != '>' { end += 1; }
            if end >= data.len { break; }
            let tag = data[i..end + 1];
            if name == "rect" {
                let x = svg_attr_f(tag, "x", 0.0) as i64;
                let y = svg_attr_f(tag, "y", 0.0) as i64;
                let rw = svg_attr_f(tag, "width", w) as i64;
                let rh = svg_attr_f(tag, "height", h) as i64;
                let rx = svg_attr_f(tag, "rx", 0.0) as i64;
                let fill = svg_attr(tag, "fill");
                let c = parse_hex_color(fill);
                svg_fill_rect(px, w, h, x, y, rw, rh, rx, c);
            } else if name == "circle" {
                let cx = svg_attr_f(tag, "cx", w / 2) as i64;
                let cy = svg_attr_f(tag, "cy", h / 2) as i64;
                let r = svg_attr_f(tag, "r", 4.0) as i64;
                let fill = svg_attr(tag, "fill");
                let c = parse_hex_color(fill);
                svg_fill_circle(px, w, h, cx, cy, r, c);
            }
            i = end + 1;
            continue;
        }
        i += 1;
    }

    let t = gfx::texture2d(w, h);
    if t.id == 0 {
        print("[uidoc] svg texture alloc fail: ", path);
        return -1;
    }
    if !gfx::update_texture(t, px) {
        print("[uidoc] svg upload fail: ", path);
        gfx::release(t);
        return -1;
    }
    t.id
}

fn image_load(path: const u8[:]) -> i64 {
    if path.len == 0 { return -1; }
    for i in images.entries.len {
        if cache_path(images.entries[i]) == path {
            return images.entries[i].tex;
        }
    }
    var tex_id: i64 = -1;
    if gfx::open_count() == 0 {
        // Auto-tests run without a window — skip GPU upload.
    } else if is_svg(path) {
        tex_id = image_load_svg(path);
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

// --- Soft AA widget marks (64x64 coverage masks) ------------------------------

var mark_check_tex: i64 = -1;
var mark_radio_tex: i64 = -1;
var mark_opened: i64 = 0;

fn dist_point_seg(px: f32, py: f32, ax: f32, ay: f32, bx: f32, by: f32) -> f32 {
    let abx = bx - ax;
    let aby = by - ay;
    let apx = px - ax;
    let apy = py - ay;
    let ab2 = abx * abx + aby * aby;
    var t = 0.0;
    if ab2 > 0.0001 { t = (apx * abx + apy * aby) / ab2; }
    if t < 0.0 { t = 0.0; }
    if t > 1.0 { t = 1.0; }
    let cx = ax + abx * t;
    let cy = ay + aby * t;
    let dx = px - cx;
    let dy = py - cy;
    sqrt(dx * dx + dy * dy) as f32
}

fn coverage_edge(d: f32, half_w: f32) -> f32 {
    // 1 inside stroke, 0 outside, smooth ~1px AA fringe.
    let a = half_w + 0.75 - d;
    if a <= 0.0 { return 0.0; }
    if a >= 1.5 { return 1.0; }
    a / 1.5
}

fn upload_rgba_tex(px: const u8[:], w: i64, h: i64) -> i64 {
    if gfx::open_count() == 0 { return -1; }
    let t = gfx::texture2d(w, h);
    if t.id == 0 { return -1; }
    if !gfx::update_texture(t, px) {
        gfx::release(t);
        return -1;
    }
    t.id
}

fn bake_check_mark() -> i64 {
    let w = 64;
    let h = 64;
    var px: u8[>..] = [];
    for _ in w * h * 4 { px.push(0); }
    // Check stroke in normalized 64px space.
    let ax = 14.0; let ay = 32.0;
    let bx = 26.0; let by = 44.0;
    let cx = 50.0; let cy = 18.0;
    let half = 3.2;
    var y: i64 = 0;
    while y < h {
        var x: i64 = 0;
        while x < w {
            let fx = x + 0.5;
            let fy = y + 0.5;
            let d1 = dist_point_seg(fx, fy, ax, ay, bx, by);
            let d2 = dist_point_seg(fx, fy, bx, by, cx, cy);
            let d = if d1 < d2 { d1 } else { d2 };
            let a = coverage_edge(d, half);
            if a > 0.01 {
                let ai = clamp_u8((a * 255.0) as i64);
                let i = (y * w + x) * 4;
                px[i] = 255; px[i + 1] = 255; px[i + 2] = 255; px[i + 3] = ai;
            }
            x += 1;
        }
        y += 1;
    }
    upload_rgba_tex(px, w, h)
}

fn bake_radio_dot() -> i64 {
    let w = 64;
    let h = 64;
    var px: u8[>..] = [];
    for _ in w * h * 4 { px.push(0); }
    let cx = 32.0;
    let cy = 32.0;
    let r = 14.0;
    var y: i64 = 0;
    while y < h {
        var x: i64 = 0;
        while x < w {
            let fx = x + 0.5;
            let fy = y + 0.5;
            let dx = fx - cx;
            let dy = fy - cy;
            let d = sqrt(dx * dx + dy * dy) as f32;
            let fill = r + 0.75 - d;
            var cov = 0.0;
            if fill >= 1.5 { cov = 1.0; }
            else if fill > 0.0 { cov = fill / 1.5; }
            if cov > 0.01 {
                let ai = clamp_u8((cov * 255.0) as i64);
                let i = (y * w + x) * 4;
                px[i] = 255; px[i + 1] = 255; px[i + 2] = 255; px[i + 3] = ai;
            }
            x += 1;
        }
        y += 1;
    }
    upload_rgba_tex(px, w, h)
}

fn ensure_widget_marks() {
    if mark_opened == gfx::open_count() && mark_check_tex > 0 && mark_radio_tex > 0 { return; }
    mark_opened = gfx::open_count();
    mark_check_tex = bake_check_mark();
    mark_radio_tex = bake_radio_dot();
}

fn mark_check_id() -> i64 {
    ensure_widget_marks();
    mark_check_tex
}

fn mark_radio_id() -> i64 {
    ensure_widget_marks();
    mark_radio_tex
}
