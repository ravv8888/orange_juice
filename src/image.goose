// Bitmaps: JPEG (baseline and progressive), PNG and the lossless SWF formats,
// decoded into one pool of premultiplied 0xAARRGGBB pixels.
import std;
import math;
import unpack;
import swf;

struct Bmp { off: i64, w: i64, h: i64, alpha: bool, dead: bool }
var bmps: Bmp[>..];
var pix: u32[>..];
struct FreeRun { off: i64, n: i64 }
var pix_free: FreeRun[>..<];

fn new_bmp(w: i64, h: i64, alpha: bool, c: u32) -> i64 {
    let n = w * h;
    var off = -1;
    for i in pix_free.len {
        if pix_free[i].n == n { off = pix_free[i].off; pix_free.swap_remove(i); break; }
    }
    if off < 0 { off = pix.len; pix.resize(off + n, c); }
    else { for i in n { pix[off + i] = c; } }
    bmps.push(Bmp { off, w, h, alpha, false });
    bmps.len - 1
}
fn free_bmp(b: i64) {
    if bmps[b].dead { return; }
    if bmps[b].w * bmps[b].h > 0 { pix_free.push(FreeRun { bmps[b].off, bmps[b].w * bmps[b].h }); }
    bmps[b].dead = true;
    bmps[b].w = 0;
    bmps[b].h = 0;
}

fn premul(c: u32) -> u32 {
    let a = c >> 24;
    if a == 255 { return c; }
    if a == 0 { return 0; }
    let r = ((c >> 16 & 255) * a + 127) / 255;
    let g = ((c >> 8 & 255) * a + 127) / 255;
    let b = ((c & 255) * a + 127) / 255;
    a << 24 | r << 16 | g << 8 | b
}
// The player divides alpha out with these factors, and scripts can see it.
const UNPREMUL: u32[256] = [
    0, 16678912, 8339456, 5559638, 4169728, 3335783, 2779819, 2386603, 2086230, 1855488, 1667892, 1518251, 1391151, 1285234, 1193302, 1111928,
    1043895, 981113, 927744, 879275, 834621, 795535, 759126, 726358, 695839, 668183, 642538, 618737, 596651, 576171, 555964, 538706, 522104, 506319,
    490557, 477321, 464038, 451353, 439544, 428244, 417582, 407500, 397768, 388535, 379630, 371117, 363179, 355235, 348050, 340965, 334052, 327038,
    321269, 315077, 309159, 303586, 298189, 293092, 287981, 283080, 278251, 273892, 269268, 265179, 261087, 256971, 253160, 249322, 245508, 242164,
    238575, 235245, 231859, 228848, 225785, 222712, 219616, 216827, 213985, 211432, 208835, 206075, 203750, 201196, 198895, 196223, 194301, 191987,
    189686, 187636, 185559, 183426, 181453, 179444, 177638, 175855, 174054, 171948, 170489, 168695, 166889, 165365, 163519, 162045, 160508, 158970,
    157429, 156150, 154610, 153081, 151803, 150511, 148986, 147709, 146420, 145116, 143868, 142586, 141545, 140277, 139194, 137957, 136954, 135676,
    134652, 133621, 132604, 131577, 130552, 129527, 128508, 127476, 126451, 125432, 124670, 123645, 122818, 121847, 121082, 120060, 119288, 118263,
    117502, 116720, 115967, 115195, 114424, 113655, 112893, 112125, 111356, 110563, 109811, 109048, 108287, 107766, 107004, 106236, 105724, 104953,
    104434, 103676, 102904, 102375, 101879, 101119, 100604, 99834, 99321, 98813, 98112, 97533, 97019, 96509, 95994, 95486, 94713, 94185, 93689, 93179,
    92667, 92149, 91643, 91129, 90621, 90068, 89597, 89342, 88829, 88318, 87804, 87294, 87034, 86523, 85994, 85499, 85245, 84732, 84222, 83956, 83450,
    82937, 82685, 82173, 81840, 81405, 80889, 80638, 80127, 79862, 79354, 79103, 78590, 78332, 78077, 77565, 77308, 76795, 76541, 76284, 75766, 75518,
    75262, 74748, 74493, 74238, 73691, 73470, 73214, 72959, 72447, 72189, 71935, 71671, 71166, 70911, 70651, 70399, 70140, 69886, 69615, 69116, 68861,
    68603, 68350, 68093, 67839, 67576, 67326, 67070, 66813, 66556, 66302, 66046, 65791, 65408];
