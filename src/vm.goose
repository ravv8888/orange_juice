// AVM1: values, objects, property lookup, calls and the bytecode interpreter
// for ActionScript 1 and 2.
import std;
import math;
import swf;
import strings;

// ---- values --------------------------------------------------------------------

let UND = 0; let NUL = 1; let BOO = 2; let NUM = 3; let STR = 4; let OBJ = 5;
struct V { t: u8, i: i32, n: f64 }
fn un() -> V { V { 0, 0, 0.0 } }
fn nul() -> V { V { 1, 0, 0.0 } }
fn num(n: f64) -> V { V { 3, 0, n } }
fn int(n: i64) -> V { V { 3, 0, n as f64 } }
fn boo(b: bool) -> V { V { 2, if b { 1 } else { 0 }, 0.0 } }
fn st(s: i64) -> V { V { 4, s as! i32, 0.0 } }
fn ob(o: i64) -> V { if o < 0 { un() } else { V { 5, o as! i32, 0.0 } } }
fn txtv(b: const u8[:]) -> V { st(mk(b)) }
fn nullish(v: V) -> bool { v.t <= 1 }

// ---- objects -------------------------------------------------------------------

let K_PLAIN = 0; let K_FUNC = 1; let K_NATIVE = 2; let K_SUPER = 3; let K_ARRAY = 4; let K_DISP = 5; let K_SCOPE = 6;
let K_BSTR = 7; let K_BNUM = 8; let K_BBOOL = 9; let K_DATE = 10; let K_NODE = 11; let K_CXFORM = 12; let K_TRANSFORM = 13;
let K_FORMAT = 14; let K_BMPDATA = 15; let K_FILTER = 16; let K_SOUND = 17; let K_SO = 18; let K_COLOR = 19;

// What a, b, c, d and n hold depends on the kind:
//   FUNC: definition, scope, constant pool, base clip    NATIVE: function id, constructor id
//   SUPER: this, depth   DISP: display object   SCOPE: parent, values, class
struct O { kind: u8, live: bool, mark: bool, proto: V, has_proto: bool, first: i32, last: i32, a: i32, b: i32, c: i32, d: i32, n: f64, ifaces: i32, watch: i32 }
var objs: O[>..];
var o_free: i32[>..<];
let F_HIDE = 1; let F_KEEP = 2; let F_CONST = 4;      // DONT_ENUM, DONT_DELETE, READ_ONLY
struct P { name: i32, o: i32, val: V, get: i32, set: i32, virt: bool, busy: i32, flags: i32, next: i32, prev: i32 }
var props: P[>..];
var p_free: i32[>..<];
var ptab: i32[>..];                            // (object, folded name) -> property + 1; -1 is a tombstone
var pcount = 0;
struct Iface { proto: i32, next: i32 }
var ifaces: Iface[>..];
struct Watch { name: i32, f: i32, data: V, next: i32, busy: i32 }
var watches: Watch[>..];

fn new_obj(kind: i64, proto: V) -> i32 {
    let o = O { kind: kind as! u8, live: true, mark: false, proto: proto, has_proto: true, first: -1, last: -1, a: 0, b: 0, c: 0, d: 0, n: 0.0, ifaces: -1, watch: -1 };
    alloced++;
    if o_free.len > 0 { let i = o_free.pop(); objs[i] = o; return i; }
    objs.push(o);
    return (objs.len - 1) as! i32;
}
var alloced = 0;
fn phash(o: i64, f: i64) -> i64 { let h = (o * 0x9E3779B1 + f * 0x85EBCA77) & 0x7FFFFFFFFFFF; h ^ h >> 17 }
fn grow_ptab(n: i64) {
    ptab.clear();
    ptab.resize(n, 0);
    pcount = 0;
    for p in props.len { if props[p].name >= 0 { ptab_add(p); } }
}
fn ptab_add(p: i64) {
    let mask = ptab.len - 1;
    var i = phash(props[p].o, folded(props[p].name)) & mask;
    while ptab[i] > 0 { i = (i + 1) & mask; }
    if ptab[i] == 0 { pcount++; }
    ptab[i] = (p + 1) as! i32;
}
// The own property `name` (an atom) of o, or -1.
fn find_prop(o: i64, name: i64, cs: bool) -> i64 {
    if ptab.len == 0 { return -1; }
    let mask = ptab.len - 1;
    let f = folded(name);
    var i = phash(o, f) & mask;
    while ptab[i] != 0 {
        let p = ptab[i] - 1;
        if p >= 0 && props[p].o == o && (if cs { props[p].name == name } else { folded(props[p].name) == f }) { return p; }
        i = (i + 1) & mask;
    }
    -1
}
fn add_prop(o: i64, name: i64, v: V, flags: i64) -> i64 {
    if pcount * 2 >= ptab.len { grow_ptab(max(8192, ptab.len * 2)); }
    let q = P { name: name as! i32, o: o as! i32, val: v, get: -1, set: -1, virt: false, busy: 0, flags: flags as! i32, next: -1, prev: objs[o].last };
    var p = 0;
    if p_free.len > 0 { p = p_free.pop(); props[p] = q; } else { props.push(q); p = props.len - 1; }
    if objs[o].last >= 0 { props[objs[o].last].next = p as! i32; } else { objs[o].first = p as! i32; }
    objs[o].last = p as! i32;
    ptab_add(p);
    p
}
fn drop_prop(p: i64) {
    let q = props[p];
    if q.prev >= 0 { props[q.prev].next = q.next; } else { objs[q.o].first = q.next; }
    if q.next >= 0 { props[q.next].prev = q.prev; } else { objs[q.o].last = q.prev; }
    let mask = ptab.len - 1;
    var i = phash(q.o, folded(q.name)) & mask;
    while ptab[i] != 0 { if ptab[i] == p + 1 { ptab[i] = -1; break; } i = (i + 1) & mask; }
    props[p].name = -1;
    p_free.push(p as! i32);
}
// Defines without setters, watchers or array bookkeeping.
fn def(o: i64, name: i64, v: V, flags: i64) {
    if name == a_proto { objs[o].proto = v; objs[o].has_proto = true; return; }
    let p = find_prop(o, name, true);
    if p >= 0 { props[p].val = v; props[p].virt = false; props[p].flags = flags as! i32; }
    else { add_prop(o, name, v, flags); }
}
fn raw(o: i64, name: i64) -> V { let p = find_prop(o, name, A.ver > 6); if p >= 0 { props[p].val } else { un() } }

// Version gates that ASSetPropFlags can put on a property.
fn visible_in(flags: i64, ver: i64) -> bool {
    if ver < 6 && flags & 128 != 0 { return false; }
    if ver == 6 && flags & 256 != 0 { return false; }
    if ver < 7 && flags & 1024 != 0 { return false; }
    if ver < 8 && flags & 4096 != 0 { return false; }
    if ver < 9 && flags & 8192 != 0 { return false; }
    if ver < 10 && flags & 16384 != 0 { return false; }
    true
}

// ---- names used by the machine itself --------------------------------------------

var a_empty: i32 = 0;
var a_proto: i32 = 0; var a_ctor_: i32 = 0; var a_ctor: i32 = 0; var a_prototype: i32 = 0;
var a_length: i32 = 0; var a_tostring: i32 = 0; var a_valueof: i32 = 0; var a_resolve: i32 = 0;
var a_this: i32 = 0; var a_super: i32 = 0; var a_arguments: i32 = 0; var a_callee: i32 = 0; var a_caller: i32 = 0;
var a_root: i32 = 0; var a_parent: i32 = 0; var a_global: i32 = 0;
var a_undefined: i32 = 0; var a_null: i32 = 0; var a_true: i32 = 0; var a_false: i32 = 0;
var a_function: i32 = 0; var a_array: i32 = 0; var a_x: i32 = 0; var a_y: i32 = 0; var a_width: i32 = 0; var a_height: i32 = 0;

// ---- activations -----------------------------------------------------------------

struct Act { ver: i64, scope: i32, pool: i32, base: i32, target: i32, this: V, callee: i32, rb: i64, nr: i64, ret: V, native: bool }
var A = Act { ver: 8, scope: 0, pool: -1, base: 0, target: -1, this: un(), callee: -1, rb: 0, nr: 0, ret: un(), native: true };
var stk: V[>..<];
var regs: V[>..<];
var gregs: V[4] = [un(); 4];
var exc = false;                               // a thrown value is on its way up
var exv = un();
var halted = false;                            // the script ran too long or too deep
var depth = 0;
var ops = 0;
var now_ms = 0.0;                              // since the movie started
var script_start = 0.0;
var dead = false;                              // a script ran away: no more scripts in this film
let MAX_TEXT = 512 << 20;                      // bytes of strings one script may leave behind
let MAX_OBJS = 8 << 20;
let MAX_PROPS = 24 << 20;
let MAX_STACK = 8 << 20;
let MAX_CLIPS = 1 << 19;

