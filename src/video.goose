// Embedded video: Sorenson's flavour of H.263. The code tables are those of
// h263-rs (Michael R. Welsh and contributors, MIT or Apache-2.0).
import std;
import math;
import swf;
import image;
import vp6;

// ---- code tables: length, code and value of each entry --------------------------

// Macroblock type * 4 + the two chroma flags; 255 is stuffing.
const MCBPC_I_CODES: i16[27] = [
    9, 1, 255, 6, 1, 17, 6, 2, 18, 6, 3, 19, 4, 1, 16, 3, 1, 13, 3, 2, 14, 3, 3, 15, 1, 1, 12];
const MCBPC_P_CODES: i16[75] = [
    11, 2, 20, 13, 12, 21, 13, 14, 22, 13, 15, 23, 9, 1, 255, 9, 2, 19, 9, 3, 18, 9, 4, 17, 9, 5, 7, 8, 3, 14, 8, 4, 13, 8, 5, 11,
    7, 3, 15, 7, 4, 10, 7, 5, 9, 7, 6, 6, 7, 7, 5, 6, 4, 16, 6, 5, 3, 5, 3, 12, 4, 2, 2, 4, 3, 1, 3, 2, 8, 3, 3, 4, 1, 1, 0];
const CBPY_CODES: i16[48] = [
    6, 2, 6, 6, 3, 9, 5, 2, 8, 5, 3, 4, 5, 4, 2, 5, 5, 1, 4, 3, 0, 4, 4, 12, 4, 5, 10, 4, 6, 14, 4, 7, 5, 4, 8, 13, 4, 9, 3, 4,
    10, 11, 4, 11, 7, 2, 3, 15];
// Motion, in half pixels; odd codes are the negative ones.
const MVD_CODES: i16[99] = [
    13, 4, 32,
    13, 6, 31, 12, 4, 30, 12, 6, 29, 12, 8, 28, 12, 10, 27, 12, 12, 26, 12, 14, 25, 11, 8, 24, 11, 10, 23, 11, 12, 22, 11, 14, 21,
    11, 16, 20, 11, 18, 19, 11, 20, 18, 11, 22, 17, 11, 24, 16, 11, 26, 15, 11, 28, 14, 11, 30, 13, 11, 32, 12, 11, 34, 11, 10,
    18, 10, 10, 20, 9, 10, 22, 8, 8, 6, 7, 8, 8, 6, 8, 10, 5, 7, 6, 4, 5, 2, 3, 4, 2, 2, 3, 2, 1, 1, 1, 0];
// Last flag << 12 | run << 5 | level; 9999 escapes to fixed lengths.
const TCOEF_CODES: i16[309] = [
    11, 4, 4130, 11, 5, 4099, 11, 6, 11, 11, 7, 10, 10, 4, 4993, 10, 5, 4961, 10, 6, 4929, 10, 7, 4897, 10, 8, 290, 10, 9, 258,
    10, 10, 226, 10, 11, 194, 10, 12, 162, 10, 13, 99, 10, 14, 67, 10, 15, 36, 11, 32, 12, 11, 33, 37, 11, 34, 737, 11, 35, 769,
    11, 36, 5025, 11, 37, 5057, 11, 38, 5089, 11, 39, 5121, 12, 80, 38, 12, 81, 68, 12, 82, 131, 12, 83, 163, 12, 84, 195, 12, 85,
    322, 12, 86, 801, 12, 87, 833, 12, 88, 5153, 12, 89, 5185, 12, 90, 5217, 12, 91, 5249, 12, 92, 5281, 12, 93, 5313, 12, 94,
    5345, 12, 95, 5377, 7, 3, 9999, 10, 32, 9, 10, 33, 8, 9, 17, 4865, 9, 18, 4833, 9, 19, 4801, 9, 20, 4769, 9, 21, 4737, 9, 22,
    4705, 9, 23, 4673, 9, 24, 4641, 9, 25, 4098, 9, 26, 705, 9, 27, 673, 9, 28, 641, 9, 29, 609, 9, 30, 577, 9, 31, 545, 9, 32,
    513, 9, 33, 481, 9, 34, 130, 9, 35, 98, 9, 36, 7, 9, 37, 6, 8, 19, 4609, 8, 20, 4577, 8, 21, 4545, 8, 22, 4513, 8, 23, 4481,
    8, 24, 4449, 8, 25, 4417, 8, 26, 4385, 8, 27, 449, 8, 28, 417, 8, 29, 66, 8, 30, 35, 8, 31, 5, 7, 16, 4353, 7, 17, 4321, 7,
    18, 4289, 7, 19, 4257, 7, 20, 385, 7, 21, 353, 7, 22, 321, 7, 23, 4, 6, 12, 4225, 6, 13, 4193, 6, 14, 4161, 6, 15, 4129, 6,
    16, 289, 6, 17, 257, 6, 18, 225, 6, 19, 193, 6, 20, 34, 6, 21, 3, 5, 11, 161, 5, 12, 129, 5, 13, 97, 4, 7, 4097, 2, 2, 1, 3,
    6, 33, 4, 14, 65, 4, 15, 2];

