// Hot-reload tracked .uidoc / .uiss files when mtime changes.

namespace uidoc;

import std;
import os;

struct ReloadFile {
    path_at: i64 = 0,
    path_len: i64 = 0,
    kind: i64 = 0, // 0=style, 1=markup
    mtime: i64 = 0,
}

root struct ReloadCtl {
    bytes: u8[>..] = [],
    files: ReloadFile[>..] = [],
    dirty: bool = false,
}

var reload_ctl: ReloadCtl;

fn reload_path(f: ReloadFile) -> const u8[:] {
    reload_ctl.bytes[f.path_at..f.path_at + f.path_len]
}

fn reload_watch_style(path: const u8[:]) {
    reload_track(path, 0);
}

fn reload_watch_markup(path: const u8[:]) {
    reload_track(path, 1);
}

fn reload_track(path: const u8[:], kind: i64) {
    for i in reload_ctl.files.len {
        if reload_path(reload_ctl.files[i]) == path {
            reload_ctl.files[i].kind = kind;
            return;
        }
    }
    let at = reload_ctl.bytes.len;
    reload_ctl.bytes.append(path);
    var mt: i64 = 0;
    // Best-effort: goose os may expose file_mtime; fall back to 0.
    mt = file_mtime_or_zero(path);
    reload_ctl.files.push(ReloadFile {
        path_at: at, path_len: path.len, kind: kind, mtime: mt,
    });
}

fn file_mtime_or_zero(path: const u8[:]) -> i64 {
    // Prefer os::mtime if available; otherwise 0 (still allows forced reload).
    var data: u8[>..] = [];
    if !read_file(path, data) { return 0; }
    // Content hash as stand-in for mtime when OS mtime API is unavailable.
    var h: i64 = data.len * 2654435761;
    let n = if data.len < 64 { data.len } else { 64 };
    for i in n { h = h * 131 + data[i]; }
    if data.len > 64 {
        let base = data.len - 64;
        for i in 64 { h = h * 131 + data[base + i]; }
    }
    h
}

fn reload_if_changed() -> bool {
    var any = false;
    for i in reload_ctl.files.len {
        let path = reload_path(reload_ctl.files[i]);
        let mt = file_mtime_or_zero(path);
        if mt != 0 && mt != reload_ctl.files[i].mtime {
            reload_ctl.files[i].mtime = mt;
            if reload_ctl.files[i].kind == 0 {
                load_stylesheet_file(path);
            } else {
                load_markup_file(path);
            }
            any = true;
        }
    }
    reload_ctl.dirty = any;
    any
}

fn reload_force() {
    for i in reload_ctl.files.len {
        let path = reload_path(reload_ctl.files[i]);
        if reload_ctl.files[i].kind == 0 {
            load_stylesheet_file(path);
        } else {
            load_markup_file(path);
        }
        reload_ctl.files[i].mtime = file_mtime_or_zero(path);
    }
    reload_ctl.dirty = true;
}

fn load_stylesheet_file_watched(path: const u8[:]) -> bool {
    let ok = load_stylesheet_file(path);
    if ok { reload_watch_style(path); }
    ok
}

fn load_markup_file_watched(path: const u8[:]) -> bool {
    let ok = load_markup_file(path);
    if ok { reload_watch_markup(path); }
    ok
}
