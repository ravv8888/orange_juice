// AVM2: objects, traits, names, conversions, classes and calls of
// ActionScript 3. The interpreter loop is in run2.goose.
import std;
import math;
import swf;
import strings;
import vm;
import abc;

// ---- objects -------------------------------------------------------------------------

let O_PLAIN = 0; let O_FUNC = 1; let O_CLASS = 2; let O_ARRAY = 3; let O_VECTOR = 4; let O_NS = 5; let O_QNAME = 6; let O_BYTES = 7; let O_DICT = 8;
let O_DATE = 9; let O_REGEXP = 10; let O_XML = 11; let O_XMLLIST = 12; let O_ERROR = 13; let O_EVENT = 14; let O_DISPATCH = 15; let O_DISP = 16;
let O_GLOBAL = 17; let O_PROXY = 18; let O_BMPDATA = 19; let O_GRAPHICS = 20; let O_TRANSFORM = 21; let O_SOUND = 22; let O_CHANNEL = 23; let O_SNDTR = 24;
let O_TIMER = 25; let O_LOADERINFO = 26; let O_FORMAT = 27; let O_SO = 28; let O_FONT = 29; let O_DOMAIN = 30; let O_MATRIX3D = 31; let O_STYLE = 32;
let O_WITH_NATIVE = 33; let O_PRIM = 34; let O_NET = 35; let O_STAGE3D = 36; let O_SHADER = 37;

// a, b, c, d and n hold what the kind needs; see where each is made.
struct Ob { ty: i32, kind: u8, live: bool, mark: bool, sealed: bool, slots: i32, nsl: i32, proto: i32, first: i32, last: i32, a: i32, b: i32, c: i32, d: i32, n: f64, ls: i32 }
var obs: Ob[>..];
var ob_free: i32[>..<];
var sv: V[>..];                                // slots, elements of arrays and vectors, bound `this`
var made = 0;                                  // objects since the last collection

struct Dp { key: i64, val: V, o: i32, next: i32, prev: i32, hide: bool, dead: bool }
var dps: Dp[>..];                              // dynamic properties
var dtab: i32[>..];                            // (object, key) -> dps index + 1, -1 a tombstone
var dcount = 0;

// Keys: a string's atom, or an object, or the method a bound function came from.
let KEY_OBJ = 1 << 40;
let KEY_BOUND = 2 << 40;

fn otag(o: i64) -> V { V { 5, o as! i32, 0.0 } }
recursive fn new_ob(ty: i64) -> i64 {
    let t .= tys[ty];
    let base = sv.len;
    var nsc = false;
    for i in t.nslots { let v = svdef[t.vals + i]; if v.t == NSC { nsc = true; } sv.push(v); }
    let o = Ob { ty: ty as! i32, kind: t.kind, live: true, sealed: t.flags & TF_SEALED != 0, slots: base as! i32, nsl: t.nslots, proto: t.proto, first: -1, last: -1, a: -1, b: -1, c: -1, d: -1, ls: -1, .. };
    made++;
    var i = obs.len;
    if ob_free.len > 0 { i = ob_free.pop(); obs[i] = o; } else { obs.push(o); }
    if nsc { let n = tys[ty].nslots; for k in n { if sv[base + k].t == NSC { let v = const_obj(sv[base + k]); sv[base + k] = v; } } }
    i
}
fn new_kind(ty: i64, kind: i64) -> i64 { let o = new_ob(ty); obs[o].kind = kind as! u8; o }
fn new_plain() -> i64 { new_ob(t_object) }

fn dhash_(o: i64, k: i64) -> i64 { let h = (o * 0x9E3779B1 + (k ^ k >> 21) * 0x85EBCA77) & 0x7FFFFFFFFFFF; h ^ h >> 15 }
fn dtab_grow() {
    var live = 0;
    for d in dps { if !d.dead { live++; } }
    var n = 16384;
    while n < live * 4 { n *= 2; }
    dtab.clear(); dtab.resize(n, 0); dcount = 0;
    for i in dps.len { if !dps[i].dead { dtab_put(i); } }
}
fn dtab_put(i: i64) {
    let mask = dtab.len - 1;
    var h = dhash_(dps[i].o, dps[i].key) & mask;
    while dtab[h] > 0 { h = (h + 1) & mask; }
    if dtab[h] == 0 { dcount++; }
    dtab[h] = (i + 1) as! i32;
}
fn dfind(o: i64, key: i64) -> i64 {
    if obs[o].first < 0 { return -1; }
    let mask = dtab.len - 1;
    var h = dhash_(o, key) & mask;
    while dtab[h] != 0 {
        let i = dtab[h] - 1;
        if i >= 0 && dps[i].o == o && dps[i].key == key { return i; }
        h = (h + 1) & mask;
    }
    -1
}
fn dset(o: i64, key: i64, v: V) -> i64 {       // keeps the enumerable flag of one that exists
    let k = dfind(o, key);
    if k >= 0 { dps[k].val = v; return k; }
    if dcount * 2 >= dtab.len { dtab_grow(); }
    dps.push(Dp { key: key, val: v, o: o as! i32, next: -1, prev: obs[o].last, hide: false, dead: false });
    let i = dps.len - 1;
    if obs[o].last >= 0 { dps[obs[o].last].next = i as! i32; } else { obs[o].first = i as! i32; }
    obs[o].last = i as! i32;
    dtab_put(i);
    i
}
fn dhide(o: i64, key: i64, v: V) { let i = dset(o, key, v); dps[i].hide = true; }
fn ddel(o: i64, key: i64) -> bool {
    let i = dfind(o, key);
    if i < 0 { return false; }
    let mask = dtab.len - 1;
    var h = dhash_(o, key) & mask;
    while dtab[h] != i + 1 { h = (h + 1) & mask; }
    dtab[h] = -1;
    let q = dps[i];
    if q.prev >= 0 { dps[q.prev].next = q.next; } else { obs[o].first = q.next; }
    if q.next >= 0 { dps[q.next].prev = q.prev; } else { obs[o].last = q.prev; }
    dps[i].dead = true;                        // `next` stays, for a loop that stands here
    true
}
fn pub_get(o: i64, name: const u8[:]) -> V { let i = dfind(o, at(name)); if i >= 0 { dps[i].val } else { un() } }
fn pub_set(o: i64, name: const u8[:], v: V) { dset(o, at(name), v); }

// ---- arrays: also the storage of vectors ------------------------------------------------------

// Elements lie at sv[off..off + len]; an array's length may be larger, what is
// beyond is either a hole or a dynamic property.
struct Al { off: i64, len: i64, cap: i64, live: bool, mark: bool }
var als: Al[>..];
var al_free: i32[>..<];
fn new_al(n: i64, fill_: V) -> i64 {
    let a = Al { sv.len, n, n, true, false };
    for i in n { sv.push(fill_); }
    if al_free.len > 0 { let i = al_free.pop(); als[i] = a; return i; }
    als.push(a);
    als.len - 1
}
fn al_resize(a: i64, n: i64, fill_: V) {
    let q .= als[a];
    if n > q.cap {
        if q.off + q.cap == sv.len { let c = n; for i in q.cap..c { sv.push(fill_); } q.cap = c; }
        else {
            let c = max(8, n + n / 2);
            let o = sv.len;
            for i in q.len { sv.push(sv[q.off + i]); }
            for i in q.len..c { sv.push(fill_); }
            q.off = o; q.cap = c;
        }
    }
    let o = q.off;
    for i in q.len..n { sv[o + i] = fill_; }
    q.len = n;
}
let DENSE_GAP = 4096;
fn new_arr() -> i64 { let o = new_ob(t_array); obs[o].a = new_al(0, hole()) as! i32; o }
fn is_arr(v: V) -> bool { v.t == OBJ && obs[v.i].kind == O_ARRAY }
fn arr_len(o: i64) -> i64 { obs[o].n as i64 }
fn arr_get(o: i64, i: i64) -> V {              // a HOLE where nothing is
    let q = als[obs[o].a];
    if i >= 0 && i < q.len { return sv[q.off + i]; }
    if obs[o].first >= 0 { let k = dfind(o, at_num(i)); if k >= 0 { return dps[k].val; } }
    hole()
}
fn arr_val(o: i64, i: i64) -> V {              // what a script reads there
    let v = arr_get(o, i);
    if v.t != HOLE { return v; }
    var p = obs[o].proto as i64;
    if p < 0 || obs[p].first < 0 && (obs[p].kind != O_ARRAY || als[obs[p].a].len <= i) { return un(); }
    let key = at_num(i);
    while p >= 0 { if obs[p].kind == O_ARRAY && i < als[obs[p].a].len { let v2 = sv[als[obs[p].a].off + i]; if v2.t != HOLE { return v2; } } let k = dfind(p, key); if k >= 0 { return dps[k].val; } p = obs[p].proto; }
    un()
}
fn arr_set(o: i64, i: i64, v: V) {
    let a = obs[o].a;
    let n = als[a].len;
    if i < n { sv[als[a].off + i] = v; }
    else if i <= n + DENSE_GAP { al_resize(a, i + 1, hole()); sv[als[a].off + i] = v; }
    else { dset(o, at_num(i), v); }
    if i >= arr_len(o) { obs[o].n = (i + 1) as f64; }
}
fn arr_push(o: i64, v: V) {
    let n = arr_len(o);
    let a = obs[o].a;
    if n == als[a].len {
        if n < als[a].cap { sv[als[a].off + n] = v; als[a].len = n + 1; }
        else {
            let q = als[a];
            if q.off + q.cap == sv.len { sv.push(v); als[a].cap++; als[a].len++; }
            else { al_resize(a, n + 1, hole()); sv[als[a].off + n] = v; }
        }
        obs[o].n = (n + 1) as f64;
    } else { arr_set(o, n, v); }
}
fn arr_setlen(o: i64, n: i64) {
    let a = obs[o].a;
    if n < als[a].len { als[a].len = n; }
    if obs[o].first >= 0 && n < arr_len(o) {
        var k = obs[o].first as i64;
        while k >= 0 { let nx = dps[k].next; let ix = if dps[k].key < KEY_OBJ { key_index(dps[k].key) } else { -1 }; if ix >= n { ddel(o, dps[k].key); } k = nx; }
    }
    obs[o].n = n as f64;
}
// Brings every element up to `length` into the dense part, if that is sane.
fn arr_dense(o: i64) -> bool {
    let n = arr_len(o);
    let a = obs[o].a;
    if als[a].len == n && obs[o].first < 0 { return true; }
    if n > 10000000 { return false; }
    al_resize(a, max(n, als[a].len), hole());
    var k = obs[o].first as i64;
    while k >= 0 { let nx = dps[k].next; let ix = if dps[k].key < KEY_OBJ { key_index(dps[k].key) } else { -1 }; if ix >= 0 && ix < n { sv[als[a].off + ix] = dps[k].val; ddel(o, dps[k].key); } k = nx; }
    true
}
fn at_num(i: i64) -> i32 { if i >= 0 && i < 1024 { return small_at(i); } var o: u8[>..] = []; format_int(o, i); at(o) }
var smalls: i32[>..];
fn small_at(i: i64) -> i32 {
    if smalls.len == 0 { for k in 1024 { var o: u8[>..] = []; format_int(o, k); smalls.push(at(o)); } }
    smalls[i]
}
// The array index that an atom spells, or -1.
fn key_index(a: i64) -> i64 {
    let e = S[a];
    if e.len == 0 || e.len > 10 { return -1; }
    let c = sheap[e.off];
    if c < '0' || c > '9' { return -1; }
    if c == '0' { return if e.len == 1 { 0 } else { -1 }; }
    var v = 0;
    for ch in txt(a) { if ch < '0' || ch > '9' { return -1; } v = v * 10 + (ch - '0'); }
    if v < 0xFFFFFFFF { v } else { -1 }
}