// Each table becomes a direct lookup of 13 bits: value << 4 | length, 0 for none.
var luts: i32[40960] = [0; 40960];
var luts_ready = false;
fn fill_lut(k: i64, codes: const i16[:], signed: bool) {
    var i = 0;
    while i < codes.len {
        let l = codes[i] as i64; let c = codes[i + 1] as i64; let v = codes[i + 2] as i64;
        i += 3;
        for j in 1 << (13 - l) { luts[k * 8192 + (c << (13 - l)) + j] = (v << 4 | l) as! i32; }
        if signed && v > 0 { for j in 1 << (13 - l) { luts[k * 8192 + (c + 1 << (13 - l)) + j] = (-v << 4 | l) as! i32; } }
    }
}
let L_I = 0; let L_P = 1; let L_Y = 2; let L_MV = 3; let L_TC = 4;

// ---- bits ------------------------------------------------------------------------

var vp = 0; var vbit = 0; var vend = 0;        // in D
var vfail = false;
fn vpeek(n: i64) -> i64 {
    var v = 0;
    for i in 5 { v = v << 8 | (if vp + i < vend { D[vp + i] as i64 } else { 0 }); }
    v >> (40 - vbit - n) & (1 << n) - 1
}
fn vskip(n: i64) { vbit += n; vp += vbit >> 3; vbit &= 7; if vp > vend + 4 { vfail = true; } }
fn vget(n: i64) -> i64 { let v = vpeek(n); vskip(n); v }
fn vcode(t: i64) -> i64 {
    let e = luts[t * 8192 + vpeek(13)] as i64;
    if e == 0 { vfail = true; return 0; }
    vskip(e & 15);
    e >> 4
}

// ---- pictures -----------------------------------------------------------------------

// Each stream keeps two pictures of three planes in `planes`: the reference
// and the one being built.
struct Film { ch: i32, w: i64, h: i64, mw: i64, mh: i64, cur: i64, off: i64, has: bool, bmp: i32, shown: i64, next: i64, model: i64, alpha: bool, gold: i64, gold_a: i64, ver: i64 }
var films: Film[>..];
var planes: u8[>..];
var mvs: i16[>..];                             // x, y of four vectors per macroblock
var dct: f32[64] = [0.0; 64];
const ZIGZAG: u8[64] = [0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
                        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63];
var basis: f32[64] = [0.0; 64];

