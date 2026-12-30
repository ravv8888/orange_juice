// The display list and the timeline: placing, moving and removing characters,
// gotos, clip events, the action queue, and the properties scripts see.
import std;
import math;
import swf;
import strings;
import vm;

let BIAS = 16384;                              // script depth 0 in timeline depths

struct DO {
    kind: i64, ch: i32, movie: i32, parent: i32, depth: i64, name: i32, obj: i32, path: i32,
    first: i32, last: i32, next: i32, prev: i32,
    mat: Mat, cx: Cx, ratio: f64, clip_depth: i64, blend: u8, filters: i32, cab: bool,
    rot: f64, sx: f64, sy: f64, skew: f64, cached: bool, moved: bool,
    visible: bool, removed: bool, pending: bool, live: bool, mark: bool, by_timeline: bool, hit_only: bool, lockroot: bool,
    frame: i64, pos: i64, playing: bool, inited: bool, ran: bool, place_frame: i64,
    act: i64, act_end: i64, enext: i32,
    draw: i32, mask: i32, maskee: i32, edit: i32, state: u8, down: bool, exec: bool,
    stream: u64, stream_from: i64, hitarea: i32, scroll: Rect, has_scroll: bool, drop: i32, bmp: i32, bsh: i32,
    track: bool, focus_rect: i8, loaded: i64, total: i64, reg: i32, vol: f64, pan: f64, opaque: i64,
}
var dos: DO[>..];                              // [0] is the stage
var d_free: i32[>..<];
var exec_list = -1;
var instances = 0;
var drag = -1; var drag_dx = 0.0; var drag_dy = 0.0; var drag_lock = false; var drag_rect: Rect = Rect { 0.0, 0.0, 0.0, 0.0 };
var mouse_x = 0.0; var mouse_y = 0.0;          // stage twips
var stage_w = 0.0; var stage_h = 0.0;          // twips

fn new_do(kind: i64, ch: i64, movie: i64) -> i64 {
    let d = DO { kind: kind, ch: ch as! i32, movie: movie as! i32, parent: -1, name: -1, obj: -1, path: -1, first: -1, last: -1, next: -1, prev: -1, mat: Mat {}, cx: Cx {}, blend: 1, filters: -1, sx: 100.0, sy: 100.0, visible: true, live: true, playing: true, act: 0, enext: -1, draw: -1, mask: -1, maskee: -1, edit: -1, hitarea: -1, drop: -1, bmp: -1, track: true, focus_rect: -1, reg: -1, vol: 100.0, opaque: -1, .. };
    if d_free.len > 0 { let i = d_free.pop(); dos[i] = d; return i; }
    dos.push(d);
    return dos.len - 1;
}
fn scriptable(kind: i64) -> bool { kind == C_SPRITE || kind == C_BUTTON || kind == C_EDIT || kind == C_VIDEO }
var dummy_obj = -1;
fn disp_obj(d: i64) -> i64 {
    if d >= 0 && dos[d].obj >= 0 { return dos[d].obj; }
    if dummy_obj < 0 || !objs[dummy_obj].live { dummy_obj = new_obj(K_PLAIN, un()); }
    dummy_obj
}
fn last_child(d: i64) -> i32 { dos[d].last }
fn clip_parent(d: i64) -> i64 { let p = dos[d].parent; if p > 0 { p } else { -1 } }
fn root_of(d0: i64) -> i64 { var d = d0; while d >= 0 && dos[d].parent > 0 && !(dos[d].lockroot && dos[d].kind == C_SPRITE) { d = dos[d].parent; } d }
fn level_clip(n: i64) -> i64 { var c = dos[0].first; while c >= 0 { if dos[c].depth == n { return c; } c = dos[c].next; } -1 }
fn level_name(b: const u8[:]) -> i64 {         // "_level3" -> 3, else -1
    if b.len < 6 { return -1; }
    let p = b[..6];
    if !(if A.ver > 6 { p == "_level" || p == "_flash" } else { same_fold(p, "_level") || same_fold(p, "_flash") }) { return -1; }
    var v = 0;
    for c in b[6..] { if c < '0' || c > '9' { break; } v = (v * 10 + (c - '0')) & 0x7FFFFFFF; }
    v
}
fn child_at(d: i64, depth: i64) -> i64 {
    var c = dos[d].last;
    while c >= 0 { if dos[c].depth == depth { return c; } if dos[c].depth < depth { return -1; } c = dos[c].prev; }
    -1
}
fn child_named(d: i64, name: const u8[:], cs: bool) -> i64 {
    var c = dos[d].first;
    while c >= 0 {
        let n = dos[c].name;
        if n >= 0 && !dos[c].hit_only && (if cs { txt(n) == name } else { same_fold(txt(n), name) }) { return c; }
        c = dos[c].next;
    }
    -1
}
recursive fn add_path(o: u8[>..]&, d: i64, slash: bool) {
    let p = clip_parent(d);
    if p < 0 { if slash { if dos[d].depth != 0 { format(o, "_level", dos[d].depth); } } else { format(o, "_level", dos[d].depth); } return; }
    add_path(o, p, slash);
    o.push(if slash { '/' } else { '.' });
    if dos[d].name >= 0 { o.append(txt(dos[d].name)); }
}
fn path_of(d: i64) -> i32 { var o: u8[>..] = []; add_path(o, d, false); return mk(o); }
fn slash_path(d: i64) -> i32 { if clip_parent(d) < 0 { return mk("/"); } var o: u8[>..] = []; add_path(o, d, true); return mk(o); }
fn clip_by_path(s: i64) -> i64 {
    var d = -1;
    var first = true;
    let b = txt(s);
    var i = 0;
    while i <= b.len {
        var e = i;
        while e < b.len && b[e] != '.' { e++; }
        if first { d = level_clip(max(0, level_name(b[i..e]))); first = false; }
        else { d = child_named(d, b[i..e], A.ver > 6); }
        if d < 0 { return -1; }
        i = e + 1;
    }
    if dos[d].kind == C_SPRITE { d } else { -1 }
}

// ---- lists ----------------------------------------------------------------------

fn unlink(d: i64) {
    let q = dos[d];
    if q.parent < 0 { return; }
    if q.prev >= 0 { dos[q.prev].next = q.next; } else { dos[q.parent].first = q.next; }
    if q.next >= 0 { dos[q.next].prev = q.prev; } else { dos[q.parent].last = q.prev; }
    dos[d].next = -1;
    dos[d].prev = -1;
}
fn link(p: i64, d: i64, depth: i64) {
    dos[d].parent = p as! i32;
    dos[d].depth = depth;
    var after = dos[p].last;
    while after >= 0 && dos[after].depth > depth { after = dos[after].prev; }
    dos[d].prev = after;
    if after >= 0 { dos[d].next = dos[after].next; dos[after].next = d as! i32; } else { dos[d].next = dos[p].first; dos[p].first = d as! i32; }
    if dos[d].next >= 0 { dos[dos[d].next].prev = d as! i32; } else { dos[p].last = d as! i32; }
}
fn swap_depth(d: i64, depth: i64) {
    let p = dos[d].parent;
    let old = dos[d].depth;
    if old == depth { return; }
    let o = child_at(p, depth);
    unlink(d);
    if o >= 0 { unlink(o); link(p, o, old); }
    link(p, d, depth);
    dos[d].moved = true;
    dos[d].by_timeline = false;
    if o >= 0 { dos[o].moved = true; }
}

// ---- clip events ------------------------------------------------------------------

