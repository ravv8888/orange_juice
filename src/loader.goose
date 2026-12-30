// Files a movie asks for, saved objects, input, garbage collection, and the
// tick that drives everything.
import std;
import math;
import os;
import path;
import swf;
import image;
import video;
import raster;
import strings;
import vm;
import display;
import draw;
import edit;
import natives;
import classes;
import sound;
import stage2;
import disp2;
import media2;
import rest2;

// ---- output -----------------------------------------------------------------------------

var out_text: u8[>..];                         // traces, for the caller to show
fn lossy(b: const u8[:]) -> u8[>..] {          // surrogates, which strings may hold, are not text
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len {
        if b[i] == 0xED && i + 2 < b.len && b[i + 1] >= 0xA0 { o.append("\xEF\xBF\xBD"); i += 3; continue; }
        o.push(if b[i] == '\r' { '\n' } else { b[i] });
        i++;
    }
    o
}
var show_warnings = false;
fn trace(s: i64, undef: bool) {
    if undef { out_text.append("undefined\n"); return; }
    if find(txt(s), "\xED") >= 0 { out_text.append(lossy(txt(s))); out_text.push('\n'); return; }
    for c in txt(s) { out_text.push(if c == '\r' { '\n' } else { c }); }
    out_text.push('\n');
}
var missed: i64[>..];                          // hashes of the names already reported missing
fn missing(u: i64) {                           // said without -v too: a game that lacks a file goes wrong later on
    var h = 7;
    for c in txt(u) { h = (h * 31 + (c as i64)) & 0xFFFFFFFFFFFF; }
    for t in missed { if t == h { return; } }
    if missed.len < 200 { missed.push(h); }
    write_stderr("gander: file not found: "); write_stderr(txt(u)); write_stderr("\n");
}
fn warn(s: const u8[:]) { if show_warnings { write_stderr("gander: "); write_stderr(s); write_stderr("\n"); } }
var start_ms = 0.0;
var fake_clock = false;                        // time follows the ticks, not the wall
var asked = 0;                                 // times the clock was read in this tick
fn clock_ms() -> f64 {
    if !fake_clock { return clock() * 1000.0; }
    // A script that waits in a loop for the time to change must see it change.
    asked++;
    if asked > 2000 { now_ms += 0.01; }
    return now_ms;
}
var fixed_now = -1.0;                          // tests stop the clock
fn wall_ms() -> f64 { if fixed_now >= 0.0 { fixed_now } else { floor(time() * 1000.0) } }

// ---- requests ------------------------------------------------------------------------------