fn plane_size(s: Film&) -> i64 { s.mw * s.mh * (if s.alpha { 640 } else { 384 }) }
fn plane(s: Film&, pic: i64, k: i64) -> i64 {    // where plane k of a picture starts
    let y = s.mw * s.mh * 256;
    s.off + pic * plane_size(s) + (match k { 0 => 0, 3 => y + y / 2, _ => y + (k - 1) * y / 4 })
}
fn idct_add(at_: i64, stride: i64, only_dc: bool) {
    if only_dc {
        let v = floor(dct[0] / 8.0 + 0.5) as i64;
        if v != 0 { for y in 8 { for x in 8 { let i = at_ + y * stride + x; planes[i] = clamp(planes[i] as i64 + v, 0, 255) as! u8; } } }
        dct[0] = 0.0;
        return;
    }
    var t: f32[64] = [0.0; 64];
    for v in 8 {
        for x in 8 { var a: f32 = 0.0; for u in 8 { a += dct[v * 8 + u] * basis[u * 8 + x]; } t[v * 8 + x] = a; }
    }
    for y in 8 {
        for x in 8 {
            var a: f32 = 0.0;
            for v in 8 { a += t[v * 8 + x] * basis[v * 8 + y]; }
            let i = at_ + y * stride + x;
            planes[i] = clamp(planes[i] as i64 + (floor(a + 0.5) as i64), 0, 255) as! u8;
        }
    }
    for &c in dct { c = 0.0; }
}
// Copies an 8 x 8 block of the reference, moved by half pixels, edges held.
fn motion(src: i64, dst: i64, w: i64, h: i64, bx: i64, by: i64, mx: i64, my: i64) {
    let sx = bx + (mx >> 1); let sy = by + (my >> 1);
    let hx = mx & 1; let hy = my & 1;
    let inside = sx >= 0 && sy >= 0 && sx + 9 <= w && sy + 9 <= h;
    for y in 8 {
        let d = dst + (by + y) * w + bx;
        let y0 = clamp(sy + y, 0, h - 1) * w; let y1 = clamp(sy + y + hy, 0, h - 1) * w;
        for x in 8 {
            let x0 = if inside { sx + x } else { clamp(sx + x, 0, w - 1) }; let x1 = if inside { x0 + hx } else { clamp(sx + x + hx, 0, w - 1) };
            let a = planes[src + y0 + x0] as i64;
            planes[d + x] = (if hx + hy == 0 { a } else if hy == 0 { (a + planes[src + y0 + x1] + 1) >> 1 } else if hx == 0 { (a + planes[src + y1 + x0] + 1) >> 1 }
                             else { (a + planes[src + y0 + x1] + planes[src + y1 + x0] + planes[src + y1 + x1] + 2) >> 2 }) as! u8;
        }
    }
}
fn median(a: i64, b: i64, c: i64) -> i64 { max(min(a, b), min(max(a, b), c)) }
fn mv_pred(s: Film&, mb: i64, k: i64, axis: i64) -> i64 {
    fn mv(mb: i64, k: i64, axis: i64) -> i64 { mvs[mb * 8 + k * 2 + axis] }
    let col = mb % s.mw; let top = mb < s.mw;
    let a = if k == 1 || k == 3 { mv(mb, k - 1, axis) } else if col == 0 { 0 } else { mv(mb - 1, k + 1, axis) };
    if k >= 2 { return median(a, mv(mb, 0, axis), mv(mb, 1, axis)); }
    let b = if top { a } else { mv(mb - s.mw, k + 2, axis) };
    let c = if col == s.mw - 1 { 0 } else if top { a } else { mv(mb - s.mw + 1, 2, axis) };
    median(a, b, c)
}
fn wrap_mv(v: i64) -> i64 { if v < -32 { v + 64 } else if v > 31 { v - 64 } else { v } }

// Reads a block's coefficients into `dct`; true if anything but DC is there.
fn block_in(intra: bool, coded: bool, q: i64, ver: i64) -> bool {
    var at_ = 0;
    if intra { let v = vget(8); dct[0] = (if v == 255 { 1024 } else { v * 8 }) as f32; at_ = 1; }
    if !coded { return false; }
    var ac = false;
    loop {
        let e = vcode(L_TC);
        if vfail { return ac; }
        var last = false; var run = 0; var level = 0;
        if e == 9999 {
            let n = if ver == 1 { if vget(1) == 1 { 11 } else { 7 } } else { 8 };
            last = vget(1) == 1; run = vget(6);
            level = vget(n);
            if level >> (n - 1) != 0 { level -= 1 << n; }
        } else {
            last = e >> 12 != 0; run = e >> 5 & 127; level = e & 31;
            if vget(1) == 1 { level = -level; }
        }
        at_ += run;
        if at_ > 63 { vfail = true; return ac; }
        let m = abs(level) * 2 * q + q - (if q % 2 == 0 { 1 } else { 0 });
        let z = ZIGZAG[at_];
        dct[z] = clamp(if level < 0 { -m } else { m }, -2048, 2047) as f32;
        if z > 0 { ac = true; }
        at_++;
        if last { break; }
    }
    ac
}