// ---- byte arrays ----------------------------------------------------------------------------------

struct Ba { off: i64, len: i64, cap: i64, pos: i64, little: bool, enc: u8, live: bool, mark: bool }
var bas: Ba[>..];
var ba_free: i32[>..<];
var bh: u8[>..];
fn new_ba() -> i64 {
    let b = Ba { bh.len, 0, 0, 0, false, 3, true, false };
    if ba_free.len > 0 { let i = ba_free.pop(); bas[i] = b; return i; }
    bas.push(b);
    bas.len - 1
}
fn ba_resize(b: i64, n: i64) -> bool {
    if n > 1 << 30 { return false; }
    let q .= bas[b];
    if n > q.cap {
        if q.off + q.cap == bh.len { bh.resize(q.off + n, 0); q.cap = n; }
        else {
            let c = max(64, n + n / 2);
            let o = bh.len;
            bh.resize(o + c, 0);
            for i in q.len { bh[o + i] = bh[q.off + i]; }
            q.off = o; q.cap = c;
        }
    }
    for i in q.len..n { bh[q.off + i] = 0; }
    q.len = n;
    true
}
fn ba_slice(b: i64) -> u8[:] { let q = bas[b]; bh[q.off..q.off + q.len] }
fn new_bytes(d: const u8[:]) -> i64 {
    let o = new_ob(t_bytearray);
    let b = new_ba();
    obs[o].a = b as! i32;
    bas[b].off = bh.len; bas[b].len = d.len; bas[b].cap = d.len;
    bh.append(d);
    o
}

// ---- scopes ------------------------------------------------------------------------------------------

struct Sc { up: i32, with: bool, live: bool, mark: bool, depth: i32, v: V }
var scs: Sc[>..];
var sc_free: i32[>..<];
fn new_sc(up: i64, v: V, with: bool) -> i32 {
    let s = Sc { up: up as! i32, with: with, live: true, mark: false, depth: if up >= 0 { scs[up].depth + 1 } else { 0 }, v: v };
    if sc_free.len > 0 { let i = sc_free.pop(); scs[i] = s; return i; }
    scs.push(s);
    (scs.len - 1) as! i32
}

// ---- the machine's state ---------------------------------------------------------------------------------

var R: V[>..<];                                // registers, operands and arguments of every frame
struct Sn { v: V, with: bool, node: i32 }
var ss: Sn[>..<];                              // scopes that the running frames pushed
var thrown = false; var tv = un();             // an exception on its way up
var depth2 = 0;
var max_depth2 = 1000;
struct Fr { m: i32, ip: i32 }
var frs: Fr[>..<];                             // the calls under way
var cur_dom = 0;                               // the domain of the code that called
var dxns: i32 = 0;                             // the default XML namespace, an atom
var as3_ready = false;
var swf_ver = 9;                               // of the main movie

// Types that the machine itself needs.
var t_object: i32 = 0; var t_class: i32 = 0; var t_function: i32 = 0; var t_array: i32 = 0; var t_string: i32 = 0; var t_number: i32 = 0; var t_int: i32 = 0; var t_uint: i32 = 0;
var t_boolean: i32 = 0; var t_namespace: i32 = 0; var t_qname: i32 = 0; var t_xml: i32 = 0; var t_xmllist: i32 = 0; var t_error: i32 = 0; var t_bytearray: i32 = 0; var t_dictionary: i32 = 0;
var t_vector: i32 = 0; var t_vobj: i32 = 0; var t_vint: i32 = 0; var t_vuint: i32 = 0; var t_vnum: i32 = 0; var t_date: i32 = 0; var t_regexp: i32 = 0; var t_proxy: i32 = 0;
let T_ANY = -1; let T_VOID = -3; let T_NONE = -2;
var lib_dom = 0;
var svdef: V[>..];                             // default values of slots
var sltab: i32[>..];                           // slot -> trait
var alltab: i32[>..];                          // every interface of a type

// The type that `pkg` and `name` stand for in the library.
fn lib_type(pkg: const u8[:], name: const u8[:]) -> i64 {
    let d = find_def(lib_dom, at(name), intern_ns(N_PUBLIC, at(pkg)), 0, 0);
    if d < 0 || trs[defs2[d].tr].kind != T_CLASS { if d >= 0 { return trs[defs2[d].tr].m; } return -1; }
    trs[defs2[d].tr].m
}
fn vty(v: V) -> i64 {
    if v.t == OBJ { return obs[v.i].ty; }
    match v.t { BOO => t_boolean as i64, NUM => t_number as i64, INT => t_number as i64, STR => t_string as i64, _ => t_object as i64 }
}

// ---- names as text ------------------------------------------------------------------------------------------

fn put_tyname(o: u8[>..]&, t: i64, sep: const u8[:]) {
    if t == T_ANY { o.push('*'); return; }
    if t == T_VOID { o.append("void"); return; }
    let uri = nst[tys[t].ns].uri;
    if S[uri].len > 0 { o.append(txt(uri)); o.append(sep); }
    if t == t_vint { o.append("Vector.<int>"); } else if t == t_vuint { o.append("Vector.<uint>"); } else if t == t_vnum { o.append("Vector.<Number>"); } else if t == t_vobj { o.append("Vector.<*>"); }
    else { o.append(txt(tys[t].name)); if tys[t].is_static { o.push('$'); } }
}
fn ty_text(t: i64, sep: const u8[:]) -> u8[>..] { var o: u8[>..] = []; put_tyname(o, t, sep); return o; }
fn mn_text(q: Q&, sep: const u8[:]) -> u8[>..] {
    var o: u8[>..] = [];
    let one = if q.one >= 0 { q.one } else if q.sn == 1 { asets[q.s0] } else { -1 };
    if one >= 0 {
        if nst[one].kind == N_ANY { o.append("*"); o.append(sep); }
        else { let u = nst[one].uri; if S[u].len > 0 { o.append(txt(u)); o.append(sep); } }
    }
    if q.name >= 0 { o.append(txt(q.name)); } else { o.push('*'); }
    return o;
}
fn put_method(o: u8[>..]&, m: i64) {           // as error messages name a method
    let q = mets[m];
    if q.own >= 0 && !(q.tname < 0 && tys[q.own].init != m) && scr_ty(q.own) {
        o.append("global/");
        put_trname(o, m);
    } else if q.own >= 0 {
        let t = if tys[q.own].is_static { tys[q.own].pair as i64 } else { q.own as i64 };
        if nst[tys[t].ns].kind == N_PUBLIC { put_tyname(o, q.own, "::"); } else { o.append(txt(tys[t].name)); if tys[q.own].is_static { o.push('$'); } }
        if tys[q.own].init == m { if tys[q.own].is_static { o.append("cinit"); } } else { o.push('/'); put_trname(o, m); }
    } else if q.fun { o.append("Function/"); if q.name >= 0 && S[q.name].len > 0 { o.append(txt(q.name)); } else { o.append("<anonymous>"); } }
    else { var top = false; for s in scrs { if s.init == m { top = true; } } if top { o.append("global$init"); } else { format(o, "MethodInfo-", q.idx); } }
    o.append("()");
}
fn scr_ty(t: i64) -> bool { tys[t].pair < 0 }
fn put_trname(o: u8[>..]&, m: i64) {
    let t = mets[m].tname;
    if t < 0 { if mets[m].name >= 0 { o.append(txt(mets[m].name)); } return; }
    if trs[t].kind == T_GET { o.append("get "); } else if trs[t].kind == T_SET { o.append("set "); }
    let u = nst[trs[t].ns].uri;
    if nst[trs[t].ns].kind == N_PUBLIC && S[u].len > 0 { o.append(txt(u)); o.append("::"); }
    o.append(txt(trs[t].name));
}

// ---- errors ------------------------------------------------------------------------------------------------------

let ER_ERROR = 0; let ER_TYPE = 1; let ER_REF = 2; let ER_ARG = 3; let ER_RANGE = 4; let ER_VERIFY = 5; let ER_SEC = 6; let ER_URI = 7; let ER_SYNTAX = 8; let ER_IO = 9; let ER_EOF = 10; let ER_ILLEGAL = 11; let ER_DEF = 12; let ER_MEM = 13; let ER_EVAL = 14;
const ER_NAMES = ["Error", "TypeError", "ReferenceError", "ArgumentError", "RangeError", "VerifyError", "SecurityError", "URIError", "SyntaxError", "IOError", "EOFError", "IllegalOperationError", "DefinitionError", "MemoryError", "EvalError"];
const MESSAGES = embed_file("errors.txt");
fn put_message(o: u8[>..]&, code: i64, a: const u8[:], b: const u8[:], c: const u8[:]) {
    var key: u8[>..] = [];
    format(key, "\n", code, " ");
    let i = find(MESSAGES, key);
    if i < 0 { return; }
    var p = i + key.len;
    while p < MESSAGES.len && MESSAGES[p] != '\n' {
        if MESSAGES[p] == '%' && p + 1 < MESSAGES.len && MESSAGES[p + 1] >= '1' && MESSAGES[p + 1] <= '9' {
            let k = MESSAGES[p + 1] - '0';
            if k == 1 { o.append(a); } else if k == 2 { o.append(b); } else if k == 3 { o.append(c); }
            p += 2;
            continue;
        }
        o.push(MESSAGES[p]);
        p++;
    }
}
fn throw_text(cls: i64, code: i64, msg: const u8[:]) -> V {
    if thrown { return un(); }
    let pkg = if cls == ER_IO || cls == ER_EOF || cls == ER_ILLEGAL || cls == ER_MEM { "flash.errors" } else { "" };
    let t = lib_type(pkg, ER_NAMES[cls]);
    thrown = true;
    if t < 0 || tys[t].obj < 0 { tv = txtv(msg); return un(); }
    // Made without running its constructor, which would only fill these in.
    let e = new_ob(t);
    note_stack(e);
    set_slot_named(e, "message", txtv(msg));
    set_slot_named(e, "_id", ival(code));
    set_slot_named(e, "name", if cls == ER_IO || cls == ER_EOF || cls == ER_ILLEGAL || cls == ER_MEM { txtv("Error") } else { st(tys[t].name) });
    tv = otag(e);
    un()
}
fn err(cls: i64, code: i64, a: const u8[:], b: const u8[:], c: const u8[:]) -> V {
    var o: u8[>..] = [];
    format(o, "Error #", code, ": ");
    put_message(o, code, a, b, c);
    throw_text(cls, code, o)
}
fn err0(cls: i64, code: i64) -> V { err(cls, code, "", "", "") }
fn err_q(cls: i64, code: i64, q: Q&, ty: i64) -> V { let a = mn_text(q, "::"); let b = ty_text(ty, "."); err(cls, code, a, b, "") }
fn err_null(v: V, q: Q&) -> V {
    let code = if v.t == UND { 1010 } else { 1009 };
    var o: u8[>..] = [];
    format(o, "Error #", code, ": ");
    put_message(o, code, "", "", "");
    if q.name >= 0 || q.one > 0 { o.append(" (accessing field: "); o.append(mn_text(q, "::")); o.push(')'); }
    throw_text(ER_TYPE, code, o)
}
fn err_cast(v: V, ty: i64) -> V {
    var a: u8[>..] = [];
    if v.t == STR { a.push('"'); a.append(txt(v.i)); a.push('"'); }
    else if v.t == OBJ { put_tyname(a, vty(v), "::"); a.append("@00000000000"); }
    else { a.append(txt(prim_s(v))); }
    let b = ty_text(ty, ".");
    err(ER_TYPE, 1034, a, b, "")
}
// What an uncaught error looks like, and clearing it.
fn report_error() {
    if !thrown { return; }
    thrown = false;
    let e = tv;
    tv = un();
    if dead { return; }
    if e.t == OBJ && obs[e.i].kind == O_ERROR {
        let s = call_name(e, "getStackTrace", 0, 0);
        if thrown || s.t != STR { thrown = false; let t = to_s2(e); thrown = false; trace(t, false); } else { trace(s.i, false); }
        if show_warnings && swf_ver < 18 && obs[e.i].b >= 0 { let m = to_s2(e); thrown = false; write_stderr("gander: "); write_stderr(txt(m)); write_stderr(txt(obs[e.i].b)); write_stderr("\n"); }
        return;
    }
    let t = to_s2(e);
    thrown = false;
    trace(t, false);
}