let LD_CLIP = 0; let LD_VARS = 1; let LD_DATA = 2; let LD_SOUND = 3;
struct Req { kind: i64, d: i32, o: i32, url: i32 }
var reqs: Req[>..];
var movie_dir: u8[>..];
var clip_text: u8[>..]; var clip_dirty = false;
var urls: i32[>..];                            // per movie
var open_url = -1;                             // a link for the window to report
var fs_quit = false;
fn movie_url(m: i64) -> i32 { if m < urls.len { urls[m] } else { a_empty } }
fn request(kind: i64, d: i64, o: i64, url: i64) { reqs.push(Req { kind, d as! i32, o as! i32, url as! i32 }); }
recursive fn make_level(n: i64) -> i64 {
    let l = level_clip(n);
    if l >= 0 || n < 0 { return l; }
    let d = new_do(C_SPRITE, -1, main_movie);
    link(0, d, n);
    dos[d].frame = 1; dos[d].playing = false; dos[d].reg = -2;
    finish_new(d, -1, true, false);
    return d;
}
// A name in a directory, whatever its case: most games were made on Windows.
fn on_disk(path: const u8[:]) -> u8[>..] {
    if file_exists(path) { return str(path); }
    var out: u8[>..] = [];
    var i = 0;
    if path.len > 0 && path[0] == '/' { out.push('/'); i = 1; }
    while i < path.len {
        var e = i;
        while e < path.len && path[e] != '/' { e++; }
        let part = path[i..e];
        if part.len > 0 && part != "." {
            let n0 = out.len;
            out.append(part);
            let last = e >= path.len;
            if part != ".." && !(if last { file_exists(out) } else { is_dir(out) }) {
                var names: u8[>..] = [];
                if !list_dir(if n0 == 0 { "." } else { out[..n0] }, names) { return ""; }
                var a = 0; var hit = false;
                while a < names.len && !hit {
                    var b = a;
                    while b < names.len && names[b] != '\n' { b++; }
                    if same_fold(names[a..b], part) {
                        out.resize(n0); out.append(names[a..b]);
                        hit = if last { file_exists(out) } else { is_dir(out) };
                    }
                    a = b + 1;
                }
                if !hit { return ""; }
            }
            if !last { out.push('/'); }
        }
        i = e + 1;
    }
    if file_exists(out) { out } else { "" }
}
fn hex_digit(c: u8) -> i64 { if c >= '0' && c <= '9' { (c - '0') as i64 } else if c >= 'a' && c <= 'f' { (c - 'a') as i64 + 10 } else if c >= 'A' && c <= 'F' { (c - 'A') as i64 + 10 } else { -1 } }
// Where the file that a url means is on disk, or "". What a game wants from its
// web site is looked for next to it: in host/path, then in path.
fn local_path(url: const u8[:]) -> u8[>..] {
    var plain: u8[>..] = [];
    for c in url { plain.push(if c == '\\' { '/' } else { c }); }
    if starts_with(plain, "file://") {
        let p = str(plain[7..]);
        let f = path_on_disk(p);
        if f.len > 0 { return f; }
        return "";
    }
    if starts_with(plain, "app:/") { return path_on_disk(str(movie_dir, plain[5..])); }
    let h = find(plain, "://");
    if h < 0 { return if plain.len == 0 { "" } else if plain[0] == '/' { path_on_disk(plain) } else { path_on_disk(str(movie_dir, plain)) }; }
    let rest = plain[h + 3..];
    let f = path_on_disk(str(movie_dir, rest));
    if f.len > 0 { return f; }
    let k = position(rest, '/');
    if k < 0 { return ""; }
    path_on_disk(str(movie_dir, rest[k + 1..]))
}
fn path_on_disk(p: const u8[:]) -> u8[>..] {   // as it is, without ?query, and with %20 and the like undone
    let whole = on_disk(p);
    if whole.len > 0 { return whole; }
    var u = p;
    let q = position(u, '?');
    if q >= 0 { u = u[..q]; }
    let g = position(u, '#');
    if g >= 0 { u = u[..g]; }
    var o: u8[>..] = [];
    var i = 0;
    while i < u.len {
        if u[i] == '%' && i + 2 < u.len && hex_digit(u[i + 1]) >= 0 && hex_digit(u[i + 2]) >= 0 { o.push((hex_digit(u[i + 1]) * 16 + hex_digit(u[i + 2])) as! u8); i += 3; }
        else { o.push(u[i]); i++; }
    }
    on_disk(o)
}
fn abs_url(u: const u8[:]) -> u8[>..] {        // a url as a loaded movie reports it
    if find(u, "://") >= 0 { return str(u); }
    let b = txt(movie_url(main_movie));
    var k = b.len;
    while k > 0 && b[k - 1] != '/' { k--; }
    return str(b[..k], u);
}
fn get_url(u: i64, target: V, flags: i64) {
    let url = txt(u);
    if url.len >= 10 && same_fold(url[..10], "fscommand:") { let t = to_s(target); fscommand(url[10..], t); return; }
    let vars = flags & 0x80 != 0; let sprite = flags & 0x40 != 0;
    let ts = to_s(target);
    let t = txt(ts);
    let lv = if target.t == OBJ { -1 } else { level_name(t) };
    var d = -1;
    if lv >= 0 { d = level_clip(lv); if d < 0 && url.len > 0 && !vars { d = make_level(lv); } }
    else if vars || sprite { d = if target.t == OBJ { obj_disp(live(target.i)) } else { find_target(target, target_or_root(), true) }; }
    if vars { if d >= 0 { request(LD_VARS, -1, dos[d].obj, u); } return; }
    if sprite || lv >= 0 { if d >= 0 { if url.len == 0 { unload_clip(d); } else { request(LD_CLIP, d, -1, u); } } return; }
    if url.len > 11 && same_fold(url[..11], "javascript:") { return; }
    open_url = u;
}
fn fscommand(c: const u8[:], arg_: i64) {
    if same_fold(c, "quit") { fs_quit = true; }
    else if same_fold(c, "fullscreen") { fullscreen_on = same_fold(txt(arg_), "true"); }
    else if same_fold(c, "allowscale") { scale_mode = if same_fold(txt(arg_), "false") { 3 } else { 0 }; }
}
fn unload_clip(d: i64) {
    var c = dos[d].first;
    while c >= 0 { let n = dos[c].next; unlink(c); discard(c); c = n; }
    dispatch(d, E_UNLOAD, 0);
    if dos[d].draw >= 0 { clear_drawing(dos[d].draw); }
    if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    dos[d].ch = -1; dos[d].frame = 1; dos[d].playing = false;
}
fn call_on(o: i64, name: const u8[:], n: i64) { let ar = mark_args(n); call_method(o, at(name), ar, 0); stk.resize(max(0, stk.len - n)); }
fn run_requests() {
    let n = reqs.len;
    if n == 0 { return; }
    let base = level_clip(0);
    for i in n {
        let q = reqs[i];
        let file = local_path(txt(q.url));
        var data: u8[>..] = [];
        let ok = file.len > 0 && read_file(file, data);
        if !ok { missing(q.url as i64); }
        finish_request(q, ok, data, base);
        drain();
    }
    var k = 0;
    for i in n..reqs.len { reqs[k] = reqs[i]; k++; }
    reqs.resize(k);
}
fn finish_request(q: Req, ok: bool, data: const u8[:], base: i64) {
    // Copy what the callbacks need first: they run scripts, which own the machine.
    var text = a_empty;
    let len = data.len;
    if q.kind == LD_VARS || q.kind == LD_DATA {
        var b = data;
        if b.len >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF { b = b[3..]; }
        text = mk(b);
    }
    match q.kind {
        LD_VARS => { if ok && q.o >= 0 { let old = enter(base); decode_vars(q.o, text); finish_script(old); let d = obj_disp(q.o); if d >= 0 { dispatch(d, E_DATA, 0); } } },
        LD_DATA => {
            let old = enter(base);
            if ok { setn(q.o, "_bytesLoaded", int(len)); setn(q.o, "_bytesTotal", int(len)); }
            push(if ok { st(text) } else { un() });
            call_on(q.o, "onData", 1);
            finish_script(old);
        },
        LD_SOUND => {
            var good = false;
            if ok {
                let p = D.len;
                D.append(data);
                var a = p;
                if len > 10 && D[p] == 'I' && D[p + 1] == 'D' && D[p + 2] == '3' { a += 10 + ((D[p + 6] as i64) << 21 | (D[p + 7] as i64) << 14 | (D[p + 8] as i64) << 7 | D[p + 9]); }
                sounds.push(SoundC { fmt: 2, rate: 44100, bits16: true, stereo: true, samples: 0, off: a, end: D.len, pcm: -1, .. });
                let s = sounds.len - 1;
                decode_sound(s);
                sounds[s].samples = sounds[s].npcm / (if sounds[s].stereo { 2 } else { 1 });
                objs[q.o].a = s as! i32;
                good = sounds[s].npcm > 0;
            }
            let old = enter(base);
            push(boo(good));
            call_on(q.o, "onLoad", 1);
            finish_script(old);
        },
        _ => { load_into(q, ok, data, base); },
    }
}
fn tell(o: i64, name: const u8[:], a: V, b: V, c: V, n: i64) {   // a MovieClipLoader's listeners
    if o < 0 { return; }
    let l = level_clip(0);
    if l < 0 { return; }
    let old = enter(l);
    push(c); push(b); push(a); push(txtv(name));
    call_method(o, at("broadcastMessage"), Ar { stk.len - 1, n + 1 }, 0);
    stk.resize(stk.len - 4);
    finish_script(old);
}
fn load_into(q: Req, ok: bool, data: const u8[:], base: i64) {
    let d = q.d;
    if d < 0 || dos[d].removed { return; }
    let me = ob(dos[d].obj);
    if !ok { tell(q.o, "onLoadError", me, txtv("URLNotFound"), int(0), 3); return; }
    unload_clip(d);
    // The new movie starts without the variables of the old one.
    var pr = objs[dos[d].obj].first;
    while pr >= 0 { let nx = props[pr].next; drop_prop(pr); pr = nx; }
    drain();
    tell(q.o, "onLoadStart", me, un(), un(), 1);
    let m = load_swf(data);
    if m >= 0 {
        run_imports(m);
        while urls.len <= m { urls.push(mk(abs_url(txt(q.url)))); }
        dos[d].movie = m as! i32;
        dos[d].ch = movies[m].root;
        dos[d].frame = 0; dos[d].playing = true; dos[d].inited = false; dos[d].reg = -2; dos[d].act = 0;
        dos[d].pos = chars[movies[m].root].off;
        if dos[d].parent == 0 && dos[d].depth == 0 {
            // A new main movie: the stage takes its size.
            main_movie = m;
            let sz = movies[m].size;
            stage_w = max(20.0, sz.x1 - sz.x0); stage_h = max(20.0, sz.y1 - sz.y0);
        }
        run_inits(m, d);
        let qm = position(txt(q.url), '?');
        if qm >= 0 { let old = enter(d); let vs = mk(txt(q.url)[qm + 1..]); decode_vars(dos[d].obj, vs); finish_script(old); }
    } else {
        let p = D.len;
        D.append(data);
        if sniff(p, D.len) == 0 { tell(q.o, "onLoadError", me, txtv("IllegalFile"), int(0), 3); return; }
        let b = decode_any(p, D.len);
        let n = new_do(C_BITMAP, -1, dos[d].movie);
        dos[n].bmp = b as! i32;
        replace_at(d, n, 1);
    }
    let sz = int(data.len);
    tell(q.o, "onLoadProgress", me, sz, sz, 3);
    tell(q.o, "onLoadComplete", me, int(0), un(), 2);
    if m >= 0 { run_clip(d); drain(); }
    tell(q.o, "onLoadInit", me, un(), un(), 1);
}
// DoInitAction code runs once, before the first frame.
fn run_inits(m: i64, d: i64) {
    for i in init_acts.len {
        let q = init_acts[i];
        if q.off < movies[m].base || q.off >= movies[m].end { continue; }
        script_start = clock() * 1000.0;
        halted = false;
        let save = dos[d].movie;
        dos[d].movie = m as! i32;
        run_action(d, q.off, q.end);
        dos[d].movie = save;
    }
}
fn run_imports(m: i64) {
    let n = imports.len;
    for i in n {
        let q = imports[i];
        if q.movie != m { continue; }
        let u = mk(D[q.url.a..q.url.b]);
        var src = -1;
        for k in urls.len { if k != m && seq(urls[k], u) { src = k; } }
        if src < 0 {
            let file = local_path(txt(u));
            var data: u8[>..] = [];
            if file.len == 0 || !read_file(file, data) { warn(str("cannot import ", txt(u))); continue; }
            src = load_swf(data);
            if src < 0 { continue; }
            while urls.len <= src { urls.push(u); }
        }
        let c = find_export(src, D[q.name.a..q.name.b], false);
        if c >= 0 {
            let k = m * 65536 + q.id;
            if char_key.len <= k { char_key.resize((m + 1) * 65536, 0); }
            char_key[k] = (c + 1) as! i32;
            exports.push(Export { m as! i32, q.id, q.name });
        }
    }
}

