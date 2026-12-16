// HTML-like markup for uidoc (.uidoc files).
//
//   <div id="hud" class="panel">
//     <label id="speed" class="gold" bind:text="speed"/>
//     <button id="play" on:click="play">Play</button>
//     <check id="mute" on:click="toggle_mute"/>
//   </div>
//
// Host: load_markup_file + load_stylesheet_file once; each frame
// bind_set_* then instantiate_markup into the current builder tree.

namespace uidoc;

import std;
import os;

struct MkAttr {
    key_at: i64 = 0,
    key_len: i64 = 0,
    val_at: i64 = 0,
    val_len: i64 = 0,
}

struct MkNode {
    tag_at: i64 = 0,
    tag_len: i64 = 0,
    text_at: i64 = 0,
    text_len: i64 = 0,
    attr_at: i64 = 0,
    attr_n: i64 = 0,
    child: i64 = -1,
    next: i64 = -1,
    parent: i64 = -1,
}

root struct Markup {
    bytes: u8[>..] = [],
    nodes: MkNode[>..] = [],
    attrs: MkAttr[>..] = [],
    root: i64 = -1,
    loaded: bool = false,
    path: u8[>..] = [],
}

var markup: Markup;

fn mk_clear() {
    markup.bytes.clear();
    markup.nodes.clear();
    markup.attrs.clear();
    markup.root = -1;
    markup.loaded = false;
}

fn mk_push(text: const u8[:]) -> i64, i64 {
    let at = markup.bytes.len;
    markup.bytes.append(text);
    return at, text.len;
}

fn mk_slice(at: i64, len: i64) -> const u8[:] {
    if len <= 0 { return ""; }
    markup.bytes[at..at + len]
}

fn mk_attr(n: MkNode, key: const u8[:]) -> const u8[:] {
    for i in n.attr_n {
        let a = markup.attrs[n.attr_at + i];
        if mk_slice(a.key_at, a.key_len) == key {
            return mk_slice(a.val_at, a.val_len);
        }
    }
    ""
}

fn mk_skip_ws(src: const u8[:], i: i64&) {
    while i < src.len {
        let c = src[i];
        if c == ' ' || c == '\t' || c == '\n' || c == '\r' { i += 1; continue; }
        if c == '<' && i + 3 < src.len && src[i + 1] == '!' && src[i + 2] == '-' && src[i + 3] == '-' {
            i += 4;
            while i + 2 < src.len && !(src[i] == '-' && src[i + 1] == '-' && src[i + 2] == '>') { i += 1; }
            if i + 2 < src.len { i += 3; }
            continue;
        }
        break;
    }
}

fn mk_parse_name(src: const u8[:], i: i64&) -> u8[>..] {
    var out: u8[>..] = [];
    while i < src.len {
        let c = src[i];
        if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
            || c == '-' || c == '_' || c == ':' {
            out.push(c); i += 1; continue;
        }
        break;
    }
    out
}

fn mk_parse_attr_val(src: const u8[:], i: i64&) -> u8[>..] {
    var out: u8[>..] = [];
    if i < src.len && (src[i] == '"' || src[i] == '\'') {
        let q = src[i]; i += 1;
        while i < src.len && src[i] != q { out.push(src[i]); i += 1; }
        if i < src.len { i += 1; }
        return out;
    }
    while i < src.len {
        let c = src[i];
        if c == ' ' || c == '\t' || c == '\n' || c == '/' || c == '>' { break; }
        out.push(c); i += 1;
    }
    out
}

fn mk_add_child(parent: i64, child: i64) {
    var c .= markup.nodes[child];
    c.parent = parent;
    if parent < 0 { return; }
    var p .= markup.nodes[parent];
    if p.child < 0 { p.child = child; return; }
    var t = p.child;
    while markup.nodes[t].next >= 0 { t = markup.nodes[t].next; }
    var last .= markup.nodes[t];
    last.next = child;
}

