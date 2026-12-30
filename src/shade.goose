// PixelBender shaders: the bytecode, and a machine that runs it over a row of pixels at a time.
import std;
import math;
import image;

let PBN = 64;                                  // pixels run together
struct PbOp { op: u8, nd: u8, ns: u8, tf: u8, ms: u8, md: u8, dint: bool, d: i32, s: i32, c: i32, cc: u8, s2: i32, sc2: u8, val: f32, dc: u8[4], sc: u8[4] }
struct PbPar { tex: bool, out: bool, coord: bool, ty: u8, idx: i32, ch: i32, reg: i32, mat: u8, nd: u8, dc: u8[4], na: i64, nb: i64, m0: i32, mn: i32, def: i32 }
struct PbMeta { ty: u8, na: i64, nb: i64, v0: i64, vn: i32 }     // a string's characters are v0 up to v0 + vn of pbt
struct PbShader { o0: i32, on: i32, p0: i32, pn: i32, m0: i32, mn: i32, na: i64, nb: i64, nreg: i32, ib: i32, out: i32, code: i64, clen: i64 }
var pbs: PbShader[>..]; var pbo: PbOp[>..]; var pbp: PbPar[>..]; var pbm: PbMeta[>..];
var pbv: f64[>..]; var pbt: u8[>..];
var pb_err = 0;                                // 1: ends too early, 2: not valid