let E_LOAD = 1; let E_FRAME = 2; let E_UNLOAD = 4; let E_MOVE = 8; let E_MDOWN = 16; let E_MUP = 32; let E_KDOWN = 64; let E_KUP = 128; let E_DATA = 256;
let E_INIT = 512; let E_PRESS = 1024; let E_RELEASE = 2048; let E_RELOUT = 4096; let E_OVER = 8192; let E_OUT = 16384; let E_DOVER = 32768; let E_DOUT = 65536;
let E_KEY = 131072; let E_CONSTRUCT = 262144;
let E_BUTTON = 0x3FC00;                        // any of these makes a clip act as a button
const EV_NAMES = ["onLoad", "onEnterFrame", "onUnload", "onMouseMove", "onMouseDown", "onMouseUp", "onKeyDown", "onKeyUp", "onData", "", "onPress", "onRelease", "onReleaseOutside", "onRollOver", "onRollOut", "onDragOver", "onDragOut"];
var ev_atoms: i32[17] = [0; 17];
fn event_method(flag: i64) -> i32 {
    let i = ctz(flag as! u64);
    if i > 16 || i == 9 { return -1; }
    if ev_atoms[i] == 0 { ev_atoms[i] = at(EV_NAMES[i]); }
    ev_atoms[i]
}

let PRIO_INIT = 0; let PRIO_CTOR = 1; let PRIO_CODE = 2;
struct Act_ { kind: u8, d: i32, a: i64, b: i64, o: i32, name: i32, unload: bool }   // kind 0 code, 1 construct, 2 method, 3 method with a V argument kept in `held`
var queue0: Act_[>..]; var queue1: Act_[>..]; var queue2: Act_[>..];
var head0 = 0; var head1 = 0; var head2 = 0;
var held: V[>..];
fn queue_code(d: i64, a: i64, b: i64, prio: i64, unload: bool) {
    let q = Act_ { 0, d as! i32, a, b, -1, -1, unload };
    if prio == PRIO_INIT { queue0.push(q); } else { queue2.push(q); }
}
fn queue_method(d: i64, o: i64, name: i64, unload: bool) { queue2.push(Act_ { 2, d as! i32, 0, 0, o as! i32, name as! i32, unload }); }
fn queue_method_args(d: i64, o: i64, name: i64, a: V, b: V, n: i64) {      // held until the queue drains
    let h = held.len;
    held.push(b); held.push(a);
    queue2.push(Act_ { 3, d as! i32, h, n, o as! i32, name as! i32, false });
}

struct Rec { flags: i64, key: i64, a: i64, b: i64, next: i64 }
fn clip_rec(d: i64, p: i64) -> Rec {           // the clip action record at p; next = -1 at the end
    let e = dos[d].act_end;
    if p <= 0 || p >= e { return Rec { 0, 0, 0, 0, -1 }; }
    var r = rd(p, e);
    let fl = if movies[dos[d].movie].ver >= 6 { u32r(r) } else { u16r(r) };
    if fl == 0 { return Rec { 0, 0, 0, 0, -1 }; }
    let n = u32r(r);
    let at_ = r.p;
    var key = 0;
    if fl & E_KEY != 0 { key = u8r(r); }
    Rec { fl, key, r.p, min(at_ + n, e), at_ + n }
}
fn has_event(d: i64, flags: i64) -> bool {
    var p = dos[d].act;
    loop { let c = clip_rec(d, p); if c.next < 0 { return false; } if c.flags & flags != 0 { return true; } p = c.next; }
}
recursive fn dispatch(d: i64, flag: i64, key: i64) -> bool {
    var used = false;
    if dos[d].kind != C_SPRITE { return false; }
    if flag >= E_PRESS && flag <= E_DOUT && dos[d].obj >= 0 {
        let f = label_frame(d, match flag { E_OUT, E_RELOUT => "_up", E_OVER, E_RELEASE, E_DOUT => "_over", _ => "_down" });
        if f > 0 && button_mode(d) { goto_frame(d, f, false); }
    }
    let ver = movies[dos[d].movie].ver;
    if ver < 5 || dos[d].obj < 0 { return false; }
    var p = dos[d].act;
    loop {
        let c = clip_rec(d, p);
        if c.next < 0 { break; }
        p = c.next;
        if c.flags & flag == 0 || flag == E_KEY && c.key != key { continue; }
        if flag == E_KEY { used = true; }
        queue_code(d, c.a, c.b, PRIO_CODE, flag == E_UNLOAD);
    }
    let m = event_method(flag);
    if m >= 0 && ver >= (if flag == E_LOAD || flag == E_FRAME || flag == E_UNLOAD || flag == E_MOVE || flag == E_MDOWN || flag == E_MUP || flag == E_KDOWN || flag == E_KUP || flag == E_DATA { 6 } else { 6 }) {
        if stored_exists(dos[d].obj, m) { queue_method(d, dos[d].obj, m, flag == E_UNLOAD); }
    }
    return used;
}
// Whether anything along the chain has the property, without running getters.
fn stored_exists(o0: i64, name: i64) -> bool {
    var o = o0;
    var n = 0;
    while o >= 0 && n < 256 {
        if find_prop(o, name, movies[main_movie].ver > 6) >= 0 { return true; }
        o = if objs[o].proto.t == OBJ { objs[o].proto.i } else { -1 };
        n++;
    }
    false
}
var main_movie = 0;

fn drain() {
    loop {
        var q = Act_ { 9, 0, 0, 0, 0, 0, false };
        if head0 < queue0.len { q = queue0[head0]; head0++; }
        else if head1 < queue1.len { q = queue1[head1]; head1++; }
        else if head2 < queue2.len { q = queue2[head2]; head2++; }
        if q.kind == 9 { break; }
        if !q.unload && (dos[q.d].removed || dos[q.d].pending) { continue; }
        script_start = clock() * 1000.0;
        halted = false;
        match q.kind {
            0 => { run_action(q.d, q.a, q.b); },
            1 => {
                if q.o >= 0 {
                    let old = enter(q.d);
                    let p = get(q.o, a_prototype);
                    let o = dos[q.d].obj;
                    objs[o].proto = p;
                    var c = dos[q.d].act;
                    ctor_props(o, q.o);
                    finish_script(old);
                    loop { let r = clip_rec(q.d, c); if r.next < 0 { break; } c = r.next; if r.flags & E_CONSTRUCT != 0 { run_action(q.d, r.a, r.b); } }
                    let old2 = enter(q.d);
                    call_fn(q.o, ob(o), Ar { -1, 0 }, 1, 2);
                    finish_script(old2);
                } else {
                    var c = dos[q.d].act;
                    loop { let r = clip_rec(q.d, c); if r.next < 0 { break; } c = r.next; if r.flags & E_CONSTRUCT != 0 { run_action(q.d, r.a, r.b); } }
                }
            },
            2 => { let old = enter(q.d); call_method(q.o, q.name, Ar { -1, 0 }, 1); finish_script(old); },
            _ => {
                let old = enter(q.d);
                push(held[q.a]); push(held[q.a + 1]);
                call_method(q.o, q.name, Ar { stk.len - 1, q.b }, 1);
                finish_script(old);
            },
        }
    }
    queue0.clear(); queue1.clear(); queue2.clear();
    head0 = 0; head1 = 0; head2 = 0;
    held.clear();
}

// ---- placing ------------------------------------------------------------------------