// ---- shared objects: AMF0 in .sol files ---------------------------------------------------------

var amf_out: u8[>..];
fn be16w(n: i64) { amf_out.push((n >> 8) as! u8); amf_out.push(n as! u8); }
fn be32w(n: i64) { be16w(n >> 16 & 0xFFFF); be16w(n & 0xFFFF); }
fn amf_str(s: i64) { let t = txt(s); be16w(min(t.len, 65535)); amf_out.append(t[..min(t.len, 65535)]); }
extern fn bits_of(x: f64) -> u64 = "gander_bits";
fn amf_num(n: f64) { let b = bits_of(n); for i in 8 { amf_out.push((b >> (56 - i * 8)) as! u8); } }
recursive fn amf_value(v: V, dp: i64) {
    match v.t {
        NUM => { amf_out.push(0); amf_num(v.n); }, BOO => { amf_out.push(1); amf_out.push(v.i as! u8); }, STR => {
            if S[v.i].len > 65535 { amf_out.push(12); be32w(S[v.i].len); amf_out.append(txt(v.i)); } else { amf_out.push(2); amf_str(v.i); } },
        NUL => { amf_out.push(5); }, UND => { amf_out.push(6); },
        _ => {
            let o = objs[v.i];
            if dp > 60 || o.kind == K_DISP || o.kind == K_FUNC || o.kind == K_NATIVE { amf_out.push(6); return; }
            if o.kind == K_DATE { amf_out.push(11); amf_num(o.n); be16w(0); return; }
            if o.kind == K_ARRAY { amf_out.push(8); be32w(alen(v.i)); } else { amf_out.push(3); }
            amf_body(v.i, dp + 1);
            be16w(0); amf_out.push(9);
        },
    }
}
recursive fn amf_body(o: i64, dp: i64) {
    var p = objs[o].first;
    while p >= 0 {
        let q = props[p];
        p = q.next;
        if q.flags & F_HIDE != 0 || q.val.t == OBJ && (objs[q.val.i].kind == K_FUNC || objs[q.val.i].kind == K_NATIVE || objs[q.val.i].kind == K_DISP) { continue; }
        amf_str(q.name);
        amf_value(q.val, dp);
        if dp == 0 { amf_out.push(0); }
    }
}
var amf_in: u8[>..]; var amf_p = 0;
fn in8() -> i64 { let v: i64 = if amf_p < amf_in.len { amf_in[amf_p] } else { 0 }; amf_p++; v }
fn in16() -> i64 { let a = in8(); a << 8 | in8() }
fn in32() -> i64 { let a = in16(); a << 16 | in16() }
fn in_num() -> f64 { var b: u64 = 0; for i in 8 { b = b << 8 | in8() as! u64; } f64_bits(b) }
fn in_str(n: i64) -> i32 { let a = min(amf_p, amf_in.len); let e = min(a + n, amf_in.len); amf_p += n; mk(amf_in[a..e]) }
recursive fn amf_read(dp: i64) -> V {
    match in8() {
        0 => num(in_num()), 1 => boo(in8() != 0), 2 => { let n = in16(); st(in_str(n)) }, 5 => nul(), 12 => { let n = in32(); st(in_str(n)) },
        11 => { let o = new_obj(K_DATE, ob(protos[PR_DATE])); objs[o].n = in_num(); in16(); ob(o) },
        3 => { let o = new_obj(K_PLAIN, ob(protos[PR_OBJECT])); amf_fields(o, dp); ob(o) },
        8 => { let n = in32(); let o = new_array(); amf_fields(o, dp); set_len(o, n); ob(o) },
        10 => { let n = in32(); let o = new_array(); for i in min(n, 1000000) { apush(o, amf_read(dp + 1)); } ob(o) },
        _ => un(),
    }
}
recursive fn amf_fields(o: i64, dp: i64) {
    while amf_p < amf_in.len && dp < 100 {
        let n = in16();
        if n == 0 { in8(); break; }
        let k = atom(in_str(n));
        let v = amf_read(dp + 1);
        if k != a_length { def(o, k, v, 0); }
    }
}
var so_dir: u8[>..];                           // empty: nothing is kept
fn so_key(name: const u8[:], path_: i64) -> i32 {
    var o: u8[>..] = [];
    // Each movie file has its own space unless the script names a shared path.
    let u = if path_ >= 0 { txt(path_) } else { txt(movie_url(main_movie)) };
    for c in u { o.push(if ascii::is_alnum(c) || c == '.' || c == '-' { c } else { '_' }); }
    o.push('_');
    for c in name { o.push(if ascii::is_alnum(c) || c == '.' || c == '-' { c } else { '_' }); }
    return mk(o);
}
fn so_file(key: i64) -> u8[>..] { return str(so_dir, "/", txt(key), ".sol"); }
fn so_load(key: i64) -> i64 {
    let d = new_obj(K_PLAIN, ob(protos[PR_OBJECT])) as i64;
    if so_dir.len == 0 { return d; }
    amf_in.clear();
    if !read_file(so_file(key), amf_in) || amf_in.len < 18 || amf_in[0] != 0 || amf_in[1] != 0xBF { return d; }
    amf_p = 16;
    amf_p += in16();
    amf_p += 4;
    while amf_p + 3 < amf_in.len { let n = in16(); if n == 0 { break; } let k = atom(in_str(n)); let v = amf_read(0); def(d, k, v, 0); in8(); }
    d
}
fn so_save(o: i64) {
    let d = raw(o, at("data"));
    if so_dir.len == 0 || d.t != OBJ || objs[o].kind != K_SO { return; }
    amf_out.clear();
    amf_body(d.i, 0);
    let body: u8[] = copy(amf_out);
    amf_out.clear();
    let nm = txt(objs[o].a);
    be16w(0xBF); be32w(body.len + nm.len + 16 - 2); amf_out.append("TCSO"); amf_out.append([0, 4, 0, 0, 0, 0]);
    be16w(nm.len); amf_out.append(nm); be32w(0); amf_out.append(body);
    make_dir(so_dir);
    write_file_atomic(so_file(objs[o].a), amf_out);
}
fn so_delete(key: i64) { if so_dir.len > 0 { delete_file(so_file(key)); } }
fn save_all() { if as3_on { save_all2(); return; } for q in sos { let d = raw(q.obj, at("data")); if d.t == OBJ && objs[d.i].first >= 0 { so_save(q.obj); } } }

