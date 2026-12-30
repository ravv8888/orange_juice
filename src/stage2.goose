// The display list and timeline as ActionScript 3 sees them: the phases of a
// frame, frame scripts, symbol classes, and the events that go with it all.
import std;
import math;
import swf;
import strings;
import vm;
import display;
import sound;
import abc;
import avm2;
import run2;
import nat_core;

// What AS3 needs to know of a display object besides its DO, at the same index.
struct Do2 {
    o: i32, ty: i32, li: i32, root: bool,
    script: bool, timeline: bool, named: bool, in_depth: bool, skip: bool, manual: bool, removing: bool, failed: bool,
    pending: bool, running: bool, constructing: bool, inited: bool, looped: bool, posted: bool, prog: bool,
    last_q: i32, qframe: i32, go: i32, go_play: bool, scripts: i32,
    mouse_on: bool, mouse_kids: bool, dbl: bool, tab_kids: bool, tab_on: i8, tab_index: i32, btn: bool, hand: bool, enabled: bool,
    up: i32, over: i32, down: i32, hit: i32, meta: V, menu: V, hitarea: i32, snd: i32, loader: i32, bd: i32, snap: u8, smooth: bool, grid: Rect, has_grid: bool,
    invalid: bool, name_set: bool, tx: i32, z: f64, m3: i32,
}
var d2: Do2[>..];
fn blank2() -> Do2 {
    Do2 { o: -1, ty: -1, li: -1, last_q: -1, qframe: 0, go: -1, scripts: -1, mouse_on: true, mouse_kids: true, tab_kids: true, tab_on: -1, tab_index: -1, hand: true, enabled: true,
        up: -1, over: -1, down: -1, hit: -1, meta: nul(), menu: nul(), hitarea: -1, snd: -1, loader: -1, bd: -1, grid: Rect { 0.0, 0.0, 0.0, 0.0 }, m3: -1, .. }
}
fn new_do2(kind: i64, ch: i64, movie: i64) -> i64 {
    let d = new_do(kind, ch, movie);
    while d2.len <= d { d2.push(blank2()); }
    d2[d] = blank2();
    if ch >= 0 && ch < chcls.len { d2[d].ty = chcls[ch]; }
    if kind == C_SPRITE { dos[d].pos = if ch >= 0 { chars[ch].off } else { 0 }; }
    if kind == C_EDIT { new_edit(d); }
    d
}
fn ob_do(v: V) -> i64 { if v.t == OBJ && obs[v.i].kind == O_DISP { obs[v.i].a as i64 } else { -1 } }
fn do_v(d: i64) -> V { if d >= 0 && d2[d].o >= 0 { otag(d2[d].o) } else { nul() } }

var chcls: i32[>..];                           // character -> its class, -1
struct SymT { ty: i32, ch: i32 }
var symbols: SymT[>..];                        // class -> character
fn symbol_up(t0: i64) -> i64 { var t = t0; while t >= 0 { let c = symbol_of(t); if c >= 0 { return c; } t = tys[t].sup; } -1 }
fn symbol_of(t: i64) -> i64 { for s in symbols { if s.ty == t { return s.ch; } } -1 }

var t_stage: i32 = 0; var t_movieclip: i32 = 0; var t_sprite: i32 = 0; var t_shape: i32 = 0; var t_morph: i32 = 0; var t_button: i32 = 0; var t_text: i32 = 0; var t_static: i32 = 0; var t_bitmap: i32 = 0;
var t_video: i32 = 0; var t_loader: i32 = 0; var t_bmpdata: i32 = 0; var t_event: i32 = 0; var t_dispatcher: i32 = 0; var t_displayobj: i32 = 0; var t_container: i32 = 0; var t_interactive: i32 = 0; var t_loaderinfo: i32 = 0;
var t_avm1movie: i32 = 0; var t_textline: i32 = 0;
fn stage_types() {
    t_stage = lib_type("flash.display", "Stage") as! i32; t_movieclip = lib_type("flash.display", "MovieClip") as! i32; t_sprite = lib_type("flash.display", "Sprite") as! i32; t_shape = lib_type("flash.display", "Shape") as! i32;
    t_morph = lib_type("flash.display", "MorphShape") as! i32; t_button = lib_type("flash.display", "SimpleButton") as! i32; t_text = lib_type("flash.text", "TextField") as! i32; t_static = lib_type("flash.text", "StaticText") as! i32;
    t_bitmap = lib_type("flash.display", "Bitmap") as! i32; t_video = lib_type("flash.media", "Video") as! i32; t_loader = lib_type("flash.display", "Loader") as! i32; t_bmpdata = lib_type("flash.display", "BitmapData") as! i32;
    t_event = lib_type("flash.events", "Event") as! i32; t_dispatcher = lib_type("flash.events", "EventDispatcher") as! i32; t_displayobj = lib_type("flash.display", "DisplayObject") as! i32; t_container = lib_type("flash.display", "DisplayObjectContainer") as! i32;
    t_interactive = lib_type("flash.display", "InteractiveObject") as! i32; t_loaderinfo = lib_type("flash.display", "LoaderInfo") as! i32; t_avm1movie = lib_type("flash.display", "AVM1Movie") as! i32; t_textline = lib_type("flash.text.engine", "TextLine") as! i32;
}
fn kind_type(k: i64) -> i64 { match k { C_SPRITE => t_movieclip, C_SHAPE => t_shape, C_MORPH => t_morph, C_BUTTON => t_button, C_EDIT => t_text, C_TEXT => t_static, C_BITMAP => t_bitmap, C_VIDEO => t_video, _ => t_shape } }
fn is_container(d: i64) -> bool { d2[d].o >= 0 && is_sub(obs[d2[d].o].ty, t_container) }
fn on_stage(d0: i64) -> bool { var d = d0; while d > 0 { d = dos[d].parent; } d == 0 }

