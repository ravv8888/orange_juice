// AVM2: turning a method's bytes into instructions, checking them, and running
// them.
import std;
import math;
import swf;
import strings;
import vm;
import abc;
import avm2;

// k and v are the instruction's memory: the type it met last, and the trait found.
struct Ins { op: u8, a: i32, b: i32, k: i32, v: i32, at_: i32 }
var code2: Ins[>..];
var jumps: i32[>..];                           // targets of lookupswitch, the default first
let X_CONST = 0xF8; let X_END = 0xFB;
var konst: V[>..];

// Operands: 0 none, 1 u30, 2 u8, 3 name, 4 string, 5 jump, 6 int, 7 uint, 8 double, 9 namespace, 10 two u30, 11 name and u30, 12 switch, 13 debug, 14 i8
fn operands(op: i64) -> i64 {
    match op {
        4, 5, 0x59, 0x5D, 0x5E, 0x5F, 0x60, 0x61, 0x66, 0x68, 0x6A, 0x80, 0x86, 0xB2 => 3,
        6, 0x2C, 0xF1 => 4,
        8, 0x25, 0x40, 0x41, 0x42, 0x49, 0x53, 0x55, 0x56, 0x58, 0x5A, 0x62, 0x63, 0x67, 0x6C, 0x6D, 0x6E, 0x6F, 0x92, 0x94, 0xC2, 0xC3, 0xF0, 0xF2 => 1,
        0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A => 5,
        0x1B => 12, 0x24 => 14, 0x2D => 6, 0x2E => 7, 0x2F => 8, 0x31 => 9, 0x32, 0x43, 0x44 => 10,
        0x45, 0x46, 0x4A, 0x4C, 0x4E, 0x4F => 11, 0x65 => 2, 0xEF => 13,
        1, 2, 3, 7, 9, 0x1C, 0x1D, 0x1E, 0x1F, 0x20, 0x21, 0x23, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x30, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x47, 0x48, 0x50, 0x51, 0x52, 0x57, 0x64, 0x70, 0x71, 0x72, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x81, 0x82, 0x83, 0x84, 0x85, 0x87, 0x88, 0x89, 0x90, 0x91, 0x93,
        0x95, 0x96, 0x97, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xAB, 0xAC, 0xAD, 0xAE, 0xAF, 0xB0, 0xB1, 0xB3, 0xB4, 0xC0, 0xC1, 0xC4, 0xC5, 0xC6, 0xC7, 0xD0, 0xD1, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xF3 => 0,
        _ => -1,
    }
}
fn rt_parts(mn: i64) -> i64 { (if mns[mn].rt { 1 } else { 0 }) + (if mns[mn].rtns { 1 } else { 0 }) }
// How many operands an instruction takes and leaves.
fn effect(i: Ins) -> i64, i64 {
    let op = i.op;
    match op {
        3, 0x29, 0x48, 0x11, 0x12, 0x1B, 0x63, 0xD4, 0xD5, 0xD6, 0xD7, 0x6F, 7 => { return 1, 0; },
        0x0C, 0x0D, 0x0E, 0x0F, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A => { return 2, 0; },
        0x1C, 0x30 => { return 1, 0; },
        0x1E, 0x1F, 0x23, 0x2B => { return 2, if op == 0x2B { 2 } else { 1 }; },
        0x20, 0x21, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2C, 0x2D, 0x2E, 0x2F, 0x31, 0x32, 0x40, 0x57, 0x5A, 0x62, 0x64, 0x65, 0x67, 0x6E, 0xD0, 0xD1, 0xD2, 0xD3, X_CONST => { return 0, 1; },
        0x2A => { return 1, 2; },
        0x35, 0x36, 0x37, 0x38, 0x39, 0x50, 0x51, 0x52, 0x58, 0x6C, 0x70, 0x71, 0x72, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x80, 0x81, 0x82, 0x83, 0x84, 0x85, 0x86, 0x88, 0x89, 0x8A, 0x8B, 0x8C, 0x8D, 0x8E, 0x8F, 0x90, 0x91, 0x93, 0x95, 0x96, 0x97, 0xB2, 0xC0, 0xC1, 0xC4, 0xF3 => { return 1, 1; },
        0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x6D => { return 2, 0; },
        0x87, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xAB, 0xAC, 0xAD, 0xAE, 0xAF, 0xB0, 0xB1, 0xB3, 0xB4, 0xC5, 0xC6, 0xC7 => { return 2, 1; },
        0x41 => { return i.a + 2, 1; }, 0x42 => { return i.a + 1, 1; }, 0x43, 0x44 => { return i.b + 1, 1; },
        0x49 => { return i.a + 1, 0; }, 0x53 => { return i.a + 1, 1; }, 0x55 => { return i.a * 2, 1; }, 0x56 => { return i.a, 1; },
        4, 0x59, 0x66, 0x6A => { return rt_parts(i.a) + 1, 1; },
        5, 0x61, 0x68 => { return rt_parts(i.a) + 2, 0; },
        0x5D, 0x5E, 0x5F, 0x60 => { return rt_parts(i.a), 1; },
        0x45, 0x46, 0x4A, 0x4C => { return rt_parts(i.a) + i.b + 1, 1; },
        0x4E, 0x4F => { return rt_parts(i.a) + i.b + 1, 0; },
        _ => { return 0, 0; },
    }
}
fn bad_code(m: i64, code: i64, a: const u8[:], b: const u8[:]) -> bool { mets[m].code = -2; if show_warnings { var s: u8[>..] = []; put_method(s, m); warn(str("bad code in ", s, " error ", code)); } err(ER_VERIFY, code, a, b, ""); false }