fn cs() -> bool { A.ver > 6 }
fn push(v: V) { stk.push(v); }
fn pop() -> V { if stk.len > 0 { stk.pop() } else { un() } }

// Arguments sit on the operand stack with the first on top.
struct Ar { b: i64, n: i64 }
fn arg(a: Ar, i: i64) -> V { if i < a.n && a.b - i >= 0 && a.b - i < stk.len { stk[a.b - i] } else { un() } }
fn mark_args(n: i64) -> Ar { let k = min(n, stk.len); Ar { stk.len - 1, k } }

var global_obj = 0;
var protos: i32[64] = [0; 64];
let PR_OBJECT = 0; let PR_FUNC = 1; let PR_ARRAY = 2; let PR_STRING = 3; let PR_NUMBER = 4; let PR_BOOL = 5; let PR_CLIP = 6; let PR_BUTTON = 7;
let PR_TEXT = 8; let PR_DATE = 9; let PR_NODE = 10; let PR_XML = 11; let PR_FORMAT = 12; let PR_VIDEO = 13; let PR_POINT = 14; let PR_RECT = 15;
let PR_MATRIX = 16; let PR_CXFORM = 17; let PR_TRANSFORM = 18; let PR_BMPDATA = 19; let PR_SO = 20; let PR_ERROR = 21; let PR_FILTER = 22;   // 22..30 filters

// ---- display objects as script objects -----------------------------------------------

fn is_disp(o: i64) -> bool { o >= 0 && objs[o].kind == K_DISP }
fn is_clip(o: i64) -> bool { is_disp(o) && dos[objs[o].a].kind == C_SPRITE }
// Follows a reference to a clip that is gone to whatever has its path now.
recursive fn live(o: i64) -> i64 {
    if !is_disp(o) || !dos[objs[o].a].removed || dos[objs[o].a].kind != C_SPRITE { return o; }
    let p = dos[objs[o].a].path;
    if p < 0 { return -1; }
    let d = clip_by_path(p);
    if d < 0 { -1 } else { dos[d].obj }
}
fn deref(v: V) -> i64 { if v.t == OBJ { live(v.i) } else { -1 } }
fn obj_disp(o: i64) -> i64 {                   // display object behind a script object, through super
    if o < 0 { return -1; }
    if objs[o].kind == K_SUPER { return obj_disp1(objs[o].a); }
    obj_disp1(o)
}
fn obj_disp1(o: i64) -> i64 { if is_disp(o) { objs[o].a } else { -1 } }

// ---- coercions -------------------------------------------------------------------------

fn prim_num(v: V) -> f64 {
    match v.t {
        UND, NUL => if A.ver < 7 { 0.0 } else { NAN },
        BOO => v.i as f64,
        NUM => v.n,
        STR => str_num(v.i, A.ver),
        _ => if A.ver < 5 && !is_clip(v.i) { 0.0 } else { NAN },
    }
}
recursive fn call_named(o: i64, name: i64, special: bool) -> V {
    let b = stk.len;
    let r = call_method(o, name, Ar { b - 1, 0 }, if special { 1 } else { 0 });
    if stk.len > b { stk.resize(b); }
    return r;
}
fn to_prim_num(v: V) -> V { if v.t == OBJ && !is_disp(v.i) { call_named(v.i, a_valueof, true) } else { v } }
fn to_num(v: V) -> f64 { if v.t == NUM { v.n } else if v.t == OBJ { prim_num(to_prim_num(v)) } else { prim_num(v) } }
fn to_int(v: V) -> i64 { to_i32(to_num(v)) }
fn to_prim(v: V) -> V {
    if v.t != OBJ { return v; }
    if is_clip(v.i) {
        let o = live(v.i);
        let r = if o < 0 { un() } else { call_named(o, a_valueof, true) };
        return if r.t == UND { st(to_s(v)) } else { v };
    }
    let r = call_named(v.i, if A.ver > 5 && objs[v.i].kind == K_DATE { a_tostring } else { a_valueof }, true);
    if r.t != OBJ { r } else { v }
}
recursive fn to_s(v: V) -> i32 {
    match v.t {
        UND => if A.ver < 7 { 0 } else { a_undefined },
        NUL => a_null,
        BOO => if A.ver < 5 { mk(if v.i != 0 { "1" } else { "0" }) } else if v.i != 0 { a_true } else { a_false },
        NUM => if v.n >= 0.0 && v.n < 1024.0 && v.n == trunc(v.n) { small_int(v.n as i64) } else { num_str(v.n) },
        STR => v.i,
        _ => {
            let o .= objs[v.i];
            if o.kind == K_BSTR { return o.a; }
            if is_clip(v.i) {
                if dos[o.a].removed { let l = live(v.i); return if l < 0 { 0 } else { dos[o.a].path }; }
                return path_of(o.a);
            }
            if is_disp(v.i) { return path_of(o.a); }
            let r = call_named(v.i, a_tostring, true);
            if r.t == STR { r.i } else if o.kind == K_FUNC || o.kind == K_NATIVE { mk("[type Function]") } else { mk("[type Object]") }
        },
    }
}
var ints: i32[1024] = [-1; 1024];
fn small_int(i: i64) -> i32 { if ints[i] < 0 { ints[i] = at(str(i)); } ints[i] }
fn int_name(i: i64) -> i32 { if i >= 0 && i < 1024 { small_int(i) } else { at(str(i)) } }
fn to_bool(v: V) -> bool {
    match v.t {
        BOO => v.i != 0,
        NUM => !is_nan(v.n) && v.n != 0.0,
        STR => if A.ver >= 7 { S[v.i].len > 0 } else { let n = str_num(v.i, A.ver); !is_nan(n) && n != 0.0 },
        OBJ => true,
        _ => false,
    }
}
// -1 for undefined and null.
recursive fn to_o(v: V) -> i64 {
    match v.t {
        UND, NUL => -1,
        OBJ => live(v.i),
        _ => {
            let c = raw(global_obj, if v.t == BOO { n_Boolean } else if v.t == NUM { n_Number } else { n_String });
            if c.t != OBJ { return -1; }
            let b = stk.len;
            push(v);
            let r = construct(c.i, mark_args(1));
            stk.resize(b);
            if r.t == OBJ { r.i } else { -1 }
        },
    }
}
fn to_o_bare(v: V) -> i64 { let o = to_o(v); if o < 0 { let b = new_obj(K_PLAIN, un()); objs[b].has_proto = false; b } else { o } }
var n_Boolean: i32 = 0; var n_Number: i32 = 0; var n_String: i32 = 0;

fn type_of(v: V) -> const u8[:] {
    match v.t {
        UND => "undefined", NUL => "null", BOO => "boolean", NUM => "number", STR => "string",
        _ => if is_clip(v.i) { "movieclip" } else if objs[v.i].kind == K_FUNC || objs[v.i].kind == K_NATIVE { "function" } else { "object" },
    }
}
fn cmp16(a: const u8[:], b: const u8[:]) -> i64 {   // the order of UTF-16 units
    let n = min(a.len, b.len);
    for i in n {
        let p = a[i]; let q = b[i];
        if p == q { continue; }
        // Characters beyond the BMP are surrogates there, below U+E000.
        if p >= 0xF0 && q >= 0xEE && q < 0xF0 { return -1; }
        if q >= 0xF0 && p >= 0xEE && p < 0xF0 { return 1; }
        return if p < q { -1 } else { 1 };
    }
    a.len - b.len
}
fn less(a: V, b: V) -> V {
    let x = to_prim_num(a);
    if x.t == OBJ && !is_disp(x.i) { return boo(false); }
    let y = to_prim_num(b);
    if y.t == OBJ && !is_disp(y.i) { return boo(false); }
    if x.t == STR && y.t == STR { return boo(cmp16(txt(x.i), txt(y.i)) < 0); }
    let p = prim_num(x); let q = prim_num(y);
    if is_nan(p) || is_nan(q) { un() } else { boo(p < q) }
}
recursive fn equal(a0: V, b0: V) -> bool {
    var a = a0; var b = b0;
    if A.ver <= 5 { a = to_prim_num(a0); b = to_prim_num(b0); }
    if a.t <= 1 && b.t <= 1 { return true; }
    if a.t <= 1 && b.t != OBJ || b.t <= 1 && a.t != OBJ { return false; }
    if a.t == b.t {
        return match a.t {
            BOO => a.i == b.i,
            NUM => a.n == b.n || is_nan(a.n) && is_nan(b.n),
            STR => seq(a.i, b.i),
            _ => if a.i == b.i { true } else if is_clip(a.i) && is_clip(b.i) { let p = to_s(a); let q = to_s(b); seq(p, q) } else { false },
        };
    }
    if a.t == BOO { return equal(b, num(a.i as f64)); }
    if b.t == BOO { return equal(a, num(b.i as f64)); }
    if a.t == NUM && b.t == STR { return a.n == prim_num(b); }
    if a.t == STR && b.t == NUM { return b.n == prim_num(a); }
    if a.t == OBJ && !is_clip(a.i) { let p = to_prim_num(a); return p.t != OBJ && equal(b, p); }
    if b.t == OBJ && !is_clip(b.i) { let p = to_prim_num(b); return p.t != OBJ && equal(a, p); }
    false
}
fn strict(a: V, b: V) -> bool {
    if a.t != b.t { return false; }
    match a.t { UND, NUL => true, NUM => a.n == b.n || is_nan(a.n) && is_nan(b.n), STR => seq(a.i, b.i), OBJ => a.i == b.i || is_clip(a.i) && is_clip(b.i) && equal(a, b), _ => a.i == b.i }
}