struct PO {
    move: bool, has_ch: bool, id: i64, depth: i64, has_m: bool, m: Mat, has_cx: bool, cx: Cx, ratio: i64, has_name: bool, name: Span,
    clip_depth: i64, act: i64, act_end: i64, blend: i64, cab: i64, visible: i64, has_filters: bool, filters: i32, bg: i64, frame: i64, index: i64,
}
fn read_place(t: Tag) -> PO {
    var r = rd(t.p, t.end);
    var o = PO { m: Mat {}, cx: Cx {}, ratio: -1, clip_depth: -1, blend: -1, cab: -1, visible: -1, filters: -1, bg: -1, .. };
    if t.code == 4 {
        o.has_ch = true;
        o.id = u16r(r); o.depth = u16r(r);
        o.has_m = true; o.m = matr(r);
        if r.p < t.end { o.has_cx = true; o.cx = cxr(r, false); }
        return o;
    }
    let f = u8r(r);
    let g = if t.code != 26 { u8r(r) } else { 0 };
    o.depth = u16r(r);
    if g & 8 != 0 || g & 16 != 0 && f & 2 != 0 && false { cstr(r); }
    o.move = f & 1 != 0;
    if f & 2 != 0 { o.has_ch = true; o.id = u16r(r); }
    if f & 4 != 0 { o.has_m = true; o.m = matr(r); }
    if f & 8 != 0 { o.has_cx = true; o.cx = cxr(r, true); }
    if f & 16 != 0 { o.ratio = u16r(r); }
    if f & 32 != 0 { o.has_name = true; o.name = cstr(r); }
    if f & 64 != 0 { o.clip_depth = u16r(r); }
    if g & 1 != 0 { o.has_filters = true; o.filters = filtersr(r); }
    if g & 2 != 0 { o.blend = u8r(r); }
    if g & 4 != 0 { o.cab = u8r(r); }
    if g & 32 != 0 { o.visible = u8r(r); }
    if g & 64 != 0 { o.bg = rgbar(r) as i64; }
    if f & 128 != 0 {
        u16r(r);
        if r.p < t.end { o.act_end = t.end; o.act = -1; }
        o.act = r.p;                           // the all-flags field sits here; its width depends on the version
        o.act_end = t.end;
    }
    return o;
}
fn filtersr(r: Rd&) -> i32 {
    let n = u8r(r);
    var head = -1; var tail = -1;
    for i in n {
        let k = u8r(r);
        var f = Filter { kind: k as! u8, strength: 1.0, quality: 1, mat: [0.0; 20], next: -1, .. };
        match k {
            0, 2, 1, 3 => {
                if k == 3 { f.color2 = rgbar(r); f.color = rgbar(r); let t = f.color; f.color = f.color2; f.color2 = t; let c1 = f.color; }
                else if k != 1 { f.color = rgbar(r); }
                f.bx = (i32r(r) / 65536.0) as f32; f.by = (i32r(r) / 65536.0) as f32;
                if k == 0 || k == 3 { f.angle = (i32r(r) / 65536.0) as f32; f.dist = (i32r(r) / 65536.0) as f32; }
                if k != 1 { f.strength = (i16r(r) / 256.0) as f32; }
                let b = u8r(r);
                if k == 1 { f.quality = (b >> 3) as! u8; }
                else {
                    f.inner = b & 128 != 0; f.knockout = b & 64 != 0; f.hide = b & 32 == 0;
                    if k == 3 { f.ontop = b & 16 != 0; f.quality = (b & 15) as! u8; f.hide = false; } else { f.quality = (b & 31) as! u8; }
                }
            },
            4, 7 => {
                let c = u8r(r);
                var cols: u32 = 0; var last: u32 = 0;
                for q in c { last = rgbar(r); if q == 0 { cols = last; } }
                for q in c { u8r(r); }
                f.color = last; f.color2 = cols;
                f.bx = (i32r(r) / 65536.0) as f32; f.by = (i32r(r) / 65536.0) as f32; f.angle = (i32r(r) / 65536.0) as f32; f.dist = (i32r(r) / 65536.0) as f32;
                f.strength = (i16r(r) / 256.0) as f32;
                let b = u8r(r);
                f.inner = b & 128 != 0; f.knockout = b & 64 != 0; f.ontop = b & 16 != 0; f.quality = (b & 15) as! u8;
                if k == 4 { f.kind = 2; }
            },
            5 => { let mx = u8r(r); let my = u8r(r); r.p += 8 + mx * my * 4 + 5; },
            6 => { for q in 20 { f.mat[q] = f32_bits(u32r(r) as! u32) as f32; } },
            _ => { return head as! i32; },
        }
        filters.push(f);
        let at_ = filters.len - 1;
        if head < 0 { head = at_; } else { filters[tail].next = at_ as! i32; }
        tail = at_;
    }
    return head as! i32;
}
fn set_matrix(d: i64, m: Mat) {
    let q .= dos[d];
    if q.cached && (m.a != q.mat.a || m.b != q.mat.b || m.c != q.mat.c || m.d != q.mat.d) { q.cached = false; }
    q.mat = m;
}
fn apply_place(d: i64, o: PO&) {
    if !dos[d].moved {
        if o.has_m { set_matrix(d, o.m); }
        if o.has_cx { dos[d].cx = o.cx; }
        if o.ratio >= 0 { dos[d].ratio = o.ratio as f64; }
        if o.blend >= 0 { dos[d].blend = max(1, o.blend) as! u8; }
        if o.cab >= 0 { dos[d].cab = o.cab != 0; }
        if o.visible >= 0 { dos[d].visible = o.visible != 0; }
        if o.has_filters { dos[d].filters = o.filters; }
        if o.bg >= 0 { dos[d].opaque = o.bg; }
    }
}
fn auto_name(d: i64) { instances++; dos[d].name = at(str("instance", instances)); }

