// The player's window: input, picture and the loop. gander.goose and
// orange_juice.goose are the programs around it.
import std;
import os;
import math;
import gfx from "aardappel/goose_gfx@v5";
import audio;
import swf;
import image;
import raster;
import strings;
import vm;
import display;
import draw;
import edit;
import natives;
import classes;
import sound;
import device;
import loader;
import dialog;

extern fn zone() -> f64 = "gander_zone";
extern fn open_link(url: const u8[:]) = "gander_open_link";
extern fn drops() = "gander_drops";
extern fn hover() -> bool = "gander_hover";
extern fn dropped(out: u8[:]) -> i64 = "gander_dropped";
extern fn dark() -> bool = "gander_dark";
extern fn polish() -> bool = "gander_polish";
extern fn window_size(w: i64, h: i64) = "gander_size";
extern fn window_icon(px: const u32[:], w: i64, h: i64) = "gander_icon";
extern fn again(args: const u8[:]) = "gander_again";
extern fn dialog_open(save: i64, many: i64, name: const u8[:], filters: const u8[:]) = "gander_dialog_open";
extern fn dialog_poll(out: u8[:]) -> i64 = "gander_dialog_poll";

// ---- keys -----------------------------------------------------------------------

// Key names, each with the code scripts know it by.
const KEYS = "Backspace=8 Tab=9 Return=13 Keypad_Enter=13 Left_Shift=16 Right_Shift=16 Left_Ctrl=17 Right_Ctrl=17 Left_Alt=18 Right_Alt=18 Pause=19 CapsLock=20 Escape=27 Space=32 PageUp=33 PageDown=34 End=35 Home=36 Left=37 Up=38 Right=39 Down=40 Insert=45 Delete=46 Keypad_*=106 Keypad_+=107 Keypad_-=109 Keypad_.=110 Keypad_/=111 Numlock=144 ScrollLock=145 ;=186 ,=188 -=189 .=190 /=191 `=192 [=219 \\=220 ]=221 '=222";
var codes: i32[512] = [0; 512];                // by scancode
fn name_key(name: const u8[:], code: i64) { let s = gfx::scancode(name); if s > 0 && s < 512 { codes[s] = code as! i32; } }
fn init_keys() {
    each_split(KEYS, ' ') {
        let q = rfind(it, "=");
        var n: u8[>..] = [];
        for c in it[..q] { n.push(if c == '_' { ' ' } else { c }); }
        let v, ok = parse_int(it[q + 1..]);
        name_key(n, v);
    };
    name_key("=", 187);
    for i in 26 { name_key([('A' + i) as! u8], 65 + i); }
    for i in 10 { name_key([('0' + i) as! u8], 48 + i); name_key(str("Keypad ", i), 96 + i); }
    for i in 12 { name_key(str("F", i + 1), 112 + i); }
}
const SHIFTED = "!@#$%^&*()";
fn char_of_key(e: gfx::Event, code: i64) -> i64 {   // what the key types, for Key.getAscii
    let shift = e.mods & gfx::MOD_SHIFT != 0;
    if code >= 65 && code <= 90 { return if shift { code } else { code + 32 }; }
    if code >= 48 && code <= 57 { return if shift { SHIFTED[(code - 39) % 10] } else { code }; }
    if code >= 96 && code <= 105 { return code - 48; }
    match code { 8, 9, 13, 27, 32 => { return code; }, 46 => { return 127; }, 106, 107, 109, 110, 111 => { return code - 64; }, _ => {}, }
    if e.keycode >= 32 && e.keycode < 127 { return e.keycode; }
    0
}

// ---- the picture --------------------------------------------------------------------