fn unpremul(c: u32) -> u32 {
    let a = c >> 24;
    if a == 255 { return c; }
    let f = UNPREMUL[a];
    a << 24 | ((c >> 16 & 255) * f + 32768 >> 16 & 255) << 16 | ((c >> 8 & 255) * f + 32768 >> 16 & 255) << 8 | ((c & 255) * f + 32768 >> 16 & 255)
}

fn decode_lossless(tag: i64, p: i64, end: i64) -> i64 {
    var r = rd(p, end);
    let f = u8r(r);
    let w = u16r(r);
    let h = u16r(r);
    let nc = if f == 3 { u8r(r) + 1 } else { 0 };
    let b = new_bmp(w, h, tag == 36, 0);
    let o = bmps[b].off;
    var d: u8[>..] = [];
    inflate_zlib(D[min(r.p, end)..end], d);
    if f == 3 {
        let es = if tag == 36 { 4 } else { 3 };
        let stride = (w + 3) / 4 * 4;
        if d.len < nc * es { return b; }
        for y in h {
            for x in w {
                let i = nc * es + y * stride + x;
                if i >= d.len { break; }
                let c = d[i] as i64;
                if c >= nc { continue; }
                let e = c * es;
                let v = (d[e] as u32) << 16 | (d[e + 1] as u32) << 8 | d[e + 2];
                // Palette and 32-bit colours are stored premultiplied.
                pix[o + y * w + x] = if es == 4 { clamp_pm(v | (d[e + 3] as u32) << 24) } else { v | 0xFF000000 };
            }
        }
    } else if f == 4 {
        let stride = (w * 2 + 3) / 4 * 4;
        for y in h { for x in w {
            let i = y * stride + x * 2;
            if i + 1 >= d.len { break; }
            let v = (d[i] as u32) << 8 | d[i + 1];
            let cr = (v >> 10 & 31) * 255 / 31; let cg = (v >> 5 & 31) * 255 / 31; let cb = (v & 31) * 255 / 31;
            pix[o + y * w + x] = 0xFF000000 | cr << 16 | cg << 8 | cb;
        } }
    } else {
        for i in w * h {
            if i * 4 + 3 >= d.len { break; }
            let v = (d[i * 4 + 1] as u32) << 16 | (d[i * 4 + 2] as u32) << 8 | d[i * 4 + 3];
            pix[o + i] = if tag == 36 { clamp_pm(v | (d[i * 4] as u32) << 24) } else { v | 0xFF000000 };
        }
    }
    return b;
}
fn clamp_pm(c: u32) -> u32 {
    let a = c >> 24;
    a << 24 | min(a, c >> 16 & 255) << 16 | min(a, c >> 8 & 255) << 8 | min(a, c & 255)
}

// ---- JPEG --------------------------------------------------------------------

struct JH { max: i32[18], delta: i32[17], vals: u8[256], ok: bool }
struct JC { id: i64, h: i64, v: i64, q: i64, dc: i64, ac: i64, pred: i64, bw: i64, bh: i64, off: i64, on: bool, stride: i64, plane: i64 }
struct Jpeg { p: i64, end: i64, buf: u32, n: i64, eob: i64, w: i64, h: i64, nc: i64, mh: i64, mv: i64, restart: i64, prog: bool, adobe: i64, marker: bool }
const ZZ: u8[64] = [0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63];