// ---- types ---------------------------------------------------------------------------------------------------------

// The type that the name mn means in a domain; T_NONE if there is none.
recursive fn mn_type(mn: i64, dom: i64) -> i64 {
    if mn <= 0 { return T_ANY; }
    if mns[mn].ty != -1 { return if mns[mn].ty == -9 { T_ANY } else { mns[mn].ty as i64 }; }
    let q = mns[mn];
    if q.base >= 0 {
        let b = mn_type(q.base, dom);
        if b == T_NONE { return T_NONE; }
        if b != t_vector { return T_NONE; }
        let p = if q.npar > 0 { mn_type(mpars[q.par], dom) } else { T_ANY };
        if p == T_NONE { return T_NONE; }
        let t = vec_type(p);
        mns[mn].ty = t as! i32;
        return t;
    }
    if q.name < 0 && q.ns == 0 { mns[mn].ty = -9; return T_ANY; }
    if q.name < 0 { return T_NONE; }
    if txt(q.name) == "void" && q.pub { mns[mn].ty = T_VOID; return T_VOID; }
    let d = find_def(dom, q.name, q.ns, q.s0, q.sn);
    if d < 0 || trs[defs2[d].tr].kind != T_CLASS { return T_NONE; }
    let t = trs[defs2[d].tr].m;
    mns[mn].ty = t;
    link_ty(t);
    t
}
fn ty_dom(t: i64) -> i64 { tys[t].dom }
fn m_dom(m: i64) -> i64 { abs_[mets[m].abc].dom }

struct VecT { par: i32, ty: i32 }
var vec_types: VecT[>..];
fn vec_name(p: i64) -> i32 { var o: u8[>..] = []; o.append("Vector.<"); put_tyname(o, p, "::"); o.push('>'); at(o) }
recursive fn vec_type(p: i64) -> i64 {
    if p == T_ANY { return t_vobj; } if p == t_int { return t_vint; } if p == t_uint { return t_vuint; } if p == t_number { return t_vnum; }
    for q in vec_types { if q.par == p { return q.ty; } }
    link_ty(t_vobj);
    let nm = vec_name(p);
    let t = new_ty(tys[t_vobj].abc, nm, tys[t_vobj].ns);
    let u = new_ty(tys[t_vobj].abc, nm, tys[t_vobj].ns);
    let k = tys[t_vobj + 1].init;
    tys[t].sup = t_vobj; tys[t].pair = u as! i32; tys[t].init = tys[t_vobj].init; tys[t].par = p as! i32; tys[t].flags = tys[t_vobj].flags; tys[t].special = tys[t_vobj].special;
    tys[u].pair = t as! i32; tys[u].is_static = true; tys[u].init = -1;
    vec_types.push(VecT { p as! i32, t as! i32 });
    link_ty(t); link_ty(u);
    t
}
fn vec_elem(t: i64) -> i64 { if t == t_vint { t_int as i64 } else if t == t_vuint { t_uint as i64 } else if t == t_vnum { t_number as i64 } else if tys[t].par == -1 && t != t_vobj && tys[t].sup >= 0 { if t == t_vobj { T_ANY } else { tys[t].par as i64 } } else { tys[t].par as i64 } }

// Settles a type's parent, slots and interfaces.
recursive fn link_ty(t: i64) -> bool {
    if tys[t].linked { return true; }
    tys[t].linked = true;
    let dom = tys[t].dom;
    if tys[t].is_static { if tys[t].sup < 0 { tys[t].sup = t_class; } }
    else if tys[t].pair < 0 { if scr_global(t) { tys[t].sup = t_object; } }
    else if tys[t].sup < 0 && tys[t].supmn >= 0 {
        let s = mn_type(tys[t].supmn, dom);
        if s < 0 { tys[t].linked = false; return false; }
        tys[t].sup = s as! i32;
    }
    let s = tys[t].sup as i64;
    if s >= 0 && !link_ty(s) { tys[t].linked = false; tys[t].sup = -1; return false; }
    for i in tys[t].nif { let f = mn_type(iface_mn[tys[t].if0 + i], dom); if f >= 0 { link_ty(f); } }
    lay_out(t);
    true
}
fn lay_out(t: i64) {
    let dom = tys[t].dom;
    let s = tys[t].sup as i64;
    var vals: V[>..] = [];
    var slots: i32[>..] = [];
    var ifs: i32[>..] = [];
    if s >= 0 {
        if tys[t].kind == 0 { tys[t].kind = tys[s].kind; }
        tys[t].depth = tys[s].depth + 1;
        for i in tys[s].nslots { slots.push(sltab[tys[s].sl0 + i]); vals.push(svdef[tys[s].vals + i]); }
        for i in tys[s].nall { ifs.push(alltab[tys[s].all0 + i]); }
    }
    let ns0 = slots.len;
    let auto = s >= 0 && ns0 > 0 && tys[s].abc != tys[t].abc;
    for pass in 2 {
        for i in tys[t].ntr {
            let k = tys[t].tr0 + i;
            let kd = trs[k].kind;
            if kd != T_SLOT && kd != T_CONST && kd != T_CLASS && kd != T_FUNC { continue; }
            let id = trs[k].slot;
            var at_ = -1;
            if pass == 0 { if !auto && id > ns0 && id < 100000 && (id > slots.len || slots[id - 1] < 0) { at_ = id - 1; } else { trs[k].slot = 0; continue; } }
            else { if id != 0 { continue; } at_ = slots.len; }
            while slots.len <= at_ { slots.push(-1); vals.push(un()); }
            slots[at_] = k as! i32;
            trs[k].slot = (at_ + 1) as! i32;
        }
    }
    for i in ns0..slots.len { let k = slots[i]; if k >= 0 { trs[k].slot = i as! i32; } }
    let v0 = svdef.len;
    for v in vals { svdef.push(v); }
    tys[t].vals = v0 as! i32;
    tys[t].sl0 = sltab.len as! i32; tys[t].nslots = slots.len as! i32;
    for x in slots { sltab.push(x); }
    for i in ns0..slots.len { let k = slots[i]; if k >= 0 { svdef[v0 + i] = slot_default(k, dom); } }
    for i in tys[t].nif {
        let mn = iface_mn[tys[t].if0 + i];
        if mn > 0 && mns[mn].ty >= 0 { add_iface(ifs, mns[mn].ty); }
    }
    tys[t].all0 = alltab.len as! i32; tys[t].nall = ifs.len as! i32;
    for x in ifs { alltab.push(x); }
}
fn scr_global(t: i64) -> bool { tys[t].pair < 0 && tys[t].name == at("global") }
fn add_iface(ifs: i32[>..]&, f: i64) {
    for x in ifs { if x == f { return; } }
    ifs.push(f as! i32);
    for i in tys[f].nall { let g = alltab[tys[f].all0 + i]; var got = false; for x in ifs { if x == g { got = true; break; } } if !got { ifs.push(g); } }
}
fn slot_default(k: i64, dom: i64) -> V {
    let q = trs[k];
    if q.kind == T_CLASS || q.kind == T_FUNC { return nul(); }
    let mn = q.ty;
    var ty = T_ANY;
    if mn > 0 && mns[mn].base < 0 && mns[mn].name >= 0 {
        // Only the primitive types matter here; others may not be loaded yet.
        if mns[mn].pub { let n = txt(mns[mn].name); if n == "int" { ty = t_int; } else if n == "uint" { ty = t_uint; } else if n == "Number" { ty = t_number; } else if n == "Boolean" { ty = t_boolean; } else if n == "String" { ty = t_string; } else { ty = t_object; } }
        else { ty = t_object; }
    } else if mn > 0 && mns[mn].base >= 0 { ty = t_object; }
    if q.val.t != HOLE {
        if ty == t_number && q.val.t == INT { return num(q.val.i); }
        if ty == t_int { return ival(to_i32(num_of(q.val))); } if ty == t_uint { return uval(to_i32(num_of(q.val))); }
        if ty == t_boolean { return boo(num_of(q.val) == 1.0 || q.val.t == BOO && q.val.i == 1); }
        if ty != T_ANY && q.val.t == UND { return if ty == t_number { num(NAN) } else { nul() }; }
        return q.val;
    }
    if ty == T_ANY { un() } else if ty == t_int || ty == t_uint { ival(0) } else if ty == t_number { num(NAN) } else if ty == t_boolean { boo(false) } else { nul() }
}
fn num_of(v: V) -> f64 { if v.t == INT || v.t == BOO { v.i } else if v.t == NUM { v.n } else if v.t == NUL { 0.0 } else { NAN } }

fn is_sub(t0: i64, t: i64) -> bool {
    var c = t0;
    if tys[t].flags & TF_IFACE != 0 {
        for i in tys[c].nall { if alltab[tys[c].all0 + i] == t { return true; } }
        return c == t;
    }
    while c >= 0 { if c == t { return true; } c = tys[c].sup; }
    false
}
fn is_type(v: V, t: i64) -> bool {
    if t == T_ANY { return true; }
    if t == T_VOID { return v.t == UND; }
    match v.t {
        UND, NUL => { return false; },
        INT => { return t == t_int || t == t_number || t == t_object || t == t_uint && v.i >= 0; },
        NUM => { return t == t_number || t == t_object || t == t_int && v.n == ((to_i32(v.n)) as f64) && abs(v.n) < 2147483649.0 || t == t_uint && v.n >= 0.0 && v.n <= 4294967295.0 && v.n == floor(v.n); },
        BOO => { return t == t_boolean || t == t_object; },
        STR => { return t == t_string || t == t_object; },
        _ => {},
    }
    t == t_object || is_sub(obs[v.i].ty, t)
}
recursive fn coerce(v: V, t: i64) -> V {
    if t == T_ANY { return v; }
    if t == t_int { return if v.t == INT { v } else { ival(to_i2(v)) }; }
    if t == t_number { return if v.t == NUM { v } else if v.t == INT { v } else { num(to_n2(v)) }; }
    if t == t_uint { return if v.t == INT && v.i >= 0 { v } else { uval(to_i2(v)) }; }
    if t == t_boolean { return boo(to_b2(v)); }
    if v.t <= NUL { return if t == T_VOID { un() } else { nul() }; }
    if t == T_VOID { return un(); }
    if t == t_string { return if v.t == STR { v } else { st(to_s2(v)) }; }
    if t == t_object { return v; }
    if v.t == OBJ && is_sub(obs[v.i].ty, t) { return v; }
    err_cast(v, t)
}
recursive fn coerce_mn(v: V, mn: i64, dom: i64) -> V {
    if mn <= 0 { return v; }
    let t = mn_type(mn, dom);
    if t == T_NONE { var q = q_of(mn); let n = mn_text(q, "::"); return err(ER_VERIFY, 1014, n, "", ""); }
    coerce(v, t)
}