recursive fn decode2(m: i64) -> bool {
    let q = mets[m];
    let a = abs_[q.abc];
    let n = q.end - q.p;
    if n <= 0 { return bad_code(m, 1043, "0", ""); }
    let base = code2.len;
    var where: i32[>..] = [];                  // byte -> instruction
    where.resize(n + 1, -1);
    var r = rd(q.p, q.end);
    let nl = max(q.nloc, q.npar + 1 + (if q.flags & (M_ARGS | M_REST) != 0 { 1 } else { 0 })) as i64;
    // Only what can be reached is read, so that junk between blocks does no harm.
    var todo: i32[>..<] = [];
    for i in q.nexc { let e = excs[q.exc + i]; if e.target >= 0 && e.target < n { todo.push(e.target); } }
    todo.push(0);                              // taken first, so that the entry is instruction 0
    while todo.len > 0 {
        var p = todo.pop() as i64;
        loop {
            if p < 0 || p >= n { code2.resize(base); return bad_code(m, if p == n { 1020 } else { 1021 }, "", ""); }
            if where[p] >= 0 { break; }
            r.p = q.p + p;
            let op = u8r(r);
            var i = Ins { op: op as! u8, k: -1, v: -1, at_: p as! i32, .. };
            var stop = false;
            match operands(op) {
                0 => {},
                1 => { i.a = u30(r) as! i32; },
                2, 14 => { i.a = if operands(op) == 14 { (u8r(r) as! i8) as i32 } else { u8r(r) as! i32 }; },
                3, 11 => {
                    let k = u30(r);
                    if k >= a.nmn || k == 0 && op != 0x80 && op != 0x86 { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.nmn as f64); return bad_code(m, 1032, txt(s), txt(t)); }
                    i.a = if k == 0 { 0 } else { (a.mn0 + k) as! i32 };
                    if operands(op) == 11 { i.b = u30(r) as! i32; }
                },
                4 => { let k = u30(r); if k >= a.ns || k == 0 && op == 0x2C { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.ns as f64); return bad_code(m, 1032, txt(s), txt(t)); } i.a = pstr(a, k); },
                5 => { let d = s24(r); i.a = (r.p - q.p + d) as! i32; todo.push(i.a); stop = op == 0x10; },
                6 => { let k = u30(r); if k >= a.ni || k == 0 { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.ni as f64); return bad_code(m, 1032, txt(s), txt(t)); } konst.push(ival(a_int[a.i0 + k])); i.op = X_CONST; i.a = (konst.len - 1) as! i32; },
                7 => { let k = u30(r); if k >= a.nu || k == 0 { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.nu as f64); return bad_code(m, 1032, txt(s), txt(t)); } konst.push(uval(a_uint[a.u0 + k])); i.op = X_CONST; i.a = (konst.len - 1) as! i32; },
                8 => { let k = u30(r); if k >= a.nd || k == 0 { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.nd as f64); return bad_code(m, 1032, txt(s), txt(t)); } konst.push(num(a_dbl[a.d0 + k])); i.op = X_CONST; i.a = (konst.len - 1) as! i32; },
                9 => { let k = u30(r); if k >= a.nn { code2.resize(base); let s = num_s(k as f64); let t = num_s(a.nn as f64); return bad_code(m, 1032, txt(s), txt(t)); } i.a = a_nsid[a.n0 + k]; },
                10 => { i.a = u30(r) as! i32; i.b = u30(r) as! i32; },
                12 => {
                    let d = s24(r); let c = u30(r);
                    if c > n { code2.resize(base); return bad_code(m, 1021, "", ""); }
                    i.k = jumps.len as! i32; i.b = (c + 1) as! i32;
                    jumps.push((p + d) as! i32);
                    for j in c + 1 { jumps.push((p + s24(r)) as! i32); }
                    for j in c + 2 { todo.push(jumps[i.k + j]); }
                    stop = true;
                },
                13 => { u8r(r); u30(r); u8r(r); u30(r); i.op = 2; },
                _ => { code2.resize(base); var s: u8[>..] = []; put_method(s, m); let o = num_s(op as f64); return bad_code(m, 1011, s, txt(o)); },
            }
            if op == 0x25 { i.a = (i.a as! i16) as i32; }
            if op == 0x24 || op == 0x25 { konst.push(ival(i.a)); i.op = X_CONST; i.a = (konst.len - 1) as! i32; }
            if op == 0x2C { konst.push(st(i.a)); i.op = X_CONST; i.a = (konst.len - 1) as! i32; }
            if op >= 0xD0 && op <= 0xD3 { i.op = 0x62; i.a = (op - 0xD0) as! i32; }
            if op >= 0xD4 && op <= 0xD7 { i.op = 0x63; i.a = (op - 0xD4) as! i32; }
            match i.op {
                0x62, 0x63, 8, 0x92, 0x94, 0xC2, 0xC3 => { if i.a < 0 || i.a >= nl { code2.resize(base); let s = num_s(i.a as f64); return bad_code(m, 1025, txt(s), ""); } },
                0x32 => { if i.a < 0 || i.a >= nl || i.b < 0 || i.b >= nl { code2.resize(base); let s = num_s(i.a as f64); return bad_code(m, 1025, txt(s), ""); } },
                0x40 => { if i.a < 0 || i.a >= a.nme { code2.resize(base); let s = num_s(i.a as f64); let t = num_s(a.nme as f64); return bad_code(m, 1027, txt(s), txt(t)); } i.a += a.me0 as! i32; },
                0x58 => { if i.a < 0 || i.a >= a.nty / 2 { code2.resize(base); let s = num_s(i.a as f64); let t = num_s((a.nty / 2) as f64); return bad_code(m, 1060, txt(s), txt(t)); } i.a = (a.ty0 + i.a * 2) as! i32; },
                0x5A => { if i.a < 0 || i.a >= q.nexc { code2.resize(base); return bad_code(m, 1054, "", ""); } i.a += q.exc; },
                0x41, 0x42, 0x49, 0x53, 0x55, 0x56 => { if i.a < 0 || i.a > 100000 { code2.resize(base); return bad_code(m, 1024, "", ""); } },
                0x43, 0x44, 0x45, 0x46, 0x4A, 0x4C, 0x4E, 0x4F => { if i.b < 0 || i.b > 100000 { code2.resize(base); return bad_code(m, 1024, "", ""); } },
                _ => {},
            }
            where[p] = (code2.len - base) as! i32;
            code2.push(i);
            if stop || op == 0x47 || op == 0x48 || op == 3 { break; }
            p = r.p - q.p;
            // Flow into code that was read already needs a jump to it.
            if p < n && p >= 0 && where[p] >= 0 { code2.push(Ins { op: 0x10, a: p as! i32, k: -1, v: -1, at_: p as! i32, .. }); break; }
        }
    }
    let cn = code2.len - base;
    for k in cn {
        let i .= code2[base + k];
        if i.op >= 0x0C && i.op <= 0x1A { i.a = where[i.a]; }
        if i.op == 0x1B { for j in i.b + 1 { jumps[i.k + j] = where[jumps[i.k + j]]; } }
    }
    // Exceptions refer to byte offsets; the instructions keep theirs in at_.
    for j in q.nexc { let e .= excs[q.exc + j]; if e.target >= 0 && e.target < n { e.target = where[e.target]; } }
    // Operand and scope depth at every instruction.
    var dep: i32[>..] = []; dep.resize(cn, -1);
    var sco: i32[>..] = []; sco.resize(cn, -1);
    var work2: i32[>..<] = [];
    work2.push(0); dep[0] = 0; sco[0] = 0;
    for j in q.nexc { let e = excs[q.exc + j]; if e.target >= 0 && dep[e.target] < 0 { dep[e.target] = 1; sco[e.target] = 0; work2.push(e.target); } }
    var top = 1;
    while work2.len > 0 {
        var k = work2.pop() as i64;
        loop {
            let i = code2[base + k];
            let need, gives = effect(i);
            if dep[k] < need { code2.resize(base); return bad_code(m, 1024, "", ""); }
            let d = dep[k] - need + gives;
            var s = sco[k] as i64;
            if i.op == 0x1C || i.op == 0x30 { s++; if s > q.nscope { code2.resize(base); return bad_code(m, 1017, "", ""); } }
            if i.op == 0x1D { s--; if s < 0 { code2.resize(base); return bad_code(m, 1018, "", ""); } }
            if i.op == 0x65 && i.a >= sco[k] { code2.resize(base); let z = num_s(i.a as f64); return bad_code(m, 1019, txt(z), ""); }
            if (i.op == 0x5D || i.op == 0x5E || i.op == 0x60) && sco[k] == 0 && q.own >= 0 && scr_ty(q.own) && tys[q.own].init == m { code2.resize(base); return bad_code(m, 1013, "", ""); }
            top = max(top, d);
            if d > q.stk { code2.resize(base); return bad_code(m, 1023, "", ""); }
            var next = k + 1;
            var stop = i.op == 0x47 || i.op == 0x48 || i.op == 3;
            if i.op >= 0x0C && i.op <= 0x1A {
                if dep[i.a] < 0 { dep[i.a] = d as! i32; sco[i.a] = s as! i32; work2.push(i.a); }
                else if dep[i.a] != d { code2.resize(base); let x = num_s(dep[i.a] as f64); let y = num_s(d as f64); return bad_code(m, 1030, txt(x), txt(y)); }
                else if sco[i.a] != s { code2.resize(base); let x = num_s(sco[i.a] as f64); let y = num_s(s as f64); return bad_code(m, 1031, txt(x), txt(y)); }
                stop = i.op == 0x10;
            }
            if i.op == 0x1B {
                for j in i.b + 1 { let t = jumps[i.k + j]; if dep[t] < 0 { dep[t] = d as! i32; sco[t] = s as! i32; work2.push(t); } else if dep[t] != d { code2.resize(base); let x = num_s(dep[t] as f64); let y = num_s(d as f64); return bad_code(m, 1030, txt(x), txt(y)); } }
                stop = true;
            }
            if stop { break; }
            if next >= cn { code2.resize(base); return bad_code(m, 1020, "", ""); }
            if dep[next] >= 0 {
                if dep[next] != d { code2.resize(base); let x = num_s(dep[next] as f64); let y = num_s(d as f64); return bad_code(m, 1030, txt(x), txt(y)); }
                if sco[next] != s { code2.resize(base); let x = num_s(sco[next] as f64); let y = num_s(s as f64); return bad_code(m, 1031, txt(x), txt(y)); }
                break;
            }
            dep[next] = d as! i32; sco[next] = s as! i32;
            k = next;
        }
    }
    mets[m].stk = (top + 1) as! i32;
    mets[m].nloc = nl as! i32;
    mets[m].code = base as! i32;
    mets[m].ncode = cn as! i32;
    true
}