fn jbits(j: Jpeg&, n: i64) -> i64 {
    while j.n < n {
        var v: u32 = 0;
        if !j.marker && j.p < j.end {
            v = D[j.p];
            if v == 255 {
                let q = if j.p + 1 < j.end { D[j.p + 1] } else { 0xD9 };
                if q == 0 { j.p += 2; } else { j.marker = true; v = 0; }
            } else { j.p++; }
        }
        j.buf = j.buf << 8 | v;
        j.n += 8;
    }
    j.n -= n;
    ((j.buf >> j.n) & ((1 << n) - 1)) as i64
}
fn jhuff(j: Jpeg&, h: JH&) -> i64 {
    var code = 0;
    for l in 1..17 {
        code = code << 1 | jbits(j, 1);
        if code <= h.max[l] { return h.vals[(code + h.delta[l]) & 255]; }
    }
    0
}
fn jext(j: Jpeg&, n: i64) -> i64 {
    if n == 0 { return 0; }
    let v = jbits(j, n);
    if v < 1 << (n - 1) { v - (1 << n) + 1 } else { v }
}
fn idct1(s: f32[:], o: i64, st: i64) {
    let s0 = s[o]; let s1 = s[o + st]; let s2 = s[o + 2 * st]; let s3 = s[o + 3 * st];
    let s4 = s[o + 4 * st]; let s5 = s[o + 5 * st]; let s6 = s[o + 6 * st]; let s7 = s[o + 7 * st];
    let c1: f32 = 0.49039264; let c2: f32 = 0.46193977; let c3: f32 = 0.41573481; let c4: f32 = 0.35355339;
    let c5: f32 = 0.27778512; let c6: f32 = 0.19134172; let c7: f32 = 0.09754516;
    let a0 = (s0 + s4) * c4; let a1 = (s0 - s4) * c4;
    let a2 = s2 * c2 + s6 * c6; let a3 = s2 * c6 - s6 * c2;
    let e0 = a0 + a2; let e3 = a0 - a2; let e1 = a1 + a3; let e2 = a1 - a3;
    let d0 = s1 * c1 + s3 * c3 + s5 * c5 + s7 * c7;
    let d1 = s1 * c3 - s3 * c7 - s5 * c1 - s7 * c5;
    let d2 = s1 * c5 - s3 * c1 + s5 * c7 + s7 * c3;
    let d3 = s1 * c7 - s3 * c5 + s5 * c3 - s7 * c1;
    s[o] = e0 + d0; s[o + 7 * st] = e0 - d0; s[o + st] = e1 + d1; s[o + 6 * st] = e1 - d1;
    s[o + 2 * st] = e2 + d2; s[o + 5 * st] = e2 - d2; s[o + 3 * st] = e3 + d3; s[o + 4 * st] = e3 - d3;
}