// ---- events ---------------------------------------------------------------------------------------------

struct Lsn { name: i32, f: i32, cap: bool, prio: i32, next: i32 }
var lsns: Lsn[>..];                            // chains from Ob.ls, highest priority first
struct Bc { name: i32, o: i32 }
var bcasts: Bc[>..];
let PH_CAP = 1; let PH_AT = 2; let PH_BUB = 3;
// An event's obs fields: a type, b target, c current target, d flags | phase << 8.
let EF_BUB = 1; let EF_CAN = 2; let EF_PREV = 4; let EF_STOP = 8; let EF_STOPNOW = 16;
fn is_bcast(n: const u8[:]) -> bool { n == "enterFrame" || n == "exitFrame" || n == "frameConstructed" || n == "render" || n == "activate" || n == "deactivate" }
fn same_func(a: i64, b: i64) -> bool { a == b || obs[a].kind == O_FUNC && obs[b].kind == O_FUNC && obs[a].a == obs[b].a && obs[a].c >= 0 && obs[b].c >= 0 && obs[a].b == obs[b].b && eq_strict2(sv[obs[a].c], sv[obs[b].c]) }
fn listen(o: i64, name: i64, f: i64, cap: bool, prio: i64) {
    var i = obs[o].ls as i64; var prev = -1;
    while i >= 0 { if lsns[i].name == name && lsns[i].cap == cap && same_func(lsns[i].f, f) { return; } i = lsns[i].next; }
    i = obs[o].ls;
    while i >= 0 && lsns[i].prio >= prio { prev = i; i = lsns[i].next; }
    lsns.push(Lsn { name as! i32, f as! i32, cap, prio as! i32, i as! i32 });
    let n = (lsns.len - 1) as! i32;
    if prev >= 0 { lsns[prev].next = n; } else { obs[o].ls = n; }
    if is_bcast(txt(name)) { for b in bcasts { if b.name == name && b.o == o { return; } } bcasts.push(Bc { name as! i32, o as! i32 }); }
}
fn unlisten(o: i64, name: i64, f: i64, cap: bool) {
    var i = obs[o].ls as i64; var prev = -1;
    while i >= 0 {
        let q = lsns[i];
        if q.name == name && q.cap == cap && same_func(q.f, f) { if prev >= 0 { lsns[prev].next = q.next; } else { obs[o].ls = q.next; } return; }
        prev = i; i = q.next;
    }
}
fn has_listener(o: i64, name: i64) -> bool { var i = obs[o].ls; while i >= 0 { if lsns[i].name == name { return true; } i = lsns[i].next; } false }
fn target_of(o: i64) -> i64 { let v = slot_named(o, "target"); if v.t == OBJ { v.i } else { o } }

fn new_event(ty: i64, name: const u8[:], bub: bool, can: bool) -> i64 {
    class_of_type(ty);
    let e = new_ob(ty);
    obs[e].a = at(name); obs[e].d = (if bub { EF_BUB } else { 0 }) | (if can { EF_CAN } else { 0 }) | PH_AT << 8;
    e
}
fn set_phase(e: i64, p: i64) { obs[e].d = (obs[e].d & 255) | (p << 8) as! i32; }
recursive fn tell_target(cur: i64, target: i64, e: i64) {
    let cap = obs[e].d >> 8 == PH_CAP;
    let l0 = il.len;
    var i = obs[cur].ls as i64;
    while i >= 0 { if lsns[i].name == obs[e].a && lsns[i].cap == cap { il.push(lsns[i].f); } i = lsns[i].next; }
    let l1 = il.len;
    if l1 > l0 { obs[e].b = target as! i32; obs[e].c = cur as! i32; }
    for k in l0..l1 {
        if obs[e].d & EF_STOPNOW != 0 { break; }
        let b = R.len;
        R.push(otag(e));
        call_v(otag(il[k]), nul(), b, 1);
        R.resize(b);
        report_error();
    }
    il_drop(l0);
}
recursive fn dispatch2(o: i64, e: i64) {
    let target = target_of(o);
    let l0 = il.len;
    let d = ob_do(otag(target));
    if d >= 0 { var p = dos[d].parent as i64; if p >= 0 && dos[p].kind == C_BUTTON { p = -1; } while p >= 0 { if d2[p].o >= 0 { il.push(d2[p].o); } p = dos[p].parent; } }
    let l1 = il.len;
    set_phase(e, PH_CAP);
    var i = l1 - 1;
    while i >= l0 { if obs[e].d & EF_STOP != 0 { break; } tell_target(il[i], target, e); i--; }
    set_phase(e, PH_AT);
    if obs[e].d & EF_STOP == 0 {
        // A dispatcher that speaks for another object keeps the listeners itself.
        if o != target { let ls = obs[target].ls; obs[target].ls = obs[o].ls; tell_target(target, target, e); obs[o].ls = obs[target].ls; obs[target].ls = ls; } else { tell_target(o, target, e); }
    }
    set_phase(e, PH_BUB);
    if obs[e].d & EF_BUB != 0 { for k in l0..l1 { if obs[e].d & EF_STOP != 0 { break; } tell_target(il[k], target, e); } }
    set_phase(e, PH_AT);
    il_drop(l0);
}
recursive fn fire(o: i64, name: const u8[:], bub: bool, can: bool) -> bool {     // true unless prevented
    if o < 0 { return true; }
    let e = new_event(t_event, name, bub, can);
    dispatch2(o, e);
    obs[e].d & EF_PREV == 0
}
recursive fn broadcast2(name: const u8[:]) {
    let n = at(name);
    var any_ = false;
    for b in bcasts { if b.name == n { any_ = true; break; } }
    if !any_ { return; }
    let count = bcasts.len;
    let e = new_event(t_event, name, false, false);
    for i in count {
        if i >= bcasts.len { break; }
        let b = bcasts[i];
        if b.name != n || !obs[b.o].live { continue; }
        obs[e].d &= ~(EF_STOP | EF_STOPNOW | EF_PREV) as! i32;
        obs[e].b = b.o;
        set_phase(e, PH_AT);
        script_start = clock() * 1000.0;
        tell_target(b.o, target_of(b.o), e);
    }
}