// ---- finding traits --------------------------------------------------------------------------------------------------

// A name in use: `one` namespace or a set; kv keeps a computed name's value.
struct Q { name: i32, one: i32, s0: i32, sn: i32, attr: bool, pub: bool, kv: V }
fn q_of(mn: i64) -> Q { let m = mns[mn]; Q { m.name, m.ns, m.s0, m.sn, m.attr, m.pub, hole() } }
fn q_pub(name: i64) -> Q { Q { name as! i32, NS_PUB, 0, 0, false, true, hole() } }

let EK_NONE = 0; let EK_SLOT = 1; let EK_CONST = 2; let EK_METHOD = 3; let EK_VIRT = 4;
struct En { ty: i32, name: i32, sk: i32, kind: u8, slot: i32, m: i32, get: i32, set: i32, own: i32, gown: i32, sown: i32, tr: i32, cty: i32 }
var ens: En[>..];
var etab: i32[>..];
fn eput(i: i64) { let mask = etab.len - 1; var h = ehash(ens[i].ty, ens[i].name, ens[i].sk) & mask; while etab[h] != 0 { h = (h + 1) & mask; } etab[h] = (i + 1) as! i32; }
fn ehash(t: i64, n: i64, sk: i64) -> i64 { let h = (t * 0x9E3779B1 + n * 0x85EBCA77 + sk * 0xC2B2AE3D) & 0x7FFFFFFFFFFF; h ^ h >> 16 }
fn trait_of(ty: i64, q: Q&) -> i64 {           // an index into ens
    let sk = if q.one >= 0 { q.one as i64 } else { -(q.s0 as i64) - 2 };
    let mask = etab.len - 1;
    if mask >= 0 {
        var h = ehash(ty, q.name, sk) & mask;
        while etab[h] != 0 { let e = etab[h] - 1; if ens[e].ty == ty && ens[e].name == q.name && ens[e].sk == sk { return e; } h = (h + 1) & mask; }
    }
    if !tys[ty].linked { link_ty(ty); }
    var e = En { ty: ty as! i32, name: q.name, sk: sk as! i32, slot: -1, m: -1, get: -1, set: -1, own: -1, gown: -1, sown: -1, tr: -1, cty: -2, .. };
    if q.name >= 0 && !q.attr {
        search_trait(e, ty, q.name, q.one, q.s0, q.sn);
        if e.kind == EK_NONE && tys[ty].nall > 0 {
            // Methods are called through the namespaces of interfaces too.
            for i in tys[ty].nall {
                var k = own_trait(alltab[tys[ty].all0 + i], q.name);
                var hit = false;
                while k >= 0 { if in_set(trs[k].ns, q.one, q.s0, q.sn) { hit = true; break; } k = trs[k].next; }
                if hit { search_trait(e, ty, q.name, NS_PUB, 0, 0); break; }
            }
        }
    }
    if ens.len * 2 >= etab.len { etab.clear(); etab.resize(max(8192, ens.len * 4), 0); var n = etab.len; if n & (n - 1) != 0 { n = next_pow2(n); etab.resize(n, 0); } for i in ens.len { eput(i); } }
    ens.push(e);
    eput(ens.len - 1);
    ens.len - 1
}
fn ent_of(ty: i64, q: Q&) -> En { let e = trait_of(ty, q); ens[e] }
fn search_trait(e: En&, ty: i64, name: i64, one: i64, s0: i64, sn: i64) {
    var t = ty;
    var prot = false;
    while t >= 0 {
        if !prot && tys[t].prot >= 0 && one != 0 && in_set(tys[t].prot, one, s0, sn) { prot = true; }
        var k = own_trait(t, name);
        while k >= 0 {
            let q = trs[k];
            if in_set(q.ns, one, s0, sn) || prot && q.ns == tys[t].prot {
                match q.kind {
                    T_SLOT, T_CONST, T_CLASS, T_FUNC => { if e.kind == EK_NONE { e.kind = (if q.kind == T_SLOT { EK_SLOT } else { EK_CONST }) as! u8; e.slot = q.slot; e.tr = k as! i32; e.own = t as! i32; return; } },
                    T_METHOD => { if e.kind == EK_NONE { e.kind = EK_METHOD as! u8; e.m = q.m; e.own = t as! i32; e.tr = k as! i32; return; } },
                    T_GET => { if e.get < 0 && (e.kind == EK_NONE || e.kind == EK_VIRT) { e.kind = EK_VIRT as! u8; e.get = q.m; e.gown = t as! i32; if e.tr < 0 { e.tr = k as! i32; } } },
                    T_SET => { if e.set < 0 && (e.kind == EK_NONE || e.kind == EK_VIRT) { e.kind = EK_VIRT as! u8; e.set = q.m; e.sown = t as! i32; if e.tr < 0 { e.tr = k as! i32; } } },
                    _ => {},
                }
            }
            k = q.next;
        }
        if e.kind == EK_VIRT && e.get >= 0 && e.set >= 0 { return; }
        t = tys[t].sup;
    }
}
fn slot_get(o: i64, s: i64) -> V { sv[obs[o].slots + s] }
fn slot_put(o: i64, s: i64, v: V) { sv[obs[o].slots + s] = v; }
recursive fn slot_store(o: i64, e: i64, v: V) {  // converts to the slot's type
    var x = v;
    if ens[e].cty == -2 { let k = ens[e].tr; let t = mn_type(max(0, trs[k].ty), tys[trs[k].own].dom); if t == T_NONE { var q = q_of(trs[k].ty); let n = mn_text(q, "::"); err(ER_VERIFY, 1014, n, "", ""); return; } ens[e].cty = t as! i32; }
    if ens[e].cty != T_ANY { x = coerce(v, ens[e].cty); if thrown { return; } }
    sv[obs[o].slots + ens[e].slot] = x;
}

// ---- properties ---------------------------------------------------------------------------------------------------------