// Decodes one or two concatenated streams (tables first, then the image).
fn decode_jpeg(a: Span, b: Span) -> i64 {
    var qt: u16[256] = [0; 256];
    var hd: JH[8] = [JH { max: [-1; 18], delta: [0; 17], vals: [0; 256], ok: false }; 8];
    var c: JC[4] = [default<JC>(); 4];
    var coef: i16[>..] = [];
    var j = Jpeg { p: 0, end: 0, buf: 0, n: 0, eob: 0, w: 0, h: 0, nc: 0, mh: 1, mv: 1, restart: 0, prog: false, adobe: -1, marker: false };
    for part in 2 {
        let sp = if part == 0 { a } else { b };
        j.p = sp.a;
        j.end = min(sp.b, D.len);
        while j.p + 1 < j.end {
            if D[j.p] != 0xFF { j.p++; continue; }
            let m = D[j.p + 1];
            j.p += 2;
            if m == 0xFF { j.p--; continue; }
            if m == 0 || m == 0xD8 || m == 0xD9 || m >= 0xD0 && m <= 0xD7 || m == 1 { continue; }
            let e = j.p + be16(j.p);
            var p = j.p + 2;
            j.p = e;
            if e > j.end { break; }
            if m == 0xDB {
                while p < e {
                    let t = D[p]; p++;
                    for i in 64 {
                        let v = if t >> 4 != 0 { p += 2; be16(p - 2) } else { p++; if p - 1 < D.len { D[p - 1] as i64 } else { 0 } };
                        qt[(t & 3) as i64 * 64 + ZZ[i]] = v as! u16;
                    }
                }
            } else if m == 0xC4 {
                while p + 17 <= e {
                    let t = D[p]; p++;
                    let h .= hd[(t >> 4 & 1) as i64 * 4 + (t & 3)];
                    var code = 0; var k = 0;
                    let vp = p + 16;
                    for l in 1..17 {
                        let n = D[p + l - 1] as i64;
                        h.delta[l] = (k - code) as! i32;
                        code += n;
                        k += n;
                        h.max[l] = if n > 0 { (code - 1) as! i32 } else { -1 };
                        code <<= 1;
                    }
                    for i in min(k, 256) { if vp + i < D.len { h.vals[i] = D[vp + i]; } }
                    p = vp + k;
                }
            } else if m == 0xC0 || m == 0xC1 || m == 0xC2 {
                j.prog = m == 0xC2;
                j.h = be16(p + 1);
                j.w = be16(p + 3);
                j.nc = min(4, D[p + 5]);
                for i in j.nc {
                    let q = p + 6 + i * 3;
                    c[i].id = D[q];
                    c[i].h = max(1, D[q + 1] >> 4);
                    c[i].v = max(1, D[q + 1] & 15);
                    c[i].q = D[q + 2] & 3;
                    j.mh = max(j.mh, c[i].h);
                    j.mv = max(j.mv, c[i].v);
                }
                if j.w * j.h == 0 || j.w * j.h > 100000000 { return new_bmp(0, 0, false, 0); }
                coef.clear();
                for i in j.nc {
                    c[i].bw = (j.w + 8 * j.mh - 1) / (8 * j.mh) * c[i].h;
                    c[i].bh = (j.h + 8 * j.mv - 1) / (8 * j.mv) * c[i].v;
                    c[i].off = coef.len;
                    coef.resize(coef.len + c[i].bw * c[i].bh * 64, 0);
                }
            } else if m == 0xDD { j.restart = be16(p); }
            else if m == 0xEE && e - p >= 12 { j.adobe = D[p + 11]; }
            else if m == 0xDA {
                if j.nc == 0 { break; }
                let ns = D[p] as i64;
                var order: i64[4] = [0; 4];
                for i in min(ns, 4) {
                    for k in j.nc { if c[k].id == D[p + 1 + i * 2] { order[i] = k; } }
                    let t = D[p + 2 + i * 2];
                    c[order[i]].dc = t >> 4 & 3;
                    c[order[i]].ac = t & 3;
                }
                p += 1 + ns * 2;
                let ss = D[p] as i64;
                let se = min(63, D[p + 1]);
                let ah = D[p + 2] as i64 >> 4;
                let al = (D[p + 2] & 15) as i64;
                j.buf = 0; j.n = 0; j.eob = 0; j.marker = false;
                for i in 4 { c[i].pred = 0; }
                let single = ns == 1;
                let c0 = c[order[0]];
                let mw = if single { ((j.w * c0.h + j.mh - 1) / j.mh + 7) / 8 } else { (j.w + 8 * j.mh - 1) / (8 * j.mh) };
                let mhh = if single { ((j.h * c0.v + j.mv - 1) / j.mv + 7) / 8 } else { (j.h + 8 * j.mv - 1) / (8 * j.mv) };
                for mcu in mw * mhh {
                    if j.restart > 0 && mcu > 0 && mcu % j.restart == 0 {
                        while j.p + 1 < j.end && !(D[j.p] == 0xFF && D[j.p + 1] >= 0xD0 && D[j.p + 1] <= 0xD7) { if D[j.p] == 0xFF && D[j.p + 1] != 0 && D[j.p + 1] != 0xFF { break; } j.p++; }
                        if j.p + 1 < j.end && D[j.p + 1] >= 0xD0 && D[j.p + 1] <= 0xD7 { j.p += 2; }
                        j.buf = 0; j.n = 0; j.eob = 0; j.marker = false;
                        for i in 4 { c[i].pred = 0; }
                    }
                    let mx = mcu % mw; let my = mcu / mw;
                    for i in ns {
                        let k = order[i & 3];
                        let bh = if single { 1 } else { c[k].h };
                        let bv = if single { 1 } else { c[k].v };
                        for y in bv { for x in bh {
                            let bx = mx * bh + x; let by = my * bv + y;
                            if bx >= c[k].bw || by >= c[k].bh { continue; }
                            let o = c[k].off + (by * c[k].bw + bx) * 64;
                            jblock(j, c[k], hd, coef[o..o + 64], ss, se, ah, al);
                        } }
                    }
                }
            }
        }
    }
    if j.nc == 0 { return new_bmp(0, 0, false, 0); }
    var planes: u8[>..] = [];
    for i in j.nc {
        c[i].plane = planes.len;
        c[i].stride = c[i].bw * 8;
        planes.resize(planes.len + c[i].bw * c[i].bh * 64, 0);
        for by in c[i].bh { for bx in c[i].bw {
            let o = c[i].off + (by * c[i].bw + bx) * 64;
            var t: f32[64] = [0.0; 64];
            for k in 64 { t[k] = coef[o + k] * (qt[c[i].q * 64 + k] as f32); }
            for k in 8 { idct1(t, k * 8, 1); }
            for k in 8 { idct1(t, k, 8); }
            let dst = c[i].plane + by * 8 * c[i].stride + bx * 8;
            for k in 64 { planes[dst + (k >> 3) * c[i].stride + (k & 7)] = clamp((t[k] + 128.5) as i64, 0, 255) as! u8; }
        } }
    }
    let out = new_bmp(j.w, j.h, false, 0xFF000000);
    let o = bmps[out].off;
    var s: i64[4] = [0; 4];
    for y in j.h { for x in j.w {
        for i in j.nc { s[i] = planes[c[i].plane + y * c[i].v / j.mv * c[i].stride + x * c[i].h / j.mh]; }
        var r = s[0]; var g = s[0]; var bl = s[0];
        if j.nc >= 3 && j.adobe != 0 {
            let cb = s[1] - 128; let cr = s[2] - 128;
            r = clamp((s[0] * 65536 + 91881 * cr + 32768) >> 16, 0, 255);
            g = clamp((s[0] * 65536 - 22554 * cb - 46802 * cr + 32768) >> 16, 0, 255);
            bl = clamp((s[0] * 65536 + 116130 * cb + 32768) >> 16, 0, 255);
        } else if j.nc >= 3 { g = s[1]; bl = s[2]; }
        if j.nc == 4 { r = r * s[3] / 255; g = g * s[3] / 255; bl = bl * s[3] / 255; }
        pix[o + y * j.w + x] = (0xFF000000 | r << 16 | g << 8 | bl) as! u32;
    } }
    return out;
}
fn jblock(j: Jpeg&, c: JC&, hd: JH[:], b: i16[:], ss: i64, se: i64, ah: i64, al: i64) {
    if !j.prog {
        let t = jhuff(j, hd[c.dc]);
        c.pred += jext(j, t & 15);
        b[0] = c.pred as! i16;
        var k = 1;
        while k < 64 {
            let rs = jhuff(j, hd[4 + c.ac]);
            let n = rs & 15;
            if n == 0 { if rs < 0xF0 { break; } k += 16; continue; }
            k += rs >> 4;
            if k > 63 { break; }
            b[ZZ[k]] = jext(j, n) as! i16;
            k++;
        }
        return;
    }
    if ss == 0 {
        if ah == 0 { let t = jhuff(j, hd[c.dc]); c.pred += jext(j, t & 15); b[0] = (c.pred << al) as! i16; }
        else if jbits(j, 1) == 1 { b[0] = ((b[0] as i64) | 1 << al) as! i16; }
        return;
    }
    if ah == 0 {
        if j.eob > 0 { j.eob--; return; }
        var k = ss;
        while k <= se {
            let rs = jhuff(j, hd[4 + c.ac]);
            let r = rs >> 4; let n = rs & 15;
            if n == 0 {
                if r < 15 { j.eob = (1 << r) - 1; if r > 0 { j.eob += jbits(j, r); } break; }
                k += 16;
                continue;
            }
            k += r;
            if k > 63 { break; }
            b[ZZ[k]] = (jext(j, n) << al) as! i16;
            k++;
        }
        return;
    }
    let bit = 1 << al;
    var k = ss;
    if j.eob == 0 {
        while k <= se {
            let rs = jhuff(j, hd[4 + c.ac]);
            var r = rs >> 4;
            var v = 0;
            if rs & 15 == 0 {
                if r < 15 { j.eob = 1 << r; if r > 0 { j.eob += jbits(j, r); } break; }
            } else { v = if jbits(j, 1) == 1 { bit } else { -bit }; }
            while k <= se {
                let z .= b[ZZ[k]];
                if z != 0 {
                    if jbits(j, 1) == 1 && (z as i64) & bit == 0 { z += (if z > 0 { bit } else { -bit }) as! i16; }
                } else {
                    if r == 0 { if v != 0 { z = v as! i16; } k++; break; }
                    r--;
                }
                k++;
            }
        }
    }
    if j.eob > 0 {
        while k <= se {
            let z .= b[ZZ[k]];
            if z != 0 && jbits(j, 1) == 1 && (z as i64) & bit == 0 { z += (if z > 0 { bit } else { -bit }) as! i16; }
            k++;
        }
        j.eob--;
    }
}