fn parse_markup(src: const u8[:]) -> bool {
    mk_clear();
    var stack: i64[>..] = [];
    var i: i64 = 0;
    while i < src.len {
        mk_skip_ws(src, i);
        if i >= src.len { break; }
        if src[i] != '<' {
            // text node
            let start = i;
            while i < src.len && src[i] != '<' { i += 1; }
            var text: u8[>..] = [];
            // trim
            var a = start;
            var b = i;
            while a < b && (src[a] == ' ' || src[a] == '\n' || src[a] == '\r' || src[a] == '\t') { a += 1; }
            while b > a && (src[b - 1] == ' ' || src[b - 1] == '\n' || src[b - 1] == '\r' || src[b - 1] == '\t') { b -= 1; }
            if b > a {
                text.append(src[a..b]);
                let tat, tlen = mk_push(text);
                let ni = markup.nodes.len;
                markup.nodes.push(MkNode { tag_at: 0, tag_len: 0, text_at: tat, text_len: tlen, .. });
                let parent = if stack.len > 0 { stack[stack.len - 1] } else { -1 };
                mk_add_child(parent, ni);
                if parent < 0 && markup.root < 0 { markup.root = ni; }
            }
            continue;
        }
        i += 1; // <
        mk_skip_ws(src, i);
        if i < src.len && src[i] == '/' {
            // closing tag
            i += 1;
            let _name = mk_parse_name(src, i);
            while i < src.len && src[i] != '>' { i += 1; }
            if i < src.len { i += 1; }
            if stack.len > 0 { stack.pop(); }
            continue;
        }
        let tag = mk_parse_name(src, i);
        let tag_at, tag_len = mk_push(tag);
        let attr_at = markup.attrs.len;
        var attr_n: i64 = 0;
        var self_close = false;
        while i < src.len {
            mk_skip_ws(src, i);
            if i >= src.len { break; }
            if src[i] == '/' {
                self_close = true; i += 1;
                mk_skip_ws(src, i);
                if i < src.len && src[i] == '>' { i += 1; }
                break;
            }
            if src[i] == '>' { i += 1; break; }
            let key = mk_parse_name(src, i);
            mk_skip_ws(src, i);
            var val: u8[>..] = [];
            if i < src.len && src[i] == '=' {
                i += 1;
                mk_skip_ws(src, i);
                val = mk_parse_attr_val(src, i);
            }
            let kat, klen = mk_push(key);
            let vat, vlen = mk_push(val);
            markup.attrs.push(MkAttr { key_at: kat, key_len: klen, val_at: vat, val_len: vlen });
            attr_n += 1;
        }
        let ni = markup.nodes.len;
        markup.nodes.push(MkNode {
            tag_at: tag_at, tag_len: tag_len,
            attr_at: attr_at, attr_n: attr_n, ..
        });
        let parent = if stack.len > 0 { stack[stack.len - 1] } else { -1 };
        mk_add_child(parent, ni);
        if parent < 0 && markup.root < 0 { markup.root = ni; }
        if !self_close && tag != "label" && tag != "button" && tag != "input"
            && tag != "check" && tag != "radio" && tag != "hr" && tag != "img"
            && tag != "link" && tag != "color" {
            // void-ish tags still allow children if not self-closed; push container tags
            if tag == "div" || tag == "row" || tag == "col" || tag == "scroll"
                || tag == "form" || tag == "select" || tag == "option" || tag == "list"
                || tag == "bar" || tag == "root" {
                stack.push(ni);
            } else {
                stack.push(ni);
            }
        } else if !self_close && (tag == "button" || tag == "label" || tag == "link"
            || tag == "option") {
            // may contain text until close — push
            stack.push(ni);
        }
    }
    markup.loaded = markup.root >= 0;
    markup.loaded
}