// ---- the list of children ----------------------------------------------------------------------------------

fn child_count(d: i64) -> i64 { var n = 0; var c = dos[d].first; while c >= 0 { n++; c = dos[c].next; } n }
fn child_no(d: i64, i: i64) -> i64 { if i < 0 { return -1; } var c = dos[d].first; var n = 0; while c >= 0 { if n == i { return c; } n++; c = dos[c].next; } -1 }
fn index_of(c: i64) -> i64 { var n = 0; var q = dos[c].prev; while q >= 0 { n++; q = dos[q].prev; } n }
fn link_before(p: i64, d: i64, next: i64) {    // next -1: at the end
    dos[d].parent = p as! i32;
    let prev = if next >= 0 { dos[next].prev } else { dos[p].last };
    dos[d].prev = prev; dos[d].next = next as! i32;
    if prev >= 0 { dos[prev].next = d as! i32; } else { dos[p].first = d as! i32; }
    if next >= 0 { dos[next].prev = d as! i32; } else { dos[p].last = d as! i32; }
}
fn at_depth(p: i64, depth: i64) -> i64 { var c = dos[p].first; while c >= 0 { if d2[c].in_depth && dos[c].depth == depth { return c; } c = dos[c].next; } -1 }
var orphans: i32[>..];
fn add_orphan(d: i64) { if dos[d].kind != C_SPRITE { return; } for o in orphans { if o == d { return; } } orphans.push(d as! i32); }

recursive fn tell_added_stage(d: i64) {
    fire(d2[d].o, "addedToStage", false, false);
    let l0 = il.len;
    push_kids(d);
    let l1 = il.len;
    for k in l0..l1 { if dos[il[k]].parent == d { tell_added_stage(il[k]); } }
    il_drop(l0);
}
fn push_kids(d: i64) { var c = dos[d].first; while c >= 0 { il.push(c); c = dos[c].next; } }
recursive fn tell_removed_stage(d: i64) {
    fire(d2[d].o, "removedFromStage", false, false);
    let l0 = il.len;
    push_kids(d);
    let l1 = il.len;
    for k in l0..l1 { if dos[il[k]].parent == d { tell_removed_stage(il[k]); } }
    il_drop(l0);
}
recursive fn tell_removed(d: i64) { if d2[d].o < 0 { return; } fire(d2[d].o, "removed", true, false); if on_stage(d) { tell_removed_stage(d); } }
recursive fn tell_added(p: i64, d: i64, was: bool) { fire(d2[d].o, "added", true, false); if on_stage(p) && !was { tell_added_stage(d); } }
recursive fn insert_child(p: i64, d: i64, index: i64) {
    let old = dos[d].parent as i64;
    let changed = old != p;
    if old >= 0 && changed { remove2(d); }
    let was = on_stage(d);
    dos[d].place_frame = 0;
    if !changed {
        // Moving within the list.
        let i = index_of(d);
        var c = dos[p].first; var n = 0; var next = -1;
        // The place is counted with the child taken out.
        unlink(d);
        c = dos[p].first;
        while c >= 0 { if n == index { next = c; break; } n++; c = dos[c].next; }
        link_before(p, d, next);
        return;
    }
    link_before(p, d, child_no(p, index));
    dos[d].removed = false;
    tell_added(p, d, was);
}
recursive fn remove2(d: i64) {
    tell_removed(d);
    let p = dos[d].parent as i64;
    if p < 0 { return; }
    d2[d].in_depth = false;
    unlink(d);
    dos[d].parent = -1;
    if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    if focus == d { focus = -1; }
    if d2[d].o >= 0 { add_orphan(d); }
}

// ---- making what the timeline places ------------------------------------------------------------------------