// ---- input -------------------------------------------------------------------------------------------

var keys_down: bool[256] = [false; 256];
var last_key = 0; var last_ascii = 0;
var cursor_on = true;
var over = -1;                                 // the button under the mouse
var pressed = -1;                              // the button the mouse went down on
var mouse_btn = false;

fn button_mode(d: i64) -> bool {               // a clip with button handlers
    let o = dos[d].obj;
    if o < 0 || dos[d].kind != C_SPRITE { return false; }
    if dos[d].act > 0 && has_event(d, E_BUTTON) { return true; }
    if movies[dos[d].movie].ver < 6 { return false; }
    for f in [E_RELEASE, E_PRESS, E_OVER, E_OUT, E_RELOUT, E_DOVER, E_DOUT] { if stored_exists(o, event_method(f)) { return true; } }
    false
}
fn is_enabled(d: i64) -> bool { let v = get(dos[d].obj, at("enabled")); v.t == UND || to_bool(v) }
// The topmost thing that takes the mouse at (x, y), below d.
recursive fn pick(d: i64, x: f64, y: f64) -> i64 {
    let o = dos[d];
    if !o.visible || o.pending || o.hit_only { return -1; }
    if o.mask >= 0 && !hit_shape(o.mask, x, y, false) { return -1; }
    if o.kind == C_BUTTON {
        // Buttons and clips inside come first.
        var b = o.last;
        while b >= 0 { let q = dos[b]; if scriptable(q.kind) && !q.hit_only { let r = pick(b, x, y); if r >= 0 { return r; } } b = q.prev; }
        return if hit_shape(d, x, y, false) { d } else { -1 };
    }
    if o.kind == C_EDIT { return if o.edit >= 0 && (edits[o.edit].select || !edits[o.edit].readonly || link_under(d, x, y) >= 0) && hit_shape(d, x, y, false) { d } else { -1 }; }
    if o.kind != C_SPRITE { return -1; }
    if d > 0 && button_mode(d) {
        let h = getn(o.obj, "hitArea");
        let hd = if h.t == OBJ { obj_disp(live(h.i)) } else { -1 };
        if hit_shape(if hd >= 0 { hd } else { d }, x, y, hd < 0) { return d; }
    }
    var c = o.last;
    while c >= 0 {
        let q = dos[c];
        if scriptable(q.kind) && q.clip_depth == 0 && q.maskee < 0 && !masked_out(d, c, x, y) {
            let r = pick(c, x, y);
            if r >= 0 { return r; }
        }
        c = q.prev;
    }
    -1
}
fn masked_out(p: i64, c: i64, x: f64, y: f64) -> bool {
    var m = dos[p].first;
    while m >= 0 && m != c { if dos[m].clip_depth > 0 && dos[m].clip_depth >= dos[c].depth && !dos[m].hit_only && !(dos[m].kind == C_SPRITE && dos[m].first < 0 && dos[m].draw < 0) { if !hit_shape(m, x, y, false) { return true; } } m = dos[m].next; }
    false
}
fn link_under(d: i64, x: f64, y: f64) -> i64 { let m, ok = invert(to_stage(d)); if ok { link_at(dos[d].edit, px(m, x, y), py(m, x, y)) } else { -1 } }
fn pick_stage() -> i64 { var c = dos[0].last; while c >= 0 { let r = pick(c, mouse_x, mouse_y); if r >= 0 { return r; } c = dos[c].prev; } -1 }