// ---- helpers of the loop ---------------------------------------------------------------------------------

// Completes a name with what lies on the stack; returns the new top.
recursive fn rt_name(q: Q&, mn: i64, s0: i64) -> i64 {
    var s = s0;
    let m = mns[mn];
    if m.rt {
        let v = R[s];
        s--;
        q.kv = v;
        if v.t == OBJ && obs[v.i].kind == O_QNAME {
            q.name = obs[v.i].b;
            if !m.rtns { q.one = obs[v.i].a; if q.one < 0 { q.one = 0; } q.pub = q.one == NS_PUB || q.one == 0; if obs[v.i].c == 1 { q.attr = true; } }
        } else if v.t == INT { q.name = if v.i >= 0 && v.i < 1024 { small_at(v.i) } else { at_num(v.i) }; }
        else if v.t == STR { q.name = atom(v.i); }
        else { let t = to_s2(v); q.name = atom(t); }
    }
    if m.rtns {
        let v = R[s];
        s--;
        if v.t == OBJ && obs[v.i].kind == O_NS { q.one = obs[v.i].a; }
        else { let k = to_s2(v); if !thrown { let a = ty_text(vty(v), "::"); err0(ER_TYPE, 1034); } q.one = NS_PUB; }
        q.pub = q.one == NS_PUB;
    }
    s
}
// Looks a name up along the scopes: HOLE if nothing has it.
recursive fn find_scope(q: Q&, sc0: i64, outer: i64, dom: i64, by_def: bool&) -> V {
    var i = ss.len - 1;
    let low = if outer < 0 { sc0 + 1 } else { sc0 };
    while i >= low {
        let v = ss[i].v;
        if ent_of(vty(v), q).kind != EK_NONE { return v; }
        if ss[i].with && has_own(v, q) { return v; }
        i--;
    }
    var s = outer;
    while s >= 0 && scs[s].up >= 0 {
        let v = scs[s].v;
        if ent_of(vty(v), q).kind != EK_NONE { return v; }
        if scs[s].with && has_own(v, q) { return v; }
        s = scs[s].up;
    }
    if q.attr { return hole(); }
    let d = if q.name >= 0 { find_def(dom, q.name, q.one, q.s0, q.sn) } else { -1 };
    if d >= 0 { by_def = true; let g = script_obj(defs2[d].scr); return if thrown { un() } else { otag(g) }; }
    // Last, what the global object holds itself.
    let g = if outer >= 0 { scope_global(outer) } else if ss.len > sc0 { ss[sc0].v } else { hole() };
    if g.t == OBJ && has_in(g, q) { return g; }
    hole()
}
fn capture(sc0: i64, outer: i64) -> i64 {      // the scopes of a frame as a chain that lasts
    var up = outer;
    for i in sc0..ss.len {
        if ss[i].node < 0 { ss[i].node = new_sc(up, ss[i].v, ss[i].with); }
        up = ss[i].node;
    }
    up
}
fn catch_type(e: i64, dom: i64) -> i64 {
    if excs[e].ity >= 0 { return excs[e].ity; }
    let t = new_ty(0, 0, NS_PUB);
    tys[t].dom = dom as! i32; tys[t].flags = TF_SEALED;
    if excs[e].name >= 0 {
        let q = mns[excs[e].name];
        trs.push(Tr { name: q.name, ns: if q.ns >= 0 { q.ns } else { NS_PUB }, kind: 0, fl: 0, slot: 1, m: -1, ty: excs[e].ty, val: hole(), own: t as! i32, next: -1, meta: 0, nmeta: 0 });
        tys[t].tr0 = (trs.len - 1) as! i32; tys[t].ntr = 1;
        tmap_put(trs.len - 1);
    }
    link_ty(t);
    excs[e].ity = t as! i32;
    t
}
fn mem_of(dom: i64) -> i64 { var d = dom; while d >= 0 { if doms[d].mem >= 0 { return obs[doms[d].mem].a; } d = doms[d].parent; } -1 }
recursive fn mem_at(dom: i64, addr: i64, n: i64) -> i64 {     // the place in bh, or -1 with an error under way
    let b = mem_of(dom);
    if b < 0 || addr < 0 || addr + n > bas[b].len { err0(ER_RANGE, 1506); return -1; }
    bas[b].off + addr
}
fn mem_u32(p: i64) -> i64 { bh[p] as i64 | (bh[p + 1] as i64) << 8 | (bh[p + 2] as i64) << 16 | (bh[p + 3] as i64) << 24 }
extern fn gander_f32(x: u32) -> f64;
extern fn gander_bits(x: f64) -> u64;
extern fn gander_f32_bits(x: f64) -> u32;
fn put_le(p: i64, v: i64, n: i64) { for i in n { bh[p + i] = (v >> (i * 8) & 255) as! u8; } }
recursive fn negate2(v: V) -> V { let n = to_n2(v); num(-n) }
fn small(x: i64) -> V { V { 6, x as! i32, 0.0 } }
recursive fn arith(op: i64, a: V, b: V) -> V {
    let x = to_n2(a); if thrown { return un(); }
    let y = to_n2(b); if thrown { return un(); }
    num(match op { 0xA1 => x - y, 0xA2 => x * y, 0xA3 => x / y, _ => if is_inf(y) && is_finite(x) { x } else { fmod(x, y) } })
}
extern fn fmod(x: f64, y: f64) -> f64;
recursive fn bits2(op: i64, a: V, b: V) -> V {
    let x = to_i2(a); if thrown { return un(); }
    let y = to_i2(b); if thrown { return un(); }
    match op {
        0xA5 => ival((x << (y & 31)) as! i32), 0xA6 => ival(x >> (y & 31)), 0xA7 => uval((x & 0xFFFFFFFF) >> (y & 31)),
        0xA8 => ival(x & y), 0xA9 => ival(x | y), 0xAA => ival(x ^ y), 0xC5 => ival((x + y) as! i32), 0xC6 => ival((x - y) as! i32), _ => ival((x * y) as! i32),
    }
}
recursive fn new_object(b: i64, n: i64) -> V {
    let o = new_plain();
    // Pairs are taken from the top, so the last of two equal names loses.
    var i = n - 1;
    while i >= 0 { let k = to_s2(R[b + i * 2]); if thrown { return un(); } dset(o, atom(k), R[b + i * 2 + 1]); i--; }
    otag(o)
}
fn new_array2(b: i64, n: i64) -> V { let a = new_arr(); al_resize(obs[a].a, n, hole()); let q = als[obs[a].a]; for i in n { sv[q.off + i] = R[b + i]; } obs[a].n = n as f64; otag(a) }
recursive fn has_next2(ro: i64, ri: i64) -> bool {
    var i = to_i2(R[ri]);
    if i < 0 { return false; }
    let v = R[ro];
    var res = v;
    var o = -1;
    if v.t <= NUL { i = 0; }
    else {
        let p = if v.t == OBJ { v.i as i64 } else { proto_of(v) };
        i = next_enum(p, i);
        o = obs[p].proto;
        if thrown { return false; }
    }
    while o >= 0 && i == 0 { i = next_enum(o, 0); res = otag(o); o = obs[o].proto; }
    if i == 0 { res = nul(); }
    R[ri] = small(i);
    R[ro] = res;
    i != 0
}
recursive fn construct_q(v: V, q: Q&, b: i64, n: i64) -> V {
    if v.t <= NUL { return err_null(v, q); }
    let e = ent_of(vty(v), q);
    if e.kind == EK_METHOD { var a: u8[>..] = []; put_method(a, e.m); return err(ER_TYPE, 1064, a, "", ""); }
    let f = get_q(v, q);
    if thrown { return un(); }
    if e.kind != EK_NONE && !(f.t == OBJ && (obs[f.i].kind == O_CLASS || obs[f.i].kind == O_FUNC)) && swf_ver < 11 { return err(ER_TYPE, 1115, "value", "", ""); }
    construct2(f, b, n)
}
recursive fn slot_index(v: V, n: i64) -> i64 {
    if v.t != OBJ { err0(ER_TYPE, if v.t == UND { 1010 } else { 1009 }); return -1; }
    if n < 1 || n > obs[v.i].nsl { let a = num_s(n as f64); let b = num_s(obs[v.i].nsl as f64); let t = ty_text(obs[v.i].ty, "."); err(ER_VERIFY, 1026, txt(a), txt(b), t); return -1; }
    obs[v.i].slots + n - 1
}
recursive fn slot_set2(v: V, n: i64, x: V) {
    let i = slot_index(v, n);
    if i < 0 { return; }
    let ty = obs[v.i].ty;
    let k = sltab[tys[ty].sl0 + n - 1];
    let c = if k >= 0 && trs[k].ty > 0 { coerce_mn(x, trs[k].ty, tys[trs[k].own].dom) } else { x };
    if !thrown { sv[obs[v.i].slots + n - 1] = c; }
}
recursive fn type_late(v: V) -> i64 { if v.t != OBJ || obs[v.i].kind != O_CLASS { if v.t == NUL && false { err0(ER_TYPE, 1009); } else { err0(ER_TYPE, 1041); } return T_NONE; } obs[v.i].a }

