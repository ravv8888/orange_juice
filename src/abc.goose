// ActionScript 3 bytecode files: constant pools, names, methods, classes and
// scripts, all read into tables that every file loaded so far shares.
import std;
import math;
import swf;
import strings;
import vm;

// ---- more kinds of value -------------------------------------------------------
// AS3 shares V with AS1/2. Its objects are entries of `obs`, not `objs`.
let INT = 6;                                   // a number known to be a 32-bit integer, in i
let NSC = 7;                                   // a namespace constant not yet made into an object
let HOLE = 9;                                  // no element here
fn ival(i: i64) -> V { V { 6, i as! i32, 0.0 } }
fn uval(u: i64) -> V { let x = u & 0xFFFFFFFF; if x < 0x80000000 { V { 6, x as! i32, 0.0 } } else { V { 3, 0, x as f64 } } }
fn hole() -> V { V { 9, 0, 0.0 } }

// ---- namespaces ------------------------------------------------------------------
let N_PUBLIC = 0; let N_INTERNAL = 1; let N_PROTECTED = 2; let N_EXPLICIT = 3; let N_STATIC = 4; let N_PRIVATE = 5; let N_ANY = 6;
struct Ns { kind: u8, uri: i32, next: i32 }
var nst: Ns[>..];                              // [0] is "any", [1] the public one
var ns_index: i32[1024] = [-1; 1024];          // chains by address
fn intern_ns(kind: i64, uri: i64) -> i32 {
    let h = (uri * 31 + kind) & 1023;
    if kind != N_PRIVATE {
        var i = ns_index[h];
        while i >= 0 { if nst[i].uri == uri && nst[i].kind == kind { return i; } i = nst[i].next; }
    }
    nst.push(Ns { kind as! u8, uri as! i32, if kind == N_PRIVATE { -1 } else { ns_index[h] } });
    let n = (nst.len - 1) as! i32;
    if kind != N_PRIVATE { ns_index[h] = n; }
    n
}
let NS_PUB = 1;

// ---- names -------------------------------------------------------------------------
// ns: the one namespace, or -1 for the set asets[s0..s0 + sn]. A part that the
// code supplies when it runs is flagged rt (the name) or rtns (the namespace).
struct MN { name: i32, ns: i32, s0: i32, sn: i32, attr: bool, rt: bool, rtns: bool, base: i32, par: i32, npar: i32, pub: bool, ty: i32 }
var mns: MN[>..];                              // [0] is "*"
var asets: i32[>..];
var mpars: i32[>..];                           // type parameters

struct Me { abc: i32, idx: i32, ret: i32, par: i32, npar: i32, nopt: i32, opt: i32, name: i32, flags: i32,
    p: i64, end: i64, stk: i32, nloc: i32, nscope: i32, exc: i32, nexc: i32, act: i32,
    nat: i32, code: i32, ncode: i32, own: i32, tname: i32, fun: bool, cinit: bool, open: bool, api: i32 }
var mets: Me[>..];
struct Par { ty: i32, name: i32 }
var mpar: Par[>..];
var mopt: V[>..];
struct Exc { from_: i32, to: i32, target: i32, ty: i32, name: i32, ity: i32 }
var excs: Exc[>..];
let M_ARGS = 1; let M_ACT = 2; let M_REST = 4; let M_NATIVE = 32;

struct MetaI { name: i32, kv: i32, n: i32 }
var metas: MetaI[>..];
var meta_kv: i32[>..];                         // key, value atoms (-1 none)

let T_SLOT = 0; let T_METHOD = 1; let T_GET = 2; let T_SET = 3; let T_CLASS = 4; let T_FUNC = 5; let T_CONST = 6;
struct Tr { name: i32, ns: i32, kind: u8, fl: u8, slot: i32, m: i32, ty: i32, val: V, own: i32, next: i32, meta: i32, nmeta: i32 }
var trs: Tr[>..];
var tr_metas: i32[>..];

