// Minimal CSS-like stylesheet for uidoc (.uiss).

namespace uidoc;

import std;
import os;

struct StyleRule {
    sel_at: i64 = 0,
    sel_len: i64 = 0, // ".class" or "#id" or "tag" (without :pseudo)
    pseudo: i64 = 0,   // PSEUDO_*
    style: Style = Style {},
}

root struct Sheet {
    bytes: u8[>..] = [],
    rules: StyleRule[>..] = [],
}

var sheet: Sheet;

fn sheet_clear() {
    sheet.bytes.clear();
    sheet.rules.clear();
}

fn sheet_push(text: const u8[:]) -> i64, i64 {
    let at = sheet.bytes.len;
    sheet.bytes.append(text);
    return at, text.len;
}

fn skip_ws(src: const u8[:], i: i64&) {
    while i < src.len {
        let c = src[i];
        if c == ' ' || c == '\t' || c == '\n' || c == '\r' { i += 1; continue; }
        // // line comment
        if c == '/' && i + 1 < src.len && src[i + 1] == '/' {
            i += 2;
            while i < src.len && src[i] != '\n' { i += 1; }
            continue;
        }
        // /* block comment */
        if c == '/' && i + 1 < src.len && src[i + 1] == '*' {
            i += 2;
            while i + 1 < src.len && !(src[i] == '*' && src[i + 1] == '/') { i += 1; }
            if i + 1 < src.len { i += 2; }
            continue;
        }
        break;
    }
}

fn parse_ident(src: const u8[:], i: i64&) -> u8[>..] {
    var out: u8[>..] = [];
    while i < src.len {
        let c = src[i];
        if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
            || c == '-' || c == '_' {
            out.push(c);
            i += 1;
            continue;
        }
        break;
    }
    out
}