// ---- the loop --------------------------------------------------------------------------------------------------

// R[base] is `this`, then come the arguments; the rest of the frame is made here.
recursive fn run2(m: i64, outer: i64, base: i64) -> V {
    if mets[m].code < 0 {
        if mets[m].code == -2 { return err0(ER_VERIFY, 1024); }
        if !decode2(m) { return un(); }
    }
    let me = mets[m];
    let cb = me.code as i64;
    let dom = abs_[me.abc].dom as i64;
    let sb = base + me.nloc;
    R.resize(sb + me.stk + 1, un());
    let sc0 = ss.len;
    let old_dom = cur_dom;
    cur_dom = dom;
    let old_dxns = dxns;
    let fi = frs.len - 1;
    var s = sb - 1;                            // the top operand
    var ip = 0;
    var ret = un();
    loop {
        let cur = cb + ip;
        let op = code2[cur].op;
        let ia = code2[cur].a as i64;
        ip++;
        ops++;
        if ops & 0x3FF == 0 { check_limits(); if dead { break; } }
        match op {
            2, 9, 1, 0xF0, 0xF1, 0xF2 => { if op == 0xF0 { frs[fi].ip = ia as! i32; } continue; },
            0x62 => { s++; R[s] = R[base + ia]; continue; },
            0x63 => { R[base + ia] = R[s]; s--; continue; },
            X_CONST => { s++; R[s] = konst[ia]; continue; },
            0x20 => { s++; R[s] = nul(); continue; },
            0x21 => { s++; R[s] = un(); continue; },
            0x26 => { s++; R[s] = boo(true); continue; },
            0x27 => { s++; R[s] = boo(false); continue; },
            0x28 => { s++; R[s] = num(NAN); continue; },
            0x29 => { s--; continue; },
            0x2A => { R[s + 1] = R[s]; s++; continue; },
            0x2B => { let t = R[s]; R[s] = R[s - 1]; R[s - 1] = t; continue; },
            0x31 => { s++; R[s] = otag(new_ns(ia, un())); continue; },
            8 => { R[base + ia] = un(); continue; },
            // jumps
            0x10 => { ip = ia; continue; },
            0x11 => { let v = R[s]; s--; if (if v.t == BOO { v.i != 0 } else { to_b2(v) }) { ip = ia; } continue; },
            0x12 => { let v = R[s]; s--; if !(if v.t == BOO { v.i != 0 } else { to_b2(v) }) { ip = ia; } continue; },
            0x13, 0x14 => { let b = R[s]; let a = R[s - 1]; s -= 2; if eq2(a, b) == (op == 0x13) { ip = ia; } },
            0x19, 0x1A => { let b = R[s]; let a = R[s - 1]; s -= 2; if eq_strict2(a, b) == (op == 0x19) { ip = ia; } continue; },
            0x15, 0x0C => { let b = R[s]; let a = R[s - 1]; s -= 2; if a.t == INT && b.t == INT { if (a.i < b.i) == (op == 0x15) { ip = ia; } continue; } if (less2(a, b) == 1) == (op == 0x15) { ip = ia; } },
            0x17, 0x0E => { let b = R[s]; let a = R[s - 1]; s -= 2; if a.t == INT && b.t == INT { if (a.i > b.i) == (op == 0x17) { ip = ia; } continue; } if (less2(b, a) == 1) == (op == 0x17) { ip = ia; } },
            0x16, 0x0D => { let b = R[s]; let a = R[s - 1]; s -= 2; if a.t == INT && b.t == INT { if (a.i <= b.i) == (op == 0x16) { ip = ia; } continue; } if (less2(b, a) == 0) == (op == 0x16) { ip = ia; } },
            0x18, 0x0F => { let b = R[s]; let a = R[s - 1]; s -= 2; if a.t == INT && b.t == INT { if (a.i >= b.i) == (op == 0x18) { ip = ia; } continue; } if (less2(a, b) == 0) == (op == 0x18) { ip = ia; } },
            0x1B => { let i = to_i2(R[s]); s--; let n = code2[cur].b as i64; let k = code2[cur].k; ip = jumps[k + (if i >= 0 && i < n { i + 1 } else { 0 })]; continue; },
            0x47 => { break; },
            0x48 => { ret = R[s]; break; },
            3 => { thrown = true; tv = R[s]; },
            // scopes
            0x30, 0x1C => { let v = R[s]; s--; if v.t <= NUL { err0(ER_TYPE, if v.t == UND { 1010 } else { 1009 }); } else { ss.push(Sn { v, op == 0x1C, -1 }); continue; } },
            0x1D => { ss.pop_n(1); continue; },
            0x64 => { s++; R[s] = if outer >= 0 { scope_global(outer) } else { ss[sc0].v }; continue; },
            0x65 => { s++; R[s] = ss[sc0 + ia].v; continue; },
            0x67 => { s++; var k = outer; while k >= 0 && scs[k].depth > ia { k = scs[k].up; } if k < 0 { err0(ER_VERIFY, 1019); } else { R[s] = scs[k].v; continue; } },
            0x5D, 0x5E, 0x5F, 0x60 => {
                if code2[cur].k >= 0 { s++; let g = otag(code2[cur].k); if op == 0x60 { let e = ens[code2[cur].v]; if e.kind == EK_SLOT || e.kind == EK_CONST { R[s] = slot_get(g.i, e.slot); continue; } var q = q_of(ia); { let z_ = get_q(g, q); R[s] = z_; } } else { R[s] = g; continue; } }
                else {
                    var q = q_of(ia);
                    let rt = mns[ia].rt || mns[ia].rtns;
                    if rt { s = rt_name(q, ia, s); }
                    var by_def = false;
                    var v = if thrown { un() } else { find_scope(q, sc0, outer, dom, by_def) };
                    if v.t == HOLE {
                        if op == 0x5E { v = if outer >= 0 { scope_global(outer) } else { ss[sc0].v }; }
                        else { let n = if q.name >= 0 { q.name as i64 } else { a_star as i64 }; err(ER_REF, 1065, txt(n), "", ""); }
                    } else if by_def && !rt && !thrown { let e = trait_of(vty(v), q); if ens[e].kind != EK_NONE { code2[cur].k = v.i; code2[cur].v = e as! i32; } }
                    s++;
                    if !thrown { { let z_ = if op == 0x60 { get_q(v, q) } else { v }; R[s] = z_; } }
                }
            },
            // properties
            0x66 => {
                let mrt = mns[ia].rt;
                if !mrt && !mns[ia].rtns {
                    let v = R[s];
                    if v.t == OBJ && obs[v.i].ty == code2[cur].k {
                        let e = ens[code2[cur].v];
                        if e.kind == EK_SLOT || e.kind == EK_CONST { R[s] = sv[obs[v.i].slots + e.slot]; continue; }
                        if e.kind == EK_VIRT && e.get >= 0 { { let z_ = exec2(e.get, tys[e.gown].scope, v, s + 1, 0, -1); R[s] = z_; } }
                        else { var q = q_of(ia); { let z_ = get_q(v, q); R[s] = z_; } }
                    } else {
                        var q = q_of(ia);
                        if v.t == OBJ { code2[cur].v = trait_of(obs[v.i].ty, q) as! i32; code2[cur].k = obs[v.i].ty; }
                        { let z_ = get_q(v, q); R[s] = z_; }
                    }
                } else {
                    let nv = R[s];
                    if mrt && !mns[ia].rtns && nv.t == INT && nv.i >= 0 {
                        let v = R[s - 1];
                        if v.t == OBJ {
                            let k = obs[v.i].kind;
                            if k == O_ARRAY || k == O_VECTOR { let a = als[obs[v.i].a]; if nv.i < a.len { let x = sv[a.off + nv.i]; if x.t != HOLE { s--; R[s] = x; continue; } } }
                            else if k == O_BYTES { let b = bas[obs[v.i].a]; if nv.i < b.len { s--; R[s] = small(bh[b.off + nv.i]); continue; } }
                        }
                    }
                    var q = q_of(ia);
                    s = rt_name(q, ia, s);
                    if !thrown { { let z_ = get_q(R[s], q); R[s] = z_; } }
                }
            },
            0x61, 0x68 => {
                let x = R[s];
                s--;
                let mrt = mns[ia].rt;
                if !mrt && !mns[ia].rtns {
                    let v = R[s];
                    s--;
                    if v.t == OBJ && obs[v.i].ty == code2[cur].k {
                        let ei = code2[cur].v;
                        if ens[ei].kind == EK_SLOT { if ens[ei].cty == T_ANY { sv[obs[v.i].slots + ens[ei].slot] = x; continue; } slot_store(v.i, ei, x); }
                        else { var q = q_of(ia); set_q(v, q, x, op == 0x68); }
                    } else {
                        var q = q_of(ia);
                        if v.t == OBJ { code2[cur].v = trait_of(obs[v.i].ty, q) as! i32; code2[cur].k = obs[v.i].ty; }
                        set_q(v, q, x, op == 0x68);
                    }
                } else {
                    let nv = R[s];
                    if mrt && !mns[ia].rtns && nv.t == INT && nv.i >= 0 {
                        let v = R[s - 1];
                        if v.t == OBJ {
                            let k = obs[v.i].kind;
                            if k == O_ARRAY { s -= 2; arr_set(v.i, nv.i, x); continue; }
                            if k == O_VECTOR { let a = als[obs[v.i].a]; if nv.i < a.len { s -= 2; let c = coerce(x, obs[v.i].b); if !thrown { sv[als[obs[v.i].a].off + nv.i] = c; continue; } } }
                            else if k == O_BYTES && x.t == INT { let b = bas[obs[v.i].a]; if nv.i < b.len { s -= 2; bh[b.off + nv.i] = ((x.i as i64) & 255) as! u8; continue; } }
                        }
                    }
                    if !thrown {
                        var q = q_of(ia);
                        s = rt_name(q, ia, s);
                        let v = R[s];
                        s--;
                        if !thrown { set_q(v, q, x, op == 0x68); }
                    }
                }
            },
            0x6A => { var q = q_of(ia); if mns[ia].rt && R[s].t == OBJ && obs[R[s].i].kind == O_XMLLIST { err0(ER_TYPE, 1119); } else { s = rt_name(q, ia, s); if !thrown { let r = del_q(R[s], q); R[s] = boo(r); } } },
            0x6C => { let i = slot_index(R[s], ia); if i >= 0 { R[s] = sv[i]; continue; } },
            0x6D => { let x = R[s]; let v = R[s - 1]; s -= 2; slot_set2(v, ia, x); },
            0x6E => { s++; let g = if outer >= 0 { scope_global(outer) } else { ss[sc0].v }; let i = slot_index(g, ia); if i >= 0 { R[s] = sv[i]; continue; } },
            0x6F => { let x = R[s]; s--; slot_set2(if outer >= 0 { scope_global(outer) } else { ss[sc0].v }, ia, x); },
            4 => { var q = q_of(ia); s = rt_name(q, ia, s); let v = R[s]; if !thrown { { let z_ = if v.t != OBJ { err_null(v, q) } else { super_get(me.own, v, q) }; R[s] = z_; } } },
            5 => { let x = R[s]; s--; var q = q_of(ia); s = rt_name(q, ia, s); let v = R[s]; s--; if !thrown { if v.t != OBJ { err_null(v, q); } else { super_set(me.own, v, q, x); } } },
            0x59 => { var q = q_of(ia); s = rt_name(q, ia, s); if !thrown { { let z_ = descend(R[s], q); R[s] = z_; } } },
            // calls
            0x46, 0x4F, 0x4C => {
                let n = code2[cur].b as i64;
                s -= n;
                let b = s + 1;
                var q = q_of(ia);
                if mns[ia].rt || mns[ia].rtns { s = rt_name(q, ia, s); }
                let v = R[s];
                var r = un();
                if !thrown {
                    if v.t == OBJ && obs[v.i].ty == code2[cur].k && !mns[ia].rt && !mns[ia].rtns && ens[code2[cur].v].kind == EK_METHOD {
                        let e = ens[code2[cur].v];
                        r = exec2(e.m, tys[e.own].scope, v, b, n, -1);
                    } else {
                        if v.t == OBJ && !mns[ia].rt && !mns[ia].rtns { code2[cur].v = trait_of(obs[v.i].ty, q) as! i32; code2[cur].k = obs[v.i].ty; }
                        r = call_q(v, q, b, n);
                    }
                }
                if op == 0x4F { s--; } else { R[s] = r; }
            },
            0x41 => { s -= ia; let f = R[s - 1]; let t = R[s]; let r = call_v(f, t, s + 1, ia); s--; R[s] = r; },
            0x42 => { s -= ia; { let z_ = construct2(R[s], s + 1, ia); R[s] = z_; } },
            0x4A => { let n = code2[cur].b as i64; s -= n; let b = s + 1; var q = q_of(ia); s = rt_name(q, ia, s); if !thrown { { let z_ = construct_q(R[s], q, b, n); R[s] = z_; } } },
            0x45, 0x4E => { let n = code2[cur].b as i64; s -= n; let b = s + 1; var q = q_of(ia); s = rt_name(q, ia, s); if !thrown { let v = R[s]; let r = if v.t != OBJ { err_null(v, q) } else { super_call(me.own, v, q, b, n) }; if op == 0x4E { s--; } else { R[s] = r; } } },
            0x49 => { s -= ia; let v = R[s]; let b = s + 1; s--; if v.t <= NUL { err0(ER_TYPE, 1009); } else if me.own < 0 { err0(ER_VERIFY, 1035); } else { super_init(me.own, v, b, ia); } },
            0x43 => { s -= code2[cur].b; err(ER_VERIFY, 1051, "", "", ""); },
            0x44 => { let n = code2[cur].b as i64; s -= n; let k = abs_[me.abc].me0 + ia; if ia >= abs_[me.abc].nme { err0(ER_VERIFY, 1027); } else if mets[k].own < 0 { err0(ER_VERIFY, 1051); } else { { let z_ = exec2(k, tys[mets[k].own].scope, R[s], s + 1, n, -1); R[s] = z_; } } },
            0x53 => { s -= ia; if ia != 1 { let t = ty_text(if R[s].t == OBJ && obs[R[s].i].kind == O_CLASS { obs[R[s].i].a as i64 } else { t_object as i64 }, "."); let n = num_s(ia as f64); err(ER_TYPE, 1128, t, "1", txt(n)); } else { { let z_ = apply_type(R[s], R[s + 1]); R[s] = z_; } } },
            0x40 => { mets[ia].fun = true; let f = new_func(ia, capture(sc0, outer)); s++; R[s] = otag(f); continue; },
            0x55 => { s -= ia * 2; s++; { let z_ = new_object(s, ia); R[s] = z_; } },
            0x56 => { s -= ia; s++; R[s] = new_array2(s, ia); continue; },
            0x57 => { let t = me.act; link_ty(t); s++; R[s] = otag(new_ob(t)); continue; },
            0x58 => { let v = R[s]; { let z_ = new_class(ia, v, capture(sc0, outer)); R[s] = z_; } },
            0x5A => { s++; R[s] = otag(new_ob(catch_type(ia, dom))); continue; },
            // conversions
            0x70 => { if R[s].t == STR { continue; } { let z_ = st(to_s2(R[s])); R[s] = z_; } },
            0x85 => { let v = R[s]; if v.t == STR { continue; } { let z_ = if v.t <= NUL { nul() } else { st(to_s2(v)) }; R[s] = z_; } },
            0x73, 0x83 => { if R[s].t == INT { continue; } { let z_ = ival(to_i2(R[s])); R[s] = z_; } },
            0x74, 0x88 => { let v = R[s]; if v.t == INT && v.i >= 0 { continue; } { let z_ = uval(to_i2(v)); R[s] = z_; } },
            0x75, 0x84 => { if R[s].t == NUM || R[s].t == INT { continue; } { let z_ = num(to_n2(R[s])); R[s] = z_; } },
            0x76, 0x81 => { if R[s].t == BOO { continue; } R[s] = boo(to_b2(R[s])); continue; },
            0x77 => { if R[s].t <= NUL { err0(ER_TYPE, if R[s].t == UND { 1010 } else { 1009 }); } },
            0x89 => { if R[s].t == UND { R[s] = nul(); } continue; },
            0x82 => { continue; },
            0x78 => { let v = R[s]; if !(v.t == OBJ && (obs[v.i].kind == O_XML || obs[v.i].kind == O_XMLLIST)) { let t = ty_text(vty(v), "."); err(ER_TYPE, 1123, t, "", ""); } },
            0x71, 0x72 => { { let z_ = st(xml_escape(R[s], op == 0x72)); R[s] = z_; } },
            0x80 => {
                let v = R[s];
                if ia == 0 { continue; }
                if v.t == OBJ && obs[v.i].ty == code2[cur].k { continue; }
                { let z_ = coerce_mn(v, ia, dom); R[s] = z_; }
                if v.t == OBJ && !thrown && R[s].t == OBJ { code2[cur].k = obs[v.i].ty; }
            },
            0x86, 0xB2 => {
                let t = mn_type(ia, dom);
                if t == T_NONE { var q = q_of(ia); let n = mn_text(q, "::"); err(ER_VERIFY, 1014, n, "", ""); }
                else { let y = is_type(R[s], t); if op == 0xB2 { R[s] = boo(y); } else if !y { R[s] = nul(); } }
            },
            0x87 => { let t = R[s]; s--; if t.t <= NUL { err0(ER_TYPE, if t.t == UND { 1010 } else { 1009 }); } else { let k = type_late(t); if !thrown && !is_type(R[s], k) { R[s] = nul(); } } },
            0xB3 => { let t = R[s]; s--; let k = type_late(t); if !thrown { R[s] = boo(is_type(R[s], k)); } },
            0xB1 => { let t = R[s]; s--; let r = instance2(R[s], t); R[s] = boo(r); },
            0xB4 => { let v = R[s]; s--; if v.t <= NUL { err0(ER_TYPE, if v.t == UND { 1010 } else { 1009 }); } else { let k = R[s]; var q = q_pub(0); if k.t == OBJ && v.t == OBJ && obs[v.i].kind == O_DICT { q.kv = k; q.name = -1; let r = dfind(v.i, KEY_OBJ | (k.i as i64)) >= 0; R[s] = boo(r); } else { if k.t == OBJ && obs[k.i].kind == O_QNAME { q.name = obs[k.i].b; q.one = obs[k.i].a; q.pub = q.one == NS_PUB; q.kv = k; } else { let n = to_s2(k); q.name = atom(n); q.kv = k; if k.t == OBJ { q.kv = hole(); } } if !thrown { let r = has_in(v, q); R[s] = boo(r); } } } },
            0x95 => { R[s] = st(at(typeof2(R[s]))); continue; },
            // arithmetic
            0xA0 => { let b = R[s]; let a = R[s - 1]; s--; if a.t == INT && b.t == INT { let r = a.i as i64 + b.i; if r == r as! i32 { R[s] = small(r); } else { R[s] = num(r as f64); } continue; } if a.t == NUM && b.t == NUM { R[s] = num(a.n + b.n); continue; } { let z_ = add2(a, b); R[s] = z_; } },
            0xA1 => { let b = R[s]; let a = R[s - 1]; s--; if a.t == INT && b.t == INT { let r = a.i as i64 - b.i; if r == r as! i32 { R[s] = small(r); } else { R[s] = num(r as f64); } continue; } if a.t == NUM && b.t == NUM { R[s] = num(a.n - b.n); continue; } { let z_ = arith(op, a, b); R[s] = z_; } },
            0xA2 => { let b = R[s]; let a = R[s - 1]; s--; if a.t == INT && b.t == INT { let r = a.i as i64 * b.i; if r == r as! i32 && r != 0 { R[s] = small(r); } else { R[s] = num(a.i as f64 * b.i); } continue; } if a.t == NUM && b.t == NUM { R[s] = num(a.n * b.n); continue; } { let z_ = arith(op, a, b); R[s] = z_; } },
            0xA3 => { let b = R[s]; let a = R[s - 1]; s--; if (a.t == NUM || a.t == INT) && (b.t == NUM || b.t == INT) { R[s] = num(num_of(a) / num_of(b)); continue; } { let z_ = arith(op, a, b); R[s] = z_; } },
            0xA4 => { let b = R[s]; let a = R[s - 1]; s--; if a.t == INT && b.t == INT && a.i >= 0 && b.i > 0 { R[s] = small(a.i % b.i); continue; } { let z_ = arith(op, a, b); R[s] = z_; } },
            0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xC5, 0xC6, 0xC7 => {
                let b = R[s]; let a = R[s - 1];
                s--;
                if a.t == INT && b.t == INT {
                    let x = a.i as i64; let y = b.i as i64;
                    R[s] = match op { 0xA8 => small(x & y), 0xA9 => small(x | y), 0xAA => small(x ^ y), 0xA5 => small((x << (y & 31)) as! i32), 0xA6 => small(x >> (y & 31)), 0xA7 => uval((x & 0xFFFFFFFF) >> (y & 31)), 0xC5 => small((x + y) as! i32), 0xC6 => small((x - y) as! i32), _ => small((x * y) as! i32) };
                    continue;
                }
                { let z_ = bits2(op, a, b); R[s] = z_; }
            },
            0x90 => { let v = R[s]; if v.t == INT && v.i != 0 && v.i != -2147483648 { R[s] = small(-(v.i as i64)); continue; } { let z_ = negate2(v); R[s] = z_; } },
            0xC4 => { { let z_ = ival((-to_i2(R[s])) as! i32); R[s] = z_; } },
            0x91, 0x93 => { let d = if op == 0x91 { 1 } else { -1 }; let v = R[s]; if v.t == INT { let r = v.i as i64 + d; R[s] = if r == r as! i32 { small(r) } else { num(r as f64) }; continue; } { let z_ = num(to_n2(v) + d); R[s] = z_; } },
            0xC0, 0xC1 => { let d = if op == 0xC0 { 1 } else { -1 }; { let z_ = ival((to_i2(R[s]) + d) as! i32); R[s] = z_; } },
            0x92, 0x94 => { let d = if op == 0x92 { 1 } else { -1 }; let v = R[base + ia]; if v.t == INT { let r = v.i as i64 + d; R[base + ia] = if r == r as! i32 { small(r) } else { num(r as f64) }; continue; } { let z_ = num(to_n2(v) + d); R[base + ia] = z_; } },
            0xC2, 0xC3 => { let d = if op == 0xC2 { 1 } else { -1 }; { let z_ = ival((to_i2(R[base + ia]) + d) as! i32); R[base + ia] = z_; } },
            0x96 => { R[s] = boo(!to_b2(R[s])); continue; },
            0x97 => { { let z_ = ival(~to_i2(R[s])); R[s] = z_; } },
            0xAB => { let r = eq2(R[s - 1], R[s]); s--; R[s] = boo(r); },
            0xAC => { let r = eq_strict2(R[s - 1], R[s]); s--; R[s] = boo(r); continue; },
            0xAD => { let r = less2(R[s - 1], R[s]) == 1; s--; R[s] = boo(r); },
            0xAE => { let r = less2(R[s], R[s - 1]) == 0; s--; R[s] = boo(r); },
            0xAF => { let r = less2(R[s], R[s - 1]) == 1; s--; R[s] = boo(r); },
            0xB0 => { let r = less2(R[s - 1], R[s]) == 0; s--; R[s] = boo(r); },
            // loops over properties
            0x32 => { let r = has_next2(base + ia, base + code2[cur].b); s++; R[s] = boo(r); },
            0x1F => { let i = to_i2(R[s]); s--; let v = R[s]; let p = if v.t <= NUL { -1 } else if v.t == OBJ { v.i as i64 } else { proto_of(v) }; { let z_ = if i < 0 || p < 0 { small(0) } else { small(next_enum(p, i)) }; R[s] = z_; } },
            0x1E, 0x23 => {
                let i = to_i2(R[s]);
                s--;
                let v = R[s];
                if i <= 0 { R[s] = if op == 0x1E { nul() } else { un() }; continue; }
                if v.t <= NUL { err0(ER_TYPE, if v.t == UND { 1010 } else { 1009 }); }
                else { let p = if v.t == OBJ { v.i as i64 } else { proto_of(v) }; { let z_ = if op == 0x1E { enum_name(p, i) } else { enum_value(p, i) }; R[s] = z_; } }
            },
            // XML
            6 => { dxns = ia as! i32; continue; },
            7 => { let v = to_s2(R[s]); dxns = v; s--; },
            // the domain's memory
            0x35, 0x36, 0x37, 0x38, 0x39 => {
                let n = match op { 0x35 => 1, 0x36 => 2, 0x37, 0x38 => 4, _ => 8 };
                let p = mem_at(dom, to_i2(R[s]), n);
                if p >= 0 {
                    R[s] = match op { 0x35 => small(bh[p]), 0x36 => small(bh[p] as i64 | (bh[p + 1] as i64) << 8), 0x37 => small(mem_u32(p) as! i32), 0x38 => num(gander_f32(mem_u32(p) as! u32)), _ => num(gander_f64((mem_u32(p) | mem_u32(p + 4) << 32) as! u64)) };
                    continue;
                }
            },
            0x3A, 0x3B, 0x3C, 0x3D, 0x3E => {
                let n = match op { 0x3A => 1, 0x3B => 2, 0x3C, 0x3D => 4, _ => 8 };
                let p = mem_at(dom, to_i2(R[s]), n);
                let x = R[s - 1];
                s -= 2;
                if p >= 0 {
                    if op <= 0x3C { put_le(p, to_i2(x), n); } else if op == 0x3D { put_le(p, gander_f32_bits(to_n2(x)) as i64, 4); } else { put_le(p, gander_bits(to_n2(x)) as! i64, 8); }
                }
            },
            0x50 => { { let z_ = ival(-(to_i2(R[s]) & 1)); R[s] = z_; } },
            0x51 => { { let z_ = ival(to_i2(R[s]) as! i8); R[s] = z_; } },
            0x52 => { { let z_ = ival(to_i2(R[s]) as! i16); R[s] = z_; } },
            0xF3 => {},
            _ => { var a: u8[>..] = []; put_method(a, m); let o = num_s(op as f64); err(ER_VERIFY, 1011, a, txt(o), ""); },
        }
        if thrown {
            if dead { break; }
            // Look for a handler around this instruction.
            let pc = code2[cur].at_;
            var found = false;
            for j in me.nexc {
                let e = excs[me.exc + j];
                if pc < e.from_ || pc >= e.to || e.target < 0 { continue; }
                if e.ty > 0 { thrown = false; let t = mn_type(e.ty, dom); thrown = true; if t == T_NONE || !is_type(tv, t) { continue; } }
                thrown = false;
                s = sb;
                R[s] = tv;
                R.resize(sb + me.stk + 1, un());
                ss.resize(sc0);
                ip = e.target;
                found = true;
                break;
            }
            if !found { break; }
        }
    }
    ss.resize(sc0);
    cur_dom = old_dom;
    dxns = old_dxns;
    if thrown { un() } else { ret }
}