// A type: the instances of a class, the class object itself, a script's
// global object, a method's activation, or a catch block's scope.
struct Ty {
    name: i32, ns: i32, sup: i32, supmn: i32, abc: i32, flags: i32, prot: i32,
    if0: i32, nif: i32, all0: i32, nall: i32, tr0: i32, ntr: i32, sl0: i32, nslots: i32,
    pair: i32, is_static: bool, init: i32, obj: i32, proto: i32, scope: i32, kind: u8, special: u8,
    base: i32, par: i32, linked: bool, dom: i32, vals: i32, abstr: bool, depth: i32,
}
var tys: Ty[>..];
let TF_SEALED = 1; let TF_FINAL = 2; let TF_IFACE = 4; let TF_PROT = 8;
let SP_ONCALL = 1; let SP_ALLOC = 2; let SP_CTOR = 4; let SP_ABSTRACT = 8; let SP_CALL = 16;

struct Scr { ty: i32, init: i32, state: u8, obj: i32, abc: i32, dom: i32 }
var scrs: Scr[>..];

struct Ab { i0: i64, u0: i64, d0: i64, s0: i64, n0: i64, st0: i64, mn0: i64, me0: i64, md0: i64, ty0: i64, sc0: i64, dom: i32, movie: i32,
    ni: i64, nu: i64, nd: i64, ns: i64, nn: i64, nst: i64, nmn: i64, nme: i64, nmd: i64, nty: i64, nsc: i64, builtin: bool }
var abs_: Ab[>..];
var a_int: i32[>..]; var a_uint: i64[>..]; var a_dbl: f64[>..]; var a_str: i32[>..]; var a_nsid: i32[>..];
struct Two { a: i32, b: i32 }
var a_set: Two[>..];

// ---- lookup of a type's own traits by name ----------------------------------------------
var tmap: i32[>..];                            // (type, name) -> first trait + 1, open addressing
var tcount = 0;
fn thash(ty: i64, name: i64) -> i64 { let h = (ty * 0x9E3779B1 + name * 0x85EBCA77) & 0x7FFFFFFFFFFF; h ^ h >> 15 }
fn tmap_put(i: i64) {
    if tcount * 2 >= tmap.len {
        let n = max(16384, tmap.len * 2);
        tmap.clear(); tmap.resize(n, 0); tcount = 0;
        for k in i { tmap_link(k); }
    }
    tmap_link(i);
}
fn tmap_link(i: i64) {
    let mask = tmap.len - 1;
    let ty = trs[i].own; let name = trs[i].name;
    trs[i].next = -1;
    var h = thash(ty, name) & mask;
    while tmap[h] != 0 {
        var t = tmap[h] - 1;
        if trs[t].own == ty && trs[t].name == name { while trs[t].next >= 0 { t = trs[t].next; } if t != i { trs[t].next = i as! i32; } return; }
        h = (h + 1) & mask;
    }
    tmap[h] = (i + 1) as! i32;
    tcount++;
}
fn own_trait(ty: i64, name: i64) -> i64 {      // the first with this name; more follow through `next`
    let mask = tmap.len - 1;
    if mask < 0 { return -1; }
    var h = thash(ty, name) & mask;
    while tmap[h] != 0 { let t = tmap[h] - 1; if trs[t].own == ty && trs[t].name == name { return t; } h = (h + 1) & mask; }
    -1
}