var tex = gfx::Texture { 0 };
var bars: u32 = 0xFF000000;                    // around a picture scaled to fit
var dirty = true;                              // something may look different
var tex_w = 0; var tex_h = 0;
var view = Mat {};                             // stage twips to window pixels
fn fit_view(w: i64, h: i64) {
    let sw = stage_w / 20.0; let sh = stage_h / 20.0;
    var kx = w / sw; var ky = h / sh;
    match scale_mode {
        0 => { kx = min(kx, ky); ky = kx; },
        2 => { kx = max(kx, ky); ky = kx; },
        3 => { kx = gfx::pixel_density() as f64; ky = kx; },
        _ => {},
    }
    var x = (w - sw * kx) / 2.0; var y = (h - sh * ky) / 2.0;
    for c in stage_align { if c == 'L' { x = 0.0; } else if c == 'R' { x = w - sw * kx; } else if c == 'T' { y = 0.0; } else if c == 'B' { y = h - sh * ky; } }
    if scale_mode == 0 { x = floor(x); y = floor(y); }
    let o = movies[main_movie].size;
    view = Mat { a: kx / 20.0, d: ky / 20.0, tx: x - o.x0 * kx / 20.0, ty: y - o.y0 * ky / 20.0 };
}
fn resize_view() {
    let size = gfx::screen_size();
    let d = max(0.5, gfx::pixel_density() as f64);
    let w = size.x / d; let h = size.y / d;
    if w != view_w || h != view_h { view_w = w; view_h = h; if scale_mode == 3 { stage_resized = true; } }
}
fn paint_window(pipe: gfx::Pipeline, sampler: gfx::Sampler) {
    let size = gfx::screen_size();
    let w = size.x as i64; let h = size.y as i64;
    if w < 1 || h < 1 { return; }
    if dirty || tex_w != w || tex_h != h {
    dirty = false;
    fit_view(w, h);
    fb_top = 0;
    let s = push_surf(w, h);
    render_stage(s, view);
    // Outside the stage the window shows bars when the picture is scaled to fit.
    if scale_mode == 0 {
        let o = movies[main_movie].size;
        let x0 = clamp(floor(px(view, o.x0, o.y0) + 0.5) as i64, 0, w); let x1 = clamp(floor(px(view, o.x0 + stage_w, o.y0) + 0.5) as i64, 0, w);
        let y0 = clamp(floor(py(view, o.x0, o.y0) + 0.5) as i64, 0, h); let y1 = clamp(floor(py(view, o.x0, o.y0 + stage_h) + 0.5) as i64, 0, h);
        for y in h { let row = s.off + y * w; if y < y0 || y >= y1 { for x in w { fb[row + x] = bars; } } else { for x in x0 { fb[row + x] = bars; } for x in x1..w { fb[row + x] = bars; } } }
    }
    if tex.id == 0 || tex_w != w || tex_h != h {
        if tex.id != 0 { gfx::release(tex); }
        tex = gfx::texture2d(w, h, gfx::BGRA8, gfx::SAMPLED);
        tex_w = w; tex_h = h;
    }
    gfx::update_texture(tex, bytes_of(fb[s.off..s.off + w * h]));
    }
    if gfx::begin_pass(gfx::screen(), gfx::Texture { 0 }, float4 { 0.0, 0.0, 0.0, 1.0 }) {
        gfx::bind(pipe);
        gfx::bind_texture(gfx::FRAGMENT, 0, tex, sampler);
        gfx::draw(3);
        gfx::end_pass();
    }
}

// ---- input --------------------------------------------------------------------------------