// ---- property access ---------------------------------------------------------------------

fn super_proto(o: i64) -> V {                  // where a super object starts to look
    var p = objs[o].a as i64;
    for i in objs[o].b { let q = objs[p].proto; if q.t != OBJ { return un(); } p = q.i; }
    objs[p].proto
}
struct Hit { ok: bool, v: V, depth: i64 }
recursive fn search(start: V, name: i64, this: i64, resolve: bool) -> Hit {
    var p = start;
    var d = 0;
    while p.t == OBJ && d < 256 {
        let o = p.i as i64;
        if is_proto(name) && objs[o].has_proto && objs[o].kind != K_SUPER { return Hit { true, objs[o].proto, d }; }
        let i = find_prop(o, name, A.ver > 6);
        if i >= 0 && visible_in(props[i].flags, A.ver) {
            if props[i].virt && props[i].busy < busy_limit() && props[i].get >= 0 {
                props[i].busy += 1;
                let v = call_fn(props[i].get, ob(this), Ar { stk.len - 1, 0 }, 1, 0);
                props[i].busy = max(0, props[i].busy - 1);
                return Hit { true, v, d };
            }
            return Hit { true, props[i].val, d };
        }
        if objs[o].kind == K_DISP {
            let ok, v = disp_get(objs[o].a, name);
            if ok { return Hit { true, v, d }; }
        }
        p = objs[o].proto;
        d++;
    }
    if d >= 256 { halt("256 levels of prototypes"); return Hit { false, un(), 0 }; }
    if resolve {
        p = start;
        d = 0;
        while p.t == OBJ && d < 256 {
            let i = find_prop(p.i, a_resolve, A.ver > 6);
            if i >= 0 && props[i].val.t == OBJ {
                let b = stk.len;
                push(st(name));
                let v = call_fn(props[i].val.i, ob(this), mark_args(1), 0, 0);
                stk.resize(b);
                return Hit { true, v, 0 };
            }
            p = objs[p.i].proto;
            d++;
        }
    }
    Hit { false, un(), 0 }
}
recursive fn is_proto(name: i64) -> bool { name == a_proto || A.ver <= 6 && S[name].len == 9 && folded(name) == a_proto }
recursive fn get(o: i64, name: i64) -> V {
    if o < 0 { return un(); }
    if objs[o].kind == K_SUPER { return search(super_proto(o), name, objs[o].a, true).v; }
    search(ob(o), name, o, true).v
}
fn getn(o: i64, name: const u8[:]) -> V { get(o, at(name)) }
fn getv(o: i64, name: V) -> V { let s = to_s(name); get(o, atom(s)) }
fn get_quiet(o: i64, name: i64) -> Hit { search(ob(o), name, o, false) }
fn has_own(o: i64, name: i64) -> bool {
    if objs[o].kind == K_SUPER { return false; }
    if is_proto(name) { return objs[o].has_proto; }
    let i = find_prop(o, name, A.ver > 6);
    i >= 0 || objs[o].kind == K_DISP && disp_has(objs[o].a, name)
}
fn has(o: i64, name: i64) -> bool {
    var p = if objs[o].kind == K_SUPER { super_proto(o) } else { ob(o) };
    var d = 0;
    while p.t == OBJ && d < 256 { if has_own(p.i, name) { return true; } p = objs[p.i].proto; d++; }
    false
}
fn array_index(name: i64) -> i64 {             // -1 if the name is no array index
    let b = txt(name);
    if b.len == 0 || b.len > 11 { return -1; }
    var v = 0;
    for c in b { if c < '0' || c > '9' { return -1; } v = v * 10 + (c - '0'); }
    if v > 0x7FFFFFFF { -1 } else { v }
}
recursive fn set(o: i64, name: i64, v0: V) {
    if o < 0 || name == a_empty || S[name].len == 0 { return; }
    var v = v0;
    var this = o;
    var start = ob(o);
    if objs[o].kind == K_SUPER { this = objs[o].a; start = super_proto(o); }
    if objs[this].watch >= 0 {
        var w = objs[this].watch;
        while w >= 0 {
            if (if A.ver > 6 { watches[w].name == name } else { folded(watches[w].name) == folded(name) }) && watches[w].f >= 0 && watches[w].busy < busy_limit() {
                let old = if is_disp(this) && dos[objs[this].a].kind == C_EDIT { raw(this, name) } else { stored(this, name) };
                let b = stk.len;
                push(watches[w].data); push(v); push(old); push(st(name));
                watches[w].busy += 1;
                v = call_fn(watches[w].f, ob(this), mark_args(4), 0, 0);
                watches[w].busy -= 1;
                stk.resize(b);
                break;
            }
            w = watches[w].next;
        }
    }
    if is_proto(name) && objs[o].kind != K_SUPER { objs[o].proto = v; objs[o].has_proto = true; return; }
    var own = find_prop(o, name, A.ver > 6);
    if own < 0 && !(objs[o].kind == K_DISP && disp_has(objs[o].a, name)) || objs[o].kind == K_SUPER {
        var p = start;
        var d = 0;
        while p.t == OBJ && d < 256 {
            let i = find_prop(p.i, name, A.ver > 6);
            if i >= 0 && props[i].virt && visible_in(props[i].flags, A.ver) { call_set(i, this, v); return; }
            p = objs[p.i].proto;
            d++;
        }
    }
    if objs[o].kind == K_SUPER { return; }
    if objs[o].kind == K_ARRAY {
        if name == a_length { let n = to_int(v); trim_array(o, max(0, n)); }
        else { let i = array_index(name); if i >= 0 && i >= alen(o) { set_len(o, i + 1); } }
    } else if objs[o].kind == K_DISP {
        disp_notify(objs[o].a, name, v);
        if own < 0 && disp_set(objs[o].a, name, v) { return; }
    }
    own = find_prop(o, name, A.ver > 6);
    if own < 0 { add_prop(o, name, v, 0); return; }
    if props[own].virt { call_set(own, this, v); if props[own].name >= 0 { props[own].val = v; } return; }
    if props[own].flags & F_CONST == 0 { props[own].val = v; props[own].flags &= ~(128 | 256 | 1024 | 4096 | 8192 | 16384); }
}
fn setn(o: i64, name: const u8[:], v: V) { set(o, at(name), v); }
fn call_set(i: i64, this: i64, v: V) {
    if props[i].set < 0 || props[i].busy >= busy_limit() { return; }
    props[i].busy += 1;
    let b = stk.len;
    push(v);
    call_fn(props[i].set, ob(this), mark_args(1), 1, 0);
    stk.resize(b);
    props[i].busy = max(0, props[i].busy - 1);
}
// A getter or setter may be on the stack this many times at once.
fn busy_limit() -> i32 { if A.ver >= 7 { 65 } else { 1 } }
fn stored(o: i64, name: i64) -> V {
    var p = ob(o);
    var d = 0;
    while p.t == OBJ && d < 256 {
        let i = find_prop(p.i, name, A.ver > 6);
        if i >= 0 { return props[i].val; }
        if objs[p.i].kind == K_DISP { let ok, v = disp_get(objs[p.i].a, name); if ok { return v; } }
        p = objs[p.i].proto;
        d++;
    }
    un()
}
fn del(o: i64, name: i64) -> bool {
    if objs[o].kind == K_SUPER { return false; }
    if is_proto(name) { return false; }
    let i = find_prop(o, name, A.ver > 6);
    if i < 0 || props[i].flags & F_KEEP != 0 { return false; }
    drop_prop(i);
    true
}
fn alen(o: i64) -> i64 { let p = find_prop(o, a_length, true); if p >= 0 && props[p].val.t == NUM { to_i32(props[p].val.n) } else { 0 } }
fn set_len(o: i64, n: i64) { let p = find_prop(o, a_length, true); if p >= 0 { props[p].val = int(n); } else { add_prop(o, a_length, int(n), F_HIDE | F_KEEP); } }
fn trim_array(o: i64, n: i64) {
    let old = alen(o);
    if old - n > 100000 {
        var p = objs[o].first;
        while p >= 0 { let q = props[p].next; let i = array_index(props[p].name); if i >= n { drop_prop(p); } p = q; }
        return;
    }
    var i = old - 1;
    while i >= n { let p = find_prop(o, int_name(i), true); if p >= 0 { drop_prop(p); } i--; }
}
fn new_array() -> i32 {
    let o = new_obj(K_ARRAY, ob(protos[PR_ARRAY]));
    add_prop(o, a_length, int(0), F_HIDE | F_KEEP);
    return o;
}
fn apush(o: i64, v: V) { let n = alen(o); add_prop(o, int_name(n), v, 0); set_len(o, n + 1); }
fn aget(o: i64, i: i64) -> V { get(o, int_name(i)) }