// ---- definitions of a domain --------------------------------------------------------------------
struct Def2 { name: i32, ns: i32, scr: i32, tr: i32, next: i32 }
var defs2: Def2[>..];
struct Dom { parent: i32, first: i32, mem: i32, obj: i32, movie: i32, own_mem: i32 }     // first: hash chains by name, in dhash
var doms: Dom[>..];
var dhash: i32[4096] = [-1; 4096];
struct DefKey { dom: i32 }
var def_dom: i32[>..];                         // parallel to defs2
fn add_def(dom: i64, name: i64, ns: i64, scr: i64, tr: i64) {
    let h = (name * 7 + dom) & 4095;
    defs2.push(Def2 { name as! i32, ns as! i32, scr as! i32, tr as! i32, dhash[h] });
    def_dom.push(dom as! i32);
    dhash[h] = (defs2.len - 1) as! i32;
}
fn in_set(ns: i64, one: i64, s0: i64, sn: i64) -> bool {
    if one >= 0 { return one == ns || one == 0; }
    for i in sn { if asets[s0 + i] == ns { return true; } }
    false
}
recursive fn find_def(dom: i64, name: i64, one: i64, s0: i64, sn: i64) -> i64 {
    if doms[dom].parent >= 0 { let d = find_def(doms[dom].parent, name, one, s0, sn); if d >= 0 { return d; } }
    var i = dhash[(name * 7 + dom) & 4095];
    var best = -1;
    while i >= 0 {
        // The first of several definitions wins, and chains run newest first.
        if defs2[i].name == name && def_dom[i] == dom && in_set(defs2[i].ns, one, s0, sn) { best = i; }
        i = defs2[i].next;
    }
    best
}

// ---- reading ---------------------------------------------------------------------------------------
fn u30(r: Rd&) -> i64 {
    var v = 0; var s = 0;
    while s < 35 {
        if r.p >= r.end { return v; }
        let b = D[r.p] as i64;
        r.p++;
        v |= (b & 127) << s;
        if b < 128 { break; }
        s += 7;
    }
    v & 0xFFFFFFFF
}
fn s24(r: Rd&) -> i64 { let v = u8r(r) | u8r(r) << 8 | u8r(r) << 16; if v >= 0x800000 { v - 0x1000000 } else { v } }
extern fn gander_f64(x: u64) -> f64;
fn f64r(r: Rd&) -> f64 { let a = u32r(r); let b = u32r(r); gander_f64((b << 32 | a) as! u64) }
fn pstr(a: Ab, i: i64) -> i32 { if i > 0 && i < a.ns { a_str[a.s0 + i] } else { -1 } }