fn proto_of(v: V) -> i64 { if v.t == OBJ { obs[v.i].proto as i64 } else { tys[vty(v)].proto as i64 } }
fn chain_get(p0: i64, key: i64) -> V {         // a HOLE if none has it
    var p = p0;
    while p >= 0 {
        let k = dfind(p, key);
        if k >= 0 { return dps[k].val; }
        if obs[p].kind == O_ARRAY { let i = key_index(key); if i >= 0 { let v = arr_get(p, i); if v.t != HOLE { return v; } } }
        p = obs[p].proto;
    }
    hole()
}
recursive fn bind_method(v: V, m: i64, own: i64) -> V {
    if v.t == OBJ { let k = dfind(v.i, KEY_BOUND | m); if k >= 0 { return dps[k].val; } }
    let f = new_func(m, if own >= 0 { tys[own].scope } else { -1 });
    obs[f].c = sv.len as! i32;
    sv.push(v);
    if v.t == OBJ { dhide(v.i, KEY_BOUND | m, otag(f)); }
    otag(f)
}
fn new_func(m: i64, scope: i64) -> i64 {
    let f = new_kind(t_function, O_FUNC);
    obs[f].a = m as! i32; obs[f].b = scope as! i32;
    f
}
recursive fn get_q(v: V, q: Q&) -> V {
    if v.t <= NUL { return err_null(v, q); }
    let e = trait_of(vty(v), q);
    let n = ens[e];
    match n.kind {
        EK_SLOT, EK_CONST => { return slot_get(v.i, n.slot); },
        EK_METHOD => {
            if v.t == OBJ && (obs[v.i].kind == O_XML || obs[v.i].kind == O_XMLLIST) && q.pub { return get_local(v.i, q); }
            return bind_method(v, n.m, n.own);
        },
        EK_VIRT => { if n.get < 0 { return err_q(ER_REF, 1077, q, vty(v)); } return exec2(n.get, tys[n.gown].scope, v, R.len, 0, -1); },
        _ => {},
    }
    if v.t == OBJ { return get_local(v.i, q); }
    if !q.pub { return err_q(ER_REF, if q.sn > 1 { 1081 } else { 1069 }, q, vty(v)); }
    if q.name < 0 { return err_q(ER_REF, 1069, q, vty(v)); }
    let r = chain_get(proto_of(v), q.name);
    if r.t == HOLE { return err_q(ER_REF, 1069, q, vty(v)); }
    r
}
fn vec_index(q: Q&) -> f64 {                   // NaN if the name is no number
    if q.kv.t == INT { return q.kv.i; } if q.kv.t == NUM { return q.kv.n; }
    if q.name < 0 { return NAN; }
    let c = S[q.name];
    if c.len == 0 { return NAN; }
    let ch = sheap[c.off];
    if !(ch >= '0' && ch <= '9' || ch == '-' || ch == '.') { return NAN; }
    let x, ok = parse_flt(txt(q.name));
    if ok { x } else { NAN }
}
recursive fn get_local(o: i64, q: Q&) -> V {
    let k = obs[o].kind;
    match k {
        O_ARRAY => { if q.pub { let i = if q.kv.t == INT && q.kv.i >= 0 { q.kv.i as i64 } else if q.name >= 0 { key_index(q.name) } else { -1 }; if i >= 0 { return arr_val(o, i); } } },
        O_VECTOR => {
            if q.pub {
                let x = vec_index(q);
                if !is_nan(x) {
                    let n = als[obs[o].a].len;
                    if x >= 0.0 && x < n && x == floor(x) { return sv[als[obs[o].a].off + (x as i64)]; }
                    if x != floor(x) && !(q.kv.t == INT || q.kv.t == NUM) || x != floor(x) { return err_q(ER_REF, 1069, q, obs[o].ty); }
                    let a = num_s(x); let b = num_s(n);
                    return err(ER_RANGE, 1125, txt(a), txt(b), "");
                }
            }
        },
        O_BYTES => { if q.pub { let x = vec_index(q); if x >= 0.0 && x == floor(x) { let b = bas[obs[o].a]; return if x < b.len { ival(bh[b.off + (x as i64)]) } else { un() }; } } },
        O_DICT => { if q.kv.t == OBJ { let i = dfind(o, KEY_OBJ | (q.kv.i as i64)); return if i >= 0 { dps[i].val } else { un() }; } },
        O_XML, O_XMLLIST => { return xml_get(o, q); },
        O_PROXY => { return proxy_call(o, "getProperty", q, un(), 0); },
        _ => {},
    }
    if !q.pub { return err_q(ER_REF, if q.sn > 1 { 1081 } else { 1069 }, q, obs[o].ty); }
    if q.name < 0 { return err_q(ER_REF, 1081, q, obs[o].ty); }
    let i = dfind(o, q.name);
    if i >= 0 { return dps[i].val; }
    let r = chain_get(obs[o].proto, q.name);
    if r.t != HOLE { return r; }
    if obs[o].kind == O_DISP { let c = disp_child(o, q.name); if c.t != HOLE { return c; } }
    if obs[o].sealed { return err_q(ER_REF, 1069, q, obs[o].ty); }
    un()
}
recursive fn set_q(v: V, q: Q&, x: V, init: bool) {
    if v.t <= NUL { err_null(v, q); return; }
    let e = trait_of(vty(v), q);
    let n = ens[e];
    match n.kind {
        EK_SLOT => { slot_store(v.i, e, x); return; },
        EK_CONST => { if init { slot_store(v.i, e, x); } else { err_q(ER_REF, 1074, q, vty(v)); } return; },
        EK_METHOD => {
            if v.t == OBJ && (obs[v.i].kind == O_XML || obs[v.i].kind == O_XMLLIST) && q.pub { set_local(v.i, q, x); return; }
            err_q(ER_REF, 1037, q, vty(v)); return;
        },
        EK_VIRT => {
            if n.set < 0 { err_q(ER_REF, 1074, q, vty(v)); return; }
            let b = R.len;
            R.push(x);
            exec2(n.set, tys[n.sown].scope, v, b, 1, -1);
            R.resize(b);
            return;
        },
        _ => {},
    }
    if v.t != OBJ { err_q(ER_REF, 1056, q, vty(v)); return; }
    set_local(v.i, q, x);
}
recursive fn vec_set(o: i64, x: f64, v: V, q: Q&) {
    let a = obs[o].a;
    let n = als[a].len;
    if x < 0.0 || x > n || x != floor(x) || x == n && obs[o].c == 1 {
        if x != floor(x) { err_q(ER_REF, 1056, q, obs[o].ty); return; }
        let s = num_s(x); let t = num_s(n);
        err(ER_RANGE, 1125, txt(s), txt(t), "");
        return;
    }
    let c = coerce(v, obs[o].b);
    if thrown { return; }
    let i = x as i64;
    if i == n { vec_push(o, c); } else { sv[als[a].off + i] = c; }
}
fn vec_push(o: i64, v: V) {
    let a = obs[o].a;
    let q = als[a];
    if q.len < q.cap { sv[q.off + q.len] = v; als[a].len++; }
    else if q.off + q.cap == sv.len { sv.push(v); als[a].cap++; als[a].len++; }
    else { al_resize(a, q.len + 1, v); }
}
recursive fn set_local(o: i64, q: Q&, x: V) {
    match obs[o].kind {
        O_ARRAY => { if q.pub { let i = if q.kv.t == INT && q.kv.i >= 0 { q.kv.i as i64 } else if q.name >= 0 { key_index(q.name) } else { -1 }; if i >= 0 { arr_set(o, i, x); return; } } },
        O_VECTOR => { if q.pub { let i = vec_index(q); if !is_nan(i) { vec_set(o, i, x, q); return; } } },
        O_BYTES => { if q.pub { let i = vec_index(q); if i >= 0.0 && i == floor(i) { let b = obs[o].a; let z = to_i2(x); if thrown { return; } if i >= bas[b].len { if !ba_resize(b, (i as i64) + 1) { err0(ER_ERROR, 1000); return; } } bh[bas[b].off + (i as i64)] = (z & 255) as! u8; return; } } },
        O_DICT => { if q.kv.t == OBJ { dset(o, KEY_OBJ | (q.kv.i as i64), x); return; } },
        O_XML, O_XMLLIST => { xml_set(o, q, x); return; },
        O_PROXY => { proxy_call(o, "setProperty", q, x, 1); return; },
        _ => {},
    }
    if obs[o].sealed || !q.pub || q.name < 0 { err_q(ER_REF, 1056, q, obs[o].ty); return; }
    dset(o, q.name, x);
}
recursive fn call_q(v: V, q: Q&, b: i64, n: i64) -> V {
    if v.t <= NUL { return err_null(v, q); }
    let e = ent_of(vty(v), q);
    match e.kind {
        EK_METHOD => { return exec2(e.m, tys[e.own].scope, v, b, n, -1); },
        EK_SLOT, EK_CONST => { return call_v(slot_get(v.i, e.slot), v, b, n); },
        EK_VIRT => { if e.get < 0 { return err_q(ER_REF, 1077, q, vty(v)); } let f = exec2(e.get, tys[e.gown].scope, v, R.len, 0, -1); if thrown { return un(); } return call_v(f, v, b, n); },
        _ => {},
    }
    if v.t == OBJ {
        let k = obs[v.i].kind;
        if k == O_PROXY { return proxy_invoke(v.i, q, b, n); }
        if k == O_XML || k == O_XMLLIST { return xml_call(v.i, q, b, n); }
        let f = get_local(v.i, q);
        if thrown { return un(); }
        return call_v(f, v, b, n);
    }
    if !q.pub || q.name < 0 { return err_q(ER_REF, if q.sn > 1 { 1081 } else { 1069 }, q, vty(v)); }
    let r = chain_get(proto_of(v), q.name);
    if r.t == HOLE { return err(ER_TYPE, 1006, "value", "", ""); }
    call_v(r, v, b, n)
}
recursive fn call_name(v: V, name: const u8[:], b: i64, n: i64) -> V { var q = q_pub(at(name)); call_q(v, q, if n == 0 { R.len } else { b }, n) }
recursive fn call1(v: V, name: const u8[:], x: V) -> V { let b = R.len; R.push(x); let r = call_name(v, name, b, 1); R.resize(b); r }
recursive fn get_name(v: V, name: const u8[:]) -> V { var q = q_pub(at(name)); get_q(v, q) }
recursive fn set_name(v: V, name: const u8[:], x: V) { var q = q_pub(at(name)); set_q(v, q, x, false); }
fn has_own(v: V, q: Q&) -> bool {
    if v.t <= NUL { return false; }
    if ent_of(vty(v), q).kind != EK_NONE { return true; }
    if v.t != OBJ { return false; }
    let o = v.i;
    match obs[o].kind {
        O_ARRAY => { if q.pub && q.name >= 0 { let i = key_index(q.name); if i >= 0 { return arr_get(o, i).t != HOLE; } } },
        O_VECTOR => { if q.pub { let x = vec_index(q); if !is_nan(x) { return x >= 0.0 && x < als[obs[o].a].len && x == floor(x); } } },
        O_BYTES => { if q.pub { let x = vec_index(q); if x >= 0.0 { return x < bas[obs[o].a].len; } } },
        O_DICT => { if q.kv.t == OBJ { return dfind(o, KEY_OBJ | (q.kv.i as i64)) >= 0; } },
        O_XML, O_XMLLIST => { return xml_has(o, q); },
        _ => {},
    }
    q.pub && q.name >= 0 && dfind(o, q.name) >= 0
}
recursive fn has_in(v: V, q: Q&) -> bool {     // the `in` operator
    if v.t == OBJ && obs[v.i].kind == O_PROXY { if ent_of(vty(v), q).kind != EK_NONE { return true; } return to_b2(proxy_call(v.i, "hasProperty", q, un(), 0)); }
    if has_own(v, q) { return true; }
    var p = proto_of(v);
    while p >= 0 { if has_own(otag(p), q) { return true; } p = obs[p].proto; }
    false
}
recursive fn del_q(v: V, q: Q&) -> bool {
    if v.t <= NUL { err_null(v, q); return false; }
    if v.t != OBJ { err_q(ER_REF, 1120, q, vty(v)); return false; }
    let o = v.i;
    let k = obs[o].kind;
    let isx = k == O_XML || k == O_XMLLIST;
    if ent_of(vty(v), q).kind != EK_NONE && !(isx && q.pub) { return false; }
    if isx { return xml_del(o, q); }
    if k == O_PROXY { return to_b2(proxy_call(o, "deleteProperty", q, un(), 0)); }
    if obs[o].sealed { return false; }
    if !q.pub { return false; }
    if k == O_ARRAY && q.name >= 0 { let i = key_index(q.name); if i >= 0 { let a = als[obs[o].a]; if i < a.len { sv[a.off + i] = hole(); return true; } } }
    if k == O_DICT && q.kv.t == OBJ { ddel(o, KEY_OBJ | (q.kv.i as i64)); return true; }
    if k == O_BYTES || k == O_VECTOR { if !is_nan(vec_index(q)) { return false; } }
    if q.name < 0 { return false; }
    ddel(o, q.name);
    true
}
recursive fn proxy_call(o: i64, m: const u8[:], q: Q&, x: V, extra: i64) -> V {
    let b = R.len;
    R.push(proxy_name(q));
    if extra > 0 { R.push(x); }
    var f = Q { at(m), intern_ns(N_PUBLIC, at("http://www.adobe.com/2006/actionscript/flash/proxy")), 0, 0, false, false, hole() };
    let r = call_q(otag(o), f, b, 1 + extra);
    R.resize(b);
    r
}
fn proxy_name(q: Q&) -> V {
    if q.kv.t == OBJ { return q.kv; }
    if q.kv.t == INT || q.kv.t == NUM { return st(q.name); }
    let one = if q.one >= 0 { q.one as i64 } else if q.pub { NS_PUB } else if q.sn > 0 { asets[q.s0] } else { NS_PUB };
    otag(new_qname(one, q.name, q.attr))
}
fn new_qname(ns: i64, name: i64, attr: bool) -> i64 {
    let o = new_kind(t_qname, O_QNAME);
    obs[o].a = ns as! i32; obs[o].b = name as! i32; obs[o].c = if attr { 1 } else { 0 };
    o
}
fn new_ns(ns: i64, prefix: V) -> i64 {
    let o = new_kind(t_namespace, O_NS);
    obs[o].a = ns as! i32;
    obs[o].b = if prefix.t == STR { prefix.i } else { -1 };
    o
}
recursive fn proxy_invoke(o: i64, q: Q&, b: i64, n: i64) -> V {
    let c = R.len;
    R.push(proxy_name(q));
    for i in n { R.push(R[b + i]); }
    var f = Q { at("callProperty"), intern_ns(N_PUBLIC, at("http://www.adobe.com/2006/actionscript/flash/proxy")), 0, 0, false, false, hole() };
    let r = call_q(otag(o), f, c, n + 1);
    R.resize(c);
    r
}

// ---- conversions -----------------------------------------------------------------------------------------------------------------