// Names in the player's order, onto the operand stack: the prototype's first,
// then its own, newest first, then a clip's children.
recursive fn push_keys(o: i64, inherit: bool) -> i64 { let b = stk.len; keys_of(o, inherit, 0); stk.len - b }
recursive fn keys_of(o: i64, inherit: bool, d: i64) {
    if d >= 256 || objs[o].kind == K_SUPER { return; }
    if inherit && objs[o].proto.t == OBJ {
        let b = stk.len;
        keys_of(objs[o].proto.i, true, d + 1);
        var k = b;
        for i in b..stk.len { if !has_own(o, stk[i].i) { stk[k] = stk[i]; k++; } }
        stk.resize(k);
    }
    var i = objs[o].last;
    while i >= 0 { let q = props[i]; i = q.prev; if q.flags & F_HIDE == 0 { stk.push(st(q.name)); } }
    if is_clip(o) {
        var c = last_child(objs[o].a);
        while c >= 0 { if dos[c].name >= 0 && !dos[c].pending { stk.push(st(dos[c].name)); } c = dos[c].prev; }
    }
}

// ---- calls ---------------------------------------------------------------------------------

struct Def { start: i64, end: i64, name: i32, par: i64, npar: i64, nreg: i64, flags: i64, ver: i64 }
struct Param { reg: i32, name: i32 }
var defs: Def[>..];
var params: Param[>..];
struct Pool { at: i64, first: i64, n: i64 }
var pools: Pool[>..];
var pool_vals: i32[>..];
var code_index: i32[>..];                      // open addressing on code offsets, for defs, pools and literals
struct CodeKey { p: i64, v: i32 }
var code_keys: CodeKey[>..];
fn cached(p: i64) -> i64 {
    if code_index.len == 0 { return -1; }
    let mask = code_index.len - 1;
    var i = (p * 0x9E3779B1 >> 7) & mask;
    while code_index[i] != 0 { let k = code_keys[code_index[i] - 1]; if k.p == p { return k.v; } i = (i + 1) & mask; }
    -1
}
fn remember(p: i64, v: i64) {
    code_keys.push(CodeKey { p, v as! i32 });
    if code_keys.len * 2 >= code_index.len {
        let n = max(1024, code_index.len * 2);
        code_index.clear();
        code_index.resize(n, 0);
        for k in code_keys.len { put_code(k); }
    } else { put_code(code_keys.len - 1); }
}
fn put_code(k: i64) {
    let mask = code_index.len - 1;
    var i = (code_keys[k].p * 0x9E3779B1 >> 7) & mask;
    while code_index[i] != 0 { i = (i + 1) & mask; }
    code_index[i] = (k + 1) as! i32;
}

fn runaway(why: const u8[:]) { halt(why); dead = true; }
fn check_limits() {
    if sheap.len > MAX_TEXT || objs.len > MAX_OBJS || props.len > MAX_PROPS || stk.len > MAX_STACK || dos.len > MAX_CLIPS { runaway("it used too much memory"); }
    // Always the real clock: the command line's own stands still during a script.
    if ops & 0xFFFF == 0 { if clock() * 1000.0 - script_start > 15000.0 { runaway("it ran for 15 seconds"); } }
}
fn halt(why: const u8[:]) { if !halted { halted = true; warn(str("script stopped: ", why)); } }

fn new_scope(parent: i64, vals: i64, cls: i64) -> i32 {      // class 0 global, 1 target, 2 local, 3 with
    let s = new_obj(K_SCOPE, un());
    objs[s].a = parent as! i32;
    objs[s].b = vals as! i32;
    objs[s].c = cls as! i32;
    return s;
}

// reason: 0 call, 1 made by the player itself, 2 constructor. `depth` is how far
// up the prototype chain the method was found, for its `super`.
recursive fn call_fn(f: i64, this: V, a: Ar, sdepth: i64, reason: i64) -> V {
    if f < 0 || exc || halted { return un(); }
    let k = objs[f].kind;
    if k == K_NATIVE {
        let id = if reason == 2 && objs[f].b >= 0 { objs[f].b } else { objs[f].a };
        if id < 0 { return un(); }
        return native(id, this, a, reason == 2, f);
    }
    if k == K_SUPER {
        // super(...) runs the parent constructor on the same object.
        var p = objs[f].a as i64;
        for i in objs[f].b { let q = objs[p].proto; if q.t != OBJ { return un(); } p = q.i; }
        let c = get_quiet(p, a_ctor_);
        if !c.ok || c.v.t != OBJ { return un(); }
        return call_fn(c.v.i, ob(objs[f].a), a, objs[f].b + 1, 2);
    }
    if k != K_FUNC { return un(); }
    if depth >= max_depth { halt("256 levels of recursion"); return un(); }
    let d = defs[objs[f].a];
    let old = A;
    let this_do = if this.t == OBJ && is_disp(this.i) { objs[this.i].a as i64 } else { target_or_root() };
    let closure = A.ver >= 6;
    var base = this_do;
    if closure || reason == 1 {
        let bo = live(objs[f].d);
        if bo >= 0 { base = objs[bo].a; }
    }
    var ver = d.ver;
    var parent = objs[f].b;
    if !closure {
        ver = max(5, movies[dos[base].movie].ver);
        parent = new_scope(global_scope, disp_obj(base), 1);
    }
    let locals = new_obj(K_PLAIN, un());
    objs[locals].has_proto = false;
    let inherits = d.flags & 3 != 0;
    A = Act { ver: ver, scope: new_scope(parent, locals, 2), pool: objs[f].c, base: base as! i32, target: base as! i32, this: if inherits { old.this } else { this },
              callee: f as! i32, rb: regs.len, nr: d.nreg, ret: un(), native: false };
    regs.resize(regs.len + d.nreg, un());
    var r = 1;
    if d.flags & 1 != 0 { set_reg(r, if d.flags & 2 != 0 { un() } else { this }); r++; }
    if d.flags & 8 == 0 || d.flags & 4 != 0 {
        let ar = new_array();
        for i in a.n { apush(ar, arg(a, i)); }
        def(ar, a_callee, ob(f), F_HIDE);
        def(ar, a_caller, if old.callee >= 0 { ob(old.callee) } else { nul() }, F_HIDE);
        if d.flags & 4 != 0 { set_reg(r, ob(ar)); r++; } else { def(locals, a_arguments, ob(ar), 0); }
    }
    var zuper = un();
    if d.flags & 32 == 0 && this.t == OBJ {
        let z = new_obj(K_SUPER, un());
        objs[z].has_proto = false;
        let real = if objs[this.i].kind == K_SUPER { objs[this.i].a } else { this.i };
        objs[z].a = real;
        objs[z].b = sdepth as! i32;
        zuper = ob(z);
    }
    if d.flags & 16 != 0 { set_reg(r, zuper); r++; } else if zuper.t == OBJ { def(locals, a_super, zuper, 0); }
    if d.flags & 64 != 0 { set_reg(r, ob(disp_obj(root_of(base)))); r++; }
    if d.flags & 128 != 0 { let p = clip_parent(base); if p >= 0 { set_reg(r, ob(disp_obj(p))); r++; } }
    if d.flags & 256 != 0 { set_reg(r, ob(global_obj)); r++; }
    for i in d.npar {
        let q = params[d.par + i];
        if q.reg > 0 { set_reg(q.reg, arg(a, i)); } else { def(locals, q.name, arg(a, i), 0); }
    }
    depth++;
    let sb = stk.len;
    run(d.start, d.end);
    depth--;
    let ret = A.ret;
    if stk.len > sb { stk.resize(sb); }
    regs.resize(min(regs.len, A.rb));
    A = old;
    if exc { un() } else { ret }
}
var global_scope = 0;
var max_depth = 255;
fn set_reg(i: i64, v: V) { if i < A.nr { regs[A.rb + i] = v; } else if A.nr == 0 && i < 4 { gregs[i] = v; } }
fn get_reg(i: i64) -> V { if i < A.nr { regs[A.rb + i] } else if A.nr == 0 && i < 4 { gregs[i] } else { un() } }