struct PbRd { p: i64, end: i64 }
fn pb8(r: PbRd&) -> i64 { if r.p >= r.end { if pb_err == 0 { pb_err = 1; } return 0; } let v = pbt[r.p] as i64; r.p++; v }
fn pb16(r: PbRd&) -> i64 { let a = pb8(r); let b = pb8(r); a | (b << 8) }
fn pb16s(r: PbRd&) -> i64 { let v = pb16(r); if v >= 32768 { v - 65536 } else { v } }
fn pb32s(r: PbRd&) -> i64 { let a = pb16(r); let b = pb16s(r); a + b * 65536 }
fn pbf(r: PbRd&) -> f32 {                      // these alone are big-endian
    let a = pb8(r); let b = pb8(r); let c = pb8(r); let d = pb8(r);
    let u = (a << 24) | (b << 16) | (c << 8) | d;
    let e = (u >> 23) & 255; let m = u & 0x7FFFFF;
    var v = 0.0;
    if e == 255 { v = if m != 0 { 0.0 / 0.0 } else { 1.0 / 0.0 }; }
    else if e == 0 { v = (m as f64) * pow(2.0, -149.0); }
    else { v = ((m + 0x800000) as f64) * pow(2.0, (e - 150) as f64); }
    return (if u >= 0x80000000 { -v } else { v }) as f32;
}
fn pb_text(r: PbRd&) -> i64, i64 { let a = r.p; while pb8(r) != 0 && pb_err == 0 {} if pb_err != 0 { return a, a; } return a, r.p - 1; }
const PB_COUNT: i64[17] = [0, 1, 2, 3, 4, 4, 9, 16, 1, 2, 3, 4, 0, 1, 2, 3, 4];
const PB_TYPES = ["", "float", "float2", "float3", "float4", "matrix2x2", "matrix3x3", "matrix4x4", "int", "int2", "int3", "int4", "string", "bool", "bool2", "bool3", "bool4"];
fn pb_isf(t: i64) -> bool { t >= 1 && t <= 7 }
// A register: whole numbers have a bank of their own, numbered below zero until the size of the first is known.
fn pb_reg(v: i64) -> i32 { let k = v & 0x7FFF; if v & 0x8000 != 0 { (-1 - k) as! i32 } else { k as! i32 } }
fn pb_mask(o: u8[4]&, mask: i64) -> u8 { var n = 0; for k in 4 { if mask & (8 >> k) != 0 { o[n] = k as! u8; n++; } } n as! u8 }
fn pb_swiz(o: u8[4]&, v: i64, n: i64) { for k in 4 { o[k] = if k < n { ((v >> (22 - k * 2)) & 3) as! u8 } else { 3 }; } }
fn pb_same(a: i64, b: i64, n: i64) -> bool { for i in n { if pbt[a + i] != pbt[b + i] { return false; } } true }
fn pb_named(a: i64, b: i64, s: const u8[:]) -> bool { b - a == s.len && pbt[a..b] == s }
// Reads a shader; -1 with pb_err if it is not one. The same code is read only once.
fn pb_load(code: const u8[:]) -> i64 {
    pb_err = 0;
    let c0 = pbt.len; let n0 = pbo.len; let p0 = pbp.len; let m0 = pbm.len; let v0 = pbv.len;
    pbt.append(code);
    for i in pbs.len { if pbs[i].clen == code.len && pb_same(pbs[i].code, c0, code.len) { pbt.resize(c0); return i; } }
    var q = PbShader { o0: n0 as! i32, p0: p0 as! i32, m0: m0 as! i32, out: -1, code: c0, clen: code.len, .. };
    var r = PbRd { c0, c0 + code.len };
    var nf = 1; var ni = 1; var last = -1; var ms = m0;
    var depth = 0;
    while r.p < r.end && pb_err == 0 {
        let op = pb8(r);
        var o = PbOp { op: op as! u8, .. };
        if op == 0 { for k in 6 { if pb8(r) != 0 { pb_err = max(pb_err, 1); } } continue; }
        if op == 0xA0 || op == 0xA2 {
            let ty = pb8(r);
            let a, b = pb_text(r);
            if ty < 1 || ty > 16 { pb_err = max(pb_err, 2); break; }
            var m = PbMeta { ty: ty as! u8, na: a, nb: b, v0: pbv.len, .. };
            if ty == 12 { let c, d = pb_text(r); m.v0 = c; m.vn = (d - c) as! i32; }
            else { m.vn = PB_COUNT[ty] as! i32; for k in PB_COUNT[ty] { let x = if pb_isf(ty) { pbf(r) as f64 } else { pb16s(r) as f64 }; pbv.push(x); } }
            pbm.push(m);
            continue;
        }
        if op == 0xA1 || op == 0xA3 {
            // What was read since the last parameter belongs to it.
            if last < 0 { q.mn = (pbm.len - ms) as! i32; } else { pbp[last].m0 = ms as! i32; pbp[last].mn = (pbm.len - ms) as! i32; }
            ms = pbm.len;
            var p = PbPar { def: -1, .. };
            if op == 0xA3 { p.tex = true; p.idx = pb8(r) as! i32; p.ch = pb8(r) as! i32; if p.ch < 1 || p.ch > 4 { pb_err = max(pb_err, 2); } }
            else {
                p.out = pb8(r) == 2;
                let ty = pb8(r); let reg = pb16(r); let mask = pb8(r);
                if ty < 1 || ty > 16 { pb_err = max(pb_err, 2); break; }
                p.ty = ty as! u8;
                if ty >= 5 && ty <= 7 { p.mat = (ty - 3) as! u8; p.reg = (reg & 0x7FFF) as! i32; nf = max(nf, (p.reg as i64) + 4); }
                else { p.reg = pb_reg(reg); p.nd = pb_mask(p.dc, mask); if p.reg < 0 { ni = max(ni, -(p.reg as i64)); } else { nf = max(nf, (p.reg as i64) + 1); } }
            }
            let a, b = pb_text(r);
            p.na = a; p.nb = b;
            p.coord = !p.tex && !p.out && pb_named(a, b, "_OutCoord");
            if p.out { q.out = pbp.len as! i32; }
            last = pbp.len;
            pbp.push(p);
            continue;
        }
        if op == 0xA4 { let n = pb16(r); q.na = r.p; if r.p + n > r.end { pb_err = max(pb_err, 1); } else { r.p += n; } q.nb = r.p; continue; }
        if op == 0xA5 { pb32s(r); continue; }
        if op > 0x3E { pb_err = max(pb_err, 2); break; }
        if op == 0x35 || op == 0x36 { r.p = min(r.p + 7, r.end); if depth == 0 { pb_err = max(pb_err, 2); break; } if op == 0x36 { depth--; } pbo.push(o); continue; }
        if op == 0x34 {
            r.p = min(r.p + 3, r.end);
            let s = pb16(r); let w = pb8(r) << 16; r.p = min(r.p + 1, r.end);
            o.s = pb_reg(s); pb_swiz(o.sc, w, 1); o.ns = 1;
            if pb_err == 0 && o.s >= 0 { pb_err = 2; }
            depth++;
        } else {
            let d = pb16(r); let mask = pb8(r);
            o.d = pb_reg(d); o.dint = o.d < 0; o.nd = pb_mask(o.dc, mask >> 4);
            for k in (o.nd as i64)..4 { o.dc[k] = 3; }
            if op == 0x32 { o.val = if o.dint { pb32s(r) as f32 } else { pbf(r) }; }
            else if op == 0x33 {
                let c = pb16(r); let cw = pb8(r) << 16; r.p = min(r.p + 1, r.end);
                let a = pb16(r); let aw = pb8(r) << 16; r.p = min(r.p + 1, r.end);
                let b = pb16(r); let bw = pb8(r) << 16; r.p = min(r.p + 1, r.end);
                var t: u8[4] = [0; 4];
                o.c = pb_reg(c); pb_swiz(t, cw, 1); o.cc = t[0];
                o.s = pb_reg(a); pb_swiz(o.sc, aw, 1); o.ns = 1;
                o.s2 = pb_reg(b); pb_swiz(t, bw, 1); o.sc2 = t[0];
                if pb_err == 0 && (o.c >= 0 || (o.d < 0) != (o.s < 0) || (o.s < 0) != (o.s2 < 0)) { pb_err = 2; }
                if o.c < 0 { ni = max(ni, -(o.c as i64)); }
                if o.s2 < 0 { ni = max(ni, -(o.s2 as i64)); } else { nf = max(nf, (o.s2 as i64) + 1); }
            } else {
                let s = pb16(r); let w = pb8(r) << 16; let last8 = pb8(r);
                o.s = pb_reg(s);
                if op == 0x30 || op == 0x31 { o.tf = last8 as! u8; o.ns = 2; pb_swiz(o.sc, w, 2); }
                else {
                    let mt = (mask >> 2) & 3;
                    if mt != 0 { o.ms = (mt + 1) as! u8; if mask >> 4 == 0 { o.md = o.ms; } if o.s < 0 || o.md > 0 && o.d < 0 { pb_err = max(pb_err, 2); break; } nf = max(nf, max(o.s as i64, o.d as i64) + 4); }
                    else { let n = (mask & 3) + 1; o.ns = n as! u8; pb_swiz(o.sc, w, n); }
                    if pb_err == 0 && (op == 0x1B || op == 0x19) && (o.dint || o.s < 0) { pb_err = 2; }
                }
            }
            if o.d < 0 { ni = max(ni, -(o.d as i64)); } else { nf = max(nf, (o.d as i64) + 1); }
        }
        if o.s < 0 { ni = max(ni, -(o.s as i64)); } else { nf = max(nf, (o.s as i64) + 1); }
        pbo.push(o);
    }
    if last < 0 { q.mn = (pbm.len - ms) as! i32; } else { pbp[last].m0 = ms as! i32; pbp[last].mn = (pbm.len - ms) as! i32; }
    if pb_err == 0 && (q.out < 0 || depth != 0 || nf + ni > 2048) { pb_err = 2; }
    if pb_err == 0 { let p = pbp[q.out]; if p.mat > 0 || p.nd == 0 || p.ty > 4 { pb_err = 2; } }
    if pb_err != 0 { pbt.resize(c0); pbo.resize(n0); pbp.resize(p0); pbm.resize(m0); pbv.resize(v0); return -1; }
    fn fix(x: i32, nf: i64) -> i32 { if x < 0 { (nf - 1 - (x as i64)) as! i32 } else { x } }
    for i in n0..pbo.len { pbo[i].d = fix(pbo[i].d, nf); pbo[i].s = fix(pbo[i].s, nf); pbo[i].c = fix(pbo[i].c, nf); pbo[i].s2 = fix(pbo[i].s2, nf); }
    for i in p0..pbp.len {
        pbp[i].reg = fix(pbp[i].reg, nf);
        for j in pbp[i].mn { let k = (pbp[i].m0 as i64) + (j as i64); if pb_named(pbm[k].na, pbm[k].nb, "defaultValue") { pbp[i].def = k as! i32; } }
    }
    q.on = (pbo.len - n0) as! i32; q.pn = (pbp.len - p0) as! i32; q.nreg = (nf + ni) as! i32;
    q.ib = nf as! i32;
    pbs.push(q);
    pbs.len - 1
}