var abc_ok = true;
fn const_val(a: Ab, i: i64, k: i64) -> V {
    match k {
        3 => if i < a.ni { ival(a_int[a.i0 + i]) } else { un() },
        4 => if i < a.nu { uval(a_uint[a.u0 + i]) } else { un() },
        6 => if i < a.nd { num(a_dbl[a.d0 + i]) } else { un() },
        1 => if i > 0 && i < a.ns { st(a_str[a.s0 + i]) } else { un() },
        11 => boo(true), 10 => boo(false), 12 => nul(),
        8, 5, 0x16, 0x17, 0x18, 0x19, 0x1A => if i < a.nn { V { 7, a_nsid[a.n0 + i], 0.0 } } else { un() },
        _ => un(),
    }
}
fn new_ty(abc: i64, name: i64, ns: i64) -> i64 {
    tys.push(Ty { name: name as! i32, ns: ns as! i32, sup: -1, supmn: -1, abc: abc as! i32, prot: -1, tr0: trs.len as! i32, pair: -1, init: -1, obj: -1, proto: -1, scope: -1, base: -1, par: -1, dom: 0, vals: -1, .. });
    tys.len - 1
}
fn mnx(a: Ab, k: i64) -> i32 { if k >= a.nmn { abc_ok = false; return 0; } if k > 0 { (a.mn0 + k) as! i32 } else { 0 } }
fn traits_r(r: Rd&, ai: i64, ty: i64) {
    let a = abs_[ai];
    let n = u30(r);
    tys[ty].tr0 = trs.len as! i32;
    for i in n {
        let mi = u30(r);
        if mi >= a.nmn || r.p >= r.end { abc_ok = false; return; }
        let q = mns[a.mn0 + mi];
        let k = u8r(r);
        let kind = k & 15;
        var t = Tr { name: q.name, ns: if q.ns >= 0 { q.ns } else { NS_PUB }, kind: kind as! u8, fl: (k >> 4) as! u8, slot: 0, m: -1, ty: -1, val: un(), own: ty as! i32, next: -1, meta: 0, nmeta: 0 };
        t.slot = u30(r) as! i32;
        match kind {
            T_SLOT, T_CONST => {
                let tn = u30(r);
                t.ty = mnx(a, tn);
                let v = u30(r);
                if v != 0 { t.val = const_val(a, v, u8r(r)); } else { t.val = hole(); }
            },
            T_METHOD, T_GET, T_SET, T_FUNC => {
                let m = u30(r);
                if m >= a.nme { abc_ok = false; return; }
                t.m = (a.me0 + m) as! i32;
                if mets[t.m].own < 0 { mets[t.m].own = ty as! i32; mets[t.m].tname = trs.len as! i32; }
            },
            T_CLASS => { let c = u30(r); if c * 2 >= a.nty { abc_ok = false; return; } t.m = (a.ty0 + c * 2) as! i32; t.ty = -1; t.val = hole(); },
            _ => { abc_ok = false; return; },
        }
        if k & 0x40 != 0 { let c = u30(r); t.meta = tr_metas.len as! i32; if c > r.end - r.p { abc_ok = false; return; } t.nmeta = c as! i32; for z in c { let k = u30(r); if k >= a.nmd { abc_ok = false; return; } tr_metas.push((a.md0 + k) as! i32); } }
        trs.push(t);
        tmap_put(trs.len - 1);
    }
    tys[ty].ntr = (trs.len - tys[ty].tr0) as! i32;
}
// playerglobal marks what newer versions added with a character from the
// private use area at the end of the namespace.
fn strip_mark(s: i64, out_: i32&) -> i32 {
    let b = txt(s);
    if b.len >= 3 && b[b.len - 3] >= 0xEE && b[b.len - 3] <= 0xEF {
        let c, k = decode_utf8(b[b.len - 3..]);
        if c >= 0xE000 && c <= 0xF8FF { out_ = (c - 0xE000) as! i32; return at(b[..b.len - 3]); }
    }
    s as! i32
}
// What a movie of an older version must not see lives in a namespace of its own;
// the library itself, which does not mark its references, sees both.
struct Hid { name: i32, ns: i32, hid: i32 }
var hids: Hid[>..];
var api_limit = 740;
fn visible(mark: i64) -> bool { if mark < 661 { return true; } let v = mark - 660; let air = !(v == 2 || v == 5 || v == 7 || v == 10 || v >= 12 && v % 2 == 0); !air && mark <= api_limit }
fn hidden_uri(u: i64) -> i32 { var b: u8[>..] = []; b.append(txt(u)); push_utf8(b, 0xE2FF); at(b) }
fn is_hidden(ns: i64) -> bool { let b = txt(nst[ns].uri); b.len >= 3 && b[b.len - 3] == 0xEE && b[b.len - 2] == 0x8B && b[b.len - 1] == 0xBF }
fn see_hidden(from: i64) {                     // adds the hidden twin to the library's references
    if hids.len == 0 { return; }
    for i in from..mns.len {
        let q = mns[i];
        if q.rtns { continue; }
        if q.name < 0 {                        // a name made while running
            if !in_set(NS_PUB, q.ns, q.s0, q.sn) { continue; }
            let hid = intern_ns(N_PUBLIC, hidden_uri(a_empty));
            let s0 = asets.len;
            if q.ns >= 0 { asets.push(q.ns); } else { for k in q.sn { let z = asets[q.s0 + k]; asets.push(z); } }
            asets.push(hid as! i32);
            mns[i].ns = -1; mns[i].s0 = s0 as! i32; mns[i].sn = (asets.len - s0) as! i32;
            continue;
        }
        for h in hids {
            if h.name != q.name || !in_set(h.ns, q.ns, q.s0, q.sn) { continue; }
            let s0 = asets.len;
            if q.ns >= 0 { asets.push(q.ns); } else { for k in q.sn { let z = asets[q.s0 + k]; asets.push(z); } }
            asets.push(h.hid);
            mns[i].ns = -1; mns[i].s0 = s0 as! i32; mns[i].sn = (asets.len - s0) as! i32;
            break;
        }
    }
}
var a_star = 0;