fn tell_button(d: i64, ev: i64) {
    if d < 0 || dos[d].removed { return; }
    if dos[d].kind == C_SPRITE { if (dos[d].visible || ev == E_RELOUT) && is_enabled(d) { dispatch(d, ev, 0); } return; }
    if dos[d].kind != C_BUTTON || !dos[d].visible && dos[d].state == 1 { return; }
    var state = match ev { E_OVER, E_RELEASE, E_DOUT => 2, E_PRESS, E_DOVER => 4, _ => 1 };
    if is_enabled(d) {
        // Conditions by transition, as the button's action records list them.
        let cond = match ev { E_OVER => 1, E_OUT => 2, E_PRESS => 4, E_RELEASE => 8, E_DOUT => 16, E_DOVER => 32, E_RELOUT => 64, _ => 0 };
        button_actions(d, cond, 0);
        button_sound(d, ev);
        let m = event_method(ev);
        if dos[d].obj >= 0 && movies[dos[d].movie].ver >= 6 && stored_exists(dos[d].obj, m) { queue_method(d, dos[d].obj, m, false); }
    } else {
        // Forgotten, so that its events start afresh if it is enabled again.
        if over == d { over = -1; }
        if pressed == d { pressed = -1; }
        if state == 2 { return; }
        state = 1;
    }
    button_state(d, state);
}
fn button_sound(d: i64, ev: i64) {             // DefineButtonSound: out, over, down, up
    if dos[d].ch < 0 { return; }
    let m = dos[d].movie;
    let id = chars[dos[d].ch].id;
    let want = match ev { E_OUT => 0, E_OVER => 1, E_PRESS => 2, E_RELEASE => 3, _ => -1 };
    if want < 0 { return; }
    var p = movies[m].tags;
    while p < movies[m].end {
        let t = next_tag(p, movies[m].end);
        if t.code == 0 { break; }
        p = t.end;
        if t.code != 17 { continue; }
        var r = rd(t.p, t.end);
        if u16r(r) != id { continue; }
        for i in 4 {
            let s = u16r(r);
            if s == 0 { continue; }
            let c = char_of(m, s);
            if i == want { if c >= 0 && chars[c].kind == C_SOUND { start_info(chars[c].a, r); } return; }
            skip_info(r);
        }
        return;
    }
}
fn skip_info(r: Rd&) { let f = u8r(r); if f & 1 != 0 { r.p += 4; } if f & 2 != 0 { r.p += 4; } if f & 4 != 0 { r.p += 2; } if f & 8 != 0 { let n = u8r(r); r.p += n * 8; } }