fn move_mouse(x: f32, y: f32) { let m, ok = invert(view); if ok { mouse_to(trunc(px(m, x, y)), trunc(py(m, x, y))); } }
fn tell_full() { if as3_on { tell_fullscreen(); } else { broadcast(stage_obj, "onFullScreen", boo(fullscreen_on), un(), 1); } }
fn typing() -> bool { focus >= 0 && dos[focus].kind == C_EDIT }
fn wants_open(e: gfx::Event) -> bool { let c = if e.scancode > 0 && e.scancode < 512 { codes[e.scancode] as i64 } else { 0 }; c == 13 || c == 32 || c == 'O' && e.mods & (gfx::MOD_CTRL | gfx::MOD_GUI) != 0 }
fn wants_quit(e: gfx::Event) -> bool { let c = if e.scancode > 0 && e.scancode < 512 { codes[e.scancode] as i64 } else { 0 }; c == 27 || c == 'Q' && e.mods & (gfx::MOD_CTRL | gfx::MOD_GUI) != 0 }
fn on_key(e: gfx::Event) {
    let code = if e.scancode > 0 && e.scancode < 512 { codes[e.scancode] as i64 } else { 0 };
    let ch = char_of_key(e, code);
    let ctrl = e.mods & (gfx::MOD_CTRL | gfx::MOD_GUI) != 0;
    if e.down && (code == 122 || ctrl && code == 'F') { if !e.repeat { fullscreen_on = !gfx::fullscreen(); gfx::set_fullscreen(fullscreen_on); tell_full(); } return; }
    if e.down && ctrl && code == 'Q' { gfx::quit(); return; }
    if e.down && code == 27 && gfx::fullscreen() { fullscreen_on = false; gfx::set_fullscreen(false); tell_full(); return; }
    if e.down && ctrl && typing() {
        let name = match code { 'A' => "SelectAll", 'C' => "Copy", 'X' => "Cut", 'V' => "Paste", _ => "" };
        if name.len > 0 {
            if code == 'V' { clip_text.clear(); let c = gfx::clipboard(); for q in c { if q != '\r' { clip_text.push(if q == '\n' { '\r' } else { q }); } } }
            text_control(name);
            return;
        }
    }
    if e.down { key_down(code, ch); } else { key_up(code, ch); }
}
fn take_input() {
    let evs = gfx::events();
    if evs.len > 0 { dirty = true; }
    for e in evs {
        match e.kind {
            1 => { on_key(e); },
            2 => { if e.codepoint >= 32 && e.codepoint != 127 && typing() { var t: u8[>..] = []; push_utf8(t, e.codepoint); text_typed(t); } },
            3 => { move_mouse(e.x, e.y); },
            4 => { move_mouse(e.x, e.y); if e.button == gfx::MOUSE_LEFT { if e.down { mouse_down(); } else { mouse_up(); } } else if as3_on { mouse_other2(if e.button == gfx::MOUSE_MIDDLE { 1 } else { 0 }, e.down); } },
            5 => { let n = if e.y > 0.0 { max(1, e.y as i64) } else if e.y < 0.0 { min(-1, e.y as i64) } else { 0 }; if n != 0 { mouse_scroll(n * 3); } },
            7 => { for k in 256 { if keys_down[k] { key_up(k, 0); } } },
            _ => {},
        }
        if halted { halted = false; }
    }
}
var cursor_now = -1;
fn show_cursor() {
    gfx::set_cursor_visible(cursor_on);
    var c = gfx::CURSOR_DEFAULT as i64;
    if as3_on { let k = cursor_kind(); if k == 1 { c = gfx::CURSOR_POINTER; } else if k == 2 { c = gfx::CURSOR_TEXT; } }
    else if over >= 0 && !dos[over].removed {
        if dos[over].kind == C_EDIT { c = if link_under(over, mouse_x, mouse_y) >= 0 { gfx::CURSOR_POINTER } else { gfx::CURSOR_TEXT }; }
        else if is_enabled(over) { let v = get(dos[over].obj, at("useHandCursor")); if v.t == UND || to_bool(v) { c = gfx::CURSOR_POINTER; } }
    }
    if c != cursor_now { cursor_now = c; gfx::set_cursor(c); }
}
fn after_scripts() {
    if out_text.len > 0 { write_stdout(out_text); out_text.clear(); }
    if clip_dirty { clip_dirty = false; gfx::set_clipboard(clip_text); }
    if open_url >= 0 {
        // Only web links leave the player; a movie has no say over local files.
        let u = txt(open_url);
        if starts_with(u, "http://") || starts_with(u, "https://") || starts_with(u, "mailto:") { open_link(u); } else { warn(str("link not opened: ", u)); }
        open_url = -1;
    }
    if fullscreen_on != gfx::fullscreen() && gfx::frame_count() % 30 == 0 { gfx::set_fullscreen(fullscreen_on); }
}

// The file dialog a movie asked for. The movie plays on while it is open.
var dlg_paths: u8[>..] = [];
fn run_dialog() {
    if dlg_state == 1 { dlg_state = 2; dialog_open(if dlg_save { 1 } else { 0 }, if dlg_many { 1 } else { 0 }, dlg_name, dlg_filters); }
    if dlg_state != 2 { return; }
    if dlg_paths.len == 0 { dlg_paths.resize(65536, 0); }
    let n = dialog_poll(dlg_paths);
    if n < 0 { return; }
    dialog_answer(dlg_paths[..n]);
    dirty = true;
}

// ---- the programs' common part --------------------------------------------------------

