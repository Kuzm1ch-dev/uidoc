// Modal / overlay layer with simple focus trap.

namespace uidoc;

import std;

root struct ModalCtl {
    open: bool = false,
    title: u8[>..] = [],
    // Absolute rect for the modal card
    x: f32 = 0.0,
    y: f32 = 0.0,
    w: f32 = 280.0,
    h: f32 = 180.0,
    // Dim background clicks close when true
    close_on_dim: bool = true,
}

var modal_ctl: ModalCtl;

fn modal_is_open() -> bool {
    modal_ctl.open
}

fn modal_open(title: const u8[:], w: f32, h: f32) {
    modal_ctl.open = true;
    modal_ctl.title.clear();
    modal_ctl.title.append(title);
    modal_ctl.w = w;
    modal_ctl.h = h;
}

fn modal_close() {
    modal_ctl.open = false;
    modal_ctl.title.clear();
}

fn modal_push(screen_w: f32, screen_h: f32) -> i64 {
    if !modal_ctl.open { return -1; }
    modal_ctl.x = (screen_w - modal_ctl.w) * 0.5;
    modal_ctl.y = (screen_h - modal_ctl.h) * 0.5;

    // Fullscreen dim (button so it receives clicks)
    let dim = button_box("modal.__dim");
    abs_at(dim, 0.0, 0.0, screen_w, screen_h);
    {
        var s .= doc.nodes[dim].style;
        s.background = rgba(0, 0, 0, 140);
        s.radius = 0.0;
        s.set_flags |= SF_BG | SF_RADIUS;
    }
    doc.nodes[dim].hoverable = true;

    let card = column();
    set_id(card, "modal.__card");
    abs_at(card, modal_ctl.x, modal_ctl.y, modal_ctl.w, modal_ctl.h);
    {
        var s .= doc.nodes[card].style;
        s.background = rgb(36, 38, 48);
        s.radius = 12.0;
        s.border_w = 1.0;
        s.border = rgb(90, 100, 130);
        s.pad_l = 12.0; s.pad_r = 12.0; s.pad_t = 12.0; s.pad_b = 12.0;
        s.gap = 8.0;
        s.set_flags |= SF_BG | SF_RADIUS | SF_BORDER | SF_PAD | SF_GAP;
    }
    if modal_ctl.title.len > 0 {
        label(modal_ctl.title);
    }
    card
}

fn modal_handle_dim_click() {
    if !modal_ctl.open || !modal_ctl.close_on_dim { return; }
    if was_clicked("modal.__dim") {
        modal_close();
    }
}