// Creates character c as a child of p. `init` is an object whose fields go to a
// clip that a script attaches, or -1.
recursive fn instantiate(p: i64, c: i64, depth: i64, o: PO&) -> i64 {
    if c < 0 { return -1; }
    let k = chars[c].kind;
    if k == C_FONT || k == C_SOUND || k == C_NONE { return -1; }
    let d = new_do(k, c, chars[c].movie);
    replace_at(p, d, depth);
    dos[d].by_timeline = true;
    dos[d].place_frame = dos[p].frame;
    apply_place(d, o);
    if o.has_name { dos[d].name = atom(from_file(o.name, movies[dos[p].movie].ver)); }
    if o.clip_depth >= 0 { dos[d].clip_depth = o.clip_depth; }
    if o.act > 0 && k == C_SPRITE {
        dos[d].act = o.act + (if movies[dos[p].movie].ver >= 6 { 4 } else { 2 });
        dos[d].act_end = o.act_end;
    }
    finish_new(d, -1, false, true);
    if k == C_SPRITE && !dos[d].removed { run_clip(d); }
    return d;
}
recursive fn replace_at(p: i64, d: i64, depth: i64) {
    let old = child_at(p, depth);
    if old >= 0 { unlink(old); discard(old); }
    link(p, d, depth);
}
// Classes that Object.registerClass ties to linkage names. Movies up to
// version 6 and later ones have separate lists.
struct ClassReg { name: i32, f: i32, cs: bool }
var classes_reg: ClassReg[>..];
fn class_of(c: i64) -> i64 {
    let q = chars[c];
    let cs = movies[q.movie].ver > 6;
    for e in exports {
        if e.movie != q.movie || e.id != q.id { continue; }
        let n = D[e.name.a..e.name.b];
        for r in classes_reg { if r.cs == cs && r.f >= 0 && (if cs { txt(r.name) == n } else { same_fold(txt(r.name), n) }) { return r.f; } }
    }
    -1
}
fn register_class(n: i64, f: i64) {
    let cs = movies[dos[A.base].movie].ver > 6;
    for &r in classes_reg { if r.cs == cs && (if cs { txt(r.name) == txt(n) } else { same_fold(txt(r.name), txt(n)) }) { r.f = f as! i32; return; } }
    classes_reg.push(ClassReg { atom(n), f as! i32, cs });
}
// Gives a new display object its name, script object and first events.
recursive fn finish_new(d: i64, init: i64, by_script: bool, run_first: bool) {
    let k = dos[d].kind;
    if !scriptable(k) { return; }
    if dos[d].name < 0 && dos[d].parent > 0 { auto_name(d); }
    let c = dos[d].ch;
    let ctor = if k == C_SPRITE && c >= 0 && classes_reg.len > 0 { class_of(c) } else { -1 };
    let proto = match k { C_SPRITE => PR_CLIP, C_BUTTON => PR_BUTTON, C_EDIT => PR_TEXT, _ => PR_VIDEO };
    let o = new_obj(K_DISP, ob(protos[proto]));
    objs[o].a = d as! i32;
    dos[d].obj = o;
    if ctor >= 0 { let old = enter(d); let p = get(ctor, a_prototype); A = old; objs[o].proto = p; }
    if k == C_SPRITE {
        dos[d].pos = if c >= 0 { chars[c].off } else { 0 };
        dos[d].exec = true;
        dos[d].enext = exec_list as! i32;
        exec_list = d;
        if by_script && run_first { run_clip(d); }
        if init >= 0 {
            let b = stk.len;
            let n = push_keys(init, false);
            var i = stk.len - 1;
            while i >= b { let nm = stk[i].i; let v = get(init, nm); set(o, nm, v); i--; }
            stk.resize(b);
        }
        if ctor >= 0 && by_script {
            ctor_props(o, ctor);
            call_fn(ctor, ob(o), Ar { -1, 0 }, 1, 2);
        } else {
            var p = dos[d].act;
            loop { let q = clip_rec(d, p); if q.next < 0 { break; } p = q.next; if q.flags & E_INIT != 0 { queue_code(d, q.a, q.b, PRIO_INIT, false); } }
            queue1.push(Act_ { 1, d as! i32, 0, 0, ctor as! i32, -1, false });
        }
    } else if k == C_EDIT { new_edit(d); if edits[dos[d].edit].var_name >= 0 { bind_edit(dos[d].edit); } }
    else if k == C_BUTTON { button_state(d, 1); }
}
recursive fn wants_unload(d: i64) -> bool {
    if dos[d].kind == C_SPRITE && dos[d].obj >= 0 && (has_event(d, E_UNLOAD) || stored_exists(dos[d].obj, event_method(E_UNLOAD))) { return true; }
    var c = dos[d].first;
    while c >= 0 { if wants_unload(c) { return true; } c = dos[c].next; }
    false
}
var pending_any = false;
recursive fn set_pending(d: i64) {
    var c = dos[d].first;
    while c >= 0 { let n = dos[c].next; set_pending(c); c = n; }
    dos[d].pending = true;
    dispatch(d, E_UNLOAD, 0);
}
fn remove_child(d: i64) {
    if dos[d].removed || dos[d].pending { return; }
    if dos[d].kind != C_SHAPE && wants_unload(d) {
        // Kept until the end of the frame, out of the way at a negative depth.
        let p = dos[d].parent;
        set_pending(d);
        unlink(d);
        link(p, d, -dos[d].depth - 1);
        pending_any = true;
        return;
    }
    unlink(d);
    discard(d);
}
recursive fn discard(d: i64) {
    if dos[d].removed { return; }
    var c = dos[d].first;
    while c >= 0 { let n = dos[c].next; discard(c); c = n; }
    if dos[d].kind == C_SPRITE && !dos[d].pending { dispatch(d, E_UNLOAD, 0); }
    if dos[d].obj >= 0 { dos[d].path = path_of(d); }
    dos[d].removed = true;
    if dos[d].mask >= 0 { dos[dos[d].mask].maskee = -1; dos[d].mask = -1; }
    if dos[d].maskee >= 0 { dos[dos[d].maskee].mask = -1; dos[d].maskee = -1; }
    if drag == d { drag = -1; }
    if focus == d { focus = -1; }
    if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    if dos[d].edit >= 0 { drop_edit(d); }
}
recursive fn sweep_pending(d: i64) {
    var c = dos[d].first;
    while c >= 0 {
        let n = dos[c].next;
        if dos[c].pending { unlink(c); discard(c); } else { sweep_pending(c); }
        c = n;
    }
}
fn remove_by_script(d: i64) {
    let k = dos[d].depth;
    // Timeline depths are protected; what a script put at 0 or above can go.
    if k >= BIAS && k < 2130706416 && dos[d].parent > 0 && !dos[d].removed { remove_child(d); }
}

// ---- the timeline ----------------------------------------------------------------------

fn total_frames(d: i64) -> i64 {
    let c = dos[d].ch;
    if c < 0 { return 1; }
    if c == movies[dos[d].movie].root { return max(1, movies[dos[d].movie].frames); }
    max(1, chars[c].n)
}
fn real_frames(d: i64) -> i64 { let c = dos[d].ch; if c < 0 { 1 } else { max(1, chars[c].n) } }
fn frames_ready(d: i64) -> i64 { real_frames(d) }

recursive fn run_clip(d: i64) {                // one tick of a clip
    if movies[dos[d].movie].as3 && false { return; }
    let first = !dos[d].inited;
    let root_first = first && dos[d].parent == 0 && dos[d].reg != -2;
    if first { if !root_first { dispatch(d, E_LOAD, 0); } dos[d].inited = true; }
    else { dispatch(d, E_FRAME, 0); }
    if dos[d].playing && !dos[d].removed { run_frame(d, true, true); }
    if root_first && dos[d].obj >= 0 { queue_method(d, dos[d].obj, event_method(E_LOAD), false); }
}
recursive fn run_frame(d: i64, display: bool, sounds: bool) {
    let c = dos[d].ch;
    if c < 0 { return; }
    let n = real_frames(d);
    if dos[d].frame < n { dos[d].frame++; }
    else if n > 1 && !chars[c].noend { run_goto(d, 1, true); return; }
    else if n > 1 { return; } else { dos[d].playing = false; }
    let end = chars[c].end;
    var p = dos[d].pos;
    let m = dos[d].movie;
    while p < end {
        let t = next_tag(p, end);
        p = t.end;
        match t.code {
            0 => { p = end; },
            1 => { break; },
            12 => { queue_code(d, t.p, t.end, PRIO_CODE, false); },
            4, 26, 70, 94 => { if display { place(d, t); } },
            5, 28 => { if display { let dp = remove_depth(t); let q = child_at(d, dp); if q >= 0 { remove_child(q); } } },
            9 => { if dos[d].parent == 0 && dos[d].depth == 0 { var r = rd(t.p, t.end); background = rgbr(r); has_background = true; } },
            15, 89 => { if sounds { start_sound_tag(m, t); } },
            19 => { if sounds { stream_block(d); } },
            _ => {},
        }
    }
    if dos[d].stream != 0 && !voice_on(dos[d].stream) { dos[d].stream = 0; }
    dos[d].pos = p;
}
var background: u32 = 0xFFFFFFFF; var has_background = false;
fn remove_depth(t: Tag) -> i64 { var r = rd(t.p, t.end); if t.code == 5 { u16r(r); } u16r(r) }
fn place(d: i64, t: Tag) {
    var o = read_place(t);
    let c = child_at(d, o.depth);
    if o.has_ch && !o.move { if c < 0 { instantiate(d, char_of(dos[d].movie, o.id), o.depth, o); } else { trace(mk(str("Warning: Failed to place object at depth ", o.depth, ".")), false); } }
    else if c >= 0 {
        if o.has_ch { swap_char(c, char_of(dos[d].movie, o.id)); apply_place(c, o); dos[c].place_frame = dos[d].frame; }
        else { apply_place(c, o); }
    }
}
fn swap_char(d: i64, c: i64) {
    if c < 0 || scriptable(dos[d].kind) || scriptable(chars[c].kind) { return; }
    dos[d].ch = c as! i32;
    dos[d].kind = chars[c].kind;
}