// ---- PNG and GIF, for pictures that a movie loads or embeds -------------------

fn decode_png(a: i64, end: i64) -> i64 {
    var p = a + 8;
    var w = 0; var h = 0; var depth = 8; var ct = 6; var inter = 0;
    var z: u8[>..] = [];
    var pal: u32[256] = [0xFF000000; 256];
    while p + 12 <= end {
        let n = be32(p);
        let q = p + 8;
        if q + n > end { break; }
        let t = D[p + 4..p + 8];
        if t == "IHDR" { w = be32(q); h = be32(q + 4); depth = D[q + 8]; ct = D[q + 9]; inter = D[q + 12]; }
        else if t == "PLTE" { for i in min(256, n / 3) { pal[i] = 0xFF000000 | (D[q + i * 3] as u32) << 16 | (D[q + i * 3 + 1] as u32) << 8 | D[q + i * 3 + 2]; } }
        else if t == "tRNS" && ct == 3 { for i in min(256, n) { pal[i] = pal[i] & 0xFFFFFF | (D[q + i] as u32) << 24; } }
        else if t == "IDAT" { z.append(D[q..q + n]); }
        else if t == "IEND" { break; }
        p = q + n + 4;
    }
    if w <= 0 || h <= 0 || w * h > 100000000 || inter != 0 { return new_bmp(max(0, min(w, 1)), max(0, min(h, 1)), true, 0); }
    var d: u8[>..] = [];
    inflate_zlib(z, d);
    let ch = match ct { 0 => 1, 2 => 3, 3 => 1, 4 => 2, _ => 4 };
    let bpp = max(1, ch * depth / 8);
    let stride = (w * ch * depth + 7) / 8;
    d.resize(max(d.len, (stride + 1) * h), 0);
    let b = new_bmp(w, h, true, 0);
    let o = bmps[b].off;
    for y in h {
        let row = y * (stride + 1) + 1;
        let f = d[row - 1];
        for x in stride {
            let l: i64 = if x >= bpp { d[row + x - bpp] } else { 0 };
            let u: i64 = if y > 0 { d[row + x - stride - 1] } else { 0 };
            let ul: i64 = if y > 0 && x >= bpp { d[row + x - stride - 1 - bpp] } else { 0 };
            let add = match f {
                1 => l, 2 => u, 3 => (l + u) / 2,
                4 => { let e = l + u - ul; let pa = abs(e - l); let pb = abs(e - u); let pc = abs(e - ul); if pa <= pb && pa <= pc { l } else if pb <= pc { u } else { ul } },
                _ => 0,
            };
            d[row + x] = (d[row + x] + add) as! u8;
        }
        for x in w {
            var v: u32 = 0;
            if depth < 8 {
                let byte = d[row + x * depth / 8] as i64;
                let s = byte >> (8 - depth - x * depth % 8) & ((1 << depth) - 1);
                let g = (s * 255 / ((1 << depth) - 1)) as! u32;
                v = if ct == 3 { pal[s] } else { 0xFF000000 | g * 0x10101 };
            } else {
                let i = row + x * bpp;
                let st = depth / 8;
                v = match ct {
                    0 => 0xFF000000 | (d[i] as u32) * 0x10101,
                    2 => 0xFF000000 | (d[i] as u32) << 16 | (d[i + st] as u32) << 8 | d[i + 2 * st],
                    3 => pal[d[i]],
                    4 => (d[i + st] as u32) << 24 | (d[i] as u32) * 0x10101,
                    _ => (d[i + 3 * st] as u32) << 24 | (d[i] as u32) << 16 | (d[i + st] as u32) << 8 | d[i + 2 * st],
                };
            }
            pix[o + y * w + x] = premul(v);
        }
    }
    return b;
}
fn decode_gif(a: i64, end: i64) -> i64 {
    fn le(p: i64) -> i64 { if p + 1 < D.len { D[p] | D[p + 1] as i64 << 8 } else { 0 } }
    let sw = le(a + 6); let sh = le(a + 8);
    let fl = D[a + 10] as i64;
    let b = new_bmp(sw, sh, true, 0);
    var p = a + 13;
    var pal = p;
    if fl & 128 != 0 { p += 3 << ((fl & 7) + 1); }
    var trans = -1;
    while p < end {
        let k = D[p]; p++;
        if k == 0x21 {
            if D[p] == 0xF9 && D[p + 2] & 1 != 0 { trans = D[p + 5]; }
            p++;
            while p < end && D[p] != 0 { p += (D[p] as i64) + 1; }
            p++;
        } else if k == 0x2C {
            let x0 = le(p); let y0 = le(p + 2); let w = le(p + 4); let h = le(p + 6);
            let lf = D[p + 8] as i64;
            p += 9;
            if lf & 128 != 0 { pal = p; p += 3 << ((lf & 7) + 1); }
            let mc = D[p] as i64; p++;
            var data: u8[>..] = [];
            while p < end && D[p] != 0 { data.append(D[p + 1..min(end, p + 1 + (D[p] as i64))]); p += (D[p] as i64) + 1; }
            var pre: i32[4096] = [0; 4096]; var suf: u8[4096] = [0; 4096];
            for i in 256 { suf[i] = i as! u8; }
            var out: u8[>..] = [];
            var bits = Bits { 0, 0, 0 };
            var size = mc + 1; var next = (1 << mc) + 2; var prev = -1; var first: u8 = 0;
            var st: u8[>..<] = [];
            while out.len < w * h && bits.p <= data.len {
                var code = take_bits(bits, data, size);
                if code == 1 << mc { size = mc + 1; next = (1 << mc) + 2; prev = -1; continue; }
                if code == (1 << mc) + 1 || code > next { break; }
                let cur = code;
                if prev < 0 { first = suf[code]; out.push(first); prev = code; continue; }
                if code == next { st.push(first); code = prev; }
                while code >= 1 << mc { st.push(suf[code]); code = pre[code]; }
                first = suf[code];
                st.push(first);
                while st.len > 0 { let v = st.pop(); out.push(v); }
                if next < 4096 { pre[next] = prev as! i32; suf[next] = first; next++; if next == 1 << size && size < 12 { size++; } }
                prev = cur;
            }
            for i in out.len {
                var y = i / w; let x = i % w;
                if lf & 64 != 0 {
                    let n1 = (h + 7) / 8; let n2 = (h + 3) / 8; let n3 = (h + 1) / 4;
                    y = if y < n1 { y * 8 } else if y < n1 + n2 { (y - n1) * 8 + 4 } else if y < n1 + n2 + n3 { (y - n1 - n2) * 4 + 2 } else { (y - n1 - n2 - n3) * 2 + 1 };
                }
                if x0 + x >= sw || y0 + y >= sh || out[i] == trans { continue; }
                let c = pal + out[i] * 3 as i64;
                pix[bmps[b].off + (y0 + y) * sw + x0 + x] = 0xFF000000 | (D[c] as u32) << 16 | (D[c + 1] as u32) << 8 | D[c + 2];
            }
            break;
        } else { break; }
    }
    return b;
}
// What a run of D looks like: 1 JPEG, 2 PNG, 3 GIF, 0 none.
fn sniff(a: i64, b: i64) -> i64 {
    if b - a < 8 { return 0; }
    if D[a] == 0xFF && D[a + 1] == 0xD8 || D[a] == 0xFF && D[a + 1] == 0xD9 { 1 }
    else if D[a] == 0x89 && D[a + 1] == 'P' { 2 }
    else if D[a..a + 3] == "GIF" { 3 } else { 0 }
}
fn decode_any(a: i64, b: i64) -> i64 {
    match sniff(a, b) { 2 => decode_png(a, b), 3 => decode_gif(a, b), _ => decode_jpeg(Span { 0, 0 }, Span { a, b }) }
}

