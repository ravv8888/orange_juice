// The headless player: runs a movie for some frames, prints what it traces,
// and can save pictures of the stage. This is what the tests drive.
import std;
import os;
import math;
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
import silent;
import loader;
import dialog;
import input_script;
import png;

var gc_every = 0;
fn main() {
    var file: u8[>..] = []; var shot: u8[>..] = []; var events: u8[>..] = [];
    var frames = 1; var every = 0; var dt = 0.0; var scale = 1.0; var shot_at = 0;
    {
    let a = args();
    var i = 1;
    while i < a.len {
        let k = a[i];
        let v: const u8[:] = if i + 1 < a.len { a[i + 1] } else { "" };
        if k == "--frames" { let n, ok = parse_int(v); frames = n; i++; }
        else if k == "--png" { shot.append(v); i++; }
        else if k == "--every" { let n, ok = parse_int(v); every = n; i++; }
        else if k == "--at" { let n, ok = parse_int(v); shot_at = n; i++; }
        else if k == "--tick" { let n, ok = parse_flt(v); dt = n; i++; }
        else if k == "--scale" { let n, ok = parse_flt(v); scale = n; i++; }
        else if k == "--input" { events.append(v); i++; }
        else if k == "--save" { so_dir.append(v); i++; }
        else if k == "--now" { let n, ok = parse_flt(v); fixed_now = n; i++; }
        else if k == "--zone" { let n, ok = parse_flt(v); tz_minutes = n; i++; }
        else if k == "--gc" { let n, ok = parse_int(v); gc_every = n; i++; }                         // for tests: collect every n ticks
        else if k == "--file" { if dlg_files.len > 0 { dlg_files.push('\n'); } dlg_files.append(v); i++; }           // the answer to every file dialog
        else if k == "-v" { show_warnings = true; }
        else { file.append(k); }
        i++;
    }
    }
    if file.len == 0 { print("usage: gander-cli movie.swf [--frames n] [--png out.png] [--every n] [--at frame] [--tick ms] [--scale s] [--input events.json] [--save dir] [-v]"); exit(2); }
    var data: u8[>..] = [];
    if !read_file(file, data) { print("cannot read ", file); exit(1); }
    let slash = last_slash(file);
    movie_dir.append(file[..slash]);
    fake_clock = true;
    dlg_auto = true;
    if !start_movie(data, str("file:///", file[slash..])) { print("not a SWF file: ", file); exit(1); }
    if events.len > 0 { load_events(events); }
    if dt <= 0.0 { dt = frame_ms(); }
    for f in frames {
        tick(dt);
        flush_text();
        play_events();
        if gc_every > 0 && f % gc_every == 0 { if as3_on { collect2(); } else { collect(); } }
        flush_text();
        if shot.len > 0 && (every > 0 && f % every == 0 || shot_at == f + 1) { var p: u8[>..] = []; p.append(shot); if every > 0 { format(p, ".", f + 1, ".png"); } save_stage(p, scale); }
        if fs_quit { break; }
    }
    if shot.len > 0 && every == 0 && shot_at == 0 { save_stage(shot, scale); }
    save_all();
}
fn last_slash(f: const u8[:]) -> i64 { var i = f.len; while i > 0 && f[i - 1] != '/' && f[i - 1] != '\\' { i--; } i }
fn flush_text() { if out_text.len > 0 { write_stdout(out_text); out_text.clear(); } }
fn save_stage(path: const u8[:], scale: f64) {
    let w = floor(stage_w / 20.0 * scale) as i64; let h = floor(stage_h / 20.0 * scale) as i64;
    fb_top = 0;
    let s = push_surf(w, h);
    let k = 0.05 * scale;
    render_stage(s, Mat { a: k, d: k, tx: -movies[main_movie].size.x0 * k, ty: -movies[main_movie].size.y0 * k });
    write_png(path, s);
}