var gotos: PO[>..<];
recursive fn run_goto(d: i64, frame: i64, implicit: bool) {
    let before = dos[d].frame;
    if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    let c = dos[d].ch;
    let rewind = frame <= dos[d].frame;
    if rewind { dos[d].pos = chars[c].off; dos[d].frame = 0; }
    let from = dos[d].frame;
    let base = gotos.len;
    let end = chars[c].end;
    let goal = min(frame, real_frames(d));
    var index = 0;
    var fpos = dos[d].pos;
    var p = dos[d].pos;
    while dos[d].frame < goal && p < end {
        dos[d].frame++;
        fpos = p;
        while p < end {
            let t = next_tag(p, end);
            p = t.end;
            if t.code == 1 || t.code == 0 { break; }
            if t.code == 4 || t.code == 26 || t.code == 70 || t.code == 94 {
                var o = read_place(t);
                o.frame = dos[d].frame;
                index++;
                o.index = index;
                if rewind && o.has_ch {
                    // What the tag leaves out is the default again, not what is there now.
                    o.has_m = true; o.has_cx = true;
                    if o.ratio < 0 { o.ratio = 0; }
                    if o.blend < 0 { o.blend = 1; }
                    if !o.has_filters { o.has_filters = true; }
                    if o.cab < 0 { o.cab = 0; }
                    if o.visible < 0 { o.visible = 1; }
                }
                merge_goto(base, o);
            } else if t.code == 5 || t.code == 28 {
                let dp = remove_depth(t);
                var i = base;
                while i < gotos.len { if gotos[i].depth == dp { gotos.remove_at(i); break; } i++; }
                if !rewind { let q = child_at(d, dp); if q >= 0 { remove_child(q); } }
            }
        }
    }
    let hit = dos[d].frame == frame;
    if rewind {
        var q = dos[d].first;
        while q >= 0 {
            let n = dos[q].next;
            if !dos[q].pending && !dos[q].hit_only && !survives(q, base, frame) { remove_child(q); }
            q = n;
        }
    }
    let count = gotos.len;
    // Children of earlier frames first, then this frame's own actions, then its children.
    for i in base..count { if gotos[i].frame < frame { do_goto(d, i, rewind); } }
    if hit {
        dos[d].frame--;
        dos[d].pos = fpos;
        if !dos[d].removed { run_frame_same(d, frame != before); }
    } else { dos[d].frame = goal; dos[d].pos = p; }
    for i in base..count { if gotos[i].frame >= frame { do_goto(d, i, rewind); } }
    gotos.resize(base);
}
// The target frame again, without its display tags.
recursive fn run_frame_same(d: i64, sounds: bool) {
    dos[d].frame++;
    let c = dos[d].ch;
    let end = chars[c].end;
    var p = dos[d].pos;
    while p < end {
        let t = next_tag(p, end);
        p = t.end;
        match t.code {
            0, 1 => { break; },
            12 => { queue_code(d, t.p, t.end, PRIO_CODE, false); },
            15, 89 => { if sounds { start_sound_tag(dos[d].movie, t); } },
            19 => { if sounds { stream_block(d); } },
            _ => {},
        }
    }
    dos[d].pos = p;
}
fn merge_goto(base: i64, o: PO&) {
    for i in base..gotos.len {
        let g .= gotos[i];
        if g.depth != o.depth { continue; }
        if o.has_ch { g.has_ch = true; g.id = o.id; g.frame = o.frame; g.move = g.move && o.move; }
        if o.has_m { g.has_m = true; g.m = o.m; }
        if o.has_cx { g.has_cx = true; g.cx = o.cx; }
        if o.ratio >= 0 { g.ratio = o.ratio; }
        if o.has_name { g.has_name = true; g.name = o.name; }
        if o.clip_depth >= 0 { g.clip_depth = o.clip_depth; }
        if o.act > 0 { g.act = o.act; g.act_end = o.act_end; }
        if o.blend >= 0 { g.blend = o.blend; }
        if o.cab >= 0 { g.cab = o.cab; }
        if o.visible >= 0 { g.visible = o.visible; }
        if o.has_filters { g.has_filters = true; g.filters = o.filters; }
        return;
    }
    gotos.push(o);
}
fn survives(q: i64, base: i64, frame: i64) -> bool {
    let o = dos[q];
    if o.depth >= BIAS && o.kind != C_MORPH { return true; }
    for i in base..gotos.len {
        let g = gotos[i];
        if g.depth != o.depth { continue; }
        if !o.by_timeline { return false; }
        if !g.has_ch || char_of(o.movie, g.id) != o.ch && !(o.ch >= 0 && chars[o.ch].id == g.id) { return false; }
        if g.ratio >= 0 && g.ratio as f64 != o.ratio { return false; }
        if g.clip_depth >= 0 && g.clip_depth != o.clip_depth { return false; }
        if !scriptable(o.kind) { return true; }
        return true;
    }
    false
}
recursive fn do_goto(d: i64, i: i64, rewind: bool) {
    var o = gotos[i];
    if dos[d].removed { return; }
    let c = child_at(d, o.depth);
    if c >= 0 && (rewind || !o.has_ch) { apply_place(c, o); return; }
    if c >= 0 && o.has_ch && o.move { swap_char(c, char_of(dos[d].movie, o.id)); apply_place(c, o); dos[c].place_frame = o.frame; return; }
    if o.has_ch && c < 0 {
        let q = instantiate(d, char_of(dos[d].movie, o.id), o.depth, o);
        if q >= 0 { dos[q].place_frame = o.frame; }
    }
}
recursive fn goto_frame(d: i64, f0: i64, playing: bool) {
    if dos[d].kind != C_SPRITE || dos[d].ch < 0 { return; }
    let f = max(1, f0);
    dos[d].playing = playing;
    if !playing && dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    if f != dos[d].frame { run_goto(d, f, false); }
}
fn next_frame(d: i64) { if dos[d].kind == C_SPRITE && dos[d].frame < real_frames(d) { goto_frame(d, dos[d].frame + 1, false); } else { stop(d); } }
fn prev_frame(d: i64) { if dos[d].kind == C_SPRITE && dos[d].frame > 1 { goto_frame(d, dos[d].frame - 1, false); } else { stop(d); } }
fn play(d: i64) { if dos[d].kind == C_SPRITE && real_frames(d) > 1 { dos[d].playing = true; } }
fn stop(d: i64) { dos[d].playing = false; if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; } }
fn label_frame(d: i64, name: const u8[:]) -> i64 { if dos[d].kind != C_SPRITE || dos[d].ch < 0 { -1 } else { find_label(dos[d].ch, name, true) } }
fn frame_of(d: i64, v: V) -> i64 {             // a frame number or label, for WaitForFrame
    if v.t == NUM { return to_i32(v.n); }
    let s = to_s(v);
    let n = str_num(s, 7);
    if is_nan(n) { label_frame(d, txt(s)) } else { to_i32(n) }
}
// gotoAndPlay and friends: numbers, labels, and "clip:label" paths.
fn goto_value(c0: i64, v: V, playing: bool, bias: i64) {
    if v.t == NUM && v.n == trunc(v.n) {
        // Zero and below do nothing; past the end means the last frame.
        let k = to_i32(v.n);
        let f = if k == -2147483648 { 0xFFFF } else { k + bias };
        if f > 0 { goto_frame(c0, min(f, 0xFFFF), playing); }
        return;
    }
    let s = to_s(v);
    var c = c0;
    let k = last_sep(txt(s), true);
    if k >= 0 { let q = obj_disp(resolve_path(root_of(c0), disp_obj(c0), upto(s, k), true, true)); if q < 0 { return; } c = q; }
    if dos[c].kind != C_SPRITE { return; }
    let l = label_frame(c, txt(s)[k + 1..]);
    if l > 0 { goto_frame(c, l + (if bias > 0 { bias } else { 0 }), playing); return; }
    let n, e = parse_num(txt(s)[k + 1..]);
    if e == S[s].len - k - 1 && e > 0 && !is_nan(n) { goto_frame(c, to_i32(n) + bias, playing); }
}
recursive fn call_frame(v: V) {
    var c = target_or_root();
    var f = -1;
    if v.t == NUM { f = to_i32(v.n); }
    else {
        let s = to_s(v);
        let k = last_sep(txt(s), true);
        if k >= 0 { let q = obj_disp(resolve_path(root_of(c), disp_obj(c), upto(s, k), true, true)); if q < 0 { return; } c = q; }
        let n, e = parse_num(txt(s)[k + 1..]);
        f = if e == S[s].len - k - 1 && e > 0 { to_i32(n) } else { label_frame(c, txt(s)[k + 1..]) };
    }
    if dos[c].kind != C_SPRITE || dos[c].ch < 0 || f < 1 || f > chars[dos[c].ch].n { return; }
    var p = frame_pos[chars[dos[c].ch].a + f - 1];
    let end = chars[dos[c].ch].end;
    while p < end {
        let t = next_tag(p, end);
        p = t.end;
        if t.code <= 1 { break; }
        if t.code == 12 {
            let old = A;
            A.base = c as! i32; A.target = c as! i32; A.this = ob(disp_obj(c)); A.nr = 0; A.pool = -1;
            A.scope = new_scope(global_scope, disp_obj(c), 1);
            depth++;
            run(t.p, t.end);
            depth--;
            A = old;
        }
    }
}