var inst_no = 1;
fn default_name(d: i64) { if dos[d].name < 0 { dos[d].name = at(str("instance", inst_no)); inst_no++; } }
fn post_make(d: i64) { if d2[d].posted { return; } d2[d].posted = true; default_name(d); }
recursive fn instantiate2(p: i64, c: i64, o: PO&) -> i64 {
    if c < 0 { return -1; }
    let k = chars[c].kind;
    if at_depth(p, o.depth) >= 0 && !d2[at_depth(p, o.depth)].script { return -1; }
    if k != C_SHAPE && k != C_MORPH && k != C_SPRITE && k != C_BUTTON && k != C_TEXT && k != C_EDIT && k != C_BITMAP && k != C_VIDEO { return -1; }
    let d = new_do2(k, c, dos[p].movie);
    var gone = -1;
    let prev = at_depth(p, o.depth);
    if prev >= 0 {
        d2[prev].in_depth = false;
        link_before(p, d, dos[prev].next);
        if !d2[prev].script { gone = prev; unlink(prev); }
    } else {
        // Below the nearest child that the timeline put higher.
        var best = -1;
        var q = dos[p].first;
        while q >= 0 { if d2[q].in_depth && dos[q].depth > o.depth && (best < 0 || dos[q].depth < dos[best].depth) { best = q; } q = dos[q].next; }
        link_before(p, d, best);
    }
    dos[d].depth = o.depth;
    d2[d].in_depth = true;
    d2[d].timeline = true;
    dos[d].by_timeline = true;
    dos[d].place_frame = dos[p].frame;
    d2[d].manual = d2[p].o < 0;
    apply_place(d, o);
    if o.clip_depth >= 0 { dos[d].clip_depth = o.clip_depth; }
    if o.has_name { dos[d].name = atom(from_file(o.name, movies[dos[d].movie].ver)); d2[d].named = true; }
    post_make(d);
    enter_frame2(d);
    if gone >= 0 { dos[gone].parent = -1; }
    d
}
fn new_disp_ob(d: i64, ty: i64) -> i64 { let o = new_ob(ty); obs[o].a = d as! i32; d2[d].o = o as! i32; if dos[d].kind == C_SPRITE && dos[d].parent < 0 { add_orphan(d); } o }
recursive fn run_init(o: i64, ty: i64) { exec2(tys[ty].init, tys[ty].scope, otag(o), R.len, 0, -1); }
recursive fn field_of_parent(d: i64) {         // what the timeline placed is a field of its parent
    if d2[d].script || !d2[d].named || dos[d].parent < 0 || d2[dos[d].parent].o < 0 { return; }
    var q = q_pub(dos[d].name);
    set_q(otag(d2[dos[d].parent].o), q, otag(d2[d].o), true);
    report_error();
}
recursive fn construct_done(d: i64) {
    if !d2[d].script && !(dos[d].parent >= 0 && dos[dos[d].parent].kind == C_BUTTON) {
        fire(d2[d].o, "added", true, false);
        if on_stage(d) { fire(d2[d].o, "addedToStage", false, false); }
    }
    if dos[d].kind != C_BUTTON { field_of_parent(d); }
    if dos[d].kind == C_SPRITE {
        if !is_sub(obs[d2[d].o].ty, t_movieclip) && !d2[d].root { stop2(d); }
        d2[d].inited = true;
    }
}

// ---- the phases of a frame -------------------------------------------------------------------------------------