fn find_substr(hay: const u8[:], needle: const u8[:], from: i64) -> i64 {
    if needle.len == 0 || from >= hay.len { return -1; }
    let last = hay.len - needle.len;
    var i = from;
    while i <= last {
        var ok = true;
        for j in needle.len {
            if hay[i + j] != needle[j] { ok = false; break; }
        }
        if ok { return i; }
        i += 1;
    }
    -1
}

fn extract_attr_from_tag(tag: const u8[:], key: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    var pat: u8[>..] = [];
    pat.append(key);
    pat.append("=\"");
    let at = find_substr(tag, pat, 0);
    if at < 0 { return out; }
    var i = at + pat.len;
    while i < tag.len && tag[i] != '"' {
        out.push(tag[i]);
        i += 1;
    }
    out
}

fn rewrite_ids_with_prefix(src: const u8[:], prefix: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if prefix.len == 0 {
        out.append(src);
        return out;
    }
    var i: i64 = 0;
    let key: const u8[:] = "id=\"";
    while i < src.len {
        let at = find_substr(src, key, i);
        if at < 0 {
            out.append(src[i..]);
            break;
        }
        out.append(src[i..at + key.len]);
        out.append(prefix);
        i = at + key.len;
    }
    out
}

// Expand <include src="..." id-prefix="..."/> in source text before parse.
fn expand_include_tags(src: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    var i: i64 = 0;
    let open_tag: const u8[:] = "<include";
    while i < src.len {
        let at = find_substr(src, open_tag, i);
        if at < 0 {
            out.append(src[i..]);
            break;
        }
        out.append(src[i..at]);
        var end = find_substr(src, "/>", at);
        var close_len: i64 = 2;
        let alt = find_substr(src, "</include>", at);
        if end < 0 || (alt >= 0 && alt < end) {
            end = alt;
            close_len = 10;
        }
        if end < 0 {
            out.append(src[at..]);
            break;
        }
        let tag = src[at..end + close_len];
        let path = extract_attr_from_tag(tag, "src");
        let prefix = extract_attr_from_tag(tag, "id-prefix");
        if path.len > 0 {
            var frag: u8[>..] = [];
            if read_file(path, frag) {
                var body: u8[>..] = [];
                let r0 = find_substr(frag, "<root", 0);
                if r0 >= 0 {
                    let gt = find_substr(frag, ">", r0);
                    let r1 = find_substr(frag, "</root>", gt);
                    if gt >= 0 && r1 > gt {
                        body.append(frag[gt + 1..r1]);
                    } else {
                        body.append(frag);
                    }
                } else {
                    body.append(frag);
                }
                let rewritten = rewrite_ids_with_prefix(body, prefix);
                out.append(rewritten);
            } else {
                print("[uidoc] include missing: ", path);
            }
        }
        i = end + close_len;
    }
    out
}

fn load_markup_file(path: const u8[:]) -> bool {
    var data: u8[>..] = [];
    if !read_file(path, data) {
        debug_log(str("markup load fail: ", path));
        return false;
    }
    let expanded = expand_include_tags(data);
    let expanded2 = expand_include_tags(expanded);
    let ok = parse_markup(expanded2);
    markup.path.clear();
    markup.path.append(path);
    if binds.debug { print("[uidoc] loaded markup ", path, " nodes=", markup.nodes.len); }
    ok
}

fn load_markup_string(src: const u8[:]) -> bool {
    parse_markup(src)
}

fn tag_kind(tag: const u8[:]) -> i64 {
    if tag == "button" { return KIND_BUTTON; }
    if tag == "label" { return KIND_LABEL; }
    if tag == "link" { return KIND_BUTTON; }
    if tag == "input" { return KIND_INPUT; }
    if tag == "img" { return KIND_IMAGE; }
    if tag == "scroll" { return KIND_SCROLL; }
    if tag == "check" { return KIND_CHECK; }
    if tag == "radio" { return KIND_RADIO; }
    if tag == "color" { return KIND_BUTTON; }
    KIND_BOX
}