fn to_b2(v: V) -> bool {
    match v.t { BOO, INT => v.i != 0, NUM => v.n != 0.0 && !is_nan(v.n), STR => S[v.i].len > 0, OBJ => true, _ => false }
}
recursive fn to_n2(v: V) -> f64 {
    match v.t {
        INT, BOO => v.i as f64, NUM => v.n, NUL => 0.0, UND => NAN, STR => str_n2(txt(v.i), true),
        _ => { let p = to_prim2(v, 1); if thrown || p.t == OBJ { NAN } else { to_n2(p) } },
    }
}
recursive fn to_i2(v: V) -> i64 { if v.t == INT { v.i as i64 } else { to_i32(to_n2(v)) } }
fn wide_space(c: i64) -> bool { c == 32 || c >= 9 && c <= 13 || c >= 0x2000 && c <= 0x200B || c == 0x2028 || c == 0x2029 || c == 0x205F || c == 0x3000 }
fn skip_wide(b: const u8[:], i0: i64) -> i64 {
    var i = i0;
    while i < b.len { let c, k = decode_utf8(b[i..]); if !wide_space(c) { break; } i += max(1, k); }
    i
}
// The number a string spells; `strict` wants nothing after it.
fn str_n2(b: const u8[:], strict: bool) -> f64 {
    var i = skip_wide(b, 0);
    if i >= b.len { return if strict { 0.0 } else { NAN }; }
    let st = i;
    var neg = false;
    if b[i] == '-' || b[i] == '+' { neg = b[i] == '-'; i++; }
    if strict && i + 1 < b.len && b[i] == '0' && (b[i + 1] == 'x' || b[i + 1] == 'X') {
        var v = 0.0; var k = i + 2;
        let k0 = k;
        while k < b.len { let h = ascii::hex_value(b[k]); if h < 0 { break; } v = v * 16.0 + h; k++; }
        if k == k0 || skip_wide(b, k) < b.len { return NAN; }
        return if neg { -v } else { v };
    }
    let d0 = i;
    while i < b.len && ascii::is_digit(b[i]) { i++; }
    var digits = i - d0;
    if i < b.len && b[i] == '.' { i++; let k = i; while i < b.len && ascii::is_digit(b[i]) { i++; } digits += i - k; }
    if digits == 0 {
        if b.len - d0 >= 8 && b[d0..d0 + 8] == "Infinity" { if strict && skip_wide(b, d0 + 8) < b.len { return NAN; } return if neg { -INF } else { INF }; }
        return NAN;
    }
    var num_end = i;
    if i < b.len && (b[i] == 'e' || b[i] == 'E') {
        var k = i + 1;
        if k < b.len && (b[k] == '-' || b[k] == '+') { let mi = b[k] == '-'; k++; if mi && k >= b.len { return NAN; } }
        let k0 = k;
        while k < b.len && ascii::is_digit(b[k]) { k++; }
        if k > k0 { num_end = k; }
        i = k;
    }
    let e = skip_wide(b, i);
    if strict && e < b.len && b[e] != 0 { return NAN; }
    var t: u8[>..] = [];
    if neg { t.push('-'); }
    if d0 < b.len && b[d0] == '.' { t.push('0'); }
    var prev: u8 = 0;
    for c in b[d0..num_end] { if (c == 'e' || c == 'E') && prev == '.' { t.push('0'); } t.push(c); prev = c; }
    if prev == '.' { t.push('0'); }
    let v, ok = parse_flt(t);
    if ok { v } else { NAN }
}
// Shortest digits, laid out as ActionScript 3 does.
fn num_text2<T>(o: T&, n: f64) {
    if is_nan(n) { o.append("NaN"); return; }
    if n == INF { o.append("Infinity"); return; }
    if n == -INF { o.append("-Infinity"); return; }
    if n == 0.0 { o.push('0'); return; }
    if n == trunc(n) && abs(n) < 1.0e15 { format_int(o, n as i64); return; }
    if n < 0.0 { o.push('-'); }
    var d: u8[>..] = [];
    let e = digits_of(abs(n), d);              // 0.d0d1d2... * 10^e
    let a = abs(n);
    if a >= 0.000001 && a < 1.0e21 {
        if e <= 0 { o.append("0."); for i in -e { o.push('0'); } o.append(d); }
        else { for i in max(e, d.len) { if i == e { o.push('.'); } o.push(if i < d.len { d[i] } else { '0' }); } }
        return;
    }
    if e > 1 && (a == 8.98846567431158e307 * 2.0 || a == 8.98846567431158e307) { o.append("1e+308"); return; }
    let k = if e > 1 { min(d.len, 15) } else { d.len };
    o.push(d[0]);
    if k > 1 { o.push('.'); o.append(d[1..k]); }
    o.push('e'); o.push(if e - 1 < 0 { '-' } else { '+' });
    format_int(o, abs(e - 1));
}
fn digits_of(a: f64, d: u8[>..]&) -> i64 {
    var t: u8[>..] = [];
    format(t, a);
    var e = 0; var seen = false; var point = -1; var i = 0;
    while i < t.len && t[i] != 'e' {
        if t[i] == '.' { point = d.len; if !seen { point = 0; } }
        else if t[i] != '0' || seen { d.push(t[i]); seen = true; }
        else if point >= 0 { e--; }
        i++;
    }
    if point < 0 { point = d.len; }
    e += if point == 0 { 0 } else { point };
    if i < t.len { let x, ok = parse_int(t[i + 1..]); e += x; }
    while d.len > 1 && d[d.len - 1] == '0' { d.pop_n(1); }
    e
}
fn num_s(n: f64) -> i32 { if n >= 0.0 && n < 1024.0 && n == floor(n) { return small_at(n as i64); } var o: u8[>..] = []; num_text2(o, n); return mk(o); }
fn prim_s(v: V) -> i32 {
    match v.t { STR => v.i, UND => at("undefined"), NUL => at("null"), BOO => if v.i != 0 { at("true") } else { at("false") }, INT => num_s(v.i as f64), NUM => num_s(v.n), _ => 0 }
}
recursive fn to_s2(v: V) -> i32 {
    match v.t {
        STR => v.i, UND => at("undefined"), NUL => at("null"), BOO => if v.i != 0 { at("true") } else { at("false") }, INT => num_s(v.i as f64), NUM => num_s(v.n),
        _ => { let p = to_prim2(v, 2); if thrown || p.t == OBJ { 0 } else { to_s2(p) } },
    }
}
// hint: 0 none, 1 number, 2 string
recursive fn to_prim2(v: V, hint: i64) -> V {
    if v.t != OBJ { return v; }
    let str_first = hint == 2 || hint == 0 && obs[v.i].kind == O_DATE;
    for k in 2 {
        let nm = if str_first == (k == 0) { a_tostring } else { a_valueof };
        var q = q_pub(nm);
        let k2 = obs[v.i].kind;
        var f = un();
        if k2 == O_XML || k2 == O_XMLLIST { let r = call_q(v, q, R.len, 0); if thrown { return un(); } if r.t != OBJ { return r; } continue; }
        f = get_q(v, q);
        if thrown { return un(); }
        if f.t == OBJ && (obs[f.i].kind == O_FUNC || obs[f.i].kind == O_CLASS) {
            let r = call_v(f, v, R.len, 0);
            if thrown { return un(); }
            if r.t != OBJ { return r; }
        }
    }
    let n = ty_text(obs[v.i].ty, "::");
    err(ER_TYPE, 1050, n, "", "")
}

fn eq_strict2(a: V, b: V) -> bool {
    if a.t == b.t {
        return match a.t { UND, NUL => true, BOO, INT => a.i == b.i, NUM => a.n == b.n, STR => seq(a.i, b.i), OBJ => a.i == b.i || obs[a.i].kind == O_XML && obs[b.i].kind == O_XML && obs[a.i].a == obs[b.i].a, _ => false };
    }
    if a.t == INT && b.t == NUM { return a.i as f64 == b.n; }
    if a.t == NUM && b.t == INT { return a.n == b.i as f64; }
    false
}
recursive fn eq2(a: V, b: V) -> bool {
    if a.t == OBJ {
        let k = obs[a.i].kind;
        if k == O_XML || k == O_XMLLIST { return xml_eq(a, b); }
        if b.t == OBJ && (k == O_QNAME && obs[b.i].kind == O_QNAME) { return obs[a.i].b == obs[b.i].b && nst[max(0, obs[a.i].a)].uri == nst[max(0, obs[b.i].a)].uri; }
        if b.t == OBJ && (k == O_NS && obs[b.i].kind == O_NS) { return nst[obs[a.i].a].uri == nst[obs[b.i].a].uri; }
    }
    if b.t == OBJ { let k = obs[b.i].kind; if k == O_XML || k == O_XMLLIST { return xml_eq(b, a); } }
    if a.t == b.t { return eq_strict2(a, b); }
    if a.t <= NUL && b.t <= NUL { return true; }
    if a.t <= NUL || b.t <= NUL { return false; }
    let na = a.t == INT || a.t == NUM; let nb = b.t == INT || b.t == NUM;
    if na && nb { return eq_strict2(a, b); }
    if a.t == BOO { return eq2(num(a.i), b); }
    if b.t == BOO { return eq2(a, num(b.i)); }
    if na && b.t == STR { return to_n2(a) == to_n2(b); }
    if nb && a.t == STR { return to_n2(a) == to_n2(b); }
    if a.t == OBJ && b.t != OBJ { let p = to_prim2(a, 0); return !thrown && eq2(p, b); }
    if b.t == OBJ && a.t != OBJ { let p = to_prim2(b, 0); return !thrown && eq2(a, p); }
    false
}
// a < b: 1 true, 0 false, -1 if either is NaN
recursive fn less2(a0: V, b0: V) -> i64 {
    if a0.t == INT && b0.t == INT { return if a0.i < b0.i { 1 } else { 0 }; }
    let a = to_prim2(a0, 1); if thrown { return 0; }
    let b = to_prim2(b0, 1); if thrown { return 0; }
    if a.t == STR && b.t == STR { return if cmp16_(txt(a.i), txt(b.i)) < 0 { 1 } else { 0 }; }
    let x = to_n2(a); let y = to_n2(b);
    if is_nan(x) || is_nan(y) { return -1; }
    if x < y { 1 } else { 0 }
}
fn cmp16_(a: const u8[:], b: const u8[:]) -> i64 {
    let n = min(a.len, b.len);
    for i in n {
        if a[i] != b[i] {
            let x = a[i]; let y = b[i];
            // Characters outside the BMP are surrogates, below U+E000.
            if x >= 0xF0 && y >= 0xEE && y < 0xF0 { return -1; }
            if y >= 0xF0 && x >= 0xEE && x < 0xF0 { return 1; }
            return if x < y { -1 } else { 1 };
        }
    }
    if a.len == b.len { 0 } else if a.len < b.len { -1 } else { 1 }
}
recursive fn add2(a: V, b: V) -> V {
    if a.t == INT && b.t == INT { let s = a.i as i64 + b.i; return if s == s as! i32 { V { 6, s as! i32, 0.0 } } else { num(s as f64) }; }
    let na = a.t == INT || a.t == NUM; let nb = b.t == INT || b.t == NUM;
    if na && nb { return num(num_of(a) + num_of(b)); }
    if a.t == STR { let s = to_s2(b); return if thrown { un() } else { st(scat(a.i, s)) }; }
    if b.t == STR { let s = to_s2(a); return if thrown { un() } else { st(scat(s, b.i)) }; }
    if a.t == OBJ && b.t == OBJ { let k = obs[a.i].kind; let j = obs[b.i].kind; if (k == O_XML || k == O_XMLLIST) && (j == O_XML || j == O_XMLLIST) { return xml_concat(a, b); } }
    let p = to_prim2(a, 0); if thrown { return un(); }
    let q = to_prim2(b, 0); if thrown { return un(); }
    if p.t == STR { let s = to_s2(q); return st(scat(p.i, s)); }
    if q.t == STR { let s = to_s2(p); return st(scat(s, q.i)); }
    num(to_n2(p) + to_n2(q))
}
fn typeof2(v: V) -> const u8[:] {
    match v.t { UND => "undefined", BOO => "boolean", INT, NUM => "number", STR => "string",
        OBJ => { let k = obs[v.i].kind; if k == O_FUNC { "function" } else if (k == O_XML || k == O_XMLLIST) && (obs[v.i].ty == t_xml || obs[v.i].ty == t_xmllist) { "xml" } else { "object" } }, _ => "object" }
}
recursive fn instance2(v: V, f: V) -> bool {
    if f.t != OBJ || obs[f.i].kind != O_CLASS && obs[f.i].kind != O_FUNC { err0(ER_TYPE, 1040); return false; }
    if v.t == UND { err0(ER_TYPE, 1010); return false; }
    if v.t == NUL { return false; }
    let p = if obs[f.i].kind == O_CLASS { tys[obs[f.i].a].proto as i64 } else { func_proto(f.i) };
    var q = proto_of(v);
    while q >= 0 { if q == p { return true; } q = obs[q].proto; }
    false
}
fn func_proto(f: i64) -> i64 {                 // made when first asked for
    if obs[f].d == -1 {
        if obs[f].c >= 0 { obs[f].d = -2; return -1; }
        let p = new_plain();
        dhide(p, a_constructor(), otag(f));
        obs[f].d = p as! i32;
    }
    obs[f].d
}
fn a_constructor() -> i32 { a_ctor }