let FP_IDLE = 0; let FP_ENTER = 1; let FP_CONSTRUCT = 2; let FP_SCRIPTS = 3; let FP_EXIT = 4;
var phase = 0; var as3_on = false;
struct Tq { d: i32, depth: i64, rm: bool, add: bool, addt: Tag, rmt: Tag }   // tags waiting for their phase
var tqs: Tq[>..<];
fn tq_at(d: i64, depth: i64) -> i64 { for i in tqs.len { if tqs[i].d == d && tqs[i].depth == depth { return i; } } -1 }
fn tag_depth(t: Tag) -> i64 { var r = rd(t.p, t.end); if t.code == 5 { u16r(r); return u16r(r); } if t.code == 28 { return u16r(r); } if t.code == 4 { u16r(r); return u16r(r); } u8r(r); if t.code != 26 { u8r(r); } u16r(r) }
fn queue_tag(d: i64, t: Tag, place: bool) {
    let dp = tag_depth(t);
    let i = tq_at(d, dp);
    if i < 0 { tqs.push(Tq { d as! i32, dp, !place, place, t, t }); return; }
    let q .= tqs[i];
    if place { if q.add && !q.rm { return; } q.add = true; q.addt = t; }
    else if q.add && !q.rm { tqs.remove_at(i); }
    else if q.add { q.add = false; }
    else { q.rm = true; q.rmt = t; }
}
// Takes the earliest waiting tag of d of one sort; code 0 if there is none.
fn take_tag(d: i64, place: bool) -> Tag {
    var best = -1;
    for i in tqs.len { let q = tqs[i]; if q.d == d && (if place { q.add } else { q.rm }) && (best < 0 || (if place { q.addt.p < tqs[best].addt.p } else { q.rmt.p < tqs[best].rmt.p })) { best = i; } }
    if best < 0 { return Tag { 0, 0, 0 }; }
    let t = if place { tqs[best].addt } else { tqs[best].rmt };
    if place { tqs[best].add = false; } else { tqs[best].rm = false; }
    if !tqs[best].add && !tqs[best].rm { tqs.remove_at(best); }
    t
}
recursive fn place2(d: i64, t: Tag) {
    var o = read_place(t);
    let c = at_depth(d, o.depth);
    if o.has_ch && !o.move { instantiate2(d, char_of(dos[d].movie, o.id), o); }
    else if c >= 0 {
        if o.has_ch { swap_char2(c, char_of(dos[d].movie, o.id)); apply_place(c, o); dos[c].place_frame = dos[d].frame; }
        else { apply_place(c, o); }
    }
}
fn swap_char2(d: i64, c: i64) {
    if c < 0 { return; }
    let k = chars[c].kind;
    if k != dos[d].kind || k == C_SPRITE || k == C_BUTTON || k == C_EDIT { return; }
    dos[d].ch = c as! i32;
}
recursive fn drop_at(d: i64, depth: i64) -> i64 {
    let c = at_depth(d, depth);
    if c < 0 { return -1; }
    if !d2[c].script {
        // A child known by name leaves the parent's variable too.
        let nm = dos[c].name; let named = d2[c].named; let co = d2[c].o;
        remove2(c);
        if named && nm >= 0 && d2[d].o >= 0 && co >= 0 { var q = q_pub(nm); let e = ent_of(obs[d2[d].o].ty, q); if e.kind == EK_NONE { ddel(d2[d].o, nm); } else if e.kind == EK_SLOT { sv[obs[d2[d].o].slots + e.slot] = nul(); } }
    } else { d2[c].in_depth = false; }
    c
}
fn stop2(d: i64) { stop(d); }
recursive fn run_frame2(d: i64, display: bool, sounds: bool) {
    let n = real_frames(d);
    let next = dos[d].frame < n;
    if !next { if n > 1 { if dos[d].ch >= 0 && chars[dos[d].ch].noend { return; } run_goto2(d, 1, true); return; } stop2(d); }
    if next && dos[d].ch >= 0 {
        let c = dos[d].ch;
        let end = chars[c].end;
        var p = dos[d].pos;
        while p < end {
            let t = next_tag(p, end);
            p = t.end;
            match t.code {
                0 => { p = end; },
                1 => { break; },
                4, 26, 70, 94 => { if display { queue_tag(d, t, true); } },
                5, 28 => { if display { queue_tag(d, t, false); } },
                9 => { if d2[d].root && dos[d].movie == main_movie { var r = rd(t.p, t.end); background = rgbr(r); has_background = true; } },
                15, 89 => { if sounds { start_sound_tag(dos[d].movie, t); } },
                19 => { if sounds { stream_block(d); } },
                _ => {},
            }
        }
        if d2[d].root { run_eager(dos[d].movie, dos[d].frame); }
        loop { let t = take_tag(d, false); if t.code == 0 { break; } drop_at(d, remove_depth(t)); }
        dos[d].pos = p;
    }
    if dos[d].stream != 0 && !voice_on(dos[d].stream) { dos[d].stream = 0; }
    if next { dos[d].frame++; }
    d2[d].qframe = dos[d].frame as! i32;
    if d2[d].last_q != dos[d].frame { d2[d].last_q = -1; }
}
recursive fn enter_frame2(d: i64) {
    let skip = d2[d].skip;
    let l0 = il.len;
    push_kids(d);
    var k = il.len - 1;
    if d == 0 { for i in l0..il.len { enter_frame2(il[i]); } il_drop(l0); broadcast2("enterFrame"); return; }
    while k >= l0 { if skip { d2[il[k]].skip = true; } enter_frame2(il[k]); k--; }
    il_drop(l0);
    if dos[d].kind != C_SPRITE { d2[d].skip = false; if dos[d].kind == C_BUTTON { button_enter(d); } return; }
    if skip { d2[d].skip = false; return; }
    if d2[d].loader >= 0 && d2[d].ty == -5 { return; }
    if dos[d].playing && dos[d].ch >= 0 { run_frame2(d, true, true); }
    loop { let t = take_tag(d, true); if t.code == 0 { break; } place2(d, t); }
}
fn frame_script(d: i64, f: i64) -> i64 { var i = d2[d].scripts; while i >= 0 { if fscripts[i].frame == f { return fscripts[i].f; } i = fscripts[i].next; } -1 }
struct Fs { frame: i32, f: i32, next: i32 }
var fscripts: Fs[>..];
recursive fn construct2_(d: i64) {             // the construct phase of one object and what is in it
    if d == 0 { let l0 = il.len; push_kids(0); let l1 = il.len; for k in l0..l1 { construct2_(il[k]); } il_drop(l0); return; }
    if dos[d].kind != C_SPRITE {
        if d2[d].o < 0 {
            let ty = if d2[d].ty >= 0 { d2[d].ty as i64 } else { kind_type(dos[d].kind) };
            let ty = if dos[d].kind == C_BITMAP && !is_sub(ty, t_bitmap) { t_bitmap as i64 } else { ty };
            let o = new_disp_ob(d, ty);
            if dos[d].kind == C_BUTTON { field_of_parent(d); button_make(d); button_frame(d); }
            if dos[d].kind == C_BITMAP { bitmap_make(d); }
            run_init(o, ty);
            report_error();
            construct_done(d);
        } else if dos[d].kind == C_BUTTON { let s = button_child(d); let l0 = il.len; push_kids(d); let l1 = il.len; for k in l0..l1 { construct2_(il[k]); } il_drop(l0); }
        return;
    }
    let load_frame = !d2[d].inited;
    d2[d].looped = false;
    if d2[d].o < 0 {
        let ty = if d2[d].ty >= 0 { d2[d].ty as i64 } else { t_movieclip as i64 };
        let o = new_disp_ob(d, ty);
        if d2[d].root { root_made(d); }
        run_init(o, ty);
        if thrown { d2[d].failed = true; }
        report_error();
        construct_done(d);
    } else if !(load_frame && d2[d].script) {
        let running = d2[d].constructing;
        let l0 = il.len;
        push_kids(d);
        let l1 = il.len;
        for k in l0..l1 { let c = il[k]; if d2[c].o < 0 && (running || d2[c].manual) { continue; } construct2_(c); }
        il_drop(l0);
    }
    if phase == FP_CONSTRUCT { d2[d].pending = frame_script(d, dos[d].frame) >= 0; }
}
recursive fn local_scripts(d: i64) {
    if d2[d].o >= 0 && d2[d].pending && !d2[d].running {
        let f = d2[d].qframe as i64;
        let s = if d2[d].last_q != f { frame_script(d, f) } else { -1 };
        if s >= 0 {
            d2[d].last_q = f as! i32;
            d2[d].pending = false;
            d2[d].running = true;
            script_start = clock() * 1000.0;
            call_v(otag(s), otag(d2[d].o), R.len, 0);
            report_error();
            d2[d].running = false;
        }
    }
    if d2[d].go >= 0 {
        let f = d2[d].go; let pl = d2[d].go_play;
        d2[d].go = -1;
        goto_now(d, f, pl);
        if movies[dos[d].movie].ver <= 9 { construct2_(d); }
    }
}
recursive fn run_scripts2(d: i64) {
    if d > 0 && dos[d].kind == C_SPRITE { local_scripts(d); }
    if dos[d].kind == C_BUTTON { button_scripts(d); return; }
    let l0 = il.len;
    push_kids(d);
    let l1 = il.len;
    for k in l0..l1 { run_scripts2(il[k]); }
    il_drop(l0);
}
var cleanup: i32[>..<];
recursive fn each_orphan(what: i64) {
    let l0 = il.len;
    for o in orphans { il.push(o); }
    let l1 = il.len;
    for k in l0..l1 { let d = il[k]; if dos[d].parent >= 0 || d2[d].o < 0 { continue; } match what { 0 => { enter_frame2(d); }, 1 => { construct2_(d); }, _ => { run_scripts2(d); } } }
    il_drop(l0);
}
fn tidy_orphans() { var w = 0; for i in orphans.len { let d = orphans[i]; if dos[d].parent < 0 && d2[d].script && d2[d].o >= 0 { orphans[w] = d; w++; } } orphans.resize(w, 0); }
recursive fn frame_phases() {
    phase = FP_ENTER;
    each_orphan(0);
    enter_frame2(0);
    phase = FP_CONSTRUCT;
    each_orphan(1);
    construct2_(0);
    broadcast2("frameConstructed");
    phase = FP_SCRIPTS;
    each_orphan(2);
    run_scripts2(0);
    var n = 0;
    while cleanup.len > 0 && n < 10000 { let d = cleanup[0]; cleanup.remove_at(0); d2[d].pending = true; d2[d].last_q = -1; local_scripts(d); n++; }
    phase = FP_EXIT;
    broadcast2("exitFrame");
    after_exit();
    tidy_orphans();
    phase = FP_IDLE;
}
recursive fn inner_goto(d: i64, r0: i64, r1: i64) {   // il[r0..r1]: clips that the jump removed
    if movies[dos[d].movie].ver <= 9 { d2[d].skip = true; return; }
    let old = phase;
    for c in cleanup { d2[c].last_q = -1; }
    cleanup.clear();
    phase = FP_CONSTRUCT;
    each_orphan(1);
    construct2_(0);
    broadcast2("frameConstructed");
    phase = FP_SCRIPTS;
    run_scripts2(0);
    each_orphan(2);
    for k in r0..r1 { if dos[il[k]].kind == C_SPRITE { run_scripts2(il[k]); } }
    phase = FP_EXIT;
    broadcast2("exitFrame");
    after_exit();
    tidy_orphans();
    phase = old;
}
// Brings an object that a script just made up to its first frame.
recursive fn catch_up(d: i64) { enter_frame2(d); if phase != FP_ENTER { construct2_(d); } }

