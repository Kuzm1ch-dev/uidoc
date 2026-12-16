// Focused text fields: gfx EVENT_TEXT + Backspace/Enter + Ctrl+A.

namespace uidoc;

import std;
import gfx;

var focus_id: u8[>..] = [];
var caret_on = true;
var caret_t: f32 = 0.0;
var text_input_on = false;
var select_all = false;

fn focus_clear() {
    focus_id.clear();
    select_all = false;
    if text_input_on {
        gfx::text_input(false);
        text_input_on = false;
    }
}

fn focus_select(id: const u8[:]) {
    focus_set(id);
    select_all = true;
}

fn focus_set(id: const u8[:]) {
    focus_id.clear();
    focus_id.append(id);
    select_all = false;
    if !text_input_on {
        gfx::text_input(true);
        text_input_on = true;
    }
    if binds.debug { print("[uidoc] focus=", id); }
}

fn has_focus(id: const u8[:]) -> bool {
    focus_id.len > 0 && focus_id == id
}

fn focused_id() -> const u8[:] {
    if focus_id.len == 0 { return ""; }
    focus_id
}

fn any_text_focused() -> bool {
    focus_id.len > 0
}

fn text_select_all() -> bool { select_all }

fn utf8_append_codepoint(buf: u8[>..]&, cp: u32) {
    if cp < 0x80 {
        buf.push(cp as u8);
    } else if cp < 0x800 {
        buf.push((0xC0 | (cp >> 6)) as u8);
        buf.push((0x80 | (cp & 0x3F)) as u8);
    } else if cp < 0x10000 {
        buf.push((0xE0 | (cp >> 12)) as u8);
        buf.push((0x80 | ((cp >> 6) & 0x3F)) as u8);
        buf.push((0x80 | (cp & 0x3F)) as u8);
    }
}

fn utf8_pop_char(buf: u8[>..]&) {
    if buf.len == 0 { return; }
    var i = buf.len - 1;
    while i > 0 && (buf[i] & 0xC0) == 0x80 { i -= 1; }
    buf.resize(i);
}

fn is_ctrl_a(e: gfx::Event) -> bool {
    if e.kind != gfx::EVENT_KEY || !e.down { return false; }
    if (e.mods & gfx::MOD_CTRL) == 0 { return false; }
    e.keycode == 97 || e.keycode == 65 || e.keycode == 'a' || e.keycode == 'A'
}

// Apply typed text into a growable host buffer when this id is focused.
fn drive_text_field(id: const u8[:], buf: u8[>..]&, dt: f32) -> bool {
    caret_t += dt;
    if caret_t > 0.5 {
        caret_t = 0.0;
        caret_on = !caret_on;
    }
    if !has_focus(id) { return false; }
    var changed = false;
    let evs = gfx::events();
    for e in evs {
        if e.kind == gfx::EVENT_TEXT {
            if e.codepoint >= 32 && e.codepoint != 127 && e.codepoint < 0xD800 {
                if select_all {
                    buf.clear();
                    select_all = false;
                }
                utf8_append_codepoint(buf, e.codepoint);
                changed = true;
                caret_on = true;
                caret_t = 0.0;
            }
        } else if e.kind == gfx::EVENT_KEY && e.down {
            if is_ctrl_a(e) {
                select_all = true;
                caret_on = true;
                caret_t = 0.0;
            } else if e.keycode == 8 && !e.repeat {
                if select_all {
                    buf.clear();
                    select_all = false;
                } else {
                    utf8_pop_char(buf);
                }
                changed = true;
                caret_on = true;
            } else if e.keycode == 13 || e.keycode == 27 {
                focus_clear();
            }
        }
    }
    if gfx::key_down("Left Ctrl") || gfx::key_down("Right Ctrl") {
        if gfx::key_pressed("A") || gfx::key_pressed("a") {
            select_all = true;
            caret_on = true;
            caret_t = 0.0;
        }
    }
    if gfx::key_pressed("Backspace") {
        if select_all {
            buf.clear();
            select_all = false;
        } else {
            utf8_pop_char(buf);
        }
        changed = true;
        caret_on = true;
    }
    if gfx::key_pressed("Return") {
        focus_clear();
    }
    if gfx::key_pressed("Escape") {
        focus_clear();
    }
    changed
}

fn caret_visible() -> bool { caret_on && focus_id.len > 0 && !select_all }