// ---- buttons ----------------------------------------------------------------------------

// States: 1 up, 2 over, 4 down, 8 hit.
fn button_state(d: i64, s: i64) {
    if dos[d].state == s { return; }
    dos[d].state = s as! u8;
    let c = dos[d].ch;
    let ch = chars[c];
    var r = rd(ch.off, ch.end);
    if ch.tag == 34 { dos[d].track = true; u8r(r); u16r(r); }
    // Mark, place, then drop whatever this state does not use.
    var q = dos[d].first;
    while q >= 0 { dos[q].mark = dos[q].hit_only; q = dos[q].next; }
    var first_time = dos[d].first < 0;
    loop {
        let f = u8r(r);
        if f == 0 || r.p > ch.end { break; }
        let id = u16r(r); let dp = u16r(r);
        var o = PO { has_m: true, m: matr(r), cx: Cx {}, ratio: -1, clip_depth: -1, blend: -1, cab: -1, visible: -1, filters: -1, bg: -1, .. };
        if ch.tag == 34 {
            o.cx = cxr(r, true); o.has_cx = true;
            if f & 16 != 0 { o.has_filters = true; o.filters = filtersr(r); }
            if f & 32 != 0 { o.blend = u8r(r); }
        } else if ch.b > 0 { o.has_cx = true; }
        let cc = char_of(ch.movie, id);
        if cc < 0 { continue; }
        if f & s != 0 {
            let e = child_at(d, dp);
            if e >= 0 && dos[e].ch == cc { apply_place(e, o); dos[e].mark = true; }
            else { let e2 = instantiate(d, cc, dp, o); if e2 >= 0 { dos[e2].mark = true; } }
        }
        if f & 8 != 0 && first_time {
            let e = instantiate(d, cc, dp + 100000, o);
            if e >= 0 { dos[e].hit_only = true; dos[e].mark = true; }
        }
    }
    q = dos[d].first;
    while q >= 0 { let n = dos[q].next; if !dos[q].mark { unlink(q); discard(q); } dos[q].mark = false; q = n; }
}
// Queues the button's own actions for a condition mask or a key.
fn button_actions(d: i64, cond: i64, key: i64) -> bool {
    let ch = chars[dos[d].ch];
    var r = rd(ch.off, ch.end);
    let p = dos[d].parent;
    var used = false;
    if ch.tag == 7 {
        loop { let f = u8r(r); if f == 0 || r.p > ch.end { break; } r.p += 4; matr(r); }
        if cond == 8 { queue_code(p, r.p, ch.end, PRIO_CODE, false); used = true; }
        return used;
    }
    u8r(r);
    let base = r.p;
    let off = u16r(r);
    if off == 0 { return false; }
    r.p = base + off;
    while r.p < ch.end {
        let at_ = r.p;
        let n = u16r(r);
        let f = u16r(r);
        let e = if n == 0 { ch.end } else { min(ch.end, at_ + n) };
        if cond != 0 && f & cond != 0 || key > 0 && f >> 9 == key { queue_code(p, r.p, e, PRIO_CODE, false); used = true; }
        if n == 0 { break; }
        r.p = at_ + n;
    }
    used
}

// ---- transforms and properties --------------------------------------------------------------

fn cache_rot(d: i64) {
    let q .= dos[d];
    if q.cached { return; }
    let rx = atan2(q.mat.b, q.mat.a);
    let ry = atan2(-q.mat.c, q.mat.d);
    q.rot = degrees(rx);
    q.sx = sqrt(q.mat.a * q.mat.a + q.mat.b * q.mat.b) * 100.0;
    q.sy = sqrt(q.mat.c * q.mat.c + q.mat.d * q.mat.d) * 100.0;
    q.skew = ry - rx;
    q.cached = true;
}
fn from_rot(d: i64) {
    let q .= dos[d];
    let r = radians(q.rot);
    let s = r + q.skew;
    q.mat.a = f16(cos(r) * q.sx / 100.0);
    q.mat.b = f16(sin(r) * q.sx / 100.0);
    q.mat.c = f16(-sin(s) * q.sy / 100.0);
    q.mat.d = f16(cos(s) * q.sy / 100.0);
}
fn f16(x: f64) -> f64 { if is_finite(x) { trunc(x * 65536.0 + (if x < 0.0 { -0.5 } else { 0.5 })) / 65536.0 } else { 0.0 } }

var engine_bounds = false;                     // scripts see a morph's starting size
recursive fn own_bounds(d: i64) -> Rect {      // in the object's own space, twips
    let o = dos[d];
    var b = norect();
    match o.kind {
        C_SHAPE, C_TEXT, C_VIDEO => { if o.ch >= 0 { b = chars[o.ch].bounds; } },
        C_MORPH => {
            let t = if engine_bounds { o.ratio / 65535.0 } else { 0.0 };
            let p = chars[o.ch].bounds; let q = chars[o.ch].bounds2;
            b = Rect { lerp(p.x0, q.x0, t), lerp(p.y0, q.y0, t), lerp(p.x1, q.x1, t), lerp(p.y1, q.y1, t) };
        },
        C_BITMAP => { let k = if o.bmp >= 0 { o.bmp as i64 } else { char_bmp(o.ch) }; if k >= 0 { b = Rect { 0.0, 0.0, bmps[k].w * 20.0, bmps[k].h * 20.0 }; } },
        C_EDIT => { b = edit_bounds(d); },
        _ => {},
    }
    if o.draw >= 0 { join_rect(b, draw_bounds(o.draw)); }
    b
}
recursive fn bounds_in(d: i64, m: Mat) -> Rect {
    var b = map_twips(m, own_bounds(d));
    var c = dos[d].first;
    while c >= 0 {
        if !dos[c].hit_only { join_rect(b, bounds_in(c, mul(m, dos[c].mat))); }
        c = dos[c].next;
    }
    b
}
fn map_twips(m: Mat, r: Rect) -> Rect { if valid(r) { let q = map_rect(m, r); Rect { round_even(q.x0), round_even(q.y0), round_even(q.x1), round_even(q.y1) } } else { r } }
fn round_even(x: f64) -> f64 { let f = floor(x + 0.5); if f - x == 0.5 && f % 2.0 != 0.0 { f - 1.0 } else { f } }
fn to_stage(d0: i64) -> Mat { var m = dos[d0].mat; var d = dos[d0].parent; while d > 0 { m = mul(dos[d].mat, m); d = dos[d].parent; } m }
fn stage_visible(d0: i64) -> bool { var d = d0; while d > 0 { if !dos[d].visible || dos[d].removed { return false; } d = dos[d].parent; } true }