recursive fn call_method(o: i64, name: i64, a: Ar, reason: i64) -> V {
    if o < 0 { return un(); }
    if objs[o].kind == K_SUPER {
        let h = search(super_proto(o), name, objs[o].a, reason != 1);
        if !h.ok || h.v.t != OBJ { return un(); }
        return call_fn(h.v.i, ob(objs[o].a), a, objs[o].b + h.depth + 1, reason);
    }
    if is_disp(o) && dos[objs[o].a].removed { return un(); }
    let h = search(ob(o), name, o, reason != 1);
    if !h.ok || h.v.t != OBJ { return un(); }
    call_fn(h.v.i, ob(o), a, max(1, h.depth), reason)
}
recursive fn construct(f: i64, a: Ar) -> V {
    if f < 0 || objs[f].kind != K_FUNC && objs[f].kind != K_NATIVE { return un(); }
    let p = raw(f, a_prototype);
    let o = new_obj(K_PLAIN, p);
    ctor_props(o, f);
    let r = call_fn(f, ob(o), a, 1, 2);
    if objs[f].kind == K_NATIVE && objs[f].b >= 0 { r } else { ob(o) }
}
fn ctor_props(o: i64, f: i64) {
    def(o, a_ctor_, ob(f), F_HIDE);
    if A.ver < 7 { def(o, a_ctor, ob(f), F_HIDE); }
}
fn instance_of(v: V, class: V) -> bool {
    if v.t != OBJ || class.t != OBJ { return false; }
    let p = get(class.i, a_prototype);
    if p.t != OBJ { return false; }
    let o = live(v.i);
    if o < 0 { return false; }
    derives(o, p.i)
}
recursive fn has_iface(o: i64, p: i64, d: i64) -> bool {
    if o == p { return true; }
    if d > 32 { return false; }
    var i = objs[o].ifaces;
    while i >= 0 { if has_iface(ifaces[i].proto, p, d + 1) { return true; } i = ifaces[i].next; }
    false
}
fn derives(o: i64, p: i64) -> bool {
    var q = objs[if objs[o].kind == K_SUPER { objs[o].a as i64 } else { o }].proto;
    if objs[o].kind == K_SUPER { q = super_proto(o); }
    var d = 0;
    while q.t == OBJ && d < 256 { if has_iface(q.i, p, 0) { return true; } q = objs[q.i].proto; d++; }
    false
}

// ---- variables and targets --------------------------------------------------------------------

fn target_or_root() -> i64 { if A.target >= 0 { A.target } else { root_of(A.base) } }
fn target_or_base() -> i64 { if A.target >= 0 { A.target } else { A.base } }

// "a.b", "/a/b", "../a:b" and so on, from object `start`; -1 if a step fails.
// The path is a range of the string heap, since getters may run on the way.
fn whole(s: i64) -> Span { Span { S[s].off, S[s].off + S[s].len } }
fn upto(s: i64, k: i64) -> Span { Span { S[s].off, S[s].off + k } }
fn heap(p: Span) -> const u8[:] { sheap[p.a..max(p.a, p.b)] }
recursive fn resolve_path(root: i64, start: i64, path: Span, first0: bool, with_this: bool) -> i64 {
    if path.b <= path.a { return start; }
    var i = path.a;
    let e = path.b;
    var first = first0;
    let v5 = A.ver >= 5;
    var o = start;
    var slash = false;
    if sheap[i] == '/' { i++; first = false; o = disp_obj(root); slash = true; }
    while i < e {
        if v5 { while i < e && sheap[i] == ':' { i++; } if i >= e { break; } }
        var v = un();
        if i + 1 < e && sheap[i] == '.' && sheap[i + 1] == '.' && (i + 2 == e || sheap[i + 2] == '/' || v5 && sheap[i + 2] == ':') {
            if i + 2 < e && sheap[i + 2] == '/' { slash = true; }
            i += 3;
            let d = obj_disp(o);
            let q = if d >= 0 { clip_parent(d) } else { -1 };
            if q < 0 { return -1; }
            v = ob(disp_obj(q));
        } else {
            let n0 = i;
            while i < e {
                let c = sheap[i];
                if c == ':' && v5 || c == '.' && v5 && !slash { break; }
                if c == '/' { slash = true; break; }
                i++;
            }
            let nm = Span { n0, i };
            i++;
            let lv = if first { level_name(heap(nm)) } else { -1 };
            if v5 && with_this && heap(nm) == "this" { v = A.this; }
            else if v5 && first && heap(nm) == "_root" { v = ob(disp_obj(root_of(A.base))); }
            else if lv >= 0 { let l = level_clip(lv); if l < 0 { return -1; } v = ob(disp_obj(l)); }
            else {
                let d = obj_disp(o);
                let c = if d >= 0 { child_named(d, heap(nm), A.ver > 6) } else { -1 };
                if c >= 0 { v = child_value(c); }
                else { v = get(o, at(heap(nm))); }
            }
        }
        first = false;
        o = deref(v);
        if o < 0 { return -1; }
    }
    o
}
// The object of a child, or its parent's when the child is not scriptable.
fn child_value(c: i64) -> V { if dos[c].obj >= 0 { ob(dos[c].obj) } else if dos[c].parent >= 0 { ob(disp_obj(dos[c].parent)) } else { un() } }

fn find_target(v: V, start: i64, allow_empty: bool) -> i64 {      // a display object, or -1
    if v.t == OBJ && !is_clip(v.i) { let d = obj_disp(v.i); if d >= 0 { return d; } }
    if v.t == OBJ && is_clip(v.i) { let o = live(v.i); return obj_disp(o); }
    let s = to_s(v);
    if S[s].len == 0 && !allow_empty { return -1; }
    obj_disp(resolve_path(root_of(start), disp_obj(start), whole(s), true, false))
}

fn last_sep(b: const u8[:], dots: bool) -> i64 { var i = b.len - 1; while i >= 0 { if b[i] == ':' || dots && b[i] == '.' { return i; } i--; } -1 }