// ---- jumps --------------------------------------------------------------------------------------------------------

recursive fn goto_now(d: i64, f: i64, pl: bool) {
    if pl { if real_frames(d) > 1 { dos[d].playing = true; } } else { stop2(d); }
    if f != dos[d].frame { run_goto2(d, f, false); }
    else { d2[d].go = -1; let k = il.len; inner_goto(d, k, k); }
}
recursive fn goto2(d: i64, f0: i64, pl: bool) {
    let f = max(1, f0);
    if d2[d].running {
        let old = movies[dos[d].movie].ver <= 9;
        if old && f == dos[d].frame { goto_now(d, f, pl); }
        else { d2[d].go = f as! i32; d2[d].go_play = pl; if old && frame_script(d, f) >= 0 { cleanup.push(d as! i32); } }
    } else { goto_now(d, f, pl); }
}
struct Gt { t: Tag }
var gtags: Tag[>..<];                          // parallel to gotos
fn survives2(q: i64, base: i64, frame: i64) -> bool {
    let o = dos[q];
    let cand = o.place_frame > frame || d2[q].script;
    if !cand && o.kind != C_MORPH { return true; }
    if !d2[q].in_depth { return true; }
    for i in base..gotos.len {
        let g = gotos[i];
        if g.depth != o.depth { continue; }
        let ratio = g.ratio < 0 || g.ratio as f64 == o.ratio;
        let same = g.has_ch && char_of(o.movie, g.id) == o.ch;
        let clip = g.clip_depth < 0 || g.clip_depth == o.clip_depth;
        if o.kind == C_SPRITE { return ratio; }
        if o.kind == C_BUTTON || o.kind == C_EDIT || o.kind == C_BITMAP || o.kind == C_VIDEO { return ratio && same && clip; }
        let m = !g.has_m || g.m.a == o.mat.a && g.m.b == o.mat.b && g.m.c == o.mat.c && g.m.d == o.mat.d && g.m.tx == o.mat.tx && g.m.ty == o.mat.ty;
        let cx = !g.has_cx || g.cx.rm == o.cx.rm && g.cx.gm == o.cx.gm && g.cx.bm == o.cx.bm && g.cx.am == o.cx.am && g.cx.ra == o.cx.ra && g.cx.ga == o.cx.ga && g.cx.ba == o.cx.ba && g.cx.aa == o.cx.aa;
        return ratio && same && clip && m && cx;
    }
    false
}
recursive fn do_goto2(d: i64, i: i64, rewind: bool, implicit: bool) {
    var o = gotos[i];
    let c = at_depth(d, o.depth);
    if implicit && c < 0 { queue_tag(d, gtags[i], true); return; }
    if c >= 0 && (rewind || !o.has_ch) { apply_place(c, o); return; }
    if c >= 0 && o.has_ch && o.move { swap_char2(c, char_of(dos[d].movie, o.id)); apply_place(c, o); dos[c].place_frame = o.frame; return; }
    if o.has_ch { let q = instantiate2(d, char_of(dos[d].movie, o.id), o); if q >= 0 { dos[q].place_frame = o.frame; } }
}
recursive fn run_goto2(d: i64, frame: i64, implicit: bool) {
    let before = dos[d].frame;
    d2[d].skip = false;
    if dos[d].stream != 0 { stop_voice(dos[d].stream); dos[d].stream = 0; }
    let c = dos[d].ch;
    if c < 0 { if !implicit { let k = il.len; inner_goto(d, k, k); } return; }
    let rewind = frame <= dos[d].frame;
    if rewind { dos[d].pos = chars[c].off; dos[d].frame = 0; }
    let from = dos[d].frame;
    if d2[d].looped { var w = 0; for i in tqs.len { if tqs[i].d != d { tqs[w] = tqs[i]; w++; } } tqs.resize(w); }
    if implicit { d2[d].looped = true; }
    let base = gotos.len;
    let r0 = il.len;
    let end = chars[c].end;
    let goal = min(frame, real_frames(d));
    var index = 0;
    var fpos = dos[d].pos; var p = dos[d].pos;
    while dos[d].frame < goal && p < end {
        dos[d].frame++;
        fpos = p;
        while p < end {
            let t = next_tag(p, end);
            p = t.end;
            if t.code == 1 || t.code == 0 { break; }
            if t.code == 4 || t.code == 26 || t.code == 70 || t.code == 94 {
                index++;
                note_goto(base, t, dos[d].frame, index, rewind);
            } else if t.code == 5 || t.code == 28 {
                let dp = remove_depth(t);
                var i = base;
                while i < gotos.len { if gotos[i].depth == dp { gotos.remove_at(i); gtags.remove_at(i); break; } i++; }
                if !rewind {
                    let to = dos[d].frame;
                    dos[d].frame = from;
                    let q = drop_at(d, dp);
                    if q >= 0 { il.push(q as! i32); }
                    dos[d].frame = to;
                }
            }
        }
        if d2[d].root { run_eager(dos[d].movie, dos[d].frame - 1); }
    }
    let r1 = il.len;
    let hit = dos[d].frame == frame;
    if rewind {
        let l0 = il.len;
        push_kids(d);
        let l1 = il.len;
        for k in l0..l1 { let q = il[k]; if dos[q].parent == d && !survives2(q, base, frame) { if !d2[q].script { drop_at_child(d, q); } else { d2[q].in_depth = false; } } }
        il_drop(l0);
    }
    let count = gotos.len;
    for i in base..count { if gotos[i].frame < frame { do_goto2(d, i, rewind, implicit); } }
    if hit { dos[d].frame--; dos[d].pos = fpos; run_frame2(d, false, frame != before); }
    else { dos[d].frame = goal; dos[d].pos = p; }
    for i in base..count { if gotos[i].frame >= frame { do_goto2(d, i, rewind, implicit); } }
    gotos.resize(base);
    gtags.resize(base, Tag { 0, 0, 0 });
    if !implicit { inner_goto(d, r0, r1); }
    il_drop(r0);
}
recursive fn drop_at_child(d: i64, q: i64) { if d2[q].in_depth { drop_at(d, dos[q].depth); } else { remove2(q); } }
fn note_goto(base: i64, t: Tag, frame: i64, index: i64, rewind: bool) {
    var o = read_place(t);
    o.frame = frame;
    o.index = index;
    if rewind && o.has_ch { o.has_m = true; o.has_cx = true; if o.ratio < 0 { o.ratio = 0; } if o.blend < 0 { o.blend = 1; } o.has_filters = true; if o.cab < 0 { o.cab = 0; } if o.visible < 0 { o.visible = 1; } }
    let n = gotos.len;
    merge_goto(base, o);
    if gotos.len > n { while gtags.len < n { gtags.push(t); } gtags.push(t); } else if o.has_ch { for i in base..gotos.len { if gotos[i].depth == o.depth { gtags[i] = t; } } }
}