// Reads the file at D[p..end]; returns its index, or -1 if it is not one.
fn load_abc(p: i64, end: i64, dom: i64, movie: i64, builtin: bool) -> i64 {
    abc_ok = true;
    var r = rd(p, end);
    let minor = u16r(r); let major = u16r(r);
    if major != 46 && major != 47 { return -1; }
    if mns.len == 0 {
        a_star = at("*");
        nst.push(Ns { N_ANY, 0, -1 });
        intern_ns(N_PUBLIC, 0);
        mns.push(MN { name: -1, ns: 0, base: -1, ty: -1, .. });
    }
    let ai = abs_.len;
    var a = Ab { i0: a_int.len, u0: a_uint.len, d0: a_dbl.len, s0: a_str.len, n0: a_nsid.len, st0: a_set.len, mn0: mns.len, me0: mets.len, md0: metas.len, ty0: tys.len, sc0: scrs.len, dom: dom as! i32, movie: movie as! i32, builtin: builtin, .. };
    a_int.push(0); a_uint.push(0); a_dbl.push(NAN); a_str.push(0); a_nsid.push(0); a_set.push(Two { 0, 0 });
    a.ni = max(1, u30(r)); for i in 1..a.ni { a_int.push(u30(r) as! i32); if r.p >= end { return -1; } }
    a.nu = max(1, u30(r)); for i in 1..a.nu { a_uint.push(u30(r)); if r.p >= end { return -1; } }
    a.nd = max(1, u30(r)); for i in 1..a.nd { a_dbl.push(f64r(r)); if r.p >= end { return -1; } }
    a.ns = max(1, u30(r));
    for i in 1..a.ns { let n = u30(r); if r.p + n > end { return -1; } a_str.push(at(D[r.p..r.p + n])); r.p += n; }
    a.nn = max(1, u30(r));
    for i in 1..a.nn {
        if r.p >= end { return -1; }
        let k = u8r(r); let s = u30(r);
        var uri: i32 = if s < a.ns { a_str[a.s0 + s] } else { 0 };
        if builtin { var mark: i32 = 0; uri = strip_mark(uri, mark); if k != 5 && !visible(mark) { uri = hidden_uri(uri); } }
        let kind = match k { 8, 0x16 => N_PUBLIC, 0x17 => N_INTERNAL, 0x18 => N_PROTECTED, 0x19 => N_EXPLICIT, 0x1A => N_STATIC, _ => N_PRIVATE };
        a_nsid.push(if k == 8 && s == 0 { 0 } else { intern_ns(kind, uri) });
    }
    a.nst = max(1, u30(r));
    for i in 1..a.nst {
        let n = u30(r);
        if r.p + n > end { return -1; }
        a_set.push(Two { asets.len as! i32, n as! i32 });
        for j in n { let q = u30(r); asets.push(if q < a.nn { a_nsid[a.n0 + q] } else { 0 }); }
    }
    a.nmn = max(1, u30(r));
    mns.push(MN { name: -1, ns: 0, base: -1, ty: -1, .. });
    for i in 1..a.nmn {
        if r.p >= end { return -1; }
        let k = u8r(r);
        var q = MN { name: -1, ns: 0, base: -1, ty: -1, .. };
        match k {
            7, 13 => { let n = u30(r); q.ns = if n < a.nn { a_nsid[a.n0 + n] } else { 0 }; q.name = pstr(a, u30(r)); q.attr = k == 13; },
            15, 16 => { q.name = pstr(a, u30(r)); q.rtns = true; q.attr = k == 16; },
            17, 18 => { q.rt = true; q.rtns = true; q.attr = k == 18; },
            9, 14 => { q.name = pstr(a, u30(r)); let s = u30(r); if s < a.nst { let z = a_set[a.st0 + s]; q.ns = -1; q.s0 = z.a; q.sn = z.b; } q.attr = k == 14; },
            27, 28 => { q.rt = true; let s = u30(r); if s < a.nst { let z = a_set[a.st0 + s]; q.ns = -1; q.s0 = z.a; q.sn = z.b; } q.attr = k == 28; },
            29 => {
                q.base = mnx(a, u30(r)); if q.base == 0 { return -1; }
                let n = u30(r);
                q.par = mpars.len as! i32; q.npar = n as! i32;
                for j in min(n, 16) { let t = u30(r); mpars.push(mnx(a, t)); }
            },
            _ => { return -1; },
        }
        q.pub = in_set(NS_PUB, q.ns, q.s0, q.sn);
        if q.sn == 1 && q.ns < 0 { q.ns = asets[q.s0]; }
        if builtin && q.ns > 0 && q.name >= 0 && is_hidden(q.ns) { let u = txt(nst[q.ns].uri); let n = intern_ns(nst[q.ns].kind, at(u[..u.len - 3])); hids.push(Hid { q.name, n, q.ns }); }
        mns.push(q);
    }
    if !abc_ok { return -1; }
    for i in a.mn0..mns.len {                  // Vector types nest, but not in a circle
        let q = mns[i];
        if q.base < 0 { continue; }
        if mns[q.base].base >= 0 { return -1; }
        for j in min(q.npar, 16) { let t = mpars[q.par + j]; if t >= i && mns[t].base >= 0 { return -1; } }
    }
    if builtin { see_hidden(a.mn0); }
    abs_.push(a);
    let nm = u30(r);
    a.nme = nm;
    for i in nm {
        if r.p >= end { return -1; }
        var m = Me { abc: ai as! i32, idx: i as! i32, p: -1, act: -1, nat: -1, code: -1, own: -1, tname: -1, .. };
        m.npar = u30(r) as! i32;
        let ret = u30(r);
        m.ret = mnx(a, ret);
        m.par = mpar.len as! i32;
        if m.npar > 100000 { return -1; }
        m.open = true;
        for j in m.npar { let t = u30(r); if t > 0 { m.open = false; } mpar.push(Par { mnx(a, t), -1 }); if r.p >= end { return -1; } }
        m.name = pstr(a, u30(r));
        m.flags = u8r(r) as! i32;
        if m.flags & 8 != 0 { m.nopt = u30(r) as! i32; m.opt = mopt.len as! i32; m.open = false; for j in m.nopt { let v = u30(r); let k = u8r(r); mopt.push(const_val(a, v, k)); if r.p >= end { return -1; } } }
        if m.flags & 128 != 0 { for j in m.npar { mpar[m.par + j].name = pstr(a, u30(r)); } }
        mets.push(m);
    }
    if !abc_ok { return -1; }
    a.nmd = u30(r);
    for i in a.nmd {
        if r.p >= end { return -1; }
        let nmx = pstr(a, u30(r));
        let n = u30(r);
        if n > end - r.p { return -1; }
        let k0 = meta_kv.len;
        let start = r.p;
        for j in n { meta_kv.push(pstr(a, u30(r))); meta_kv.push(-1); if r.p > end { return -1; } }
        for j in n { meta_kv[k0 + j * 2 + 1] = pstr(a, u30(r)); }
        metas.push(MetaI { nmx, k0 as! i32, n as! i32 });
    }
    abs_[ai] = a;
    let nc = u30(r);
    if nc > end - r.p { return -1; }
    a.nty = nc * 2;
    abs_[ai] = a;
    for i in nc { for s in 2 { let t = new_ty(ai, 0, NS_PUB); tys[t].dom = dom as! i32; } }
    for i in nc {
        let t = a.ty0 + i * 2;
        let mi = u30(r);
        if mi >= a.nmn || r.p >= end { return -1; }
        let q = mns[a.mn0 + mi];
        tys[t].name = q.name; tys[t].ns = if q.ns >= 0 { q.ns } else { NS_PUB };
        tys[t].pair = (t + 1) as! i32;
        tys[t + 1].name = q.name; tys[t + 1].ns = tys[t].ns; tys[t + 1].pair = t as! i32; tys[t + 1].is_static = true;
        let s = u30(r);
        tys[t].supmn = if s > 0 { mnx(a, s) } else { -1 };
        tys[t].flags = u8r(r) as! i32;
        if tys[t].flags & TF_PROT != 0 { let n = u30(r); tys[t].prot = if n < a.nn { a_nsid[a.n0 + n] } else { -1 }; }
        let ni = u30(r);
        if ni > end - r.p { return -1; }
        tys[t].if0 = iface_mn.len as! i32; tys[t].nif = ni as! i32;
        for j in ni { iface_mn.push(mnx(a, u30(r))); }
        let im = u30(r);
        if im >= a.nme { return -1; }
        tys[t].init = (a.me0 + im) as! i32;
        mets[tys[t].init].own = t as! i32;
        traits_r(r, ai, t);
        if !abc_ok { return -1; }
    }
    for i in nc {
        let t = a.ty0 + i * 2 + 1;
        let im = u30(r);
        if im >= a.nme { return -1; }
        tys[t].init = (a.me0 + im) as! i32;
        mets[tys[t].init].own = t as! i32; mets[tys[t].init].cinit = true;
        traits_r(r, ai, t);
        if !abc_ok { return -1; }
    }
    a.nsc = u30(r);
    let glob = at("global");
    for i in a.nsc {
        if r.p >= end { return -1; }
        let im = u30(r);
        if im >= a.nme { return -1; }
        let t = new_ty(ai, glob, NS_PUB);
        tys[t].dom = dom as! i32;
        scrs.push(Scr { t as! i32, (a.me0 + im) as! i32, 0, -1, ai as! i32, dom as! i32 });
        traits_r(r, ai, t);
        if !abc_ok { return -1; }
        for k in tys[t].ntr { let q = tys[t].tr0 + k; add_def(dom, trs[q].name, trs[q].ns, scrs.len - 1, q); }
    }
    abs_[ai] = a;
    let nb = u30(r);
    for i in nb {
        if r.p >= end { return -1; }
        let mi = u30(r);
        if mi >= a.nme { return -1; }
        let m = a.me0 + mi;
        mets[m].stk = u30(r) as! i32; mets[m].nloc = u30(r) as! i32;
        let isd = u30(r);
        mets[m].nscope = (u30(r) - isd) as! i32;
        let n = u30(r);
        if n > end - r.p { return -1; }
        mets[m].p = r.p; mets[m].end = r.p + n;
        r.p += n;
        let ne = u30(r);
        if ne > end - r.p + 1 { return -1; }
        mets[m].exc = excs.len as! i32; mets[m].nexc = ne as! i32;
        for j in ne {
            let f = u30(r); let to = u30(r); let tg = u30(r); let ty = u30(r); let nx = u30(r);
            excs.push(Exc { f as! i32, to as! i32, tg as! i32, mnx(a, ty), if nx > 0 { mnx(a, nx) } else { -1 }, -1 });
        }
        if !abc_ok { return -1; }
        let t = new_ty(ai, mets[m].name, NS_PUB);
        tys[t].dom = dom as! i32;
        traits_r(r, ai, t);
        if !abc_ok { return -1; }
        mets[m].act = t as! i32;
    }
    ai
}
var iface_mn: i32[>..];
fn abc_of(t: i64) -> i64 { tys[t].abc }