// A variable's value, and the object that holds it (for calls), or -1.
struct Var { v: V, o: i64 }
recursive fn get_var(s: i64) -> Var {
    var plain = true; var slash = false;
    for c in txt(s) { if c == ':' || c == '.' || c == '/' { plain = false; if c == '/' { slash = true; } } }
    if plain { return resolve(atom(s)); }
    let start = target_or_root();
    let k = last_sep(txt(s), A.ver >= 5);
    if k >= 0 {
        if k == 0 { return Var { un(), -1 }; }
        let name = at(txt(s)[k + 1..]);
        var sc = A.scope;
        while sc >= 0 {
            let o = resolve_path(root_of(start), objs[sc].b, upto(s, k), true, true);
            if o >= 0 && has(o, name) { return Var { get(o, name), o }; }
            sc = objs[sc].a;
        }
        return Var { un(), -1 };
    }
    if A.ver >= 5 && slash {
        var sc = A.scope;
        while sc >= 0 {
            let o = resolve_path(root_of(start), objs[sc].b, whole(s), false, false);
            if o >= 0 { return Var { ob(o), -1 }; }
            sc = objs[sc].a;
        }
    }
    resolve(atom(s))
}
recursive fn resolve(name: i64) -> Var {
    if A.ver >= 5 && (name == a_this || (if A.ver <= 5 { objs[A.scope].c != 2 } else { A.ver == 6 }) && folded(name) == a_this) { return Var { A.this, -1 }; }
    var sc = A.scope as i64;
    while sc >= 0 {
        var o = objs[sc].b as i64;
        if is_disp(o) && dos[objs[o].a].removed { o = disp_obj(target_or_root()); }
        if o >= 0 {
            // One walk instead of has() and then get().
            let h = search(ob(o), name, o, false);
            if h.ok { return Var { h.v, o }; }
            if exc { return Var { un(), -1 }; }
        }
        sc = objs[sc].a;
    }
    let ok, v = path_prop(target_or_root(), name);
    Var { if ok { v } else { un() }, -1 }
}
recursive fn set_var(s: i64, v: V) {
    if S[s].len == 0 { return; }
    if atom(s) == a_this && A.ver >= 5 { A.this = v; return; }
    let k = last_sep(txt(s), true);
    if k >= 0 {
        let start = target_or_root();
        var sc = A.scope;
        while sc >= 0 {
            let o = resolve_path(root_of(start), objs[sc].b, upto(s, k), true, true);
            if o >= 0 { set(o, at(txt(s)[k + 1..]), v); return; }
            sc = objs[sc].a;
        }
        return;
    }
    let name = atom(s);
    var sc = A.scope;
    while sc >= 0 {
        let q = objs[sc];
        let gone = is_disp(q.b) && dos[objs[q.b].a].removed;
        if !gone && (q.c == 1 || has(q.b, name)) || q.a < 0 { set(q.b, name, v); return; }
        sc = q.a;
    }
}
fn define_local(name: i64, v: V) {
    var sc = A.scope;
    var local = false;
    while sc >= 0 { if objs[sc].c == 2 { local = true; break; } if objs[sc].c == 1 { break; } sc = objs[sc].a; }
    if !local && last_sep(txt(name), true) >= 0 { set_var(name, v); return; }
    sc = A.scope;
    let n = atom(name);
    while objs[sc].c == 3 && objs[sc].a >= 0 { if has_own(objs[sc].b, n) { break; } sc = objs[sc].a; }
    set(objs[sc].b, n, v);
}
// tellTarget: the same scopes, with the clip exchanged.
recursive fn retarget(sc: i64, o: i64) -> i32 {
    let q = objs[sc];
    if q.c == 1 { return new_scope(q.a, o, 1); }
    if q.a < 0 { return sc as! i32; }
    new_scope(retarget(q.a, o), q.b, q.c)
}
fn set_target(path: i64) {
    if S[path].len == 0 { A.target = A.base; }
    else {
        let d = obj_disp(resolve_path(root_of(A.base), disp_obj(A.base), whole(path), true, false));
        A.target = if d >= 0 && !dos[d].removed && !dos[A.base].removed { d as! i32 } else { -1 };
    }
    A.scope = retarget(A.scope, disp_obj(target_or_root()));
}

// ---- the interpreter ----------------------------------------------------------------------------

fn new_func(d: i64) -> i32 {
    let f = new_obj(K_FUNC, ob(protos[PR_FUNC]));
    objs[f].a = d as! i32;
    objs[f].b = A.scope;
    objs[f].c = A.pool;
    objs[f].d = disp_obj(A.base) as! i32;
    let p = new_obj(K_PLAIN, ob(protos[PR_OBJECT]));
    def(p, a_ctor, ob(f), F_HIDE);
    def(f, a_prototype, ob(p), F_HIDE | F_KEEP);
    let c = raw(global_obj, a_function);
    if c.t == OBJ { def(f, a_ctor, c, F_HIDE); }
    return f;
}
fn lit(sp: Span) -> i32 {                      // a string in the code, as an atom
    let c = cached(sp.a);
    if c >= 0 { return c as! i32; }
    let s = atom(from_file(sp, A.ver));
    remember(sp.a, s);
    s
}
fn truth(b: bool) -> V { boo(b) }

