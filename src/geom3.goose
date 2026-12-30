// Matrix3D and PerspectiveProjection.
import std;
import math;
import vm;
import display;
import abc;
import avm2;
import nat_core;
import stage2;
import disp2;

enum NatGeom {
    Matrix3D_get_rawData, Matrix3D_set_rawData, Matrix3D_get_position, Matrix3D_set_position, Matrix3D_identity, Matrix3D_transpose, Matrix3D_get_determinant, Matrix3D_invert, Matrix3D_append, Matrix3D_appendTranslation, Matrix3D_appendScale,
    Matrix3D_appendRotation, Matrix3D_prepend, Matrix3D_prependTranslation, Matrix3D_prependScale, Matrix3D_deltaTransformVector, Matrix3D_transformVector, Matrix3D_transformVectors, Matrix3D_decompose, Matrix3D_recompose, Matrix3D_copyRowFrom,
    Matrix3D_copyRowTo, Matrix3D_copyColumnFrom, Matrix3D_copyColumnTo, Matrix3D_copyRawDataFrom, Matrix3D_copyRawDataTo, Matrix3D_copyFrom, Matrix3D_copyToMatrix3D, Matrix3D_clone,
    PerspectiveProjection_get_fieldOfView, PerspectiveProjection_set_fieldOfView, PerspectiveProjection_get_focalLength, PerspectiveProjection_set_focalLength, PerspectiveProjection_get_projectionCenter,
    PerspectiveProjection_set_projectionCenter, PerspectiveProjection_toMatrix3D,
}
var nat_geom: NatGeom[>..];
struct M4 { m: f32[16] }
var m4s: M4[>..];
fn ident4() -> M4 { var r = M4 { [0.0; 16] }; for i in 4 { r.m[i * 5] = 1.0; } r }
fn move4(x: f64, y: f64, z: f64) -> M4 { var r = ident4(); r.m[12] = x as f32; r.m[13] = y as f32; r.m[14] = z as f32; r }
fn scale4(x: f64, y: f64, z: f64) -> M4 { var r = ident4(); r.m[0] = x as f32; r.m[5] = y as f32; r.m[10] = z as f32; r }
fn mul4(a: M4, b: M4) -> M4 {
    var r = M4 { [0.0; 16] };
    for c in 4 { for w in 4 { r.m[c * 4 + w] = a.m[w] * b.m[c * 4] + a.m[4 + w] * b.m[c * 4 + 1] + a.m[8 + w] * b.m[c * 4 + 2] + a.m[12 + w] * b.m[c * 4 + 3]; } }
    r
}
fn flip4(a: M4) -> M4 { var r = a; for i in 4 { for j in 4 { r.m[i * 4 + j] = a.m[j * 4 + i]; } } r }
fn d3(a: f32, b: f32, c: f32, d: f32, e: f32, f: f32, g: f32, h: f32, i: f32) -> f32 { a * (e * i - h * f) - d * (b * i - h * c) + g * (b * f - e * c) }
fn det4(q: M4) -> f32 {
    let m = q.m;
    if m[3] == 0.0 && m[7] == 0.0 && m[11] == 0.0 { return d3(m[0], m[1], m[2] * m[15], m[4], m[5], m[6] * m[15], m[8], m[9], m[10] * m[15]); }
    m[0] * d3(m[5], m[6], m[7], m[9], m[10], m[11], m[13], m[14], m[15]) - m[4] * d3(m[1], m[2], m[3], m[9], m[10], m[11], m[13], m[14], m[15])
        + m[8] * d3(m[1], m[2], m[3], m[5], m[6], m[7], m[13], m[14], m[15]) - m[12] * d3(m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11])
}
fn inv4(q: M4) -> M4, bool {
    let det = det4(q);
    if !(abs(det) > 0.00000000001) { return q, false; }
    let d: f32 = 1.0 / det;
    var r = q;
    // Cofactors, transposed; a's index is by column.
    for c in 4 { for w in 4 {
        var s: f32[9] = [0.0; 9];
        var k = 0;
        for i in 4 { if i == w { continue; } for j in 4 { if j == c { continue; } s[k] = q.m[i * 4 + j]; k++; } }
        let v = d3(s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8]);
        r.m[c * 4 + w] = d * (if (c + w) % 2 == 0 { v } else { -v });
    } }
    return r, true;
}
struct V4 { x: f64, y: f64, z: f64, w: f64 }
fn vec4(v: V) -> V4 { let o = v.i; V4 { fld(o, "x"), fld(o, "y"), fld(o, "z"), fld(o, "w") } }
recursive fn vec4_ob(a: f64, b: f64, c: f64, d: f64) -> V { R.push(num(a)); R.push(num(b)); R.push(num(c)); R.push(num(d)); make1(lib_type("flash.geom", "Vector3D"), 4) }
recursive fn put4(v: V, a: f64, b: f64, c: f64, d: f64) { set_slot_named(v.i, "x", num(a)); set_slot_named(v.i, "y", num(b)); set_slot_named(v.i, "z", num(c)); set_slot_named(v.i, "w", num(d)); }
fn m4_ob(m: M4) -> V { let t = lib_type("flash.geom", "Matrix3D"); class_of_type(t); let o = new_ob(t); m4s.push(m); obs[o].a = (m4s.len - 1) as! i32; otag(o) }
fn style_of(s: V) -> i64 { if s.t != STR { return -1; } let t = txt(s.i); if t == "eulerAngles" { 0 } else if t == "axisAngle" { 1 } else if t == "quaternion" { 2 } else { -1 } }
recursive fn vec_resize(o: i64, n: i64) { set_name(otag(o), "length", ival(n)); }
recursive fn native_geom(k: i64, this: V, b: i64, n: i64) -> V {
    if this.t != OBJ { return un(); }
    let o = this.i as i64;
    let z = nat_geom[k];
    if obs[o].kind != O_MATRIX3D { return persp(z, o, b, n); }
    let i = obs[o].a;
    let m = m4s[i];
    fn d(x: f32) -> f64 { x as f64 }
    match z {
        Matrix3D_get_rawData => { let v = new_vector(t_number); for j in 16 { vec_push(v, num(d(m.m[j]))); } return otag(v); },
        Matrix3D_set_rawData => { if R[b].t == OBJ && item_count(R[b].i) == 16 { for j in 16 { m4s[i].m[j] = num_of(item_at(R[b].i, j)) as f32; } } },
        Matrix3D_identity => { m4s[i] = ident4(); }, Matrix3D_transpose => { m4s[i] = flip4(m); }, Matrix3D_get_determinant => { return num(d(det4(m))); },
        Matrix3D_invert => { let r, ok = inv4(m); if ok { m4s[i] = r; } return boo(ok); }, Matrix3D_clone => { return m4_ob(m); },
        Matrix3D_get_position => { return vec4_ob(d(m.m[12]), d(m.m[13]), d(m.m[14]), 0.0); }, Matrix3D_set_position => { if R[b].t == OBJ { let v = vec4(R[b]); m4s[i].m[12] = v.x as f32; m4s[i].m[13] = v.y as f32; m4s[i].m[14] = v.z as f32; } },
        Matrix3D_append => { if null_arg(R[b], "lhs") { return un(); } m4s[i] = mul4(m4s[obs[R[b].i].a], m); }, Matrix3D_prepend => { if null_arg(R[b], "rhs") { return un(); } m4s[i] = mul4(m, m4s[obs[R[b].i].a]); },
        Matrix3D_appendTranslation => { m4s[i].m[12] += an(b, 0) as f32; m4s[i].m[13] += an(b, 1) as f32; m4s[i].m[14] += an(b, 2) as f32; }, Matrix3D_prependTranslation => { m4s[i] = mul4(m, move4(an(b, 0), an(b, 1), an(b, 2))); },
        Matrix3D_appendScale, Matrix3D_prependScale => {
            if an(b, 0) == 0.0 || an(b, 1) == 0.0 || an(b, 2) == 0.0 { return err0(ER_ARG, 2183); }
            let s = scale4(an(b, 0), an(b, 1), an(b, 2));
            let after = match z { Matrix3D_appendScale => true, _ => false };
            m4s[i] = if after { mul4(s, m) } else { mul4(m, s) };
        },
        Matrix3D_appendRotation => {
            if null_arg(R[b + 1], "axis") { return un(); }
            let p = if aa(b, n, 2).t == OBJ { vec4(R[b + 2]) } else { V4 { 0.0, 0.0, 0.0, 0.0 } };
            let a = an(b, 0) * PI / 180.0; let c = cos(a); let s = sin(a);
            var v = vec4(R[b + 1]);
            var x2 = v.x * v.x; var y2 = v.y * v.y; var z2 = v.z * v.z;
            let ls = x2 + y2 + z2;
            if ls != 0.0 { let l = sqrt(ls); v.x /= l; v.y /= l; v.z /= l; x2 /= ls; y2 /= ls; z2 /= ls; }
            let q = 1.0 - c;
            let f: f64[16] = [x2 + (y2 + z2) * c, v.x * v.y * q + v.z * s, v.x * v.z * q - v.y * s, 0.0, v.x * v.y * q - v.z * s, y2 + (x2 + z2) * c, v.y * v.z * q + v.x * s, 0.0, v.x * v.z * q + v.y * s, v.y * v.z * q - v.x * s, z2 + (x2 + y2) * c, 0.0,
                (p.x * (y2 + z2) - v.x * (p.y * v.y + p.z * v.z)) * q + (p.y * v.z - p.z * v.y) * s, (p.y * (x2 + z2) - v.y * (p.x * v.x + p.z * v.z)) * q + (p.z * v.x - p.x * v.z) * s, (p.z * (x2 + y2) - v.z * (p.x * v.x + p.y * v.y)) * q + (p.x * v.y - p.y * v.x) * s, 1.0];
            var t = ident4();
            for j in 16 { t.m[j] = f[j] as f32; }
            m4s[i] = mul4(t, m);
        },
        Matrix3D_deltaTransformVector, Matrix3D_transformVector => {
            if null_arg(R[b], "vector") { return un(); }
            let v = vec4(R[b]); let x = v.x as f32; let y = v.y as f32; let zz = v.z as f32;
            let whole_ = match z { Matrix3D_transformVector => true, _ => false };
            var r: f32[4] = [0.0; 4];
            for j in 4 { r[j] = m.m[j] * x + m.m[4 + j] * y + m.m[8 + j] * zz + (if whole_ { m.m[12 + j] } else { 0.0 }); }
            return vec4_ob(d(r[0]), d(r[1]), d(r[2]), d(r[3]));
        },
        Matrix3D_transformVectors => {
            if null_arg(R[b], "vin") || null_arg(R[b + 1], "vout") { return un(); }
            let vi = R[b].i; let vo = R[b + 1].i;
            let cnt = item_count(vi) / 3 * 3;
            if cnt > item_count(vo) { vec_resize(vo, cnt); if thrown { return un(); } }
            var j = 0;
            while j < cnt {
                let x = num_of(item_at(vi, j)); let y = num_of(item_at(vi, j + 1)); let w = num_of(item_at(vi, j + 2));
                for q in 3 { let r = d(m.m[q]) * x + d(m.m[4 + q]) * y + d(m.m[8 + q]) * w + d(m.m[12 + q]); sv[als[obs[vo].a].off + j + q] = num(r); }
                j += 3;
            }
        },
        Matrix3D_copyRowFrom, Matrix3D_copyRowTo, Matrix3D_copyColumnFrom, Matrix3D_copyColumnTo => {
            let c = au(b, 0);
            if null_arg(R[b + 1], "vector3D") { return un(); }
            if c > 3 { return err0(ER_ARG, 2004); }
            let row = match z { Matrix3D_copyRowFrom, Matrix3D_copyRowTo => true, _ => false };
            let from = match z { Matrix3D_copyRowFrom, Matrix3D_copyColumnFrom => true, _ => false };
            let st_ = if row { 4 } else { 1 }; let b0 = if row { c } else { c * 4 };
            if from { let v = vec4(R[b + 1]); m4s[i].m[b0] = v.x as f32; m4s[i].m[b0 + st_] = v.y as f32; m4s[i].m[b0 + st_ * 2] = v.z as f32; m4s[i].m[b0 + st_ * 3] = v.w as f32; }
            else { put4(R[b + 1], d(m.m[b0]), d(m.m[b0 + st_]), d(m.m[b0 + st_ * 2]), d(m.m[b0 + st_ * 3])); }
        },
        Matrix3D_copyFrom => { if null_arg(R[b], "source") { return un(); } m4s[i] = m4s[obs[R[b].i].a]; }, Matrix3D_copyToMatrix3D => { if null_arg(R[b], "dest") { return un(); } m4s[obs[R[b].i].a] = m; },
        Matrix3D_copyRawDataFrom => {
            if null_arg(R[b], "source") { return un(); }
            let ix = au(b, 1);
            if ix + 16 > item_count(R[b].i) { return err0(ER_ARG, 2004); }
            var r = m;
            for j in 16 { r.m[j] = num_of(item_at(R[b].i, ix + j)) as f32; }
            m4s[i] = if ab(b, 2) { flip4(r) } else { r };
        },
        Matrix3D_copyRawDataTo => {
            if null_arg(R[b], "dest") { return un(); }
            let ix = au(b, 1); let v = R[b].i;
            if ix + 16 > item_count(v) { vec_resize(v, ix + 16); if thrown { return un(); } }
            let r = if ab(b, 2) { flip4(m) } else { m };
            for j in 16 { sv[als[obs[v].a].off + ix + j] = num(d(r.m[j])); }
        },
        Matrix3D_decompose => {
            if R[b].t != STR { return err(ER_TYPE, 2007, "orientationStyle", "", ""); }
            let st_ = style_of(R[b]);
            if st_ < 0 { return err(ER_ERROR, 2187, txt(R[b].i), "", ""); }
            var a: f64[16] = [0.0; 16];
            for j in 16 { a[j] = d(m.m[j]); }
            let sx = sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]); let sy = sqrt(a[4] * a[4] + a[5] * a[5] + a[6] * a[6]); var sz = sqrt(a[8] * a[8] + a[9] * a[9] + a[10] * a[10]);
            if a[0] * (a[5] * a[10] - a[6] * a[9]) - a[1] * (a[4] * a[10] - a[6] * a[8]) + a[2] * (a[4] * a[9] - a[5] * a[8]) < 0.0 { sz = -sz; }
            for j in 3 { a[j] /= sx; a[4 + j] /= sy; a[8 + j] /= sz; }
            var r = V4 { 0.0, 0.0, 0.0, 0.0 };
            if st_ == 1 {
                r.w = acos((a[0] + a[5] + a[10] - 1.0) / 2.0);
                let l = sqrt((a[6] - a[9]) * (a[6] - a[9]) + (a[8] - a[2]) * (a[8] - a[2]) + (a[1] - a[4]) * (a[1] - a[4]));
                if l != 0.0 { r.x = (a[6] - a[9]) / l; r.y = (a[8] - a[2]) / l; r.z = (a[1] - a[4]) / l; }
            } else if st_ == 2 {
                let t = a[0] + a[5] + a[10];
                if t > 0.0 { r.w = sqrt(1.0 + t) / 2.0; r.x = (a[6] - a[9]) / (4.0 * r.w); r.y = (a[8] - a[2]) / (4.0 * r.w); r.z = (a[1] - a[4]) / (4.0 * r.w); }
                else if a[0] > a[5] && a[0] > a[10] { r.x = sqrt(1.0 + a[0] - a[5] - a[10]) / 2.0; r.w = (a[6] - a[9]) / (4.0 * r.x); r.y = (a[1] + a[4]) / (4.0 * r.x); r.z = (a[8] + a[2]) / (4.0 * r.x); }
                else if a[5] > a[10] { r.y = sqrt(1.0 + a[5] - a[0] - a[10]) / 2.0; r.x = (a[1] + a[4]) / (4.0 * r.y); r.w = (a[8] - a[2]) / (4.0 * r.y); r.z = (a[6] + a[9]) / (4.0 * r.y); }
                else { r.z = sqrt(1.0 + a[10] - a[0] - a[5]) / 2.0; r.x = (a[8] + a[2]) / (4.0 * r.z); r.y = (a[6] + a[9]) / (4.0 * r.z); r.w = (a[1] - a[4]) / (4.0 * r.z); }
            } else {
                r.y = asin(-a[2]);
                if a[2] != 1.0 && a[2] != -1.0 { r.x = atan2(a[6], a[10]); r.z = atan2(a[1], a[0]); } else { r.x = atan2(a[4], a[5]); }
            }
            let v = new_vector(lib_type("flash.geom", "Vector3D"));
            let p1 = vec4_ob(a[12], a[13], a[14], 0.0); vec_push(v, p1);
            let p2 = vec4_ob(r.x, r.y, r.z, r.w); vec_push(v, p2);
            let p3 = vec4_ob(sx, sy, sz, 0.0); vec_push(v, p3);
            return otag(v);
        },
        Matrix3D_recompose => {
            if null_arg(R[b], "components") { return un(); }
            if aa(b, n, 1).t != STR { return err(ER_TYPE, 2007, "orientationStyle", "", ""); }
            let st_ = style_of(R[b + 1]);
            if st_ < 0 { return err(ER_ERROR, 2187, txt(R[b + 1].i), "", ""); }
            for j in 3 { if j >= item_count(R[b].i) || item_at(R[b].i, j).t != OBJ { return boo(false); } }
            let t = vec4(item_at(R[b].i, 0)); let r = vec4(item_at(R[b].i, 1)); let s = vec4(item_at(R[b].i, 2));
            var a: f64[16] = [0.0; 16];
            if st_ == 0 {
                let cx = cos(r.x); let cy = cos(r.y); let cz = cos(r.z); let sx = sin(r.x); let sy = sin(r.y); let sz = sin(r.z);
                a[0] = cy * cz; a[1] = cy * sz; a[2] = -sy; a[4] = sx * sy * cz - cx * sz; a[5] = sx * sy * sz + cx * cz; a[6] = sx * cy; a[8] = cx * sy * cz + sx * sz; a[9] = cx * sy * sz - sx * cz; a[10] = cx * cy;
            } else {
                var x = r.x; var y = r.y; var q = r.z; var w = r.w;
                if st_ == 1 { let h = sin(w / 2.0); x *= h; y *= h; q *= h; w = cos(w / 2.0); }
                a[0] = 1.0 - 2.0 * y * y - 2.0 * q * q; a[1] = 2.0 * x * y + 2.0 * w * q; a[2] = 2.0 * x * q - 2.0 * w * y; a[4] = 2.0 * x * y - 2.0 * w * q; a[5] = 1.0 - 2.0 * x * x - 2.0 * q * q; a[6] = 2.0 * y * q + 2.0 * w * x;
                a[8] = 2.0 * x * q + 2.0 * w * y; a[9] = 2.0 * y * q - 2.0 * w * x; a[10] = 1.0 - 2.0 * x * x - 2.0 * y * y;
            }
            a[15] = 1.0;
            var rm = ident4();
            for j in 16 { rm.m[j] = a[j] as f32; }
            m4s[i] = mul4(move4(t.x, t.y, t.z), mul4(rm, scale4(s.x, s.y, s.z)));
            return boo(true);
        },
        _ => {},
    }
    un()
}
recursive fn persp(z: NatGeom, o: i64, b: i64, n: i64) -> V {
    let d = ob_do(slot_named(o, "displayObject"));
    let w = if d > 0 { stage_w / 20.0 } else { 500.0 };
    let fov = fld(o, "fov");
    let focal = ((w as f32) / 2.0) * (tan((PI - fov * PI / 180.0) / 2.0) as f32);
    match z {
        PerspectiveProjection_get_fieldOfView => { return num(fov); },
        PerspectiveProjection_set_fieldOfView => { let v = an(b, 0); if v <= 0.0 || v >= 180.0 { return err0(ER_ARG, 2182); } set_slot_named(o, "fov", num(v)); },
        PerspectiveProjection_get_focalLength => { return num(focal as f64); },
        PerspectiveProjection_set_focalLength => { let v = an(b, 0); if v <= 0.0 { let s = num_s(v); return err(ER_ARG, 2186, txt(s), "", ""); } set_slot_named(o, "fov", num(atan(w / 2.0 / v) * 180.0 / PI * 2.0)); },
        PerspectiveProjection_get_projectionCenter => { let c = slot_named(o, "center"); return if c.t == OBJ { point2(fld(c.i, "x"), fld(c.i, "y")) } else { nul() }; },
        PerspectiveProjection_set_projectionCenter => { if null_arg(R[b], "point") { return un(); } let p = point2(fld(R[b].i, "x"), fld(R[b].i, "y")); set_slot_named(o, "center", p); },
        _ => { var r = M4 { [0.0; 16] }; r.m[0] = focal; r.m[5] = focal; r.m[10] = 1.0; r.m[11] = 1.0; return m4_ob(r); },
    }
    un()
}

// Accessors of classes whose work is not done here: values are kept as they are set.
recursive fn native_bag(k: i64, this: V, b: i64, me: i64) -> V {
    if this.t != OBJ { return un(); }
    let t = mets[me].tname;
    if t < 0 { return un(); }
    let key = 2 * (KEY_BOUND as i64) + (trs[t].name as i64);
    if k == 1 { dhide(this.i, key, R[b]); return un(); }
    let i = dfind(this.i, key);
    if i >= 0 { return dps[i].val; }
    let r = mets[me].ret;
    if r <= 0 { return un(); }
    let y = mn_type(r, abs_[mets[me].abc].dom);
    if y == t_int || y == t_uint { ival(0) } else if y == t_number { num(0.0) } else if y == t_boolean { boo(false) } else { nul() }
}