// ---- scripts and symbols that arrive with the frames of a movie ---------------------------------------------------------

struct Eager { movie: i32, frame: i32, code: i32, p: i64, end: i64, done: bool }
var eagers: Eager[>..];
fn collect_eager(m: i64) {
    let mv = movies[m];
    var p = mv.tags; var f = 0;
    loop {
        let t = next_tag(p, mv.end);
        if t.code == 0 { break; }
        p = t.end;
        if t.code == 1 { f++; }
        if t.code == 72 || t.code == 82 || t.code == 76 { eagers.push(Eager { m as! i32, f as! i32, t.code as! i32, t.p, t.end, false }); }
    }
}
fn movie_dom(m: i64) -> i64 { if m < mdoms.len && mdoms[m] >= 0 { return mdoms[m]; } for d, i in doms { if d.movie == m { return i; } } 1 }
recursive fn run_eager(m: i64, frame: i64) {
    let l0 = il.len;
    for i in eagers.len {
        let e = eagers[i];
        if e.movie != m || e.frame > frame || e.done || e.code == 76 { continue; }
        eagers[i].done = true;
        var q = e.p; var lazy = false;
        if e.code == 82 { lazy = D[q] & 1 != 0; q += 4; while q < e.end && D[q] != 0 { q++; } q++; }
        let a = load_abc(q, e.end, movie_dom(m), m, false);
        if a < 0 { warn("bad ActionScript 3 bytecode"); continue; }
        if !lazy && abs_[a].nsc > 0 { il.push((abs_[a].sc0 + abs_[a].nsc - 1) as! i32); }
    }
    let l1 = il.len;
    for i in eagers.len {
        let e = eagers[i];
        if e.movie != m || e.frame > frame || e.done || e.code != 76 { continue; }
        eagers[i].done = true;
        var r = rd(e.p, e.end);
        for k in u16r(r) { let id = u16r(r); let nm = cstr(r); if r.p > e.end { break; } bind_symbol(m, id, mk(D[nm.a..nm.b])); report_error(); }
    }
    for k in l0..l1 { script_obj(il[k]); report_error(); }
    il_drop(l0);
}
recursive fn bind_symbol(m: i64, id: i64, name: i64) {
    let v = definition(movie_dom(m), name, 1065);
    if thrown { return; }
    if v.t != OBJ || obs[v.i].kind != O_CLASS { return; }
    let t = obs[v.i].a;
    let c = char_of(m, id);
    let root_ = id == 0 || c < 0 && root_clip(m) >= 0 && d2[root_clip(m)].ty < 0;
    let ch = if root_ { movies[m].root as i64 } else { c };
    if ch < 0 { return; }
    if root_ {
        if !is_sub(t, t_sprite) { let a = ty_text(t, "."); let s = str(a, "$"); err(ER_TYPE, if is_sub(t, t_sprite) { 2022 } else { 2023 }, s, "", ""); return; }
        let d = root_clip(m);
        if d >= 0 { d2[d].ty = t; }
    }
    while chcls.len <= ch { chcls.push(-1); }
    chcls[ch] = t;
    symbols.push(SymT { t, ch as! i32 });
}
struct RootT { movie: i32, d: i32 }
var roots: RootT[>..];
fn root_clip(m: i64) -> i64 { for r in roots { if r.movie == m { return r.d; } } -1 }
fn new_root(m: i64) -> i64 {
    let d = new_do2(C_SPRITE, movies[m].root, m);
    d2[d].root = true;
    d2[d].posted = true;
    roots.push(RootT { m as! i32, d as! i32 });
    d
}