// Runs the actions in D[start..end]. True if they returned or threw.
recursive fn run(start: i64, end: i64) -> bool {
    var r = rd(start, end);
    while r.p < end && r.p >= 0 {
        ops++;
        if ops & 0xFF == 0 || sheap.len > MAX_TEXT { check_limits(); }
        if halted || dead { return true; }
        let op = u8r(r);
        var next = r.p;
        var len = 0;
        if op >= 0x80 { len = u16r(r); next = r.p + len; }
        match op {
            0 => { return false; },
            // timeline
            4 => { let c = target_or_root(); if A.target >= 0 { next_frame(c); } },
            5 => { if A.target >= 0 { prev_frame(A.target); } },
            6 => { if A.target >= 0 { play(A.target); } },
            7 => { if A.target >= 0 { stop(A.target); } },
            8 => {},
            9 => { stop_all_sounds(); },
            // SWF 4 arithmetic and logic
            0x0A => { let a = pop(); let b = to_num(pop()); push(num(b + to_num(a))); },
            0x0B => { let a = to_num(pop()); let b = to_num(pop()); push(num(b - a)); },
            0x0C => { let a = to_num(pop()); let b = to_num(pop()); push(num(a * b)); },
            0x0D => {
                let a = to_num(pop()); let b = to_num(pop());
                push(if A.ver < 5 && a == 0.0 { txtv("#ERROR#") } else { num(b / a) });
            },
            0x0E => { let a = to_num(pop()); let b = to_num(pop()); push(truth(b == a)); },
            0x0F => { let a = pop(); let b = to_num(pop()); push(truth(b < to_num(a))); },
            0x10 => { let a = to_bool(pop()); let b = to_bool(pop()); push(truth(a && b)); },
            0x11 => { let a = to_bool(pop()); let b = to_bool(pop()); push(truth(a || b)); },
            0x12 => { let a = to_bool(pop()); push(truth(!a)); },
            0x13 => { let a = to_s(pop()); let b = to_s(pop()); push(truth(seq(a, b))); },
            0x14 => { let a = to_s(pop()); push(int(slen(a))); },
            0x15, 0x35 => {
                let n = to_int(pop()); let i = to_int(pop()); let s = to_s(pop());
                let from = max(i - 1, 0);
                push(st(ssub(s, from, if n < 0 { slen(s) } else { from + n })));
            },
            0x17 => { pop(); },
            0x18 => { let n = to_num(pop()); push(int(to_i32(trunc(n)))); },
            0x1C => { let s = to_s(pop()); let v = get_var(s); push(if A.ver < 5 && v.v.t == OBJ && is_disp(v.v.i) { un() } else { v.v }); },
            0x1D => { let v = pop(); let s = to_s(pop()); set_var(s, v); },
            0x20 => { let v = pop(); if v.t == OBJ { let o = live(v.i); let d = obj_disp(o); if d >= 0 { A.target = d as! i32; } else { let ts = to_s(v); A.target = -1; set_target(ts); } A.scope = retarget(A.scope, disp_obj(target_or_root())); } else { let s = to_s(v); set_target(s); } },
            0x21 => { let a = to_s(pop()); let b = to_s(pop()); push(st(scat(b, a))); },
            0x22 => {
                let i = to_num(pop()); let p = pop();
                let d = if A.target >= 0 { find_target(p, A.target, true) } else { find_target(p, A.base, false) };
                push(if d >= 0 && is_finite(i) && i > -1.0 { get_prop(d, i as i64) } else { un() });
            },
            0x23 => {
                let v = pop(); let i = to_num(pop()); let p = pop();
                let d = if A.target >= 0 { find_target(p, A.target, true) } else { find_target(p, A.base, false) };
                if d >= 0 && is_finite(i) && i > -1.0 { set_prop(d, i as i64, v); }
            },
            0x24 => {
                let dp = to_int(pop()); let name = to_s(pop()); let src = pop();
                let d = find_target(src, target_or_root(), true);
                if d >= 0 && dos[d].kind == C_SPRITE { duplicate_clip(d, name, dp, -1); }
            },
            0x25 => { let v = pop();
                let d = find_target(v, target_or_root(), true);
                if d >= 0 { remove_by_script(d); if A.target >= 0 && dos[A.target].removed { A.target = if dos[A.base].removed { -1 } else { A.base }; A.scope = retarget(A.scope, disp_obj(target_or_root())); } } },
            0x26 => { let v = pop(); let s = to_s(v); trace(s, v.t == UND); },
            0x27 => {
                let v = pop();
                let lock = to_bool(pop()); 
                var bounds = norect();
                if to_bool(pop()) { let y1 = to_num(pop()); let x1 = to_num(pop()); let y0 = to_num(pop()); let x0 = to_num(pop()); grow(bounds, x0 * 20.0, y0 * 20.0); grow(bounds, x1 * 20.0, y1 * 20.0); }
                let d = find_target(v, target_or_root(), true);
                if d >= 0 { start_drag(d, lock, bounds); }
            },
            0x28 => { drag = -1; },
            0x29 => { let a = to_s(pop()); let b = to_s(pop()); push(truth(compare(txt(b), txt(a)) < 0)); },
            0x2A => { exv = pop(); exc = true; },
            0x2B => { let o = pop(); let c = pop(); push(if instance_of(o, c) { o } else { nul() }); },
            0x2C => {
                let c = deref(pop()); let nv = pop();
                let n = if nv.t == OBJ { 0 } else { to_int(nv) };
                var head = -1;
                for i in clamp(n, 0, stk.len) {
                    let q = pop();
                    if q.t == OBJ { let p = get(q.i, a_prototype); if p.t == OBJ { ifaces.push(Iface { p.i, head as! i32 }); head = ifaces.len - 1; } }
                }
                if c >= 0 && n > 0 && A.ver >= 7 { let p = get(c, a_prototype); if p.t == OBJ { objs[p.i].ifaces = head as! i32; } }
            },
            0x30 => { let n = to_int(pop()); push(int(if n > 0 { rnd.rand_int(n) } else { 0 })); },
            0x31 => { let s = to_s(pop()); push(int(slen(s))); },
            0x32, 0x36 => { let s = to_s(pop()); let c = char_at(s, 0); push(int(if c > 0xFFFF { 0xFFFD } else { max(0, c) })); },
            0x33, 0x37 => { let n = to_int(pop()) & 0xFFFF; push(st(if n == 0 { 0 } else { mk_char(if op == 0x33 && A.ver < 6 { n & 255 } else { n }) })); },
            0x34 => { push(num(floor(clock_ms() - start_ms))); },
            // SWF 5 and later
            0x3A => { let n = to_s(pop()); let o = to_o(pop()); push(boo(o >= 0 && del(o, atom(n)))); },
            0x3B => {
                let s = to_s(pop());
                let n = atom(s);
                var sc = A.scope; var done = false;
                let k = last_sep(txt(s), true);
                if k >= 0 {
                    let o = deref(get_var(ssub(s, 0, ulen(txt(s)[..k]))).v);
                    if o >= 0 { done = del(o, at(txt(s)[k + 1..])); }
                    else { let pv = get_var(ssub(s, 0, ulen(txt(s)[..k]))).v; if !nullish(pv) { trace(mk("Parameters of primitive types are no longer coerced into the required type - Object."), false); } }
                    sc = -1;
                }
                while sc >= 0 { if has(objs[sc].b, n) { done = del(objs[sc].b, n); break; } sc = objs[sc].a; }
                push(boo(done));
            },
            0x3C => { let v = pop(); let n = to_s(pop()); define_local(n, v); },
            0x3D => {
                let n = to_s(pop()); let c = to_int(pop());
                let a = mark_args(c);
                let v = get_var(n);
                // A plain function is called on the scope object that holds it.
                let this = ob(if v.o >= 0 { v.o } else { disp_obj(target_or_root()) });
                let res = if v.v.t == OBJ { call_fn(v.v.i, this, a, 0, 0) } else { un() };
                stk.resize(min(stk.len, a.b + 1 - a.n));
                push(res);
                if dos[A.base].removed { A.ret = un(); return true; }
            },
            0x3E => { A.ret = pop(); return true; },
            0x3F => { let a = to_num(pop()); let b = to_num(pop()); push(num(b % a)); },
            0x40 => {
                let n = atom(to_s(pop())); let c = to_int(pop());
                let a = mark_args(c);
                let v = resolve(n);
                let f = to_o(v.v);
                let res = construct(f, a);
                stk.resize(min(stk.len, a.b + 1 - a.n));
                push(res);
                if dos[A.base].removed { A.ret = un(); return true; }
            },
            0x41 => { let n = to_s(pop()); define_undef(atom(n)); },
            0x42 => {
                let nv = to_num(pop());
                let ar = new_array();
                if nv >= 0.0 && nv <= 0x7FFFFFFF { for i in min(nv as i64, max(stk.len, 0)) { apush(ar, pop()); } set_len(ar, max(alen(ar), nv as i64)); }
                push(if nv < 0.0 || nv > 0x7FFFFFFF { un() } else { ob(ar) });
            },
            0x43 => {
                let n = to_int(pop());
                let o = new_obj(K_PLAIN, ob(protos[PR_OBJECT]));
                if n >= 0 { for i in min(n, stk.len / 2 + 1) { let v = pop(); let k = to_s(pop()); set(o, atom(k), v); } }
                push(ob(o));
            },
            0x44 => { let v = pop(); push(txtv(type_of(v))); },
            0x45 => { let v = pop(); push(if v.t == OBJ && is_disp(v.i) { let l = live(v.i); if l < 0 { un() } else { st(path_of(objs[l].a)) } } else { un() }); },
            0x46, 0x55 => {
                let v = pop();
                let o = if op == 0x46 { let s = to_s(v); deref(get_var(s).v) } else { deref(v) };
                push(un());
                if o >= 0 { let b = stk.len; let k = push_keys(o, true); reverse_tail(b); }
            },
            0x47 => {
                let a = to_prim(pop()); let b = to_prim(pop());
                if a.t == STR || b.t == STR { let x = to_s(a); let y = to_s(b); push(st(scat(y, x))); }
                else { let y = to_num(b); let x = to_num(a); push(num(y + x)); }
            },
            0x48 => { let a = pop(); let b = pop(); push(less(b, a)); },
            0x49 => { let a = pop(); let b = pop(); push(boo(equal(b, a))); },
            0x4A => { let v = to_num(pop()); push(num(v)); },
            0x4B => { let s = to_s(pop()); push(st(s)); },
            0x4C => { let v = pop(); push(v); push(v); },
            0x4D => { let a = pop(); let b = pop(); push(a); push(b); },
            0x4E => {
                let nv = pop(); let ov = pop();
                let n = atom(to_s(nv));
                let o = to_o(ov);
                push(get(o, n));
            },
            0x4F => {
                let v = pop(); let nv = pop(); let ov = pop();
                let n = atom(to_s(nv));
                let o = to_o(ov);
                if o >= 0 { set(o, n, v); }
            },
            0x50 => { let v = to_num(pop()); push(num(v + 1.0)); },
            0x51 => { let v = to_num(pop()); push(num(v - 1.0)); },
            0x52, 0x53 => {
                let nv = pop(); let ov = pop(); let c = to_int(pop());
                let a = mark_args(c);
                var res = un();
                if !nullish(ov) {
                    let name = if nv.t == UND { a_empty } else { atom(to_s(nv)) };
                    // Primitives become objects first, which pushes above the arguments.
                    let o = to_o(ov);
                    if o >= 0 {
                        if op == 0x52 {
                            if S[name].len == 0 { res = call_fn(o, un(), a, 0, 0); } else { res = call_method(o, name, a, 0); }
                        } else {
                            if S[name].len == 0 { res = construct(o, a); }
                            else { let f = get(o, name); if f.t == OBJ { res = construct(f.i, a); } }
                        }
                    }
                }
                stk.resize(min(stk.len, a.b + 1 - a.n));
                push(res);
                if !nullish(ov) && dos[A.base].removed { A.ret = un(); return true; }
            },
            0x54 => { let c = pop(); let o = pop(); push(boo(instance_of(o, c))); },
            0x59 => { },
            0x60 => { let a = to_int(pop()); let b = to_int(pop()); push(int((a & b) as! i32)); },
            0x61 => { let a = to_int(pop()); let b = to_int(pop()); push(int((a | b) as! i32)); },
            0x62 => { let a = to_int(pop()); let b = to_int(pop()); push(int((a ^ b) as! i32)); },
            0x63 => { let a = to_int(pop()) & 31; let b = to_int(pop()); push(int((b << a) as! i32)); },
            0x64 => { let a = to_int(pop()) & 31; let b = to_int(pop()); push(int(b >> a)); },
            0x65 => { let a = to_int(pop()) & 31; let b = to_int(pop()) & 0xFFFFFFFF; let v = b >> a; push(int(if A.ver == 8 || A.ver == 9 { v as! i32 } else { v })); },
            0x66 => { let a = pop(); let b = pop(); push(boo(strict(a, b))); },
            0x67 => { let a = pop(); let b = pop(); push(less(a, b)); },
            0x68 => { let a = to_s(pop()); let b = to_s(pop()); push(truth(compare(txt(b), txt(a)) > 0)); },
            0x69 => {
                let sup = to_o_bare(pop()); let sub = to_o_bare(pop());
                let p = new_obj(K_PLAIN, get(sup, a_prototype));
                def(p, a_ctor_, ob(sup), F_HIDE);
                set(sub, a_prototype, ob(p));
            },
            0x81 => { let f = u16r(r); if A.target >= 0 { goto_frame(A.target, f + 1, false); } },
            0x83 => { let u = lit(cstr(r)); let t = lit(cstr(r)); get_url(u, st(t), 0); },
            0x87 => { let i = u8r(r); if stk.len > 0 { set_reg(i, stk[stk.len - 1]); } },
            0x88 => {
                var p = cached(start_of(r.p));
                if p < 0 {
                    p = pools.len;
                    let at_ = r.p;
                    let n = u16r(r);
                    let first = pool_vals.len;
                    for i in n { if r.p > next { pool_vals.push(a_undefined); } else { let s = atom(from_file(cstr(r), A.ver)); pool_vals.push(s); } }
                    pools.push(Pool { at_, first, n });
                    remember(start_of(at_), p);
                }
                A.pool = p as! i32;
            },
            0x8A => { r.p = next; },               // everything has loaded before the movie starts
            0x8B => { let s = lit(cstr(r)); set_target(s); },
            0x8C => { let s = lit(cstr(r)); if A.target >= 0 { let f = label_frame(A.target, txt(s)); if f > 0 { goto_frame(A.target, f, false); } } },
            0x8D => { pop(); },
            0x8E, 0x9B => {
                let at_ = r.p;
                var d = cached(at_);
                if d < 0 {
                    var q = Def { par: params.len, ver: A.ver, .. };
                    let name = from_file(cstr(r), A.ver);
                    q.name = name;
                    q.npar = u16r(r);
                    if op == 0x8E { q.nreg = u8r(r); q.flags = u16r(r); } else { q.flags = 0; }
                    for i in q.npar { let g = if op == 0x8E { u8r(r) } else { 0 }; let s = atom(from_file(cstr(r), A.ver)); params.push(Param { g as! i32, s }); }
                    q.start = next;
                    let n = u16r(r);
                    q.start = r.p;
                    q.end = min(r.p + n, D.len);
                    d = defs.len;
                    defs.push(q);
                    remember(at_, d);
                }
                let q = defs[d];
                next = q.end;
                let f = new_func(d);
                if S[q.name].len > 0 { define_local(q.name, ob(f)); } else { push(ob(f)); }
            },
            0x8F => {
                let fl = u8r(r);
                let nt = u16r(r); let nc = u16r(r); let nf = u16r(r);
                var name = -1;
                var reg = -1;
                if fl & 4 != 0 { reg = u8r(r); } else { name = lit(cstr(r)); }
                let t0 = r.p;
                let c0 = t0 + nt; let f0 = c0 + nc;
                next = f0 + nf;
                let old_scope = A.scope; let height = stk.len;
                var done = run(t0, c0);
                if exc && !halted && fl & 1 != 0 {
                    exc = false;
                    if stk.len > height { stk.resize(height); }
                    A.scope = old_scope;
                    let v = exv;
                    if reg >= 0 { set_reg(reg, v); } else { set_var(name, v); }
                    done = run(c0, f0);
                }
                if fl & 2 != 0 && !halted {
                    let e = exc; let ev = exv; let rv = A.ret;
                    exc = false;
                    let d2 = run(f0, next);
                    if d2 || exc { return true; }
                    exc = e; exv = ev; A.ret = rv;
                }
                if done { return true; }
            },
            0x94 => {
                let n = u16r(r);
                let v = pop();
                let b = r.p;
                next = b + n;
                let o = to_o(v);
                if o >= 0 {
                    let old = A.scope;
                    A.scope = new_scope(old, o, 3);
                    let done = run(b, next);
                    A.scope = old;
                    if done { return true; }
                }
            },
            0x96 => {
                while r.p < next {
                    match u8r(r) {
                        0 => { let s = lit(cstr(r)); push(st(s)); },
                        1 => { push(num(f32_bits(u32r(r) as! u32))); },
                        2 => { push(nul()); },
                        3 => { push(un()); },
                        4 => { let g = u8r(r); push(get_reg(g)); },
                        5 => { push(boo(u8r(r) != 0)); },
                        6 => { let hi = u32r(r) as! u64; let lo = u32r(r) as! u64; push(num(f64_bits(hi << 32 | lo))); },
                        7 => { push(int(i32r(r))); },
                        8 => { let i = u8r(r); push_const(i); },
                        9 => { let i = u16r(r); push_const(i); },
                        _ => { break; },
                    }
                }
            },
            0x99 => { let d = i16r(r); next += d; },
            0x9A => {
                let fl = u8r(r);
                let t = pop(); let u = to_s(pop());
                get_url(u, t, fl);
            },
            0x9D => { let d = i16r(r); if to_bool(pop()) { next += d; } },
            0x9E => { let v = pop(); call_frame(v); },
            0x9F => {
                let fl = u8r(r);
                let bias = if fl & 2 != 0 { u16r(r) } else { 0 };
                let v = pop();
                let c = target_or_root();
                if dos[c].kind == C_SPRITE { goto_value(c, v, fl & 1 != 0, bias); }
            },
            _ => {},
        }
        if exc { return true; }
        r.p = next;
        r.bit = 0;
    }
    false
}
fn start_of(p: i64) -> i64 { -p - 1 }          // pools and definitions never share a key with literals
fn define_undef(n: i64) {
    var sc = A.scope;
    while objs[sc].c == 3 && objs[sc].a >= 0 { sc = objs[sc].a; }
    let o = objs[sc].b;
    if !has(objs[A.scope].b, n) { set(o, n, un()); }
}
fn push_const(i: i64) {
    if A.pool >= 0 && i < pools[A.pool].n { push(st(pool_vals[pools[A.pool].first + i])); } else { push(un()); }
}
fn reverse_tail(b: i64) { var i = b; var j = stk.len - 1; while i < j { let t = stk[i]; stk[i] = stk[j]; stk[j] = t; i++; j--; } }
fn skip_actions(p0: i64, n: i64, end: i64) -> i64 {
    var p = p0;
    for i in n { if p >= end { break; } let op = D[p]; p++; if op >= 0x80 { p += 2 + (D[p] as i64 | (D[p + 1] as i64) << 8); } }
    p
}
extern fn f32_bits(x: u32) -> f64 = "gander_f32";
extern fn f64_bits(x: u64) -> f64 = "gander_f64";