// Decodes one picture of stream k into its spare planes and makes it current.
fn decode_h263(k: i64, off: i64, end: i64) -> bool {
    if !luts_ready {
        luts_ready = true;
        fill_lut(L_I, MCBPC_I_CODES, false); fill_lut(L_P, MCBPC_P_CODES, false); fill_lut(L_Y, CBPY_CODES, false); fill_lut(L_MV, MVD_CODES, true); fill_lut(L_TC, TCOEF_CODES, false);
        for u in 8 { for x in 8 { basis[u * 8 + x] = (cos((2 * x + 1) * u * PI / 16.0) * (if u == 0 { sqrt(0.125) } else { 0.5 })) as f32; } }
    }
    vp = off; vbit = 0; vend = end; vfail = false;
    if vget(17) != 1 { return false; }
    let ver = vget(5);
    vget(8);
    var w = 0; var h = 0;
    match vget(3) { 0 => { w = vget(8); h = vget(8); }, 1 => { w = vget(16); h = vget(16); }, 2 => { w = 352; h = 288; }, 3 => { w = 176; h = 144; }, 4 => { w = 128; h = 96; }, 5 => { w = 320; h = 240; }, 6 => { w = 160; h = 120; }, _ => { return false; }, }
    let kind = vget(2);                        // 0 whole, 1 from the last, 2 the same but not referred to
    vget(1);
    var q = vget(5);
    while vget(1) == 1 { vget(8); if vfail { return false; } }
    if w < 1 || h < 1 || w * h > 16777216 { return false; }
    let s .= films[k];
    if s.w != w || s.h != h {
        if kind != 0 { return false; }
        s.w = w; s.h = h; s.mw = (w + 15) / 16; s.mh = (h + 15) / 16; s.has = false;
        s.off = planes.len; s.cur = 0;
        planes.resize(s.off + plane_size(s) * 2, 0);
    }
    if kind != 0 && !s.has { return false; }
    let ref = s.cur; let pic = 1 - s.cur;
    for i in plane_size(s) { planes[s.off + pic * plane_size(s) + i] = 0; }
    let count = s.mw * s.mh;
    mvs.clear(); mvs.resize(count * 8, 0);
    let lw = s.mw * 16; let lh = s.mh * 16;
    for mb in count {
        let mx = mb % s.mw; let my = mb / s.mw;
        var kind_ = 0; var cbpc = 0; var skip = false;
        if vfail || vp >= vend { skip = true; }
        else if kind != 0 && vget(1) == 1 { skip = true; }
        else {
            var c = vcode(if kind == 0 { L_I } else { L_P });
            while c == 255 && !vfail { if kind != 0 { vget(1); } c = vcode(if kind == 0 { L_I } else { L_P }); }
            kind_ = c >> 2; cbpc = c & 3;
        }
        let intra = !skip && (kind_ == 3 || kind_ == 4);
        var cbpy = 0;
        if !skip {
            cbpy = vcode(L_Y);
            if !intra { cbpy = 15 - cbpy; }
            if kind_ == 1 || kind_ == 4 || kind_ == 5 { q = clamp(q + (match vget(2) { 0 => -1, 1 => -2, 2 => 1, _ => 2 }), 1, 31); }
        }
        if !intra {
            if !skip {
                let four = kind_ == 2 || kind_ == 5;
                for b in (if four { 4 } else { 1 }) {
                    let x = wrap_mv(mv_pred(s, mb, b, 0) + vcode(L_MV)); let y = wrap_mv(mv_pred(s, mb, b, 1) + vcode(L_MV));
                    mvs[mb * 8 + b * 2] = x as! i16; mvs[mb * 8 + b * 2 + 1] = y as! i16;
                }
                if !four { for b in 1..4 { mvs[mb * 8 + b * 2] = mvs[mb * 8]; mvs[mb * 8 + b * 2 + 1] = mvs[mb * 8 + 1]; } }
            }
            var tx = 0; var ty = 0;
            for b in 4 {
                let vx = mvs[mb * 8 + b * 2] as i64; let vy = mvs[mb * 8 + b * 2 + 1] as i64;
                tx += vx; ty += vy;
                motion(plane(s, ref, 0), plane(s, pic, 0), lw, lh, mx * 16 + (b & 1) * 8, my * 16 + (b >> 1) * 8, vx, vy);
            }
            fn chroma_mv(t: i64) -> i64 { let a = abs(t); let f = a & 15; let r = (a >> 4) * 2 + (if f < 3 { 0 } else if f < 14 { 1 } else { 2 }); if t < 0 { -r } else { r } }
            let cx = chroma_mv(tx); let cy = chroma_mv(ty);
            for p in 1..3 { motion(plane(s, ref, p), plane(s, pic, p), lw / 2, lh / 2, mx * 8, my * 8, cx, cy); }
        }
        if skip || vfail { continue; }
        for b in 6 {
            let coded = if b < 4 { cbpy >> (3 - b) & 1 != 0 } else { cbpc >> (5 - b) & 1 != 0 };
            if !intra && !coded { continue; }
            let ac = block_in(intra, coded, q, ver);
            if b < 4 { idct_add(plane(s, pic, 0) + (my * 16 + (b >> 1) * 8) * lw + mx * 16 + (b & 1) * 8, lw, !ac); }
            else { idct_add(plane(s, pic, b - 3) + my * 8 * (lw / 2) + mx * 8, lw / 2, !ac); }
        }
    }
    s.has = true;
    if kind != 2 { s.cur = pic; }
    to_bitmap(s, pic);
    true
}
// BT.601, studio range, to the stream's bitmap.
fn to_bitmap(s: Film&, pic: i64) {
    if s.model >= 0 { s.w = min(chars[s.ch].bounds.x1 as i64 / 20, s.mw * 16); s.h = min(chars[s.ch].bounds.y1 as i64 / 20, s.mh * 16); }
    if s.bmp < 0 || bmps[s.bmp].w != s.w || bmps[s.bmp].h != s.h { s.bmp = new_bmp(s.w, s.h, s.alpha, 0xFF000000) as! i32; }
    let o = bmps[s.bmp].off;
    let lw = s.mw * 16; let cw = lw / 2;
    let py_ = plane(s, pic, 0); let pu = plane(s, pic, 1); let pv = plane(s, pic, 2); let pa = plane(s, pic, 3);
    for y in s.h {
        for x in s.w {
            let l = (planes[py_ + y * lw + x] as i64 - 16) * 76309;
            let u = planes[pu + (y / 2) * cw + x / 2] as i64 - 128; let v = planes[pv + (y / 2) * cw + x / 2] as i64 - 128;
            let r = clamp((l + 104597 * v + 32768) >> 16, 0, 255); let g = clamp((l - 25675 * u - 53279 * v + 32768) >> 16, 0, 255); let b = clamp((l + 132201 * u + 32768) >> 16, 0, 255);
            pix[o + y * s.w + x] = (0xFF000000 | r << 16 | g << 8 | b) as! u32;
            if s.alpha {
                // The colours come premultiplied already, give or take the coding.
                let a = planes[pa + y * lw + x] as i64;
                pix[o + y * s.w + x] = (a << 24 | min(r, a) << 16 | min(g, a) << 8 | min(b, a)) as! u32;
            }
        }
    }
}

// The bitmap of video character c at frame `num`, or -1 if there is none yet.
fn video_bmp(c: i64, num: i64) -> i64 {
    var k = -1;
    for i in films.len { if films[i].ch == c { k = i; } }
    if k < 0 { films.push(Film { ch: c as! i32, cur: -1, off: -1, bmp: -1, shown: -1, model: -1, gold: -1, gold_a: -1, .. }); k = films.len - 1; }
    if num < films[k].shown { films[k].next = 0; films[k].has = false; films[k].shown = -1; }
    if num == films[k].shown { return films[k].bmp; }
    // Every picture up to this one: each builds on the one before.
    var i = films[k].next;
    while i < vframes.len {
        let f = vframes[i];
        if f.ch == c { if f.num > num { break; } match chars[c].b { 2 => { decode_h263(k, f.off, f.end); }, 4, 5 => { decode_vp6(k, f.off, f.end, chars[c].b == 5); }, _ => {}, } }
        i++;
    }
    films[k].next = i;
    films[k].shown = num;
    films[k].bmp
}