// ---- a shader with its parameters filled in -----------------------------------------------------

struct PbSet { col: i32, v: f32 }              // a register's component and what it starts as
let TX_NONE = 0; let TX_BMP = 1; let TX_FLOATS = 2; let TX_LAYER = 3; let TX_BACK = 4;
struct PbTex { kind: u8, idx: i32, id: i64, w: i64, h: i64, ch: i64 }
struct PbRun { sh: i32, s0: i64, sn: i64, t0: i64, tn: i64 }
var pb_sets: PbSet[>..]; var pb_tex: PbTex[>..]; var pb_runs: PbRun[>..]; var pb_floats: f32[>..];
struct Layer { w: i64, h: i64, ox: f64, oy: f64, sc: f64 }        // pixels of the screen behind the coordinates of a shader
var lay_px: u32[>..]; var lay_at = Layer { sc: 1.0, .. };          // what is filtered
var back_px: u32[>..];                         // what is under it, for blending: as large

var rg: f32[>..];                              // registers: pixels by component by register
var xa: f32[256] = [0.0; 256]; var xb: f32[256] = [0.0; 256];
var act: u8[64] = [1; 64];
var act_stack: u8[>..];
var tex_row: PbTex[16] = [PbTex { .. }; 16];

fn pb_load4(t: f32[:], r: i64, c: u8[4], n: i64) { for k in 4 { let o = (r * 4 + (c[k] as i64)) * PBN; for i in n { t[k * PBN + i] = rg[o + i]; } } }
fn pb_whole(x: f32) -> f32 { if x != x { 0.0 } else { trunc(x as f64) as f32 } }
// The first nd rows of xa go where the operation says.
fn pb_store(o: PbOp, n: i64, all: bool) {
    for k in o.nd as i64 {
        let at = ((o.d as i64) * 4 + (o.dc[k] as i64)) * PBN;
        if o.dint { for i in n { if act[i] != 0 { rg[at + i] = pb_whole(xa[k * PBN + i]); } } }
        else if all { for i in n { rg[at + i] = xa[k * PBN + i]; } }
        else { for i in n { if act[i] != 0 { rg[at + i] = xa[k * PBN + i]; } } }
    }
}
fn pb_px(q: PbTex, x0: i64, y0: i64, o: f32[4]&) {
    let x = clamp(x0, 0, q.w - 1); let y = clamp(y0, 0, q.h - 1);
    if q.kind == TX_FLOATS {
        o = [0.0, 0.0, 0.0, 1.0];
        let at = q.id + (y * q.w + x) * q.ch;
        for k in q.ch { o[k] = pb_floats[at + k]; }
        return;
    }
    let c = if q.kind == TX_BMP { pix[q.id + y * q.w + x] } else if q.kind == TX_LAYER { lay_px[y * q.w + x] } else { back_px[y * q.w + x] };
    o[0] = ((c >> 16) & 255) as f32 / 255.0; o[1] = ((c >> 8) & 255) as f32 / 255.0; o[2] = (c & 255) as f32 / 255.0; o[3] = (c >> 24) as f32 / 255.0;
}
fn pb_sample(tf: i64, lin: bool, outside: bool, n: i64) {      // at xa: x, y -> xa: r, g, b, a
    let q = if tf < 16 { tex_row[tf] } else { PbTex { .. } };
    if q.kind == TX_NONE || q.w <= 0 || q.h <= 0 { for i in 4 * PBN { xa[i] = 0.0; } return; }
    var p: f32[4] = [0.0; 4]; var a: f32[4] = [0.0; 4]; var b: f32[4] = [0.0; 4]; var c: f32[4] = [0.0; 4];
    let on_layer = q.kind >= TX_LAYER;
    for i in n {
        var x = xa[i] as f64; var y = xa[PBN + i] as f64;
        if on_layer { x = x * lay_at.sc + lay_at.ox; y = y * lay_at.sc + lay_at.oy; }
        if x != x || y != y || outside && (x < 0.0 || y < 0.0 || x > q.w as f64 || y > q.h as f64) { for k in 4 { xa[k * PBN + i] = 0.0; } continue; }
        x = clamp(x, -1.0, q.w as f64 + 1.0); y = clamp(y, -1.0, q.h as f64 + 1.0);
        if !lin { pb_px(q, floor(x) as i64, floor(y) as i64, p); }
        else {
            let fx = floor(x - 0.5); let fy = floor(y - 0.5);
            let u = (x - 0.5 - fx) as f32; let v = (y - 0.5 - fy) as f32;
            let ix = fx as i64; let iy = fy as i64;
            pb_px(q, ix, iy, p);
            if u > 0.0005 || v > 0.0005 {
                pb_px(q, ix + 1, iy, a); pb_px(q, ix, iy + 1, b); pb_px(q, ix + 1, iy + 1, c);
                for k in 4 { p[k] = (p[k] * (1.0 - u) + a[k] * u) * (1.0 - v) + (b[k] * (1.0 - u) + c[k] * u) * v; }
            }
        }
        for k in 4 { xa[k * PBN + i] = p[k]; }
    }
}
fn pb_prepare(run: i64) {
    let q = pb_runs[run];
    for i in 16 { tex_row[i] = PbTex { .. }; }
    for i in q.t0..q.t0 + q.tn {
        var t = pb_tex[i];
        if t.kind == TX_BMP { let k = t.id; if bmps[k].dead { t.kind = 0; } else { t.id = bmps[k].off; t.w = bmps[k].w; t.h = bmps[k].h; } }
        if t.kind >= TX_LAYER { t.w = lay_at.w; t.h = lay_at.h; }
        if t.idx < 16 { tex_row[t.idx] = t; }
    }
    rg.resize(0);
    rg.resize((pbs[q.sh].nreg as i64) * 4 * PBN, 0.0);
}
fn mcell(m: i64, reg: i64, c: i64, r: i64) -> i64 { if m == 2 { (reg * 4 + c * 2 + r) * PBN } else { ((reg + c) * 4 + r) * PBN } }     // column c, row r
// Runs n <= PBN pixels from x on; what comes out is in xa, a row for each of the four channels.
fn pb_exec(run: i64, x: f64, y: f64, step: f64, n: i64, outside: bool) {
    let u = pb_runs[run]; let q = pbs[u.sh];
    for i in rg.len { rg[i] = 0.0; }
    for i in u.s0..u.s0 + u.sn { let o = (pb_sets[i].col as i64) * PBN; let v = pb_sets[i].v; for j in n { rg[o + j] = v; } }
    for i in q.p0..q.p0 + q.pn {
        let p = pbp[i];
        if !p.coord { continue; }
        for k in min(p.nd as i64, 2) { let o = ((p.reg as i64) * 4 + (p.dc[k] as i64)) * PBN; for j in n { rg[o + j] = (if k == 0 { x + j * step } else { y }) as f32; } }
    }
    for i in PBN { act[i] = 1; }
    act_stack.resize(0);
    var all = true; var none = false;
    for oi in q.o0..q.o0 + q.on {
        let o = pbo[oi];
        let op = o.op as i64;
        if op == 0x34 {
            let c = ((o.s as i64) * 4 + (o.sc[0] as i64)) * PBN;
            for i in PBN { act_stack.push(act[i]); }
            for i in PBN { let t: u8 = if i < n && rg[c + i] != 0.0 { 1 } else { 0 }; act_stack.push(t); act[i] = act[i] & t; }
        } else if op == 0x35 {
            let b = act_stack.len - 2 * PBN;
            for i in PBN { act[i] = act_stack[b + i] & (1 - act_stack[b + PBN + i]); }
        } else if op == 0x36 {
            let b = act_stack.len - 2 * PBN;
            for i in PBN { act[i] = act_stack[b + i]; }
            act_stack.resize(b);
        }
        if op >= 0x34 && op <= 0x36 { all = true; none = true; for i in n { if act[i] != 0 { none = false; } else { all = false; } } continue; }
        if none { continue; }
        let m = (o.nd as i64) * PBN; let ns = o.ns as i64; let s = o.s as i64; let d = o.d as i64;
        if op == 0x32 { for i in m { xa[i] = o.val; } pb_store(o, n, all); continue; }
        if op == 0x33 {
            let c = ((o.c as i64) * 4 + (o.cc as i64)) * PBN; let a = (s * 4 + (o.sc[0] as i64)) * PBN; let b = ((o.s2 as i64) * 4 + (o.sc2 as i64)) * PBN;
            for i in n { let v = if rg[c + i] == 1.0 { rg[a + i] } else { rg[b + i] }; for k in 4 { xa[k * PBN + i] = v; } }
            pb_store(o, n, all);
            continue;
        }
        if op == 0x30 || op == 0x31 { pb_load4(xa, s, o.sc, n); pb_sample(o.tf as i64, op == 0x31, outside, n); pb_store(o, n, all); continue; }
        if o.ms > 0 {
            let z = o.ms as i64;
            if o.md > 0 {                      // both are matrices
                for i in n {
                    if act[i] == 0 { continue; }
                    var a: f32[16] = [0.0; 16]; var b: f32[16] = [0.0; 16]; var e: f32[16] = [0.0; 16];
                    for c in z { for r in z { a[c * 4 + r] = rg[mcell(z, d, c, r) + i]; b[c * 4 + r] = rg[mcell(z, s, c, r) + i]; } }
                    for c in z { for r in z {
                        let k = c * 4 + r;
                        e[k] = match op { 0x01 => a[k] + b[k], 0x02 => a[k] - b[k], 0x03, 0x20 => { var t: f32 = 0.0; for j in z { t += a[j * 4 + r] * b[c * 4 + j]; } t }, _ => b[k] };
                    } }
                    for c in z { for r in z { rg[mcell(z, d, c, r) + i] = e[c * 4 + r]; } }
                }
                continue;
            }
            pb_load4(xb, d, o.dc, n);          // a vector and a matrix
            for r in z { for i in n { var t: f32 = 0.0; for j in z { t += xb[j * PBN + i] * rg[(if op == 0x22 { mcell(z, s, j, r) } else { mcell(z, s, r, j) }) + i]; } xa[r * PBN + i] = t; } }
            for i in z * PBN..4 * PBN { xa[i] = 0.0; }
            pb_store(o, n, all);
            continue;
        }
        pb_load4(xb, s, o.sc, n);
        // Those that work on the destination too have it in xa.
        if op <= 3 || op >= 5 && op <= 0x0B || op >= 0x25 && op <= 0x2B || op >= 0x2D && op <= 0x2F || op == 0x3B || op == 0x3C { pb_load4(xa, d, o.dc, n); }
        match op {
            0x01 => { for i in m { xa[i] += xb[i]; } },
            0x02 => { for i in m { xa[i] -= xb[i]; } },
            0x03 => { for i in m { xa[i] *= xb[i]; } },
            0x04 => { for i in m { xa[i] = 1.0 / xb[i]; } },
            0x05 => { for i in m { xa[i] = xa[i] / xb[i]; } },
            0x06 => { for i in m { xa[i] = atan2(xa[i] as f64, xb[i] as f64) as f32; } },
            0x07 => { for i in m { xa[i] = pow(xa[i] as f64, xb[i] as f64) as f32; } },
            0x08 => { for i in m { let a = xa[i]; let b = xb[i]; xa[i] = a - b * (trunc((a / b) as f64) as f32); } },
            0x09 => { for i in m { xa[i] = min(xa[i], xb[i]); } },
            0x0A => { for i in m { xa[i] = max(xa[i], xb[i]); } },
            0x0B => { for i in m { xa[i] = if xb[i] <= xa[i] { 1.0 } else { 0.0 }; } },
            0x0C => { for i in m { xa[i] = sin(xb[i] as f64) as f32; } },
            0x0D => { for i in m { xa[i] = cos(xb[i] as f64) as f32; } },
            0x0E => { for i in m { xa[i] = tan(xb[i] as f64) as f32; } },
            0x0F => { for i in m { xa[i] = asin(xb[i] as f64) as f32; } },
            0x10 => { for i in m { xa[i] = acos(xb[i] as f64) as f32; } },
            0x11 => { for i in m { xa[i] = atan(xb[i] as f64) as f32; } },
            0x12 => { for i in m { xa[i] = exp(xb[i] as f64) as f32; } },
            0x13 => { for i in m { xa[i] = pow(2.0, xb[i] as f64) as f32; } },
            0x14 => { for i in m { xa[i] = log(xb[i] as f64) as f32; } },
            0x15 => { for i in m { xa[i] = log2(xb[i] as f64) as f32; } },
            0x16 => { for i in m { xa[i] = sqrt(xb[i]); } },
            0x17 => { for i in m { xa[i] = 1.0 / sqrt(xb[i]); } },
            0x18 => { for i in m { xa[i] = abs(xb[i]); } },
            0x19 => { for i in m { xa[i] = if xb[i] > 0.0 { 1.0 } else if xb[i] < 0.0 { -1.0 } else { 0.0 }; } },
            0x1A => { for i in m { xa[i] = floor(xb[i]); } },
            0x1B => { for i in m { xa[i] = ceil(xb[i]); } },
            0x1C => { for i in m { xa[i] = xb[i] - floor(xb[i]); } },
            0x1E => { for i in m { let x = xb[i] as f64; let f = floor(x + 0.5); xa[i] = (if f - x == 0.5 && f % 2.0 != 0.0 { f - 1.0 } else { f }) as f32; } },
            0x23 => { for i in n { var t: f32 = 0.0; for k in ns { let v = xb[k * PBN + i]; t += v * v; } t = sqrt(t); for k in 4 { xa[k * PBN + i] = xb[k * PBN + i] / t; } } },
            0x24 => { for i in n { var t: f32 = 0.0; for k in ns { let v = xb[k * PBN + i]; t += v * v; } t = sqrt(t); for k in 4 { xa[k * PBN + i] = t; } } },
            0x25 => { for i in n { var t: f32 = 0.0; for k in ns { let v = xa[k * PBN + i] - xb[k * PBN + i]; t += v * v; } t = sqrt(t); for k in 4 { xa[k * PBN + i] = t; } } },
            0x26 => { for i in n { var t: f32 = 0.0; for k in ns { t += xa[k * PBN + i] * xb[k * PBN + i]; } for k in 4 { xa[k * PBN + i] = t; } } },
            0x27 => { for i in n {
                let a = xa[i]; let b = xa[PBN + i]; let c = xa[2 * PBN + i]; let e = xb[i]; let f = xb[PBN + i]; let g = xb[2 * PBN + i];
                xa[i] = b * g - c * f; xa[PBN + i] = c * e - a * g; xa[2 * PBN + i] = a * f - b * e;
            } },
            0x28, 0x29, 0x2A, 0x2B, 0x3B, 0x3C => {      // the answer goes to the first of the whole numbers
                let at = int_bank(q) * 4 * PBN;
                for i in n {
                    if act[i] == 0 { continue; }
                    let a = xa[i]; let b = xb[i];
                    var t = match op { 0x28 => a == b, 0x29 => a != b, 0x2A => a < b, 0x2B => a <= b, _ => true };
                    if op >= 0x3B { for k in ns { if xa[k * PBN + i] != xb[k * PBN + i] { t = false; } } if op == 0x3C { t = !t; } }
                    rg[at + i] = if t { 1.0 } else { 0.0 };
                }
                continue;
            },
            0x2C => { for i in m { xa[i] = -1.0 - xb[i]; } },                // Flash turns every bit round
            0x2D => { for i in m { xa[i] = if xa[i] != 0.0 && xb[i] != 0.0 { 1.0 } else { 0.0 }; } },
            0x2E => { for i in m { xa[i] = if xa[i] != 0.0 || xb[i] != 0.0 { 1.0 } else { 0.0 }; } },
            0x2F => { for i in m { xa[i] = if (xa[i] != 0.0) != (xb[i] != 0.0) { 1.0 } else { 0.0 }; } },
            0x37 => { for i in m { xa[i] = if xb[i] != 0.0 { 1.0 } else { 0.0 }; } },
            0x38 => { for i in m { xa[i] = 0.0; } },                         // broken in Flash
            0x3D => { for i in n { var t = false; for k in ns { if xb[k * PBN + i] != 0.0 { t = true; } } for k in 4 { xa[k * PBN + i] = if t { 1.0 } else { 0.0 }; } } },
            0x3E => { for i in n { var t = true; for k in ns { if xb[k * PBN + i] == 0.0 { t = false; } } for k in 4 { xa[k * PBN + i] = if t { 1.0 } else { 0.0 }; } } },
            _ => { for i in 4 * PBN { xa[i] = xb[i]; } },
        }
        pb_store(o, n, all);
    }
    let p = pbp[q.out];
    for k in 4 { if k < p.nd as i64 { let at = ((p.reg as i64) * 4 + (p.dc[k] as i64)) * PBN; for i in n { xa[k * PBN + i] = rg[at + i]; } } else { let v: f32 = if k == 3 { 1.0 } else { 0.0 }; for i in n { xa[k * PBN + i] = v; } } }
}
fn int_bank(q: PbShader) -> i64 { q.ib as i64 }
fn pb_channels(run: i64) -> i64 { pbp[pbs[pb_runs[run].sh].out].nd as i64 }
fn pb_color(i: i64) -> u32 {                   // what came out for pixel i, as a pixel
    fn b(x: f32) -> u32 { if x > 0.0 { (min(x, 1.0) * 255.0 + 0.5) as! u32 } else { 0 } }
    let a = b(xa[3 * PBN + i]);
    (a << 24) | (min(a, b(xa[i])) << 16) | (min(a, b(xa[PBN + i])) << 8) | min(a, b(xa[2 * PBN + i]))
}
// Runs a shader over w by h pixels behind lay_at and appends the pixels to o.
fn pb_picture(run: i64, w: i64, h: i64, outside: bool, o: u32[>..]&) {
    pb_prepare(run);
    let inv = 1.0 / lay_at.sc;
    for y in h {
        var x = 0;
        while x < w {
            let n = min(PBN, w - x);
            pb_exec(run, (x + 0.5 - lay_at.ox) * inv, (y + 0.5 - lay_at.oy) * inv, inv, n, outside);
            for i in n { let c = pb_color(i); o.push(c); }
            x += n;
        }
    }
}
