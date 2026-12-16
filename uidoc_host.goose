// Host helpers: browser open, render quality presets, 2x supersample blit.

namespace uidoc;

import std;
import gfx;
import ui;

extern "shell32" {
    fn ShellExecuteA(hwnd: i64, op: const u8&, file: const u8&,
                     params: i64, dir: i64, show: i32) -> i64;
}

fn open_url(url: const u8[:]) {
    var op: u8[>..] = [];
    var file: u8[>..] = [];
    op.append("open");
    op.push(0);
    file.append(url);
    file.push(0);
    let r = ShellExecuteA(0, op[0], file[0], 0, 0, 1);
    print("[uidoc] open_url ", url, " result=", r);
}

fn suggested_ui_scale() -> f32 {
    var sc = gfx::display_scale();
    let dens = gfx::pixel_density();
    if dens > sc { sc = dens; }
    if sc < 1.0 { sc = 1.0; }
    if sc > 3.0 { sc = 3.0; }
    sc
}

fn default_convert_config(high_quality: bool) -> ui::ConvertConfig {
    var cfg = ui::ConvertConfig {};
    cfg.line_aa = high_quality;
    cfg.shape_aa = high_quality;
    let segs: i32 = if high_quality { 64 } else { 12 };
    cfg.circle_segment_count = segs;
    cfg.arc_segment_count = segs;
    cfg.curve_segment_count = segs;
    cfg
}

// --- 2x supersample blit (gallery / host) ------------------------------------

struct SsBlit {
    opened: i64 = 0,
    pipeline: gfx::Pipeline = gfx::Pipeline { 0 },
    sampler: gfx::Sampler = gfx::Sampler { 0 },
    vbo: gfx::Buffer = gfx::Buffer { 0 },
    target: gfx::Texture = gfx::Texture { 0 },
    tw: i64 = 0,
    th: i64 = 0,
}

var ss_blit = SsBlit {};

fn ss_ensure_pipeline() {
    if ss_blit.opened == gfx::open_count() && ss_blit.pipeline.id != 0 { return; }
    if ss_blit.pipeline.id != 0 { gfx::release(ss_blit.pipeline); }
    if ss_blit.sampler.id != 0 { gfx::release(ss_blit.sampler); }
    if ss_blit.vbo.id != 0 { gfx::release(ss_blit.vbo); }
    if ss_blit.target.id != 0 { gfx::release(ss_blit.target); ss_blit.target = gfx::Texture { 0 }; }
    let vs = embed_shader("vert", """
        layout(location = 0) in vec2 a_pos;
        layout(location = 1) in vec2 a_uv;
        layout(location = 0) out vec2 v_uv;
        void main() {
            v_uv = a_uv;
            gl_Position = vec4(a_pos, 0.0, 1.0);
        }
        """);
    let fs = embed_shader("frag", """
        layout(set = 2, binding = 0) uniform sampler2D tex;
        layout(location = 0) in vec2 v_uv;
        layout(location = 0) out vec4 result;
        void main() { result = texture(tex, v_uv); }
        """);
    ss_blit.pipeline = gfx::pipeline(vs, fs, gfx::PipelineDesc {
        blend: gfx::BLEND_ALPHA,
        primitive: gfx::TRIANGLE_STRIP,
    });
    ss_blit.sampler = gfx::sampler(gfx::LINEAR, gfx::CLAMP);
    // NDC fullscreen triangle strip: TL, TR, BL, BR (UI top-left UVs).
    let verts: f32[16] = [
        -1.0,  1.0, 0.0, 0.0,
         1.0,  1.0, 1.0, 0.0,
        -1.0, -1.0, 0.0, 1.0,
         1.0, -1.0, 1.0, 1.0,
    ];
    ss_blit.vbo = gfx::vertex_buffer(bytes_of(verts));
    ss_blit.opened = gfx::open_count();
    ss_blit.tw = 0;
    ss_blit.th = 0;
}

fn ss_ensure_target(w0: i64, h0: i64) -> gfx::Texture {
    ss_ensure_pipeline();
    var w = w0;
    var h = h0;
    if w < 2 { w = 2; }
    if h < 2 { h = 2; }
    if ss_blit.target.id != 0 && ss_blit.tw == w && ss_blit.th == h {
        return ss_blit.target;
    }
    if ss_blit.target.id != 0 { gfx::release(ss_blit.target); }
    ss_blit.target = gfx::render_target(w, h, gfx::RGBA8);
    ss_blit.tw = w;
    ss_blit.th = h;
    ss_blit.target
}

// Clear a hi-res target sized `screen * ui_scale` (Nuklear convert output).
fn ss_begin(clear: float4, ui_scale: f32) -> gfx::Texture {
    let px = gfx::screen_size();
    var s = ui_scale;
    if s < 1.0 { s = 1.0; }
    if s > 8.0 { s = 8.0; }
    let t = ss_ensure_target((px.x * s) as i64, (px.y * s) as i64);
    gfx::begin_pass(t, gfx::Texture { 0 }, clear);
    gfx::end_pass();
    t
}

fn blit_ss_to_screen(src: gfx::Texture, clear: float4) {
    ss_ensure_pipeline();
    if src.id == 0 || ss_blit.pipeline.id == 0 { return; }
    gfx::begin_pass(gfx::screen(), gfx::Texture { 0 }, clear);
    gfx::bind(ss_blit.pipeline);
    gfx::bind_vertex_buffer(ss_blit.vbo);
    gfx::bind_texture(gfx::FRAGMENT, 0, src, ss_blit.sampler);
    gfx::draw(4); // triangle strip needs TRIANGLE_STRIP primitive
    gfx::end_pass();
}