// ---- starting and ticking --------------------------------------------------------------------------------------------------

fn start_movie2(m: i64) {
    as3_on = true;
    script_start = clock() * 1000.0;
    swf_ver = movies[m].ver;
    max_depth2 = 1000;
    api_limit = if swf_ver <= 9 { 660 } else if swf_ver == 10 { 667 } else if swf_ver == 11 { 670 } else { min(728, 672 + (swf_ver - 12) * 2) };
    if !start_as3() { return; }
    stage_types();
    while d2.len < dos.len { d2.push(blank2()); }
    root_dom = 1;
    doms.push(Dom { 0, -1, -1, -1, m as! i32, -1 });
    domain_mem(1);
    class_of_type(t_stage);
    let so = new_disp_ob(0, t_stage);
    d2[0].in_depth = true;
    let d = new_root(m);
    dos[d].name = at("root1");
    link_before(0, d, -1);
    d2[d].in_depth = true;
    d2[d].li = new_loader_info(m, d) as! i32;
    load_scenes(m);
    collect_eager(m);
}
fn tick2(dt: f64) {
    now_ms += dt;
    asked = 0;
    blink++;
    script_start = clock() * 1000.0;
    halted = false;
    frame_phases();
    run_timers2();
    run_requests2();
    update_voices();
    sound_ends2();
    if stage_resized { stage_resized = false; fire(d2[0].o, "resize", false, false); }
    move_drag();
    update_mouse2(false, 0);
    if render_wanted { render_wanted = false; broadcast2("render"); }
    R.resize(0); ss.clear(); frs.clear(); il.clear(); tb.clear(); depth2 = 0;
    if made > gc_made || sv.len > gc_sv || bh.len > gc_bh || sheap.len > gc_heap || dps.len > gc_dps { collect2(); }
}
var render_wanted = false;
var gc_made = 200000; var gc_sv = 4000000; var gc_bh = 64000000; var gc_dps = 1000000;