const PROP_NAMES = ["_x", "_y", "_xscale", "_yscale", "_currentframe", "_totalframes", "_alpha", "_visible", "_width", "_height", "_rotation", "_target", "_framesloaded", "_name", "_droptarget", "_url", "_highquality", "_focusrect", "_soundbuftime", "_quality", "_xmouse", "_ymouse"];
var prop_atoms: i32[22] = [-1; 22];
fn init_props() { for i in 22 { prop_atoms[i] = at(PROP_NAMES[i]); } }
fn prop_index(name: i64) -> i64 {
    if S[name].len < 2 || sheap[S[name].off] != '_' { return -1; }
    let f = folded(name);
    for i in 22 { if prop_atoms[i] == f { return i; } }
    -1
}
var high_quality = 1;
var focus_rects = true;
var sound_buf = 5.0;
let QUALITIES = ["LOW", "MEDIUM", "HIGH", "BEST"];
var quality = 2;

fn px2(v: f64) -> f64 { v / 20.0 }
fn get_prop(d: i64, i: i64) -> V {
    let o = dos[d];
    match i {
        0 => num(o.mat.tx / 20.0),
        1 => num(o.mat.ty / 20.0),
        2 => { cache_rot(d); num(dos[d].sx) },
        3 => { cache_rot(d); num(dos[d].sy) },
        4 => if o.kind == C_SPRITE { int(max(o.frame, 0)) } else { un() },
        5 => if o.kind == C_SPRITE { int(total_frames(d)) } else { un() },
        6 => num(o.cx.am * 100.0),
        7 => boo(o.visible),
        8 => { let b = bounds_in(d, o.mat); num(if valid(b) { (b.x1 - b.x0) / 20.0 } else { 0.0 }) },
        9 => { let b = bounds_in(d, o.mat); num(if valid(b) { (b.y1 - b.y0) / 20.0 } else { 0.0 }) },
        10 => { cache_rot(d); num(norm_deg(dos[d].rot)) },
        11 => st(slash_path(d)),
        12 => if o.kind == C_SPRITE { int(min(real_frames(d), total_frames(d))) } else { un() },
        13 => st(if o.name >= 0 { o.name } else { a_empty }),
        14 => if o.drop >= 0 && !dos[o.drop].removed { st(slash_path(o.drop)) } else if A.ver < 6 { un() } else { st(a_empty) },
        15 => st(movie_url(o.movie)),
        16 => int(if quality == 3 { 2 } else if quality == 2 { 1 } else { 0 }),
        17 => if A.ver <= 5 { int(if focus_rects { 1 } else { 0 }) } else if o.parent == 0 { boo(focus_rects) } else if o.focus_rect < 0 { nul() } else { boo(o.focus_rect != 0) },
        18 => num(sound_buf),
        19 => txtv(QUALITIES[quality]),
        20 => { let m, ok = invert(to_stage(d)); num(if ok { trunc(px(m, mouse_x, mouse_y)) / 20.0 } else { 0.0 }) },
        21 => { let m, ok = invert(to_stage(d)); num(if ok { trunc(py(m, mouse_x, mouse_y)) / 20.0 } else { 0.0 }) },
        _ => un(),
    }
}
fn norm_deg(x: f64) -> f64 { if !is_finite(x) { return NAN; } var r = x % 360.0; if r > 180.0 { r -= 360.0; } if r < -180.0 { r += 360.0; } r }
fn twips(x: f64) -> f64 { if is_inf(x) { -107374182.4 * 20.0 } else { clamp(trunc(x * 20.0), -2147483648.0, 2147483647.0) } }
recursive fn set_prop(d: i64, i: i64, v: V) {
    if i == 13 {
        let w = if v.t == NUM && is_nan(v.n) && A.ver >= 7 { int(0) } else { v };
        let s = to_s(w);
        dos[d].name = atom(s);
        return;
    }
    if i == 19 { let s = to_s(v); for k in 4 { if same_fold(txt(s), QUALITIES[k]) { quality = k; } } return; }
    if nullish(v) { return; }
    let n = to_num(v);
    if is_nan(n) { return; }
    let o .= dos[d];
    match i {
        0 => { o.mat.tx = twips(n); o.moved = true; },
        1 => { o.mat.ty = twips(n); o.moved = true; },
        2 => { cache_rot(d); o.moved = true; if o.sx != n { o.sx = n; from_rot(d); } },
        3 => { cache_rot(d); o.moved = true; if o.sy != n { o.sy = n; from_rot(d); } },
        6 => { o.cx.am = trunc((if is_inf(n) { 0.0 } else { n }) * 2.56) / 256.0; o.moved = true; },
        7 => { o.visible = n != 0.0; },
        8, 9 => {
            let b = bounds_in(d, Mat {});
            let w = if valid(b) { (b.x1 - b.x0) / 20.0 } else { 0.0 }; let h = if valid(b) { (b.y1 - b.y0) / 20.0 } else { 0.0 };
            if o.kind == C_EDIT { edit_resize(d, if i == 8 { n } else { -1.0 }, if i == 9 { n } else { -1.0 }); return; }
            let asp = h / w;
            cache_rot(d);
            var tx = 0.0; var ty = 0.0;
            if w != 0.0 { tx = n / w; ty = n / h; }
            let px_ = o.sx / 100.0; let py_ = o.sy / 100.0;
            let c = abs(cos(radians(o.rot))); let s = abs(sin(radians(o.rot)));
            var nx = 0.0; var ny = 0.0;
            if i == 8 {
                nx = asp * (c * tx + s * ty) / ((c + asp * s) * (asp * c + s));
                ny = (s * px_ + asp * c * py_) / (asp * c + s);
            } else {
                nx = (asp * c * px_ + s * py_) / (asp * c + s);
                ny = asp * (s * tx + c * ty) / ((c + asp * s) * (asp * c + s));
            }
            o.sx = (if is_finite(nx) { nx } else { 0.0 }) * 100.0;
            o.sy = (if is_finite(ny) { ny } else { 0.0 }) * 100.0;
            from_rot(d);
            o.moved = true;
        },
        10 => { cache_rot(d); o.moved = true; if o.rot != n { o.rot = n; from_rot(d); } },
        16 => { quality = if n > 1.5 { 3 } else if n == 0.0 { 0 } else { 2 }; },
        17 => { if A.ver <= 5 || o.parent == 0 { focus_rects = n != 0.0; } else { o.focus_rect = if n != 0.0 { 1 } else { 0 }; } },
        18 => { sound_buf = n; },
        _ => {},
    }
}
// The names a display object answers to besides its own properties.
fn path_prop(d: i64, name: i64) -> bool, V {
    if A.ver < 5 || S[name].len < 5 || sheap[S[name].off] != '_' { return false, un(); }
    let n = if A.ver > 6 { name } else { folded(name) as i64 };
    if n == a_root { return true, ob(disp_obj(root_of(d))); }
    if n == a_parent { let p = clip_parent(d); return true, if p >= 0 { ob(disp_obj(p)) } else { un() }; }
    if n == a_global && A.ver >= 6 { return true, ob(global_obj); }
    let l = level_name(txt(name));
    if l >= 0 { let c = level_clip(l); return true, if c >= 0 { ob(disp_obj(c)) } else { un() }; }
    return false, un();
}
fn disp_get(d: i64, name: i64) -> bool, V {
    let ok, v = path_prop(d, name);
    if ok { return true, v; }
    if dos[d].first >= 0 { let c = child_named(d, txt(name), A.ver > 6); if c >= 0 { return true, child_value(c); } }
    let i = prop_index(name);
    if i >= 0 { let r = get_prop(d, i); return true, r; }
    if dos[d].kind == C_EDIT { let e, r = edit_get(d, name); return e, r; }
    if dos[d].kind == C_SPRITE { let e, r = clip_extra(d, name); return e, r; }
    return false, un();
}
fn disp_has(d: i64, name: i64) -> bool {
    if prop_index(name) >= 0 { return true; }
    if dos[d].first >= 0 && child_named(d, txt(name), A.ver > 6) >= 0 { return true; }
    let ok, v = path_prop(d, name);
    ok
}
fn disp_set(d: i64, name: i64, v: V) -> bool {
    let i = prop_index(name);
    if i >= 0 { set_prop(d, i, v); return true; }
    if dos[d].kind == C_EDIT { return edit_set(d, name, v); }
    if dos[d].kind == C_SPRITE { return clip_extra_set(d, name, v); }
    if dos[d].kind == C_BUTTON { return button_extra_set(d, name, v); }
    false
}
var a_lockroot: i32 = 0; var a_blend: i32 = 0; var a_cab: i32 = 0; var a_filters: i32 = 0; var a_scrollrect: i32 = 0;
var a_transform: i32 = 0; var a_opaque: i32 = 0; var a_scale9: i32 = 0; var a_hitarea: i32 = 0;
const BLENDS = ["", "normal", "layer", "multiply", "screen", "lighten", "darken", "difference", "add", "subtract", "invert", "alpha", "erase", "overlay", "hardlight"];
fn clip_extra(d: i64, name: i64) -> bool, V {
    if name == a_lockroot { return true, boo(dos[d].lockroot); }
    if name == a_transform { return true, new_transform(d); }
    let v8 = movies[main_movie].ver >= 8 || true;
    if name == a_blend { return v8, txtv(BLENDS[min(dos[d].blend, 14)]); }
    if name == a_cab { return v8, boo(dos[d].cab || dos[d].filters >= 0); }
    if name == a_filters { return v8, filter_array(dos[d].filters); }
    if name == a_opaque { return v8, if dos[d].opaque >= 0 { int(dos[d].opaque & 0xFFFFFF) } else { un() }; }
    if name == a_scrollrect { return v8, if dos[d].has_scroll { let s = dos[d].scroll; new_rect(s.x0 / 20.0, s.y0 / 20.0, (s.x1 - s.x0) / 20.0, (s.y1 - s.y0) / 20.0) } else { un() }; }
    return false, un();
}
fn button_extra_set(d: i64, name: i64, v: V) -> bool { if name == a_blend || name == a_cab || name == a_filters { return clip_extra_set(d, name, v); } false }
fn clip_extra_set(d: i64, name: i64, v: V) -> bool {
    if name == a_lockroot { dos[d].lockroot = to_bool(v); return true; }
    if name == a_blend {
        if nullish(v) { dos[d].blend = 1; }
        else if v.t == NUM { let n = to_i32(v.n) & 255; if n >= 1 && n <= 14 { dos[d].blend = n as! u8; } }
        else if v.t == STR { for i in 15 { if i > 0 && txt(v.i) == BLENDS[i] { dos[d].blend = i as! u8; } } }
        return true;
    }
    if name == a_cab { if v.t == BOO { dos[d].cab = v.i != 0; } return true; }
    if name == a_filters { dos[d].filters = filters_of(v); return true; }
    if name == a_opaque { dos[d].opaque = if nullish(v) { -1 } else { to_int(v) & 0xFFFFFF | 0xFF000000 }; return true; }
    if name == a_transform { copy_transform(d, v); return true; }
    if name == a_scrollrect {
        if v.t != OBJ { dos[d].has_scroll = false; return true; }
        let x = to_num(get(v.i, a_x)); let y = to_num(get(v.i, a_y)); let w = to_num(get(v.i, a_width)); let h = to_num(get(v.i, a_height));
        dos[d].has_scroll = true;
        dos[d].scroll = Rect { trunc(x) * 20.0, trunc(y) * 20.0, trunc(x + w) * 20.0, trunc(y + h) * 20.0 };
        return true;
    }
    false
}