recursive fn instantiate_node(mi: i64) -> i64 {
    if mi < 0 || mi >= markup.nodes.len { return -1; }
    let mn = markup.nodes[mi];
    let tag = mk_slice(mn.tag_at, mn.tag_len);
    // Pure text node
    if tag.len == 0 && mn.text_len > 0 {
        let t = mk_slice(mn.text_at, mn.text_len);
        return label(t);
    }
    let id = mk_attr(mn, "id");
    let class_name = mk_attr(mn, "class");
    let bind_text = mk_attr(mn, "bind:text");
    let bind_width = mk_attr(mn, "bind:width");
    let bind_value = mk_attr(mn, "bind:value");
    let on_click = mk_attr(mn, "on:click");
    let text_attr = mk_attr(mn, "text");
    let src_attr = mk_attr(mn, "src");
    let disabled_attr = mk_attr(mn, "disabled");

    var ui_i: i64 = -1;
    var skip_children = false;
    if tag == "row" || tag == "tr" {
        ui_i = row();
        if tag == "tr" {
            var s .= doc.nodes[ui_i].style;
            s.align = ALIGN_STRETCH;
            s.gap = 4.0;
        }
    } else if tag == "col" || tag == "div" || tag == "form" || tag == "root" || tag == "list"
        || tag == "table" || tag == "td" {
        ui_i = column();
        if tag == "table" {
            var s .= doc.nodes[ui_i].style;
            s.direction = FLEX_COLUMN;
            s.gap = 2.0;
            s.align = ALIGN_STRETCH;
        }
        if tag == "td" {
            var s .= doc.nodes[ui_i].style;
            // Equal columns: basis 0 + grow shares row width evenly across rows.
            s.width = 0.0;
            s.grow = 1.0;
            s.min_width = 0.0;
            s.align = ALIGN_CENTER;
            s.justify = JUSTIFY_CENTER;
            s.set_flags |= SF_WIDTH | SF_GROW;
        }
    } else if tag == "scroll" {
        ui_i = scroll_box(if id.len > 0 { id } else { "scroll" });
    } else if tag == "check" || tag == "radio" {
        let bid = if id.len > 0 { id } else { if tag == "check" { "chk" } else { "rad" } };
        let kind = if tag == "check" { KIND_CHECK } else { KIND_RADIO };
        ui_i = alloc(kind);
        set_id(ui_i, bid);
        append_child(current(), ui_i);
        let on = bind_get_number(if bind_value.len > 0 { bind_value } else { id }) > 0.5;
        {
            var n .= doc.nodes[ui_i];
            n.hoverable = true;
            n.checked = on;
            var s .= n.style;
            s.width = 20.0;
            s.height = 20.0;
            s.radius = if tag == "check" { 5.0 } else { 10.0 };
            s.border_w = 1.5;
            s.border = rgb(120, 130, 150);
            s.background = rgb(50, 54, 64);
            s.color = rgb(255, 255, 255); // mark / radio-dot color
            s.set_flags |= SF_WIDTH | SF_HEIGHT | SF_RADIUS | SF_BORDER | SF_BG | SF_COLOR;
            style_pad(s, 0.0);
        }
    } else if tag == "button" || tag == "color" || tag == "option" {
        var caption: u8[>..] = [];
        if text_attr.len > 0 { caption.append(text_attr); }
        else if mn.text_len > 0 { caption.append(mk_slice(mn.text_at, mn.text_len)); }
        else if tag == "color" { caption.append(" "); }
        else { caption.append("Button"); }
        if bind_text.len > 0 {
            let t = bind_get_text(bind_text);
            if t.len > 0 { caption.clear(); caption.append(t); }
        }
        let bid = if id.len > 0 { id } else { "btn" };
        ui_i = button(bid, caption);
        if tag == "color" {
            var s .= doc.nodes[ui_i].style;
            s.background = rgb(220, 90, 70);
            s.width = 28.0;
            s.height = 22.0;
        }
        if tag == "option" {
            var s .= doc.nodes[ui_i].style;
            s.min_width = 0.0;
            // Width comes from popup ALIGN_STRETCH; don't grow height.
        }
    } else if tag == "link" {
        var caption: u8[>..] = [];
        if bind_text.len > 0 { caption.append(bind_get_text(bind_text)); }
        else if text_attr.len > 0 { caption.append(text_attr); }
        else if mn.text_len > 0 { caption.append(mk_slice(mn.text_at, mn.text_len)); }
        let bid = if id.len > 0 { id } else { "link" };
        ui_i = button(bid, caption);
        {
            var s .= doc.nodes[ui_i].style;
            s.background = transparent();
            s.border_w = 0.0;
            s.radius = 0.0;
            s.color = rgb(120, 170, 255);
            style_pad2(s, 4.0, 2.0);
        }
    } else if tag == "label" {
        var caption: u8[>..] = [];
        if bind_text.len > 0 { caption.append(bind_get_text(bind_text)); }
        else if text_attr.len > 0 { caption.append(text_attr); }
        else if mn.text_len > 0 { caption.append(mk_slice(mn.text_at, mn.text_len)); }
        ui_i = label(caption);
        if id.len > 0 { set_id(ui_i, id); }
    } else if tag == "input" {
        var caption: u8[>..] = [];
        if bind_text.len > 0 { caption.append(bind_get_text(bind_text)); }
        else if text_attr.len > 0 { caption.append(text_attr); }
        else { caption.append(""); }
        let bid = if id.len > 0 { id } else { "input" };
        ui_i = button(bid, caption);
        var s .= doc.nodes[ui_i].style;
        s.background = rgb(28, 30, 36);
        style_pad2(s, 8.0, 4.0);
        doc.nodes[ui_i].kind = KIND_INPUT;
    } else if tag == "img" {
        let tex = image_load(src_attr);
        let iw = 32.0;
        let ih = 32.0;
        if tex > 0 {
            ui_i = icon(tex, iw, ih);
        } else {
            var ph: u8[>..] = [];
            if is_svg(src_attr) { ph.append("[svg]"); }
            else { ph.append("[img]"); }
            ui_i = label(ph);
        }
        if id.len > 0 { set_id(ui_i, id); }
    } else if tag == "bar" {
        ui_i = row();
        {
            var s .= doc.nodes[ui_i].style;
            s.height = 12.0;
            s.grow = 1.0;
            s.min_width = 0.0;
            s.background = rgb(45, 48, 56);
            s.radius = 6.0;
        }
        var t = bind_get_number(if bind_value.len > 0 { bind_value } else { "bar" });
        if t < 0.0 { t = 0.0; }
        if t > 1.0 { t = 1.0; }
        let fill = row();
        {
            var s .= doc.nodes[fill].style;
            s.height = 12.0;
            s.grow = if t > 0.001 { t } else { 0.001 };
            s.min_width = 0.0;
            s.background = rgb(220, 85, 70);
            s.radius = 6.0;
        }
        pop();
        let spacer = row();
        {
            var s .= doc.nodes[spacer].style;
            s.height = 12.0;
            s.grow = if t < 0.999 { 1.0 - t } else { 0.001 };
            s.min_width = 0.0;
            s.background = transparent();
        }
        pop();
    } else if tag == "hr" {
        ui_i = hline();
    } else if tag == "select" {
        let bid = if id.len > 0 { id } else { "select" };
        {
            var caption: u8[>..] = [];
            let cur = select_get_label(bid);
            if cur.len > 0 { caption.append(cur); }
            else if bind_text.len > 0 { caption.append(bind_get_text(bind_text)); }
            else { caption.append("Select..."); }
            caption.append("  v");
            ui_i = button(bid, caption);
        }
        select_register_face(bid);
        {
            var s .= doc.nodes[ui_i].style;
            style_pad2(s, 10.0, 6.0);
            s.grow = 1.0;
            s.min_width = 0.0;
        }
        // Dropdown popup from previous-frame face rect
        if select_is_open(bid) {
            // Attach to document root so the menu paints above other columns.
            doc.stack.push(doc.root);
            let menu = column();
            set_id(menu, "__select_popup");
            let ph = 8.0 + count_markup_kids(mi) * 30.0;
            abs_at(menu, select_ctl.face_x, select_ctl.face_y + select_ctl.face_h + 2.0,
                   max(160.0, select_ctl.face_w), ph);
            {
                var s .= doc.nodes[menu].style;
                s.direction = FLEX_COLUMN;
                s.align = ALIGN_STRETCH; // options fill popup width
                s.gap = 2.0;
                s.pad_l = 4.0; s.pad_r = 4.0; s.pad_t = 4.0; s.pad_b = 4.0;
                s.radius = 8.0;
                s.border_w = 1.0;
                s.border = rgb(90, 100, 120);
                s.background = rgb(36, 40, 50);
                s.set_flags |= SF_BG | SF_RADIUS | SF_BORDER | SF_SHADOW | SF_ALIGN | SF_DIR;
                s.shadow_x = 0.0; s.shadow_y = 4.0; s.shadow_blur = 10.0;
                s.shadow = rgba(0, 0, 0, 100);
            }
            apply_sheet_to_node(menu, "div", "__select_popup", "select-popup");
            // Re-assert stretch after sheet (sheet may reset align).
            {
                var s .= doc.nodes[menu].style;
                s.align = ALIGN_STRETCH;
                s.direction = FLEX_COLUMN;
            }
            var c = mn.child;
            while c >= 0 {
                let ct = mk_slice(markup.nodes[c].tag_at, markup.nodes[c].tag_len);
                if ct == "option" || ct == "button" {
                    instantiate_node(c);
                }
                c = markup.nodes[c].next;
            }
            pop(); // menu
            pop(); // root
        }
        skip_children = true;
    } else {
        ui_i = column();
    }

    if ui_i < 0 { return -1; }
    if id.len > 0 && node_id(ui_i).len == 0 { set_id(ui_i, id); }
    if disabled_attr == "true" || disabled_attr == "1" || disabled_attr == "disabled" {
        var dn .= doc.nodes[ui_i];
        dn.disabled = true;
    }
    apply_sheet_to_node(ui_i, tag, id, class_name);
    scroll_restore_node(ui_i);
    if tag == "link" {
        var s .= doc.nodes[ui_i].style;
        s.background = transparent();
        s.border_w = 0.0;
        s.radius = 0.0;
        if (s.set_flags & SF_COLOR) == 0 { s.color = rgb(120, 170, 255); }
    }
    if bind_width.len > 0 && tag != "bar" {
        let w = bind_get_number(bind_width);
        var s .= doc.nodes[ui_i].style;
        s.width = w;
    }

    if on_click.len > 0 && id.len > 0 {
        register_click_action(id, on_click);
    }

    if !skip_children {
        var c = mn.child;
        while c >= 0 {
            instantiate_node(c);
            c = markup.nodes[c].next;
        }
    }

    if tag == "row" || tag == "tr" || tag == "col" || tag == "div" || tag == "form" || tag == "root"
        || tag == "list" || tag == "scroll" || tag == "bar" || tag == "table" || tag == "td" {
        pop();
    }
    ui_i
}

fn count_markup_kids(mi: i64) -> i64 {
    var n: i64 = 0;
    var c = markup.nodes[mi].child;
    while c >= 0 {
        n += 1;
        c = markup.nodes[c].next;
    }
    n
}

fn instantiate_markup() -> i64 {
    if !markup.loaded || markup.root < 0 { return -1; }
    binds.actions.clear();
    select_begin_frame();
    instantiate_node(markup.root)
}