// ---- classes -----------------------------------------------------------------------------------------------------------------------

// The class object of a type, running the script that defines it if need be.
recursive fn class_of_type(t: i64) -> i64 {
    if t < 0 { return -1; }
    if tys[t].obj >= 0 { return tys[t].obj; }
    if tys[t].par != -1 || is_vec_ty(t) && t != t_vobj { if class_of_type(t_vobj) >= 0 && tys[t].obj < 0 && tys[t].sup == t_vobj { make_class(t, tys[t_vobj].obj, tys[t_vobj].scope); } return tys[t].obj; }
    // Find the definition that holds it.
    let d = find_def(tys[t].dom, tys[t].name, tys[t].ns, 0, 0);
    if d >= 0 { script_obj(defs2[d].scr); }
    tys[t].obj
}
fn is_vec_ty(t: i64) -> bool { t == t_vobj || t == t_vint || t == t_vuint || t == t_vnum || t >= 0 && tys[t].sup == t_vobj && t_vobj > 0 }
recursive fn make_class(t: i64, base: i64, scope: i64) -> i64 {
    let u = tys[t].pair as i64;
    link_ty(t); link_ty(u);
    let c = new_kind(u, O_CLASS);
    obs[c].a = t as! i32;
    obs[c].proto = tys[t_class].proto;
    tys[t].obj = c as! i32;
    tys[u].scope = scope as! i32;
    tys[t].scope = new_sc(scope, otag(c), false);
    // The prototype may exist already, for the classes the machine starts with.
    if tys[t].proto < 0 {
        let p = new_plain();
        obs[p].proto = if tys[t].sup >= 0 { tys[tys[t].sup].proto } else { -1 };
        tys[t].proto = p as! i32;
    }
    dhide(tys[t].proto, a_ctor, otag(c));
    if tys[u].init >= 0 { exec2(tys[u].init, scope, otag(c), R.len, 0, -1); }
    c
}
recursive fn new_class(t: i64, base: V, scope: i64) -> V {
    if !link_ty(t) { var q = q_of(tys[t].supmn); let n = mn_text(q, "::"); return err(ER_REF, 1014, n, "", ""); }
    if tys[t].sup >= 0 {
        if base.t <= NUL { return err0(ER_TYPE, 1009); }
        if base.t != OBJ || obs[base.i].kind != O_CLASS { return err_cast(base, t_class); }
        if obs[base.i].a != tys[t].sup { return err0(ER_VERIFY, 1108); }
    }
    if tys[t].sup >= 0 && tys[tys[t].sup].flags & TF_FINAL != 0 { let a = ty_text(t, "."); let b = ty_text(tys[t].sup, "."); return err(ER_VERIFY, 1103, a, b, ""); }
    let c = make_class(t, if base.t == OBJ { base.i as i64 } else { -1 }, scope);
    if thrown { return un(); }
    otag(c)
}
// A script's global object; its initialiser runs the first time.
recursive fn script_obj(s: i64) -> i64 {
    if scrs[s].state == 0 {
        scrs[s].state = 1;
        let t = scrs[s].ty;
        link_ty(t);
        let o = new_kind(t, O_GLOBAL);
        obs[o].proto = tys[t_object].proto;
        scrs[s].obj = o as! i32;
        tys[t].scope = new_sc(-1, otag(o), false);
        exec2(scrs[s].init, -1, otag(o), R.len, 0, -1);
        scrs[s].state = 2;
        if thrown { scrs[s].state = 3; }
    }
    scrs[s].obj
}
// The value a name has in a domain; HOLE if nothing defines it.
recursive fn def_value(dom: i64, name: i64, one: i64, s0: i64, sn: i64) -> V {
    let d = find_def(dom, name, one, s0, sn);
    if d < 0 { return hole(); }
    let g = script_obj(defs2[d].scr);
    if thrown { return un(); }
    var q = Q { name as! i32, one as! i32, s0 as! i32, sn as! i32, false, false, hole() };
    get_q(otag(g), q)
}
recursive fn apply_type(f: V, p: V) -> V {
    if f.t != OBJ || obs[f.i].kind != O_CLASS || obs[f.i].a != t_vector { return err0(ER_TYPE, 1127); }
    if p.t != NUL && (p.t != OBJ || obs[p.i].kind != O_CLASS) { return err0(ER_VERIFY, 1107); }
    let t = vec_type(if p.t == NUL { T_ANY } else { obs[p.i].a as i64 });
    let c = class_of_type(t);
    if c < 0 { return un(); }
    otag(c)
}

// ---- calls --------------------------------------------------------------------------------------------------------------------------

recursive fn call_v(f: V, this: V, b: i64, n: i64) -> V {
    if f.t == OBJ {
        let k = obs[f.i].kind;
        if k == O_FUNC {
            let m = obs[f.i].a;
            var t = this;
            if obs[f.i].c >= 0 { t = sv[obs[f.i].c]; }
            else if t.t <= NUL { t = scope_global(obs[f.i].b); }
            return exec2(m, obs[f.i].b, t, b, n, f.i);
        }
        if k == O_CLASS {
            let t = obs[f.i].a;
            if tys[t].special & SP_ONCALL != 0 { return construct2(f, b, n); }
            if tys[t].special & SP_CALL != 0 { return class_call(t, b, n); }
            if n == 1 { return coerce(R[b], t); }
            var s: u8[>..] = [];
            format(s, n);
            return err(ER_ARG, 1112, s, "", "");
        }
    }
    err(ER_TYPE, 1006, "value", "", "")
}
fn scope_global(s0: i64) -> V { var s = s0; if s < 0 { return nul(); } while scs[s].up >= 0 { s = scs[s].up; } scs[s].v }
recursive fn construct2(f: V, b: i64, n: i64) -> V {
    if f.t == OBJ {
        let k = obs[f.i].kind;
        if k == O_CLASS {
            let t = obs[f.i].a;
            if tys[t].flags & TF_IFACE != 0 { let a = ty_text(t, "::"); return err(ER_VERIFY, 1001, a, "", ""); }
            if tys[t].special & SP_CTOR != 0 { return class_ctor(t, b, n); }
            let o = alloc_ob(t);
            if thrown { return un(); }
            // Held on the stack, so that a script which throws leaves no trace.
            exec2(tys[t].init, tys[t].scope, otag(o), b, n, -1);
            if thrown { return un(); }
            return otag(o);
        }
        if k == O_FUNC {
            if obs[f.i].c >= 0 && !mets[obs[f.i].a].fun { return err0(ER_TYPE, 1064); }
            let o = new_plain();
            let p = func_proto(f.i);
            obs[o].proto = if p >= 0 { p as! i32 } else { tys[t_object].proto };
            let r = exec2(obs[f.i].a, obs[f.i].b, otag(o), b, n, f.i);
            if thrown { return un(); }
            return if r.t == OBJ { r } else { otag(o) };
        }
    }
    err0(ER_TYPE, 1007)
}
fn ty_name_is(t: i64, n: const u8[:]) -> bool { txt(tys[t].name) == n }

// Runs a method: its arguments are R[b..b + n].
recursive fn exec2(m: i64, scope: i64, this: V, b: i64, n: i64, callee: i64) -> V {
    if thrown || dead { return un(); }
    if depth2 >= max_depth2 { return err0(ER_ERROR, 1023); }
    let q .= mets[m];
    let nreq = q.npar - q.nopt;
    let rest = q.flags & (M_ARGS | M_REST) != 0;
    let loose = q.fun && q.open;
    if n < nreq && !loose || n > q.npar && !rest && !loose {
        if n < nreq || !(q.nat >= 0) || true {
            var a: u8[>..] = []; put_method(a, m);
            var c: u8[>..] = []; format(c, nreq);
            var d: u8[>..] = []; format(d, n);
            return err(ER_ARG, 1063, a, c, d);
        }
    }
    let base = R.len;
    R.push(this);
    let np = q.npar as i64;
    for i in np {
        let ty = mpar[q.par + i].ty;
        if i < n {
            let v = R[b + i];
            if ty == 0 { R.push(v); }
            else {
                let c = coerce_mn(v, ty, m_dom(m));
                if thrown { R.resize(base); return un(); }
                R.push(c);
            }
        } else if i >= np - q.nopt { R.push(par_default(m, i)); }
        else { R.push(un()); }
    }
    frs.push(Fr { m as! i32, 0 });
    depth2++;
    var r = un();
    if q.nat >= 0 {
        for i in np..n { R.push(R[b + i]); }
        r = native2(q.nat, this, base + 1, max(np, n), m);
        // Results are what the signature says.
        if q.ret > 0 && !thrown { r = coerce_mn(r, q.ret, lib_dom); }
    } else if q.p < 0 {
        var a: u8[>..] = []; put_method(a, m);
        let is_native = q.flags & M_NATIVE != 0;
        if is_native && abs_[q.abc].builtin { warn(str("not implemented: ", a)); }
        else { err(ER_VERIFY, 1001, a, "", ""); }
    } else {
        if rest {
            let ar = new_arr();
            for i in (if q.flags & M_REST != 0 { np } else { 0 })..n { arr_push(ar, R[b + i]); }
            if q.flags & M_ARGS != 0 { dhide(ar, a_callee, if callee >= 0 { otag(callee) } else { bind_method(this, m, q.own) }); }
            R.push(otag(ar));
        }
        r = run2(m, scope, base);
        if q.ret > 0 && !thrown { r = coerce_mn(r, q.ret, m_dom(m)); }
    }
    depth2--;
    frs.pop_n(1);
    R.resize(base);
    if thrown { un() } else { r }
}
recursive fn par_default(m: i64, i: i64) -> V {
    let q = mets[m];
    let v = mopt[q.opt + i - (q.npar - q.nopt)];
    let c = const_obj(v);
    let ty = mpar[q.par + i].ty;
    if ty == 0 { c } else { coerce_mn(c, ty, m_dom(m)) }
}
fn const_obj(v: V) -> V { if v.t == NSC { otag(new_ns(v.i, un())) } else { v } }