// Runs frame or event code on a clip.
fn run_action(d: i64, start: i64, end: i64) {
    let old = A;
    let o = disp_obj(d);
    exc = false;
    A = Act { ver: movies[dos[d].movie].ver, scope: 0, pool: -1, base: d as! i32, target: d as! i32, this: ob(o), callee: -1, rb: regs.len, nr: 0, ret: un(), native: false };
    A.scope = new_scope(global_scope, o, 1);
    run(start, end);
    finish_script(old);
}
fn finish_script(old: Act) {
    if exc { let v = exv; exc = false; let s = to_s(v); if !halted { trace(scat(mk("Warning: Uncaught exception, "), s), false); } exc = false; }
    A = old;
    if depth == 0 { regs.resize(0); }
}
// Enters code that no script called: an event handler, a timer, a constructor.
fn enter(d: i64) -> Act {
    let old = A;
    exc = false;
    A = Act { ver: movies[dos[d].movie].ver, scope: 0, pool: -1, base: d as! i32, target: d as! i32, this: ob(disp_obj(d)), callee: -1, rb: regs.len, nr: 0, ret: un(), native: false };
    A.scope = new_scope(global_scope, disp_obj(d), 1);
    return old;
}
// Interns the names above; globals cannot do it themselves.
fn name_atoms() {
    a_empty = mk("");                          // must be string 0
    a_function = at("Function"); a_array = at("Array");
    a_proto = at("__proto__");
    a_ctor_ = at("__constructor__");
    a_ctor = at("constructor");
    a_prototype = at("prototype");
    a_length = at("length");
    a_tostring = at("toString");
    a_valueof = at("valueOf");
    a_resolve = at("__resolve");
    a_this = at("this");
    a_super = at("super");
    a_arguments = at("arguments");
    a_callee = at("callee");
    a_caller = at("caller");
    a_root = at("_root");
    a_parent = at("_parent");
    a_global = at("_global");
    a_undefined = at("undefined");
    a_null = at("null");
    a_true = at("true");
    a_false = at("false");
    a_x = at("x");
    a_y = at("y");
    a_width = at("width");
    a_height = at("height");
    n_Boolean = at("Boolean");
    n_Number = at("Number");
    n_String = at("String");
}