fn same_place(a: i64, b: i64) -> bool { dos[a].depth == dos[b].depth && dos[a].ch == dos[b].ch && dos[a].ch >= 0 }
recursive fn find_same(d: i64, q: i64) -> i64 {
    var c = dos[d].first;
    while c >= 0 { if same_place(c, q) { return c; } let r = find_same(c, q); if r >= 0 { return r; } c = dos[c].next; }
    -1
}
let CH_NONE = 0; let CH_DOWN = 1; let CH_UP = 2;
var told: i32[>..<]; var told_ev: i32[>..<];
fn will_tell(d: i64, ev: i64) { told.push(d as! i32); told_ev.push(ev as! i32); }
// Works out what the mouse is on, and the events that follow from a change.
fn update_mouse(moved: bool, change: i64) {
    var skip = !moved && change == CH_NONE && over >= 0;
    let now = pick_stage();
    var kept = false;
    told.clear(); told_ev.clear();
    if over >= 0 {
        if dos[over].removed {
            // Its successor on a new frame takes over without fresh events.
            let was = over;
            over = -1;
            if now >= 0 && same_place(now, was) { if dos[was].kind == C_BUTTON { button_state(now, dos[was].state); } over = now; kept = true; }
        } else if !dos[over].visible { skip = false; }
    }
    if pressed >= 0 && dos[pressed].removed {
        let was = pressed;
        let l = level_clip(0);
        pressed = if l >= 0 { find_same(l, was) } else { -1 };
        if pressed >= 0 && dos[pressed].kind == C_BUTTON && dos[was].kind == C_BUTTON { button_state(pressed, dos[was].state); }
    }
    let old = over;
    if !skip && old != now {
        if mouse_btn && change != CH_DOWN || mouse_btn {
            over = now;
            if pressed >= 0 { if pressed == old { will_tell(pressed, E_DOUT); } else if pressed == now { will_tell(pressed, E_DOVER); } }
            if drag < 0 {
                if old >= 0 && old != pressed { will_tell(old, E_DOUT); }
                if now >= 0 && now != pressed { will_tell(now, E_DOVER); }
            }
        } else {
            if old >= 0 { will_tell(old, E_OUT); }
            if now >= 0 { will_tell(now, E_OVER); }
        }
    }
    if !skip && !kept { over = now; }
    if change == CH_DOWN { if over >= 0 { will_tell(over, E_PRESS); pressed = over; } }
    else if change == CH_UP {
        if pressed >= 0 && (pressed == over || over >= 0 && same_place(pressed, over)) { will_tell(pressed, E_RELEASE); }
        else {
            if pressed >= 0 { will_tell(pressed, E_RELOUT); }
            if over >= 0 { will_tell(over, E_OVER); }
        }
        pressed = -1;
    }
    for i in told.len {
        let d = told[i];
        if dos[d].removed { continue; }
        tell_button(d, told_ev[i]);
        if told_ev[i] == E_PRESS { focus_by_mouse(d); }
    }
    if change == CH_DOWN && over < 0 { focus_by_mouse(-1); }
    drain();
}
fn mouse_focusable(d: i64) -> bool { d >= 0 && dos[d].kind == C_EDIT }
fn focus_by_mouse(d: i64) {
    let l = level_clip(0);
    if l < 0 { return; }
    let old = enter(l);
    if mouse_focusable(d) { let was = over; if focus != d { over = -1; set_focus(d); } over = was; highlight = false; select_to(false); } else if mouse_focusable(focus) { set_focus(-1); }
    finish_script(old);
}
recursive fn all_clips(d: i64, ev: i64) {
    var c = dos[d].last;
    while c >= 0 { let p = dos[c].prev; if dos[c].kind == C_SPRITE { all_clips(c, ev); if !dos[c].removed && !dos[c].pending { dispatch(c, ev, 0); } } c = p; }
}
fn mouse_to(x: f64, y: f64) {                  // stage twips
    if as3_on { mouse_to2(x, y); return; }
    if x == mouse_x && y == mouse_y { return; }
    mouse_x = x; mouse_y = y;
    highlight = false;
    move_drag();
    all_clips(0, E_MOVE);
    drain();
    broadcast(mouse_obj, "onMouseMove", un(), un(), 0);
    if mouse_btn && focus >= 0 && dos[focus].kind == C_EDIT && pressed == focus { select_to(true); }
    update_mouse(true, CH_NONE);
}
fn select_to(extend: bool) {
    let i = dos[focus].edit;
    let m, ok = invert(to_stage(focus));
    if !ok { return; }
    let p = text_at(i, px(m, mouse_x, mouse_y), py(m, mouse_x, mouse_y));
    edits[i].sel1 = p;
    if !extend { edits[i].sel0 = p; }
}
fn mouse_down() {
    if as3_on { mouse_btn2(true); return; }
    mouse_btn = true;
    highlight = false;
    all_clips(0, E_MDOWN);
    drain();
    broadcast(mouse_obj, "onMouseDown", un(), un(), 0);
    update_mouse(false, CH_DOWN);
}
fn mouse_up() {
    if as3_on { mouse_btn2(false); return; }
    mouse_btn = false;
    all_clips(0, E_MUP);
    drain();
    broadcast(mouse_obj, "onMouseUp", un(), un(), 0);
    let p = pressed;
    update_mouse(false, CH_UP);
    if p >= 0 && !dos[p].removed && over == p && dos[p].kind == C_EDIT {
        let f = link_under(p, mouse_x, mouse_y);
        if f >= 0 { follow_link(p, lay_f[f].url, lay_f[f].target); }
        drain();
    }
}
fn follow_link(d: i64, url: i64, target: i64) {
    let u = txt(url);
    let old = enter(clip_parent(d));
    if u.len > 11 && same_fold(u[..11], "asfunction:") {
        let f, a, ok = split_once(u[11..], ',');
        let v = get_var(mk(f));
        push(st(mk(a)));
        if !ok { stk.resize(stk.len - 1); push(un()); }
        if v.v.t == OBJ { call_fn(v.v.i, if v.o >= 0 { ob(v.o) } else { A.this }, mark_args(1), 0, 0); }
    } else { get_url(url, st(target), 0); }
    finish_script(old);
}
fn mouse_scroll(n: i64) {
    if as3_on { scroll2(n); return; }
    let l = level_clip(0);
    if l < 0 { return; }
    let t = if over >= 0 { path_of(over) } else { -1 };
    broadcast(mouse_obj, "onMouseWheel", int(n), if t >= 0 { st(t) } else { un() }, 2);
    if over >= 0 && dos[over].kind == C_EDIT && edits[dos[over].edit].wheel { let i = dos[over].edit; layout(i); edits[i].scroll = clamp(edits[i].scroll - n, 1, max_scroll(i)); }
}
recursive fn key_buttons(d: i64, key: i64) -> bool {   // the KeyPress conditions of buttons and clips
    var c = dos[d].last;
    while c >= 0 {
        let p = dos[c].prev;
        if dos[c].kind == C_BUTTON && button_actions(c, 0, key) { return true; }
        if dos[c].kind == C_SPRITE { if key_buttons(c, key) { return true; } if dispatch(c, E_KEY, key) { return true; } }
        c = p;
    }
    false
}
// `code` is Flash's key code, `ch` the character it types or 0.
fn key_down(code: i64, ch: i64) {
    if code > 0 && code < 256 { keys_down[code] = true; }
    last_key = code; last_ascii = ch;
    if as3_on { key_down2(code, ch); return; }
    all_clips(0, E_KDOWN);
    drain();
    broadcast(key_obj, "onKeyDown", un(), un(), 0);
    let typing = focus >= 0 && dos[focus].kind == C_EDIT && !edits[dos[focus].edit].readonly;
    let cond = match code { 37 => 1, 39 => 2, 36 => 3, 35 => 4, 45 => 5, 46 => 6, 8 => 8, 13 => 13, 38 => 14, 40 => 15, 33 => 16, 34 => 17, 9 => 18, 27 => 19, _ => if ch >= 32 && ch < 127 { ch } else { 0 } };
    var taken = false;
    if cond > 0 && !typing { taken = key_buttons(0, cond); drain(); }
    if taken { return; }
    if focus >= 0 {
        if dos[focus].kind == C_EDIT { if edit_key(focus, code, keys_down[16], keys_down[17]) { field_changed(); } blink = 0; }
        else if highlight && (code == 13 || code == 32) { tell_button(focus, E_PRESS); tell_button(focus, E_RELEASE); drain(); }
    }
    if code == 9 { next_focus(keys_down[16]); }
}
fn key_up(code: i64, ch: i64) {
    if code > 0 && code < 256 { keys_down[code] = false; }
    last_key = code; last_ascii = ch;
    if as3_on { key_event2(false, code, ch); return; }
    all_clips(0, E_KUP);
    drain();
    broadcast(key_obj, "onKeyUp", un(), un(), 0);
}
fn text_typed(t: const u8[:]) {
    if as3_on { typed2(t); return; }
    if focus >= 0 && dos[focus].kind == C_EDIT && type_text(focus, t) { field_changed(); }
    blink = 0;
}
fn field_changed() {
    let d = focus;
    if d < 0 { return; }
    let old = enter(clip_parent(d));
    push(ob(dos[d].obj));
    let ar = mark_args(1);
    call_method(dos[d].obj, at("onChanged"), ar, 0);
    let ls = getn(dos[d].obj, "_listeners");
    if ls.t == OBJ { for i in alen(ls.i) { let v = aget(ls.i, i); if v.t == OBJ { call_method(live(v.i), at("onChanged"), ar, 0); } } }
    finish_script(old);
    drain();
}
// Tab order: by tabIndex if anything has one, else by place.
struct TabStop { d: i32, index: f64, place: f64 }
var tabs: TabStop[>..];
fn tab_index(d: i64) -> f64 {
    let v = get(dos[d].obj, at("tabIndex"));
    if v.t == UND { return -1.0; }
    let n = to_int(v);
    if n == -1 { -1.0 } else { n as f64 + 1.0e10 }    // any index will do, even a negative one
}
fn tab_enabled(d: i64) -> bool {
    let q = dos[d];
    if q.obj < 0 || q.kind == C_EDIT && edits[q.edit].readonly || q.kind == C_SPRITE && clip_parent(d) < 0 { return false; }
    let e = get(q.obj, at("tabEnabled"));
    if e.t != UND { return to_bool(e); }
    q.kind != C_SPRITE || button_mode(d) || tab_index(d) >= 0.0
}
recursive fn collect_focus(d: i64) {
    var c = dos[d].last;
    while c >= 0 {
        let q = dos[c];
        if q.visible && !q.pending && !q.hit_only {
            if (q.kind == C_EDIT || q.kind == C_BUTTON || q.kind == C_SPRITE) && tab_enabled(c) {
                engine_bounds = true;
                let b = bounds_in(c, to_stage(c));
                engine_bounds = false;
                tabs.push(TabStop { c, tab_index(c), if valid(b) { b.y0 * 6.0 + b.x0 } else { 0.0 } });
            }
            if q.kind == C_SPRITE { let v = get(q.obj, at("tabChildren")); if v.t == UND || to_bool(v) { collect_focus(c); } }
        }
        c = q.prev;
    }
}
fn next_focus(back: bool) {
    let l = level_clip(0);
    if l < 0 { return; }
    let old = enter(l);
    tabs.clear();
    collect_focus(0);
    let custom = tabs.any() { it.index >= 0.0 };
    if custom { tabs.retain() { it.index >= 0.0 }; for &t in tabs { t.place = t.index; } }
    // A stable sort; without indices, one of several in the same place is enough.
    var i = 1;
    while i < tabs.len { var k = i; while k > 0 && tabs[k - 1].place > tabs[k].place { let t = tabs[k]; tabs[k] = tabs[k - 1]; tabs[k - 1] = t; k--; } i++; }
    if !custom { i = 1; while i < tabs.len { if tabs[i].place == tabs[i - 1].place { tabs.remove_at(i); } else { i++; } } }
    if tabs.len > 0 {
        i = tabs.find_index() { it.d == focus };
        i = if i < 0 { if back { tabs.len - 1 } else { 0 } } else { (i + (if back { tabs.len - 1 } else { 1 })) % tabs.len };
        set_focus(tabs[i].d);
        select_all();
        highlight = true;
    }
    finish_script(old);
    drain();
}
fn select_all() { if focus >= 0 && dos[focus].edit >= 0 { let e = dos[focus].edit; edits[e].sel0 = 0; edits[e].sel1 = S[edits[e].text].len; } }