// Parent-class access: the traits that a class hides from its instances.
recursive fn super_call(own: i64, this: V, q: Q&, b: i64, n: i64) -> V {
    let s = if own >= 0 { tys[own].sup as i64 } else { -1 };
    if s < 0 { return err0(ER_VERIFY, 1035); }
    let e = ent_of(s, q);
    match e.kind {
        EK_METHOD => exec2(e.m, tys[e.own].scope, this, b, n, -1),
        EK_SLOT, EK_CONST => call_v(slot_get(this.i, e.slot), this, b, n),
        EK_VIRT => { if e.get < 0 { return err_q(ER_REF, 1077, q, s); } let f = exec2(e.get, tys[e.gown].scope, this, R.len, 0, -1); if thrown { return un(); } call_v(f, this, b, n) },
        _ => err_q(ER_REF, 1070, q, s),
    }
}
recursive fn super_get(own: i64, this: V, q: Q&) -> V {
    let s = if own >= 0 { tys[own].sup as i64 } else { -1 };
    if s < 0 { return err0(ER_VERIFY, 1035); }
    let e = ent_of(s, q);
    match e.kind {
        EK_METHOD => { let f = new_func(e.m, tys[e.own].scope); obs[f].c = sv.len as! i32; sv.push(this); otag(f) },
        EK_SLOT, EK_CONST => slot_get(this.i, e.slot),
        EK_VIRT => if e.get < 0 { err_q(ER_REF, 1077, q, s) } else { exec2(e.get, tys[e.gown].scope, this, R.len, 0, -1) },
        _ => err_q(ER_REF, 1069, q, s),
    }
}
recursive fn super_set(own: i64, this: V, q: Q&, v: V) {
    let s = if own >= 0 { tys[own].sup as i64 } else { -1 };
    if s < 0 { err0(ER_VERIFY, 1035); return; }
    let ei = trait_of(s, q);
    let e = ens[ei];
    match e.kind {
        EK_METHOD => { err_q(ER_REF, 1037, q, s); },
        EK_SLOT => { slot_store(this.i, ei, v); },
        EK_VIRT => { if e.set >= 0 { let b = R.len; R.push(v); exec2(e.set, tys[e.sown].scope, this, b, 1, -1); R.resize(b); } },
        EK_NONE => { err_q(ER_REF, 1056, q, s); },
        _ => {},
    }
}
recursive fn super_init(own: i64, this: V, b: i64, n: i64) {
    let s = if own >= 0 { tys[own].sup as i64 } else { -1 };
    if s < 0 { return; }
    if tys[s].init < 0 { return; }
    if s == t_object { if n != 0 { let nn = num_s(n as f64); err(ER_ARG, 1063, "Object()", "0", txt(nn)); } return; }
    exec2(tys[s].init, tys[s].scope, this, b, n, -1);
}

// ---- enumeration --------------------------------------------------------------------------------------------------------------------

// Positions: 0 ends; dense elements are 1..; dynamic properties ENUM_DP + index.
let ENUM_DP = 1 << 29;
recursive fn next_enum(o: i64, at_: i64) -> i64 {
    let k = obs[o].kind;
    if k == O_PROXY { let b = R.len; R.push(ival(at_)); var f = Q { at("nextNameIndex"), intern_ns(N_PUBLIC, at("http://www.adobe.com/2006/actionscript/flash/proxy")), 0, 0, false, false, hole() }; let r = call_q(otag(o), f, b, 1); R.resize(b); return if thrown { 0 } else { to_i2(r) }; }
    if k == O_XML { return if at_ == 0 { 1 } else { 0 }; }
    if k == O_XMLLIST { return if at_ < xml_count(o) { at_ + 1 } else { 0 }; }
    if k == O_BYTES { return if at_ < bas[obs[o].a].len { at_ + 1 } else { 0 }; }
    var p = -1;
    if at_ < ENUM_DP {
        if k == O_ARRAY || k == O_VECTOR {
            let a = als[obs[o].a];
            var i = at_;
            while i < a.len { if sv[a.off + i].t != HOLE { return i + 1; } i++; }
        }
        p = obs[o].first;
    } else { p = dps[at_ - ENUM_DP].next; }
    while p >= 0 && (dps[p].hide || dps[p].dead || dps[p].key >= KEY_BOUND) { p = dps[p].next; }
    if p >= 0 { p + ENUM_DP } else { 0 }
}
recursive fn enum_name(o: i64, i: i64) -> V {
    let k = obs[o].kind;
    if k == O_PROXY { return proxy_at(o, "nextName", i); }
    if i >= ENUM_DP {
        let d = dps[i - ENUM_DP];
        if d.key >= KEY_OBJ { return otag(d.key & 0xFFFFFFFF); }
        let x = key_index(d.key);
        return if x >= 0 && x < 1 << 28 { ival(x) } else { st(d.key) };
    }
    if k == O_XML || k == O_XMLLIST { return st(num_s((i - 1) as f64)); }
    ival(i - 1)
}
recursive fn proxy_at(o: i64, m: const u8[:], i: i64) -> V { let b = R.len; R.push(ival(i)); var f = Q { at(m), intern_ns(N_PUBLIC, at("http://www.adobe.com/2006/actionscript/flash/proxy")), 0, 0, false, false, hole() }; let r = call_q(otag(o), f, b, 1); R.resize(b); r }
recursive fn enum_value(o: i64, i: i64) -> V {
    let k = obs[o].kind;
    if k == O_PROXY { return proxy_at(o, "nextValue", i); }
    if i >= ENUM_DP { return dps[i - ENUM_DP].val; }
    if k == O_XML { return otag(o); }
    if k == O_XMLLIST { return xml_item(o, i - 1); }
    if k == O_BYTES { let b = bas[obs[o].a]; return if i <= b.len { ival(bh[b.off + i - 1]) } else { un() }; }
    let a = als[obs[o].a];
    if i <= a.len { let v = sv[a.off + i - 1]; if v.t == HOLE { un() } else { v } } else { un() }
}

// ---- starting ------------------------------------------------------------------------------------------------------------------------

fn start_as3() -> bool {
    if as3_ready { return true; }
    doms.push(Dom { -1, -1, -1, -1, -1, -1 });
    let p = D.len;
    var d: u8[>..] = [];
    if !inflate_zlib(LIBRARY, d) { return false; }
    D.append(d);
    if load_abc(p, D.len, 0, 0, true) < 0 { warn("the ActionScript 3 library is damaged"); return false; }
    t_object = lib_type("", "Object") as! i32; t_class = lib_type("", "Class") as! i32; t_function = lib_type("", "Function") as! i32; t_array = lib_type("", "Array") as! i32;
    t_string = lib_type("", "String") as! i32; t_number = lib_type("", "Number") as! i32; t_int = lib_type("", "int") as! i32; t_uint = lib_type("", "uint") as! i32; t_boolean = lib_type("", "Boolean") as! i32;
    t_namespace = lib_type("", "Namespace") as! i32; t_qname = lib_type("", "QName") as! i32; t_xml = lib_type("", "XML") as! i32; t_xmllist = lib_type("", "XMLList") as! i32; t_error = lib_type("", "Error") as! i32;
    t_bytearray = lib_type("flash.utils", "ByteArray") as! i32; t_dictionary = lib_type("flash.utils", "Dictionary") as! i32; t_date = lib_type("", "Date") as! i32; t_regexp = lib_type("", "RegExp") as! i32;
    t_vector = lib_type("__AS3__.vec", "Vector") as! i32; t_proxy = lib_type("flash.utils", "Proxy") as! i32;
    let vns = intern_ns(N_INTERNAL, at("__AS3__.vec"));
    t_vobj = vec_def("Vector$object", vns); t_vint = vec_def("Vector$int", vns); t_vuint = vec_def("Vector$uint", vns); t_vnum = vec_def("Vector$double", vns);
    // Vectors print as if they were public.
    for t in [t_vobj, t_vint, t_vuint, t_vnum] { tys[t].ns = intern_ns(N_PUBLIC, at("__AS3__.vec")); tys[t + 1].ns = tys[t].ns; }
    specials();
    set_kinds();
    bind_natives();
    // The first few prototypes hang together before any script runs.
    link_ty(t_object); link_ty(t_class);
    let po = new_plain();
    tys[t_object].proto = po as! i32;
    obs[po].proto = -1;
    let pc = new_plain(); obs[pc].proto = po as! i32; tys[t_class].proto = pc as! i32;
    as3_ready = true;
    script_obj(1);
    if thrown { report_error(); return false; }
    script_obj(0);
    if thrown { report_error(); return false; }
    true
}
const LIBRARY = embed_file("library.abc.z");
fn vec_def(n: const u8[:], ns: i64) -> i32 { let d = find_def(0, at(n), ns, 0, 0); if d < 0 { -1 } else { trs[defs2[d].tr].m } }
// [Ruffle(...)] metadata in the library says which classes behave specially.
fn specials() {
    let rf = at("Ruffle");
    for i in trs.len {
        let q = trs[i];
        if q.kind != T_CLASS { continue; }
        for j in q.nmeta {
            let m = metas[tr_metas[q.meta + j]];
            if m.name != rf { continue; }
            for k in m.n {
                let s = txt(meta_kv[m.kv + k * 2 + 1]);
                let f = if s == "ConstructOnCall" { SP_ONCALL } else if s == "InstanceAllocator" { SP_ALLOC } else if s == "CustomConstructor" { SP_CTOR } else if s == "Abstract" { SP_ABSTRACT } else if s == "CallHandler" { SP_CALL } else { 0 };
                tys[q.m].special |= f as! u8;
            }
        }
    }
}
fn kind_of(pkg: const u8[:], name: const u8[:], k: i64) { let t = lib_type(pkg, name); if t >= 0 { tys[t].kind = k as! u8; } }
fn set_kinds() {
    kind_of("", "Function", O_FUNC); kind_of("", "Class", O_CLASS); kind_of("", "Array", O_ARRAY); kind_of("", "Namespace", O_NS); kind_of("", "QName", O_QNAME);
    tys[t_vobj].kind = O_VECTOR as! u8; tys[t_vint].kind = O_VECTOR as! u8; tys[t_vuint].kind = O_VECTOR as! u8; tys[t_vnum].kind = O_VECTOR as! u8;
    kind_of("flash.utils", "ByteArray", O_BYTES); kind_of("flash.utils", "Dictionary", O_DICT); kind_of("", "Date", O_DATE); kind_of("", "RegExp", O_REGEXP);
    kind_of("", "XML", O_XML); kind_of("", "XMLList", O_XMLLIST); kind_of("", "Error", O_ERROR); kind_of("flash.events", "Event", O_EVENT); kind_of("flash.utils", "Proxy", O_PROXY);
    kind_of("flash.events", "EventDispatcher", O_DISPATCH); kind_of("flash.display", "DisplayObject", O_DISP); kind_of("flash.display", "BitmapData", O_BMPDATA);
    kind_of("flash.display", "Graphics", O_GRAPHICS); kind_of("flash.geom", "Transform", O_TRANSFORM); kind_of("flash.media", "Sound", O_SOUND); kind_of("flash.media", "SoundChannel", O_CHANNEL);
    kind_of("flash.media", "SoundTransform", O_SNDTR); kind_of("flash.utils", "Timer", O_TIMER); kind_of("flash.display", "LoaderInfo", O_LOADERINFO); kind_of("flash.text", "TextFormat", O_FORMAT);
    kind_of("flash.net", "SharedObject", O_SO); kind_of("flash.text", "Font", O_FONT); kind_of("flash.system", "ApplicationDomain", O_DOMAIN); kind_of("flash.geom", "Matrix3D", O_MATRIX3D); kind_of("flash.text", "StyleSheet", O_STYLE);
    kind_of("flash.display", "Stage3D", O_STAGE3D); kind_of("flash.display", "ShaderData", O_SHADER);
}