fn parse_number(src: const u8[:], i: i64&) -> f32 {
    var sign: f32 = 1.0;
    if i < src.len && src[i] == '-' { sign = -1.0; i += 1; }
    var v: f32 = 0.0;
    while i < src.len && src[i] >= '0' && src[i] <= '9' {
        v = v * 10.0 + (src[i] - '0');
        i += 1;
    }
    if i < src.len && src[i] == '.' {
        i += 1;
        var place: f32 = 0.1;
        while i < src.len && src[i] >= '0' && src[i] <= '9' {
            v += (src[i] - '0') * place;
            place *= 0.1;
            i += 1;
        }
    }
    // skip units px/em
    while i < src.len && ((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z')) {
        i += 1;
    }
    v * sign
}

fn hex_digit(c: u8) -> u8 {
    if c >= '0' && c <= '9' { return c - '0'; }
    if c >= 'a' && c <= 'f' { return c - 'a' + 10; }
    if c >= 'A' && c <= 'F' { return c - 'A' + 10; }
    0
}

fn parse_color_token(src: const u8[:], i: i64&) -> Color {
    skip_ws(src, i);
    if i + 3 < src.len && src[i] == 'r' && src[i + 1] == 'g' && src[i + 2] == 'b' {
        i += 3;
        var a: u8 = 255;
        if i < src.len && src[i] == 'a' { i += 1; }
        skip_ws(src, i);
        if i < src.len && src[i] == '(' { i += 1; }
        skip_ws(src, i);
        let r = parse_number(src, i) as i64;
        skip_ws(src, i);
        if i < src.len && src[i] == ',' { i += 1; }
        skip_ws(src, i);
        let g = parse_number(src, i) as i64;
        skip_ws(src, i);
        if i < src.len && src[i] == ',' { i += 1; }
        skip_ws(src, i);
        let b = parse_number(src, i) as i64;
        skip_ws(src, i);
        if i < src.len && src[i] == ',' {
            i += 1;
            skip_ws(src, i);
            let af = parse_number(src, i);
            if af <= 1.0 { a = (af * 255.0) as i64 as u8; }
            else { a = af as i64 as u8; }
        }
        skip_ws(src, i);
        if i < src.len && src[i] == ')' { i += 1; }
        return rgba(r as u8, g as u8, b as u8, a);
    }
    if i < src.len && src[i] == '#' {
        i += 1;
        var hex: u8[>..] = [];
        while i < src.len {
            let c = src[i];
            if (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F') {
                hex.push(c); i += 1; continue;
            }
            break;
        }
        if hex.len >= 6 {
            let r = hex_digit(hex[0]) * 16 + hex_digit(hex[1]);
            let g = hex_digit(hex[2]) * 16 + hex_digit(hex[3]);
            let b = hex_digit(hex[4]) * 16 + hex_digit(hex[5]);
            var a: u8 = 255;
            if hex.len >= 8 { a = hex_digit(hex[6]) * 16 + hex_digit(hex[7]); }
            return rgba(r, g, b, a);
        }
    }
    rgb(200, 200, 200)
}

fn apply_decl(st: Style&, prop: const u8[:], src: const u8[:], i: i64&) {
    skip_ws(src, i);
    if prop == "flex-direction" || prop == "direction" {
        let v = parse_ident(src, i);
        if v == "row" { st.direction = FLEX_ROW; }
        else { st.direction = FLEX_COLUMN; }
        st.set_flags |= SF_DIR;
    } else if prop == "width" {
        st.width = parse_number(src, i);
        st.set_flags |= SF_WIDTH;
    } else if prop == "height" {
        st.height = parse_number(src, i);
        st.set_flags |= SF_HEIGHT;
    } else if prop == "min-width" {
        st.min_width = parse_number(src, i);
        st.set_flags |= SF_WIDTH | SF_GROW; // allow 0 (flex shrink past content)
    } else if prop == "min-height" {
        st.min_height = parse_number(src, i);
        st.set_flags |= SF_HEIGHT;
    } else if prop == "padding" {
        let v = parse_number(src, i);
        style_pad(st, v);
        st.set_flags |= SF_PAD;
    } else if prop == "padding-x" {
        let v = parse_number(src, i);
        st.pad_l = v; st.pad_r = v;
        st.set_flags |= SF_PAD;
    } else if prop == "padding-y" {
        let v = parse_number(src, i);
        st.pad_t = v; st.pad_b = v;
        st.set_flags |= SF_PAD;
    } else if prop == "margin" {
        let v = parse_number(src, i);
        style_margin(st, v);
        st.set_flags |= SF_MARGIN;
    } else if prop == "margin-left" {
        st.margin_l = parse_number(src, i);
        st.set_flags |= SF_MARGIN;
    } else if prop == "margin-top" {
        st.margin_t = parse_number(src, i);
        st.set_flags |= SF_MARGIN;
    } else if prop == "gap" {
        st.gap = parse_number(src, i);
        st.set_flags |= SF_GAP;
    } else if prop == "grow" || prop == "flex-grow" {
        st.grow = parse_number(src, i);
        st.set_flags |= SF_GROW;
    } else if prop == "shrink" || prop == "flex-shrink" {
        st.shrink = parse_number(src, i);
        st.set_flags |= SF_SHRINK;
    } else if prop == "font-size" {
        st.font_size = parse_number(src, i);
        st.set_flags |= SF_FONT;
    } else if prop == "border-radius" || prop == "radius" {
        st.radius = parse_number(src, i);
        st.set_flags |= SF_RADIUS;
    } else if prop == "background" || prop == "background-color" {
        st.background = parse_color_token(src, i);
        st.set_flags |= SF_BG;
    } else if prop == "background-gradient" || prop == "gradient" {
        // gradient: color1, color2
        st.background = parse_color_token(src, i);
        skip_ws(src, i);
        if i < src.len && src[i] == ',' { i += 1; }
        st.bg2 = parse_color_token(src, i);
        st.set_flags |= SF_BG | SF_GRADIENT;
    } else if prop == "color" {
        st.color = parse_color_token(src, i);
        st.set_flags |= SF_COLOR;
    } else if prop == "border-color" {
        st.border = parse_color_token(src, i);
        st.set_flags |= SF_BORDER;
    } else if prop == "border-width" {
        st.border_w = parse_number(src, i);
        st.set_flags |= SF_BORDER;
    } else if prop == "align-items" || prop == "align" {
        let v = parse_ident(src, i);
        if v == "center" { st.align = ALIGN_CENTER; }
        else if v == "end" || v == "flex-end" { st.align = ALIGN_END; }
        else if v == "stretch" { st.align = ALIGN_STRETCH; }
        else { st.align = ALIGN_START; }
        st.set_flags |= SF_ALIGN;
    } else if prop == "justify-content" || prop == "justify" {
        let v = parse_ident(src, i);
        if v == "center" { st.justify = JUSTIFY_CENTER; }
        else if v == "end" || v == "flex-end" { st.justify = JUSTIFY_END; }
        else if v == "space-between" { st.justify = JUSTIFY_BETWEEN; }
        else { st.justify = JUSTIFY_START; }
        st.set_flags |= SF_JUSTIFY;
    } else if prop == "box-shadow" || prop == "shadow" {
        // box-shadow: offset-x offset-y blur color
        st.shadow_x = parse_number(src, i);
        skip_ws(src, i);
        st.shadow_y = parse_number(src, i);
        skip_ws(src, i);
        st.shadow_blur = parse_number(src, i);
        skip_ws(src, i);
        st.shadow = parse_color_token(src, i);
        // Default alpha only when a real shadow is requested; 0/0/0 + a0 clears it.
        let no_offset = st.shadow_x == 0.0 && st.shadow_y == 0.0 && st.shadow_blur == 0.0;
        if st.shadow.a == 0 && !no_offset { st.shadow.a = 90; }
        st.set_flags |= SF_SHADOW;
    } else if prop == "transition" || prop == "transition-ms" {
        // transition: 0.2  (seconds)  or transition-ms: 200
        var v = parse_number(src, i);
        if prop == "transition-ms" { v = v / 1000.0; }
        // allow unit "ms" already skipped by parse_number letter skip — if user wrote 200ms, number is 200
        if v > 5.0 { v = v / 1000.0; } // treat large values as ms
        st.transition = v;
        st.set_flags |= SF_TRANSITION;
    } else if prop == "overflow" {
        let v = parse_ident(src, i);
        if v == "hidden" { st.overflow = OVERFLOW_HIDDEN; }
        else if v == "scroll" { st.overflow = OVERFLOW_SCROLL; }
        else { st.overflow = OVERFLOW_VISIBLE; }
        st.set_flags |= SF_OVERFLOW;
    } else if prop == "text-overflow" {
        let v = parse_ident(src, i);
        st.ellipsis = v == "ellipsis";
        st.set_flags |= SF_ELLIPSIS;
    } else if prop == "object-fit" {
        let v = parse_ident(src, i);
        if v == "contain" { st.object_fit = 1; }
        else if v == "cover" { st.object_fit = 2; }
        else { st.object_fit = 0; } // fill
        st.set_flags |= SF_OBJECT_FIT;
    } else {
        while i < src.len && src[i] != ';' && src[i] != '}' { i += 1; }
    }
}

fn push_rule_from_selector_text(raw: const u8[:], st: Style) {
    // One selector: optional ./#, ident, optional :pseudo
    var i: i64 = 0;
    skip_ws(raw, i);
    if i >= raw.len { return; }
    var sel: u8[>..] = [];
    if raw[i] == '.' || raw[i] == '#' {
        sel.push(raw[i]); i += 1;
    }
    sel.append(parse_ident(raw, i));
    var pseudo = PSEUDO_NONE;
    if i < raw.len && raw[i] == ':' {
        i += 1;
        let p = parse_ident(raw, i);
        if p == "hover" { pseudo = PSEUDO_HOVER; }
        else if p == "active" { pseudo = PSEUDO_ACTIVE; }
        else if p == "focus" { pseudo = PSEUDO_FOCUS; }
        else if p == "disabled" { pseudo = PSEUDO_DISABLED; }
    }
    if sel.len == 0 { return; }
    let at, len = sheet_push(sel);
    sheet.rules.push(StyleRule { sel_at: at, sel_len: len, pseudo: pseudo, style: st });
}

fn parse_stylesheet(src: const u8[:]) {
    sheet_clear();
    var i: i64 = 0;
    while i < src.len {
        skip_ws(src, i);
        if i >= src.len { break; }
        // Selector list before '{': `.a, check:hover, #x`
        let sel_start = i;
        while i < src.len && src[i] != '{' { i += 1; }
        if i >= src.len { break; }
        let sel_blob = src[sel_start..i];
        i += 1; // skip '{'
        var st = style_default();
        while i < src.len && src[i] != '}' {
            skip_ws(src, i);
            if i < src.len && src[i] == '}' { break; }
            let prop = parse_ident(src, i);
            skip_ws(src, i);
            if i < src.len && src[i] == ':' { i += 1; }
            apply_decl(st, prop, src, i);
            skip_ws(src, i);
            if i < src.len && src[i] == ';' { i += 1; }
        }
        if i < src.len && src[i] == '}' { i += 1; }
        // Split selectors on commas.
        var a: i64 = 0;
        while a <= sel_blob.len {
            var b = a;
            while b < sel_blob.len && sel_blob[b] != ',' { b += 1; }
            push_rule_from_selector_text(sel_blob[a..b], st);
            if b >= sel_blob.len { break; }
            a = b + 1;
        }
    }
}

fn load_stylesheet_file(path: const u8[:]) -> bool {
    var data: u8[>..] = [];
    if !read_file(path, data) {
        print("[uidoc] style load fail: ", path);
        return false;
    }
    parse_stylesheet(data);
    anim_clear(); // theme switch must not keep stale interpolated colors/slots
    print("[uidoc] styles ", path, " rules=", sheet.rules.len);
    sheet.rules.len > 0
}

fn rule_sel(r: StyleRule) -> const u8[:] {
    sheet.bytes[r.sel_at..r.sel_at + r.sel_len]
}

fn merge_style(dst: Style&, src: Style) {
    let f = src.set_flags;
    if (f & SF_BG) != 0 {
        dst.background = src.background;
        if (f & SF_GRADIENT) != 0 { dst.bg2 = src.bg2; dst.set_flags |= SF_GRADIENT; }
    }
    if (f & SF_COLOR) != 0 { dst.color = src.color; }
    if (f & SF_WIDTH) != 0 {
        if src.width >= 0.0 { dst.width = src.width; }
        dst.min_width = src.min_width;
    }
    if (f & SF_HEIGHT) != 0 {
        if src.height >= 0.0 { dst.height = src.height; }
        if src.min_height > 0.0 { dst.min_height = src.min_height; }
    }
    if (f & SF_PAD) != 0 {
        dst.pad_l = src.pad_l; dst.pad_t = src.pad_t;
        dst.pad_r = src.pad_r; dst.pad_b = src.pad_b;
    }
    if (f & SF_MARGIN) != 0 {
        dst.margin_l = src.margin_l; dst.margin_t = src.margin_t;
        dst.margin_r = src.margin_r; dst.margin_b = src.margin_b;
    }
    if (f & SF_GAP) != 0 { dst.gap = src.gap; }
    if (f & SF_GROW) != 0 { dst.grow = src.grow; }
    if (f & SF_SHRINK) != 0 { dst.shrink = src.shrink; }
    if (f & SF_FONT) != 0 { dst.font_size = src.font_size; }
    if (f & SF_RADIUS) != 0 { dst.radius = src.radius; }
    if (f & SF_BORDER) != 0 {
        dst.border = src.border;
        dst.border_w = src.border_w;
    }
    if (f & SF_DIR) != 0 { dst.direction = src.direction; }
    if (f & SF_ALIGN) != 0 { dst.align = src.align; }
    if (f & SF_JUSTIFY) != 0 { dst.justify = src.justify; }
    if (f & SF_SHADOW) != 0 {
        dst.shadow_x = src.shadow_x;
        dst.shadow_y = src.shadow_y;
        dst.shadow_blur = src.shadow_blur;
        dst.shadow = src.shadow;
    }
    if (f & SF_TRANSITION) != 0 { dst.transition = src.transition; }
    if (f & SF_OVERFLOW) != 0 { dst.overflow = src.overflow; }
    if (f & SF_ELLIPSIS) != 0 { dst.ellipsis = src.ellipsis; }
    if (f & SF_OBJECT_FIT) != 0 { dst.object_fit = src.object_fit; }
    dst.set_flags |= f;
}

fn class_attr_has(class_attr: const u8[:], name: const u8[:]) -> bool {
    if name.len == 0 || class_attr.len == 0 { return false; }
    var i: i64 = 0;
    while i < class_attr.len {
        while i < class_attr.len && (class_attr[i] == ' ' || class_attr[i] == '\t') { i += 1; }
        let start = i;
        while i < class_attr.len && class_attr[i] != ' ' && class_attr[i] != '\t' { i += 1; }
        if i > start && class_attr[start..i] == name { return true; }
    }
    false
}

fn rule_matches_base(sel: const u8[:], tag: const u8[:], id: const u8[:], class_name: const u8[:]) -> bool {
    if sel.len == 0 { return false; }
    if sel[0] == '.' && class_attr_has(class_name, sel[1..]) { return true; }
    if sel[0] == '#' && id.len > 0 && sel[1..] == id { return true; }
    if sel == tag { return true; }
    false
}

fn apply_sheet_to_node(i: i64, tag: const u8[:], id: const u8[:], class_name: const u8[:]) {
    if tag.len > 0 { set_tag(i, tag); }
    if class_name.len > 0 { set_class(i, class_name); }
    {
        var n .= doc.nodes[i];
        if class_name.len > 0
            || n.kind == KIND_BUTTON || n.kind == KIND_INPUT || n.kind == KIND_SCROLL {
            n.hoverable = true;
        }
    }
    var s .= doc.nodes[i].style;
    for r in sheet.rules.len {
        if sheet.rules[r].pseudo != PSEUDO_NONE { continue; }
        let sel = rule_sel(sheet.rules[r]);
        if rule_matches_base(sel, tag, id, class_name) {
            merge_style(s, sheet.rules[r].style);
        }
    }
}

fn node_pseudo_matches(i: i64, pseudo: i64) -> bool {
    if i < 0 || i >= doc.nodes.len { return false; }
    let n = doc.nodes[i];
    if n.disabled && pseudo != PSEUDO_DISABLED { return false; }
    if pseudo == PSEUDO_HOVER { return n.hovered; }
    if pseudo == PSEUDO_ACTIVE { return n.clicked || (n.hovered && doc.mouse_down); }
    if pseudo == PSEUDO_FOCUS {
        let id = node_id(i);
        return id.len > 0 && has_focus(id);
    }
    if pseudo == PSEUDO_DISABLED { return n.disabled; }
    false
}

fn apply_pseudo_styles() {
    for i in doc.nodes.len {
        let tag = node_tag(i);
        let id = node_id(i);
        let class_name = node_class(i);
        var s .= doc.nodes[i].style;
        for r in sheet.rules.len {
            let pseudo = sheet.rules[r].pseudo;
            if pseudo == PSEUDO_NONE { continue; }
            if !node_pseudo_matches(i, pseudo) { continue; }
            let sel = rule_sel(sheet.rules[r]);
            if rule_matches_base(sel, tag, id, class_name) {
                merge_style(s, sheet.rules[r].style);
            }
        }
    }
}