var opt_file: u8[>..] = []; var opt_vars: u8[>..] = []; var opt_shot: u8[>..] = [];
var opt_theme = 0;                             // 1 light, 2 dark; Orange Juice only
var opt_args: u8[>..] = [];                    // the options another movie should get too, one a line
var opt_flags = gfx::WINDOW_RESIZABLE as i64; var opt_scale = 1.0; var opt_mute = false; var opt_keep = true; var opt_frames = -1;
fn read_options(name: const u8[:], usage: const u8[:]) {
    tz_minutes = zone();
    {
        let a = args();
        var i = 1;
        while i < a.len {
            let k = a[i];
            let from = i;
            let v: const u8[:] = if i + 1 < a.len { a[i + 1] } else { "" };
            if k == "--fullscreen" { opt_flags |= gfx::WINDOW_FULLSCREEN; fullscreen_on = true; }
            else if k == "--scale" { let n, ok = parse_flt(v); if ok && n > 0.0 { opt_scale = n; } i++; }
            else if k == "--vars" { opt_vars.append(v); i++; }
            else if k == "--save" { so_dir.append(v); i++; }
            else if k == "--no-save" { opt_keep = false; }
            else if k == "--mute" { opt_mute = true; }
            else if k == "--zone" { let n, ok = parse_flt(v); if ok { tz_minutes = n; } i++; }
            else if k == "--frames" { let n, ok = parse_int(v); if ok { opt_frames = n; } i++; }     // for tests: stop after n pictures
            else if k == "--shot" { opt_shot.append(v); i++; }                                       // and save the last
            else if k == "--theme" { opt_theme = if v == "light" { 1 } else if v == "dark" { 2 } else { 0 }; i++; }
            else if k == "-v" { show_warnings = true; }
            else if k == "-h" || k == "--help" { print(trim(usage)); exit(0); }
            else if starts_with(k, "-") { write_stderr(str(name, ": unknown option ", k, "\n")); exit(2); }
            else { opt_file.clear(); opt_file.append(k); i++; continue; }
            i++;
            if k != "--vars" && k != "--shot" && k != "--frames" { for j in from..min(i, a.len) { opt_args.append(a[j]); opt_args.push('\n'); } }
        }
    }
}
fn after_slash(p: const u8[:]) -> i64 { var n = p.len; while n > 0 && p[n - 1] != '/' && p[n - 1] != '\\' { n--; } n }
// Where the movie finds its files and keeps its data.
fn set_places(file: const u8[:]) {
    movie_dir.clear();
    movie_dir.append(file[..after_slash(file)]);
    if opt_keep && so_dir.len == 0 { var h: u8[>..] = []; if home_dir(h) { h.append("/.gander"); so_dir.append(h); } }
    if !opt_keep { so_dir.clear(); }
}
fn movie_w() -> i64 { clamp(ceil(stage_w / 20.0 * opt_scale) as i64, 64, 4096) }
fn movie_h() -> i64 { clamp(ceil(stage_h / 20.0 * opt_scale) as i64, 64, 4096) }
fn open_sound() { if !opt_mute { dev_ok = audio::open(); if !dev_ok { warn(str("no sound: ", audio::error())); } } }

const COVER = embed_shader("vert", """
        layout(location = 0) out vec2 uv;
        void main() {
            uv = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
            gl_Position = vec4(uv * vec2(2.0, -2.0) + vec2(-1.0, 1.0), 0.0, 1.0);
        }
        """);
const PICTURE = embed_shader("frag", """
        layout(location = 0) in vec2 uv;
        layout(location = 0) out vec4 result;
        layout(set = 2, binding = 0) uniform sampler2D picture;
        void main() { result = vec4(texture(picture, uv).rgb, 1.0); }
        """);

// A file dropped on the window, in drop_path.
var drops_on = false;
var drop_path: u8[>..] = [];
var drop_buf: u8[>..] = [];
fn take_drop() -> bool {
    if drop_buf.len == 0 { drop_buf.resize(8192, 0); }
    let n = dropped(drop_buf);
    if n <= 0 { return false; }
    drop_path.clear(); drop_path.append(drop_buf[..n]);
    true
}
// Plays the loaded movie until it or the user ends it.
fn play() {
    init_keys();
    gfx::text_input(true);
    let pipe = gfx::pipeline(COVER, PICTURE);
    let sampler = gfx::sampler(gfx::NEAREST, gfx::CLAMP);
    var last = clock() * 1000.0;
    var due = 0.0;                             // milliseconds of movie time not yet played
    var drawn = 0;
    resize_view();
    tick(frame_ms());
    after_scripts();
    while gfx::frame() {
        resize_view();
        take_input();
        let now = clock() * 1000.0;
        due += min(now - last, 250.0);         // a stall is skipped, not caught up with
        last = now;
        let step = frame_ms();
        var n = 0;
        while due >= step && n < 4 { tick(step); dirty = true; due -= step; n++; }
        if due > step { due = step; }
        run_dialog();
        after_scripts();
        show_cursor();
        paint_window(pipe, sampler);
        drawn++;
        if drops_on && take_drop() { break; }
        if fs_quit || drawn == opt_frames { break; }
    }
    if opt_shot.len > 0 { gfx::screenshot(opt_shot); }
    save_all();
}