// Editing commands, by name.
fn text_control(k: const u8[:]) {
    if focus < 0 || dos[focus].kind != C_EDIT { return; }
    let i = dos[focus].edit;
    if k == "SelectAll" { edits[i].sel0 = 0; edits[i].sel1 = S[edits[i].text].len; }
    else if k == "Paste" { let c: u8[] = copy(clip_text); text_typed(c); }
    else if k == "Copy" || k == "Cut" {
        let a = min(edits[i].sel0, edits[i].sel1); let b = max(edits[i].sel0, edits[i].sel1);
        if b > a && !edits[i].password { clip_text.clear(); clip_text.append(txt(edits[i].text)[a..b]); clip_dirty = true; if k == "Cut" && !edits[i].readonly { if delete_sel(focus) { field_changed(); } } }
    } else {
        let code = if k == "MoveLeft" { 37 } else if k == "MoveRight" { 39 } else if k == "MoveLeftLine" { 36 } else if k == "MoveRightLine" { 35 } else if k == "Backspace" { 8 } else if k == "Delete" { 46 } else if k == "Enter" { 13 } else { 0 };
        if code > 0 && edit_key(focus, code, false, false) { field_changed(); }
    }
}

// ---- garbage collection ------------------------------------------------------------------------------------

var work: i32[>..<];
fn mark_s(s: i64) {
    if s < 0 || s >= S.len || smark[s] { return; }
    smark[s] = true;
    let a = S[s].atom;
    if a >= 0 && !smark[a] { smark[a] = true; }
    let f = if a >= 0 { S[a].fold } else { -1 };
    if f >= 0 { smark[f] = true; }
}
fn mark_o(o: i64) { if o >= 0 && o < objs.len && !objs[o].mark && objs[o].live { objs[o].mark = true; work.push(o as! i32); } }
fn mark_v(v: V) { if v.t == STR { mark_s(v.i); } else if v.t == OBJ { mark_o(v.i); } }
fn mark_d(d: i64) {
    if d < 0 || dos[d].mark { return; }
    dos[d].mark = true;
    mark_o(dos[d].obj); mark_s(dos[d].name); mark_s(dos[d].path);
    if dos[d].bmp >= 0 { bmark[dos[d].bmp] = true; }
}
var bmark: bool[>..];
fn mark_tf(f: TF) { mark_s(f.font); mark_s(f.url); mark_s(f.target); }
fn mark_node(n0: i64) {
    var n = n0;
    while nodes[n].parent >= 0 { n = nodes[n].parent; }
    mark_tree(n);
}
recursive fn mark_tree(n: i64) {
    if nodes[n].mark { return; }
    nodes[n].mark = true;
    let q = nodes[n];
    mark_s(q.name); mark_s(q.value); mark_o(q.attrs); mark_o(q.obj); mark_s(q.decl); mark_s(q.doct);
    var c = q.first;
    while c >= 0 { mark_tree(c); c = nodes[c].next; }
}
fn trace_marks() {
    while work.len > 0 {
        let i = work.pop();
        let o = objs[i];
        mark_v(o.proto);
        var p = o.first;
        while p >= 0 { let q = props[p]; mark_s(q.name); mark_v(q.val); mark_o(q.get); mark_o(q.set); p = q.next; }
        var f = o.ifaces;
        while f >= 0 { mark_o(ifaces[f].proto); f = ifaces[f].next; }
        var w = o.watch;
        while w >= 0 { mark_s(watches[w].name); mark_o(watches[w].f); mark_v(watches[w].data); w = watches[w].next; }
        match o.kind {
            K_FUNC => { mark_o(o.b); mark_o(o.d); }, K_SUPER, K_TRANSFORM => { mark_o(o.a); }, K_SCOPE => { mark_o(o.a); mark_o(o.b); },
            K_DISP => { mark_d(o.a); }, K_BSTR, K_SO => { mark_s(o.a); }, K_NODE => { mark_node(o.a); }, K_FORMAT => { mark_tf(fmts[o.a]); }, K_BMPDATA => { bmark[o.a] = true; },
            _ => {},
        }
    }
}
var gc_objs = 200000; var gc_heap = 16000000;
var gc_runs = 0;
fn collect() {                                 // only between scripts
    gc_runs++;
    smark.clear(); smark.resize(S.len, false);
    bmark.clear(); bmark.resize(bmps.len, false);
    for i in s_perm { smark[i] = true; }
    for i in s_perm { mark_s(i); }
    mark_o(global_obj); mark_o(global_scope); mark_o(dummy_obj);
    for p in protos { if p > 0 { mark_o(p); } }
    for d in dos.len { let q = dos[d]; if q.live && !q.removed { mark_d(d); } }
    for r in classes_reg { mark_o(r.f); mark_s(r.name); }
    for v in films { if v.bmp >= 0 { bmark[v.bmp] = true; } }
    for c in chars { if c.kind == C_BITMAP && c.done && c.a >= 0 { bmark[c.a] = true; } }
    for t in timers { mark_o(t.f); mark_o(t.o); mark_o(t.args); mark_s(t.name); }
    for v in stk { mark_v(v); } for v in regs { mark_v(v); } for v in gregs { mark_v(v); }
    mark_o(A.scope); mark_v(A.this);
    for q in reqs { mark_o(q.o); mark_s(q.url); if q.d >= 0 { mark_d(q.d); } }
    for u in urls { mark_s(u); }
    for q in sos { mark_o(q.obj); mark_s(q.key); }
    for v in voices { if v.live { mark_o(v.obj); } }
    for v in ended { mark_o(v.obj); }
    for e in edits { if e.live { mark_s(e.text); mark_s(e.var_name); mark_s(e.restrict); mark_tf(e.fmt); var s = e.spans; while s >= 0 { mark_tf(spans[s].f); s = spans[s].next; } } }
    for s in pool_vals { mark_s(s); } for p in params { mark_s(p.name); } for d in defs { mark_s(d.name); } for k in code_keys { mark_s(k.v); }
    for i in 1024 { mark_s(ints[i]); }
    for s in ev_atoms { mark_s(s); } for s in prop_atoms { mark_s(s); } for s in edit_atoms { mark_s(s); }
    trace_marks();
    for s in styles { if s.fill.is_bmpdata && s.fill.bmp >= 0 { bmark[s.fill.bmp] = true; } }
    // Sweep.
    var alive = 0;
    for i in objs.len {
        let o .= objs[i];
        if !o.live { continue; }
        if o.mark { o.mark = false; alive++; continue; }
        while o.first >= 0 { drop_prop(o.first); }
        o.live = false;
        if o.kind == K_DISP { dos[o.a].obj = -1; }
        o_free.push(i as! i32);
    }
    for d in 1..dos.len { let q .= dos[d]; if q.live && q.removed && !q.mark && !in_exec(d) { q.live = false; if q.draw >= 0 { clear_drawing(q.draw); draw_free.push(q.draw); q.draw = -1; } if q.edit >= 0 { edit_free.push(q.edit); q.edit = -1; } d_free.push(d as! i32); } q.mark = false; }
    dos[0].mark = false;
    for n in nodes.len { if nodes[n].live && !nodes[n].mark { nodes[n].live = false; n_free.push(n as! i32); } nodes[n].mark = false; }
    for b in bmps.len { if !bmps[b].dead && !bmark[b] { free_bmp(b); } }
    // Move the strings that stay together.
    var h: u8[>..] = [];
    for s in S.len {
        let e .= S[s];
        if e.dead { continue; }
        if !smark[s] { e.dead = true; s_free.push(s as! i32); continue; }
        let o = h.len;
        h.append(sheap[e.off..e.off + e.len]);
        e.off = o;
    }
    sheap.clear();
    sheap.append(h);
    rehash(max(4096, atab.len));
    grow_ptab(max(8192, ptab.len));
    alloced = 0;
    gc_objs = max(200000, alive);
    gc_heap = max(16000000, sheap.len * 2);
}
fn in_exec(d: i64) -> bool { dos[d].exec }