// The bitmap of a character, decoded on first use; -1 if there is none.
fn char_bmp(c: i64) -> i64 {
    if c < 0 || chars[c].kind != C_BITMAP { return -1; }
    if chars[c].done { return chars[c].a; }
    chars[c].done = true;
    let ch = chars[c];
    var b = -1;
    if ch.tag == 20 || ch.tag == 36 { b = decode_lossless(ch.tag, ch.off, ch.end); }
    else if ch.tag == 6 { b = decode_jpeg(jpeg_tables[ch.movie], Span { ch.off, ch.end }); }
    else if ch.tag == 21 { b = decode_any(ch.off, ch.end); }
    else {
        var r = rd(ch.off, ch.end);
        let n = u32r(r);
        if ch.tag == 90 { u16r(r); }
        let e = min(r.p + n, ch.end);
        b = decode_any(r.p, e);
        let w = bmps[b].w; let h = bmps[b].h;
        if e < ch.end && w * h > 0 && sniff(r.p, e) <= 1 {
            var al: u8[>..] = [];
            inflate_zlib(D[e..ch.end], al);
            if al.len >= w * h {
                bmps[b].alpha = true;
                for i in w * h { let p .= pix[bmps[b].off + i]; p = clamp_pm(p & 0xFFFFFF | (al[i] as u32) << 24); }
            }
        }
    }
    chars[c].a = b;
    return b;
}
