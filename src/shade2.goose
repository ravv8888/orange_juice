// Shader, ShaderData, ShaderJob, and shaders as filters and blend modes.
import std;
import math;
import strings;
import vm;
import display;
import image;
import raster;
import shade;
import avm2;
import nat_core;
import bytes2;
import stage2;
import disp2;

enum NatShade { ShaderData__setByteCode, ShaderJob_start, DisplayObject_set_blendShader }
var nat_shade: NatShade[>..];

// A value of the bytecode as Flash shows it: numbers in an array, whole ones as int.
fn pb_value(m: PbMeta, bare_int: bool) -> V {
    if m.ty == 12 { return st(mk(pbt[m.v0..m.v0 + m.vn])); }
    if m.ty == 8 && bare_int { return ival(pbv[m.v0] as i64); }
    let r = new_arr();
    for i in m.vn as i64 { let x = pbv[m.v0 + i]; arr_push(r, if x == floor(x) && abs(x) < 9.0e15 { ival(to_i32(x)) } else { num(x) }); }
    otag(r)
}
fn pb_name(a: i64, b: i64) -> i64 { at(pbt[a..b]) as i64 }
recursive fn get_at(v: V, a: i64) -> V { var q = q_pub(a); get_q(v, q) }
recursive fn set_at(v: V, a: i64, x: V) { var q = q_pub(a); set_q(v, q, x, false); }
recursive fn set_code(o: i64, v: V) -> V {
    if null_arg(v, "bytecode") { return un(); }
    let b = bas[obs[v.i].a];
    let s = pb_load(bh[b.off..b.off + b.len]);
    if s < 0 { return if pb_err == 1 { err0(ER_EOF, 2030) } else { err0(ER_ARG, 2004) }; }
    obs[o].a = s as! i32;
    let q = pbs[s];
    for i in q.m0..q.m0 + q.mn { let nm = pb_name(pbm[i].na, pbm[i].nb); set_at(otag(o), nm, pb_value(pbm[i], true)); }
    let nm = pb_name(q.na, q.nb);
    set_name(otag(o), "name", st(nm));
    var plain = 0; var tex = 0;
    for i in q.p0..q.p0 + q.pn {
        let p = pbp[i];
        if p.out || p.coord { continue; }
        let v = make1(lib_type("flash.display", if p.tex { "ShaderInput" } else { "ShaderParameter" }), 0);
        if thrown || v.t != OBJ { return un(); }
        if p.tex { set_slot_named(v.i, "_channels", ival(p.ch)); set_slot_named(v.i, "_index", ival(tex)); tex++; }
        else {
            set_slot_named(v.i, "_index", ival(plain)); plain++;
            set_slot_named(v.i, "_type", sval(PB_TYPES[p.ty]));
            for j in p.m0..p.m0 + p.mn {
                let key = pb_name(pbm[j].na, pbm[j].nb);
                let x = pb_value(pbm[j], false);
                set_at(v, key, x);
                if j == p.def as i64 && x.t == OBJ { set_slot_named(v.i, "_value", x); }
            }
        }
        let nm = pb_name(p.na, p.nb);
        set_name(v, "name", st(nm));
        set_at(otag(o), nm, v);
        if thrown { return un(); }
    }
    un()
}
fn is_lib(v: V, name: const u8[:]) -> bool { v.t == OBJ && obs[v.i].ty as i64 == lib_type("flash.display", name) }
fn pb_too_short(p: PbPar) -> i64 { let nm = pb_name(p.na, p.nb); err(ER_ARG, 2165, txt(nm), "", ""); -1 }
// Takes down what the shader's parameters are now; -1 if that cannot be done. The first
// images of a filter (one) or a blend (two: what is below, then the object) are given by who draws.
recursive fn shader_run(sh: V, given: i64) -> i64 {
    let dv = slot_named(sh.i, "_data");
    if dv.t != OBJ || obs[dv.i].kind != O_SHADER { return -1; }
    let s = obs[dv.i].a as i64;
    if s < 0 || s >= pbs.len { return -1; }
    let q = pbs[s];
    var r = PbRun { s as! i32, pb_sets.len, 0, pb_tex.len, 0 };
    var seen = 0;
    for i in q.p0..q.p0 + q.pn {
        let p = pbp[i];
        if p.out || p.coord { continue; }
        let nm = pb_name(p.na, p.nb);
        let v = get_at(dv, nm);
        if thrown { return -1; }
        if p.tex {
            var t = PbTex { idx: p.idx, ch: p.ch, .. };
            seen++;
            if seen <= given { t.kind = (if given == 2 && seen == 1 { TX_BACK } else { TX_LAYER }) as! u8; pb_tex.push(t); continue; }
            if is_lib(v, "ShaderInput") {
                let x = slot_named(v.i, "_input");
                if x.t == OBJ && obs[x.i].kind == O_BMPDATA { if obs[x.i].a >= 0 { t.kind = TX_BMP as! u8; t.id = obs[x.i].a; } }
                else if x.t == OBJ && (obs[x.i].kind == O_BYTES || obs[x.i].kind == O_VECTOR) {
                    t.w = clamp(to_i2(slot_named(v.i, "_width")), 0, 8192); t.h = clamp(to_i2(slot_named(v.i, "_height")), 0, 8192);
                    t.kind = TX_FLOATS as! u8; t.id = pb_floats.len;
                    let n = t.w * t.h * t.ch;
                    if obs[x.i].kind == O_BYTES {
                        let b = bas[obs[x.i].a];
                        if b.len < n * 4 { return pb_too_short(p); }
                        for k in n { let z = float_at(b.off + k * 4); pb_floats.push(z); }
                    } else {
                        let a = als[obs[x.i].a];
                        if a.len < n { return pb_too_short(p); }
                        for k in n { let z = num_of(sv[a.off + k]) as f32; pb_floats.push(z); }
                    }
                }
            }
            pb_tex.push(t);
            continue;
        }
        if p.ty == 12 { continue; }
        var x: f64[16] = [0.0; 16];
        let n = PB_COUNT[p.ty];
        if is_lib(v, "ShaderParameter") {
            let a = slot_named(v.i, "_value");
            if is_arr(a) { for k in min(n, arr_len(a.i)) { let z = arr_get(a.i, k); if z.t == HOLE { continue; } if z.t != INT && z.t != NUM { err0(ER_ARG, 2004); return -1; } x[k] = num_of(z); } }
        } else if p.def >= 0 { let m = pbm[p.def]; for k in min(n, m.vn as i64) { x[k] = pbv[m.v0 + k]; } }
        if !pb_isf(p.ty as i64) { for k in n { x[k] = if is_nan(x[k]) { 0.0 } else { trunc(clamp(x[k], -32768.0, 32767.0)) }; } }
        for k in n {
            let col = if p.mat == 2 { (p.reg as i64) * 4 + k } else if p.mat > 0 { (p.reg as i64 + k / (p.mat as i64)) * 4 + k % (p.mat as i64) } else if k < p.nd as i64 { (p.reg as i64) * 4 + (p.dc[k] as i64) } else { -1 };
            if col >= 0 { pb_sets.push(PbSet { col as! i32, x[k] as f32 }); }
        }
    }
    r.sn = pb_sets.len - r.s0; r.tn = pb_tex.len - r.t0;
    pb_runs.push(r);
    pb_runs.len - 1
}
fn float_at(p: i64) -> f32 {                   // little-endian
    let u = (bh[p] as i64) | ((bh[p + 1] as i64) << 8) | ((bh[p + 2] as i64) << 16) | ((bh[p + 3] as i64) << 24);
    let e = (u >> 23) & 255; let m = u & 0x7FFFFF;
    let v = if e == 255 { if m != 0 { 0.0 / 0.0 } else { 1.0 / 0.0 } } else if e == 0 { (m as f64) * pow(2.0, -149.0) } else { ((m + 0x800000) as f64) * pow(2.0, (e - 150) as f64) };
    (if u >= 0x80000000 { -v } else { v }) as f32
}
recursive fn job_start(o: i64, wait: bool) {
    let sh = slot_named(o, "_shader");
    if sh.t != OBJ { err0(ER_ARG, 2004); return; }
    let n0 = pb_runs.len; let n1 = pb_sets.len; let n2 = pb_tex.len; let n3 = pb_floats.len;
    let r = shader_run(sh, 0);
    if r >= 0 { job_run(o, r); }
    pb_runs.resize(n0); pb_sets.resize(n1); pb_tex.resize(n2); pb_floats.resize(n3);
    if thrown || r < 0 { return; }
    if !wait { push_req(4, o, 0, 0); }         // tells when it is done, on the next frame
}
recursive fn job_run(o: i64, r: i64) {
    let t = slot_named(o, "_target");
    let ch = pb_channels(r);
    lay_at = Layer { sc: 1.0, .. };
    let kind = if t.t == OBJ { obs[t.i].kind as i64 } else { -1 };
    if kind == O_BMPDATA {
        let k = obs[t.i].a as i64;
        if k < 0 || bmps[k].dead { err0(ER_ARG, 2015); return; }
        if ch < 3 { err0(ER_ARG, 2162); return; }
        var px: u32[>..] = [];
        pb_picture(r, bmps[k].w, bmps[k].h, false, px);
        for i in px.len { pix[bmps[k].off + i] = if bmps[k].alpha { px[i] } else { px[i] | 0xFF000000 }; }
        return;
    }
    if kind != O_BYTES && kind != O_VECTOR { err0(ER_ARG, 2004); return; }
    let w = clamp(to_i2(slot_named(o, "_width")), 0, 8192); let h = clamp(to_i2(slot_named(o, "_height")), 0, 8192);
    var f: f32[>..] = [];
    pb_prepare(r);
    for y in h { var x = 0; while x < w { let n = min(PBN, w - x); pb_exec(r, x + 0.5, y + 0.5, 1.0, n, false); for i in n { for k in ch { f.push(xa[k * PBN + i]); } } x += n; } }
    if kind == O_VECTOR {
        al_resize(obs[t.i].a, 0, un());
        for x in f { vec_push(t.i, num(x as f64)); }
        return;
    }
    let a = obs[t.i].a as i64;
    if bas[a].len < f.len * 4 && !ba_resize(a, f.len * 4) { err0(ER_ERROR, 1000); return; }
    for i in f.len { let u = gander_f32_bits(f[i] as f64) as i64; for k in 4 { bh[bas[a].off + i * 4 + k] = ((u >> (k * 8)) & 255) as! u8; } }
}
recursive fn native_shade(k: i64, this: V, b: i64, n: i64) -> V {
    let o = this.i as i64;
    match nat_shade[k] {
        ShaderData__setByteCode => { return set_code(o, R[b]); },
        ShaderJob_start => { job_start(o, n > 0 && to_b2(R[b])); },
        DisplayObject_set_blendShader => {
            let d = obs[o].a as i64;
            if d < 0 { return un(); }
            if R[b].t != OBJ { dos[d].bsh = 0; if dos[d].blend == 15 { dos[d].blend = 0; } return un(); }
            if slot_named(R[b].i, "_data").t != OBJ { return err(ER_TYPE, 2007, "data", "", ""); }
            let r = shader_run(R[b], 2);
            if r >= 0 { dos[d].bsh = (r + 1) as! i32; dos[d].blend = 15; }
        },
    }
    un()
}