// ---- clips made by scripts --------------------------------------------------------------------

fn attach(p: i64, c: i64, name: i64, depth: i64, init: i64) -> i64 {
    if depth < 0 || depth > 2130706428 { return -1; }
    let d = new_do(if c >= 0 { chars[c].kind } else { C_SPRITE }, c, if c >= 0 { chars[c].movie } else { dos[p].movie });
    replace_at(p, d, depth);
    dos[d].name = atom(name);
    if c < 0 { dos[d].frame = 1; dos[d].playing = false; }
    finish_new(d, init, true, true);
    if c < 0 { dos[d].frame = 1; }
    return d;
}
fn duplicate_clip(d: i64, name: i64, depth: i64, init: i64) -> i64 {
    let p = dos[d].parent;
    if p < 0 || depth < 0 || depth > 2130706428 { return -1; }
    let n = new_do(dos[d].kind, dos[d].ch, dos[d].movie);
    replace_at(p, n, depth);
    dos[n].name = atom(name);
    dos[n].mat = dos[d].mat;
    dos[n].cx = dos[d].cx;
    dos[n].act = dos[d].act;
    dos[n].act_end = dos[d].act_end;
    dos[n].blend = dos[d].blend;
    dos[n].filters = dos[d].filters;
    if dos[d].draw >= 0 { dos[n].draw = copy_drawing(dos[d].draw) as! i32; }
    if dos[d].ch < 0 { dos[n].frame = 1; }
    finish_new(n, init, true, true);
    return n;
}
fn start_drag(d: i64, lock: bool, b: Rect) {
    drag = d;
    drag_lock = lock;
    drag_rect = b;
    if !lock {
        let m, ok = invert(if dos[d].parent > 0 { to_stage(dos[d].parent) } else { Mat {} });
        drag_dx = dos[d].mat.tx - px(m, mouse_x, mouse_y);
        drag_dy = dos[d].mat.ty - py(m, mouse_x, mouse_y);
    }
}
fn move_drag() {
    if drag < 0 { return; }
    if dos[drag].removed { drag = -1; return; }
    let m, ok = invert(if dos[drag].parent > 0 { to_stage(dos[drag].parent) } else { Mat {} });
    var x = px(m, mouse_x, mouse_y); var y = py(m, mouse_x, mouse_y);
    if !drag_lock { x += drag_dx; y += drag_dy; }
    if valid(drag_rect) { x = clamp(x, drag_rect.x0, drag_rect.x1); y = clamp(y, drag_rect.y0, drag_rect.y1); }
    dos[drag].mat.tx = trunc(x);
    dos[drag].mat.ty = trunc(y);
    dos[drag].moved = true;
    if dos[drag].kind == C_SPRITE {
        // What lies under the mouse, apart from the dragged clip itself.
        let was = dos[drag].visible;
        dos[drag].visible = false;
        var hit = -1;
        var c = dos[0].last;
        while c >= 0 && hit < 0 { hit = drop_pick(c, mouse_x, mouse_y); c = dos[c].prev; }
        dos[drag].drop = hit as! i32;
        dos[drag].visible = was;
    }
}
recursive fn drop_pick(d: i64, x: f64, y: f64) -> i64 {
    let o = dos[d];
    if !o.visible || o.pending || o.hit_only { return -1; }
    if o.mask >= 0 && !hit_shape(o.mask, x, y, false) { return -1; }
    if o.kind != C_SPRITE { return if hit_shape(d, x, y, false) { d } else { -1 }; }
    var c = o.last;
    while c >= 0 {
        let q = dos[c];
        if q.clip_depth == 0 && q.maskee < 0 && !masked_out(d, c, x, y) {
            let r = drop_pick(c, x, y);
            if r >= 0 { return if scriptable(dos[r].kind) { r } else { d }; }
        }
        c = q.prev;
    }
    if o.draw >= 0 && hit_shape(d, x, y, false) { d } else { -1 }
}
// Interns the names above; globals cannot do it themselves.
fn name_atoms2() {
    a_lockroot = at("_lockroot");
    a_blend = at("blendMode");
    a_cab = at("cacheAsBitmap");
    a_filters = at("filters");
    a_scrollrect = at("scrollRect");
    a_transform = at("transform");
    a_opaque = at("opaqueBackground");
    a_scale9 = at("scale9Grid");
    a_hitarea = at("hitArea");
}