// ---- the player --------------------------------------------------------------------------------------------------

fn start_movie(file: const u8[:], url: const u8[:]) -> bool {
    if !boot(file) { return false; }
    while !boot_step(1.0e300) {}
    boot_end(url);
    true
}
// The same in steps, for a window that shows them: boot, boot_step until it says so, boot_end.
var booting = Load { .. };
var boot_file: u8[>..] = [];
fn boot(file: const u8[:]) -> bool { if device_font < 0 { device_font = load_ttf(DEVICE_FONT); } boot_file.clear(); boot_file.append(file); swf_begin(booting, boot_file) }
fn boot_step(until: f64) -> bool { swf_step(booting, boot_file, until) }
fn boot_part() -> f64 { load_part(booting) }
fn boot_end(url: const u8[:]) {
    dos.push(DO { kind: C_NONE, ch: -1, parent: -1, name: -1, obj: -1, path: -1, first: -1, last: -1, next: -1, prev: -1, mat: Mat {}, cx: Cx {}, filters: -1, visible: true, live: true, enext: -1, draw: -1, mask: -1, maskee: -1, edit: -1, hitarea: -1, drop: -1, bmp: -1, reg: -1, vol: 100.0, opaque: -1, .. });
    let m = booting.m;
    main_movie = m;
    max_depth = max(1, script_limit) - 1;
    name_atoms();
    name_atoms2();
    let mv = movies[m];
    stage_w = max(20.0, mv.size.x1 - mv.size.x0); stage_h = max(20.0, mv.size.y1 - mv.size.y0);
    view_w = floor(stage_w / 20.0); view_h = floor(stage_h / 20.0);
    background = mv.bg; has_background = mv.has_bg;
    A.ver = mv.ver;
    init_natives();
    init_classes();
    urls.push(mk(url));
    s_perm = S.len;
    run_imports(m);
    start_ms = clock_ms();
    if mv.as3 { main_file.append(boot_file); boot_file.clear(); start_movie2(m); return; }
    boot_file.clear();
    // The root clip, level 0.
    let d = new_do(C_SPRITE, mv.root, m);
    link(0, d, 0);
    finish_new(d, -1, false, false);
    run_inits(m, d);
    drain();
}
const DEVICE_FONT = embed_file("font.ttf");
fn flash_vars(q: const u8[:]) { if as3_on { flash_args = mk(q); return; } let d = level_clip(0); let old = enter(d); let s = mk(q); decode_vars(dos[d].obj, s); finish_script(old); }

fn frame_ms() -> f64 { 1000.0 / movies[main_movie].fps }
fn run_frame_all() {
    if pending_any { pending_any = false; sweep_pending(0); }
    var prev = -1;
    var d = exec_list;
    while d >= 0 {
        let next = dos[d].enext;
        if dos[d].removed {
            if prev >= 0 { dos[prev].enext = next; } else { exec_list = next; }
            dos[d].exec = false;
            dos[d].enext = -1;
        } else { run_clip(d); prev = d; }
        d = next;
        // Clips made during this pass went to the front and wait for the next one.
        if prev < 0 && d >= 0 && exec_list != d { var q = exec_list; while q >= 0 && dos[q].enext != d { q = dos[q].enext; } prev = q; }
    }
    drain();
    stk.clear();
}
// One frame of the movie, at time now_ms + dt.
fn tick(dt: f64) {
    if as3_on { tick2(dt); return; }
    now_ms += dt;
    asked = 0;
    blink++;
    run_frame_all();
    run_requests();
    bind_all();
    run_timers();
    update_voices();
    for i in ended.len { let l = level_clip(0); if l >= 0 { let old = enter(l); call_method(ended[i].obj, at("onSoundComplete"), Ar { -1, 0 }, 0); finish_script(old); } }
    ended.clear();
    if stage_resized { stage_resized = false; broadcast(stage_obj, "onResize", un(), un(), 0); }
    move_drag();
    update_mouse(false, CH_NONE);
    if alloced > gc_objs || sheap.len > gc_heap { collect(); }
}
