// An MPEG Layer III decoder, translated to Goose from minimp3 (CC0,
// github.com/lieff/minimp3) and reduced to what SWF files need.
import std;
import math;
import swf;
import mp3_tables;

struct Gr { len23: i64, big: i64, gain: i64, scf_comp: i64, btype: i64, mixed: bool, tab: i64[3], reg: i64[3], sub: i64[3], pre: bool, scale: i64, c1: i64, scfsi: i64, kind: u8, row: i64, nlong: i64, nshort: i64 }
struct Dec { hdr: u8[4], reserv: u8[512], nres: i64, overlap: f32[576], qmf: f32[960] }
var dec: Dec;
var gr: Gr[4];
var grbuf: f32[1152];
var scfs: f32[40];
var lins: f32[2112];
var ist: u8[78];
var mbits: u8[4096];                           // the reservoir plus this frame
var mpos = 0; var mlimit = 0;
var ppcm: f32[2304];

fn mget(n: i64) -> i64 {
    mpos += n;
    if mpos > mlimit { return 0; }
    var v = 0;
    var p = mpos - n;
    var left = n;
    while left > 0 {
        let k = min(left, 8 - (p & 7));
        v = v << k | (mbits[p >> 3 & 4095] as i64) >> (8 - (p & 7) - k) & ((1 << k) - 1);
        p += k; left -= k;
    }
    v
}
fn m1() -> bool { dec.hdr[1] & 8 != 0 }
fn mono() -> bool { dec.hdr[3] & 0xC0 == 0xC0 }
fn sfb(g: Gr&, i: i64) -> i64 { match g.kind { 0 => SCF_LONG[g.row * 23 + min(i, 22)], 1 => SCF_SHORT[g.row * 40 + min(i, 39)], _ => SCF_MIXED[g.row * 40 + min(i, 39)] } }
fn sr_index() -> i64 { let s = (dec.hdr[2] >> 2 & 3) as i64 + (((dec.hdr[1] >> 3 & 1) + (dec.hdr[1] >> 4 & 1)) as i64) * 3; if s != 0 { s - 1 } else { 0 } }

fn side_info() -> i64 {
    var n = if mono() { 1 } else { 2 };
    var scfsi = 0; var begin = 0; var sum = 0;
    if m1() { n *= 2; begin = mget(9); scfsi = mget(7 + n); } else { begin = mget(8 + n) >> n; }
    for i in n {
        if mono() { scfsi <<= 4; }
        let g .= gr[i & 3];
        g.len23 = mget(12); sum += g.len23;
        g.big = mget(9);
        if g.big > 288 { return -1; }
        g.gain = mget(8);
        g.scf_comp = mget(if m1() { 4 } else { 9 });
        g.row = sr_index(); g.kind = 0; g.nlong = 22; g.nshort = 0;
        var tables = 0;
        if mget(1) == 1 {
            g.btype = mget(2);
            if g.btype == 0 { return -1; }
            g.mixed = mget(1) == 1;
            g.reg = [7, 255, 0];
            if g.btype == 2 {
                scfsi &= 0x0F0F;
                if !g.mixed { g.reg[0] = 8; g.kind = 1; g.nlong = 0; g.nshort = 39; }
                else { g.kind = 2; g.nlong = if m1() { 8 } else { 6 }; g.nshort = 30; }
            }
            tables = mget(10) << 5;
            for k in 3 { g.sub[k] = mget(3); }
        } else {
            g.btype = 0; g.mixed = false;
            tables = mget(15);
            g.reg[0] = mget(4); g.reg[1] = mget(3); g.reg[2] = 255;
        }
        g.tab = [tables >> 10, tables >> 5 & 31, tables & 31];
        g.pre = if m1() { mget(1) == 1 } else { g.scf_comp >= 500 };
        g.scale = mget(1); g.c1 = mget(1);
        g.scfsi = scfsi >> 12 & 15;
        scfsi <<= 4;
    }
    if sum + mpos > mlimit + begin * 8 { return -1; }
    begin
}
fn ldexp_q2(y0: f32, q0: i64) -> f32 {
    let e4: f32[4] = [9.31322575e-10, 7.83145814e-10, 6.58544508e-10, 5.53767716e-10];
    var y = y0; var q = q0;
    loop { let e = min(120, q); y *= e4[e & 3] * (((1 << 30) >> (e >> 2)) as f32); q -= e; if q <= 0 { break; } }
    y
}
fn scalefactors(g: Gr&, ch: i64) {
    var part = ((if g.nshort != 0 { 1 } else { 0 }) + (if g.nlong == 0 { 1 } else { 0 })) * 28;
    var size: i64[4] = [0; 4];
    var iscf: i64[43] = [0; 43];
    var scfsi = g.scfsi;
    if m1() {
        const t: u8[16] = [0,1,2,3,12,5,6,7,9,10,11,13,14,15,18,19];
        let p = t[g.scf_comp & 15] as i64;
        size = [p >> 2, p >> 2, p & 3, p & 3];
    } else {
        const md: u8[24] = [5,5,4,4,5,5,4,1,4,3,1,1,5,6,6,1,4,4,4,1,4,3,1,1];
        let is_ = dec.hdr[3] & 0x10 != 0 && ch == 1;
        var sfc = if is_ { g.scf_comp >> 1 } else { g.scf_comp };
        var k = if is_ { 12 } else { 0 };
        while sfc >= 0 && k <= 20 {
            var mp = 1;
            for j in 4 { let i = 3 - j; size[i] = sfc / mp % md[k + i]; mp *= md[k + i]; }
            sfc -= mp; k += 4;
        }
        part += k;
        scfsi = -16;
    }
    var o = 0;
    let io = ch * 39;
    for i in 4 {
        let cnt = SCF_PART[min(part + i, 83)] as i64;
        if cnt == 0 { break; }
        if scfsi & 8 != 0 { for k in cnt { iscf[o + k] = ist[io + o + k]; } }
        else if size[i] == 0 { for k in cnt { iscf[o + k] = 0; ist[io + o + k] = 0; } }
        else {
            let mx = if scfsi < 0 { (1 << size[i]) - 1 } else { -1 };
            for k in cnt { let s = mget(size[i]); ist[io + o + k] = if s == mx { 255 } else { s as! u8 }; iscf[o + k] = s; }
        }
        o += cnt;
        scfsi *= 2;
    }
    let sh = g.scale + 1;
    if g.nshort != 0 { var i = 0; while i < g.nshort { for k in 3 { iscf[g.nlong + i + k] += g.sub[k] << (3 - sh); } i += 3; } }
    else if g.pre { const pa: u8[10] = [1,1,1,1,2,2,3,3,3,2]; for i in 10 { iscf[11 + i] += pa[i]; } }
    let ge = g.gain - 4 - 210 - (if dec.hdr[3] & 0xE0 == 0x60 { 2 } else { 0 });
    // MAX_SCFI = (255 + 14*4) rounded down to a multiple of 4, less bias: keeps the products in range.
    let gain = ldexp_q2((1 << (MAX_SCFI / 4)) as f32, MAX_SCFI - ge);
    for i in g.nlong + g.nshort { scfs[i] = ldexp_q2(gain, iscf[i] << sh); }
}
let MAX_SCFI = 44;                             // (255 - 4 - 210) rounded up to 4
fn pow43(x0: i64) -> f32 {
    var x = x0; var mult: f32 = 256.0;
    if x < 129 { return POW43[16 + x]; }
    if x < 1024 { mult = 16.0; x <<= 3; }
    let sign = 2 * x & 64;
    let frac = ((x & 63) - sign) as f32 / (((x & ~63) + sign) as f32);
    POW43[16 + ((x + sign) >> 6)] * (1.0 + frac * (1.3333333 + frac * 0.22222222)) * mult
}
fn peek(n: i64) -> i64 {                       // without moving; zeroes past the end
    var v = 0;
    let p = mpos >> 3;
    for i in 4 { v = v << 8 | (if (p + i) * 8 < mlimit { mbits[p + i & 4095] as i64 } else { 0 }); }
    (v << (mpos & 7) & 0xFFFFFFFF) >> (32 - n)
}
fn huffman(g: Gr&, o: i64, limit: i64) {
    var d = o;
    let e = o + 576;
    var big = g.big;
    var ireg = 0; var sb_ = 0; var sc = 0;
    var np = 0;
    var one: f32 = 0.0;
    while big > 0 && mpos <= limit {
        let tab = g.tab[ireg % 3]; var cnt = g.reg[ireg % 3];
        ireg++;
        let book = HINDEX[tab] as i64; let lin = LINBITS[tab] as i64;
        loop {
            np = sfb(g, sb_) / 2; sb_++;
            var pairs = min(big, np);
            one = scfs[min(sc, 39)]; sc++;
            while pairs > 0 {
                if mpos > limit { break; }
                var w = 5;
                var leaf = HTABS[book + peek(5)] as i64;
                while leaf < 0 { mpos += w; w = leaf & 7; leaf = HTABS[book + (if w > 0 { peek(w) } else { 0 }) - (leaf >> 3)]; }
                mpos += leaf >> 8;
                for j in 2 {
                    var v = leaf & 15;
                    if v == 15 && lin > 0 { v += peek(lin); mpos += lin; let neg = peek(1) == 1; if d < e { grbuf[d] = one * pow43(v) * (if neg { -1.0 } else { 1.0 }); } }
                    else if d < e { grbuf[d] = POW43[16 + v - 16 * peek(1)] * one; }
                    if v != 0 { mpos++; }
                    d++;
                    leaf >>= 4;
                }
                pairs--;
            }
            big -= np;
            if big <= 0 { break; }
            cnt--;
            if cnt < 0 { break; }
        }
    }
    np = 1 - big;
    loop {
        var leaf = (if g.c1 != 0 { HT33[peek(4)] } else { HT32[peek(4)] }) as i64;
        if leaf & 8 == 0 {
            let q = leaf & 3;
            // The next bits after the four already peeked.
            let x = (leaf >> 3) + (peek(4 + q) & ((1 << q) - 1));
            leaf = (if g.c1 != 0 { HT33[min(x, 15)] } else { HT32[min(x, 27)] }) as i64;
        }
        mpos += leaf & 7;
        if mpos > limit { break; }
        var stop_ = false;
        for s in 4 {
            if s & 1 == 0 { np--; if np == 0 { np = sfb(g, sb_) / 2; sb_++; if np == 0 { stop_ = true; break; } one = scfs[min(sc, 39)]; sc++; } }
            if leaf & 128 >> s != 0 { let neg = peek(1) == 1; if d + s < e { grbuf[d + s] = if neg { -one } else { one }; } mpos++; }
        }
        if stop_ || d >= e { break; }
        d += 4;
    }
    mpos = limit;
}
fn midside(o: i64, n: i64) { for i in o..o + n { let a = grbuf[i]; let b = grbuf[i + 576]; grbuf[i] = a + b; grbuf[i + 576] = a - b; } }
fn intensity() {
    let g .= gr_at;
    let n = g.nlong + g.nshort;
    let mb = if g.nshort != 0 { 3 } else { 1 };
    var top: i64[3] = [-1; 3];
    var r = 576;
    for i in n { let l = sfb(g, i); for k in l { if grbuf[r + k] != 0.0 { top[i % 3] = i; break; } } r += l; }
    if g.nlong != 0 { let t = max(top[0], max(top[1], top[2])); top = [t; 3]; }
    for i in mb { let it = n - mb + i; let prev = it - mb; ist[39 + it] = if top[i] >= prev { if m1() { 3 } else { 0 } } else { ist[39 + prev] }; }
    let ms = dec.hdr[3] & 0x20 != 0;
    let sh = gr_next_comp & 1;
    var o = 0;
    var i = 0;
    loop {
        let l = sfb(g, i);
        if l == 0 { break; }
        let ip = ist[39 + min(i, 38)] as i64;
        if i > top[i % 3] && ip < (if m1() { 7 } else { 64 }) {
            let s: f32 = if ms { 1.41421356 } else { 1.0 };
            var kl: f32 = 1.0; var kr: f32 = 1.0;
            if m1() { kl = PAN[2 * ip]; kr = PAN[2 * ip + 1]; }
            else { kr = ldexp_q2(1.0, (ip + 1) >> 1 << sh); if ip & 1 == 1 { kl = kr; kr = 1.0; } }
            for k in l { grbuf[o + k + 576] = grbuf[o + k] * kr * s; grbuf[o + k] *= kl * s; }
        } else if ms { midside(o, l); }
        o += l;
        i++;
    }
}
var gr_at: Gr;
var gr_next_comp = 0;
fn dct3_9(y: f32[9]&) {
    var s0 = y[0]; var s2 = y[2]; var s4 = y[4]; var s6 = y[6]; var s8 = y[8];
    var t0 = s0 + s6 * 0.5; s0 -= s6;
    var t4 = (s4 + s2) * 0.93969262; var t2 = (s8 + s2) * 0.76604444; s6 = (s4 - s8) * 0.17364818;
    s4 += s8 - s2;
    s2 = s0 - s4 * 0.5; y[4] = s4 + s0; s8 = t0 - t2 + s6; s0 = t0 - t4 + t2; s4 = t0 + t4 - s6;
    var s1 = y[1]; var s3 = y[3]; var s5 = y[5]; var s7 = y[7];
    s3 *= 0.86602540;
    t0 = (s5 + s1) * 0.98480775; t4 = (s5 - s7) * 0.34202014; t2 = (s1 + s7) * 0.64278761; s1 = (s1 - s5 - s7) * 0.86602540;
    s5 = t0 - s3 - t2; s7 = t4 - s3 - t0; s3 = t4 + s3 - t2;
    y[0] = s4 - s7; y[1] = s2 + s1; y[2] = s0 - s3; y[3] = s8 + s5; y[5] = s8 - s5; y[6] = s0 + s3; y[7] = s2 - s1; y[8] = s4 + s7;
}
fn imdct36(o0: i64, v0: i64, win: i64, bands: i64) {
    for j in bands {
        let o = o0 + j * 18; let v = v0 + j * 9;
        var co: f32[9] = [0.0; 9]; var si: f32[9] = [0.0; 9];
        co[0] = -grbuf[o]; si[0] = grbuf[o + 17];
        for i in 4 {
            si[8 - 2 * i] = grbuf[o + 4 * i + 1] - grbuf[o + 4 * i + 2]; co[1 + 2 * i] = grbuf[o + 4 * i + 1] + grbuf[o + 4 * i + 2];
            si[7 - 2 * i] = grbuf[o + 4 * i + 4] - grbuf[o + 4 * i + 3]; co[2 + 2 * i] = -(grbuf[o + 4 * i + 3] + grbuf[o + 4 * i + 4]);
        }
        dct3_9(co); dct3_9(si);
        si[1] = -si[1]; si[3] = -si[3]; si[5] = -si[5]; si[7] = -si[7];
        for i in 9 {
            let ov = dec.overlap[v + i];
            let s = co[i] * TWID9[9 + i] + si[i] * TWID9[i];
            dec.overlap[v + i] = co[i] * TWID9[i] - si[i] * TWID9[9 + i];
            grbuf[o + i] = ov * MDCT_WIN[win + i] - s * MDCT_WIN[win + 9 + i];
            grbuf[o + 17 - i] = ov * MDCT_WIN[win + 9 + i] + s * MDCT_WIN[win + i];
        }
    }
}
fn imdct12(x: f32[18]&, k: i64, v: i64) -> f32[6] {
    fn idct3(a: f32, b: f32, c: f32) -> f32[3] { let m: f32 = b * 0.86602540; let a1: f32 = a - c * 0.5; [a1 + m, a + c, a1 - m] }
    let co = idct3(-x[k], x[k + 6] + x[k + 3], x[k + 12] + x[k + 9]);
    var si = idct3(x[k + 15], x[k + 12] - x[k + 9], x[k + 6] - x[k + 3]);
    si[1] = -si[1];
    var d: f32[6] = [0.0; 6];
    for i in 3 {
        let ov = dec.overlap[v + i];
        let s = co[i] * TWID3[3 + i] + si[i] * TWID3[i];
        dec.overlap[v + i] = co[i] * TWID3[i] - si[i] * TWID3[3 + i];
        d[i] = ov * TWID3[2 - i] - s * TWID3[5 - i];
        d[5 - i] = ov * TWID3[5 - i] + s * TWID3[2 - i];
    }
    return d;
}
fn imdct_short(o0: i64, v0: i64, bands: i64) {
    for j in bands {
        let o = o0 + j * 18; let v = v0 + j * 9;
        var t: f32[18] = [0.0; 18];
        for i in 18 { t[i] = grbuf[o + i]; }
        for i in 6 { grbuf[o + i] = dec.overlap[v + i]; }
        let a = imdct12(t, 0, v + 6); for i in 6 { grbuf[o + 6 + i] = a[i]; }
        let b = imdct12(t, 1, v + 6); for i in 6 { grbuf[o + 12 + i] = b[i]; }
        let c = imdct12(t, 2, v + 6); for i in 6 { dec.overlap[v + i] = c[i]; }
    }
}
fn hybrid(g: Gr&, ch: i64) {
    let o = ch * 576; let v = ch * 288;
    var aa = 31;
    let sr = (dec.hdr[2] >> 2 & 3) as i64 + (((dec.hdr[1] >> 3 & 1) + (dec.hdr[1] >> 4 & 1)) as i64) * 3;
    let nl = if g.mixed { if sr == 2 { 4 } else { 2 } } else { 0 };
    if g.nshort != 0 {
        aa = nl - 1;
        var t: f32[576] = [0.0; 576];
        var s = o + nl * 18; var d = 0; var k = g.nlong;
        loop { let l = sfb(g, k); if l == 0 { break; } for i in l { if d + 2 < 576 { t[d] = grbuf[s + i]; t[d + 1] = grbuf[s + l + i]; t[d + 2] = grbuf[s + 2 * l + i]; } d += 3; } s += 3 * l; k += 3; }
        for i in min(d, 576 - nl * 18) { grbuf[o + nl * 18 + i] = t[i]; }
    }
    for b in max(aa, 0) { let q = o + b * 18; for i in 8 { let u = grbuf[q + 18 + i]; let w = grbuf[q + 17 - i]; grbuf[q + 18 + i] = u * AA[i] - w * AA[8 + i]; grbuf[q + 17 - i] = u * AA[8 + i] + w * AA[i]; } }
    if nl > 0 { imdct36(o, v, 0, nl); }
    if g.btype == 2 { imdct_short(o + nl * 18, v + nl * 9, 32 - nl); } else { imdct36(o + nl * 18, v + nl * 9, if g.btype == 3 { 18 } else { 0 }, 32 - nl); }
    var b = 1;
    while b < 32 { var i = 1; while i < 18 { grbuf[o + b * 18 + i] = -grbuf[o + b * 18 + i]; i += 2; } b += 2; }
}
fn dct2(o: i64) {
    for k in 18 {
        var t: f32[32] = [0.0; 32];
        let y = o + k;
        for i in 8 {
            let x0 = grbuf[y + i * 18]; let x1 = grbuf[y + (15 - i) * 18]; let x2 = grbuf[y + (16 + i) * 18]; let x3 = grbuf[y + (31 - i) * 18];
            let t0 = x0 + x3; let t1 = x1 + x2; let t2 = (x1 - x2) * SEC[3 * i]; let t3 = (x0 - x3) * SEC[3 * i + 1];
            t[i] = t0 + t1; t[8 + i] = (t0 - t1) * SEC[3 * i + 2]; t[16 + i] = t3 + t2; t[24 + i] = (t3 - t2) * SEC[3 * i + 2];
        }
        for i in 4 {
            let q = i * 8;
            var x0 = t[q]; var x1 = t[q + 1]; var x2 = t[q + 2]; var x3 = t[q + 3]; var x4 = t[q + 4]; var x5 = t[q + 5]; var x6 = t[q + 6]; var x7 = t[q + 7];
            var xt = x0 - x7; x0 += x7; x7 = x1 - x6; x1 += x6; x6 = x2 - x5; x2 += x5; x5 = x3 - x4; x3 += x4; x4 = x0 - x3; x0 += x3; x3 = x1 - x2; x1 += x2;
            t[q] = x0 + x1; t[q + 4] = (x0 - x1) * 0.70710677;
            x5 = x5 + x6; x6 = (x6 + x7) * 0.70710677; x7 = x7 + xt; x3 = (x3 + x4) * 0.70710677;
            x5 -= x7 * 0.198912367; x7 += x5 * 0.382683432; x5 -= x7 * 0.198912367;
            x0 = xt - x6; xt += x6;
            t[q + 1] = (xt + x7) * 0.50979561; t[q + 2] = (x4 + x3) * 0.54119611; t[q + 3] = (x0 - x5) * 0.60134488; t[q + 5] = (x0 + x5) * 0.89997619; t[q + 6] = (x4 - x3) * 1.30656302; t[q + 7] = (xt - x7) * 2.56291556;
        }
        for i in 7 {
            let q = y + i * 72;
            grbuf[q] = t[i]; grbuf[q + 18] = t[16 + i] + t[24 + i] + t[25 + i]; grbuf[q + 36] = t[8 + i] + t[9 + i]; grbuf[q + 54] = t[17 + i] + t[24 + i] + t[25 + i];
        }
        let q = y + 7 * 72;
        grbuf[q] = t[7]; grbuf[q + 18] = t[23] + t[31]; grbuf[q + 36] = t[15]; grbuf[q + 54] = t[31];
    }
}
fn synth_pair(p: i64, nch: i64, z: i64) {
    let sc: f32 = 1.0 / 32768.0;
    var a = (lins[z + 896] - lins[z]) * 29.0 + (lins[z + 64] + lins[z + 832]) * 213.0 + (lins[z + 768] - lins[z + 128]) * 459.0 + (lins[z + 192] + lins[z + 704]) * 2037.0 + (lins[z + 640] - lins[z + 256]) * 5153.0
        + (lins[z + 320] + lins[z + 576]) * 6574.0 + (lins[z + 512] - lins[z + 384]) * 37489.0 + lins[z + 448] * 75038.0;
    ppcm[p] = a * sc;
    let y = z + 2;
    a = lins[y + 896] * 104.0 + lins[y + 768] * 1567.0 + lins[y + 640] * 9727.0 + lins[y + 512] * 64019.0 - lins[y + 384] * 9975.0 - lins[y + 256] * 45.0 + lins[y + 128] * 146.0 - lins[y] * 5.0;
    ppcm[p + 16 * nch] = a * sc;
}
fn synth(xl: i64, dl: i64, nch: i64, l0: i64) {
    let sc: f32 = 1.0 / 32768.0;
    let xr = xl + 576 * (nch - 1); let dr = dl + nch - 1;
    let z = l0 + 960;
    lins[z + 60] = grbuf[xl + 288]; lins[z + 61] = grbuf[xr + 288]; lins[z + 62] = grbuf[xl]; lins[z + 63] = grbuf[xr];
    lins[z + 124] = grbuf[xl + 289]; lins[z + 125] = grbuf[xr + 289]; lins[z + 126] = grbuf[xl + 1]; lins[z + 127] = grbuf[xr + 1];
    synth_pair(dr, nch, l0 + 61); synth_pair(dr + 32 * nch, nch, l0 + 125); synth_pair(dl, nch, l0 + 60); synth_pair(dl + 32 * nch, nch, l0 + 124);
    var w = 0;
    for ii in 15 {
        let i = 14 - ii;
        let q = z + 4 * i;
        lins[q] = grbuf[xl + 18 * (31 - i)]; lins[q + 1] = grbuf[xr + 18 * (31 - i)]; lins[q + 2] = grbuf[xl + 1 + 18 * (31 - i)]; lins[q + 3] = grbuf[xr + 1 + 18 * (31 - i)];
        lins[q + 64] = grbuf[xl + 1 + 18 * (1 + i)]; lins[q + 65] = grbuf[xr + 1 + 18 * (1 + i)]; lins[q - 62] = grbuf[xl + 18 * (1 + i)]; lins[q - 61] = grbuf[xr + 18 * (1 + i)];
        var a: f32[4] = [0.0; 4]; var b: f32[4] = [0.0; 4];
        for k in 8 {
            let w0 = GWIN[w]; let w1 = GWIN[w + 1];
            w += 2;
            let vz = q - k * 64; let vy = q - (15 - k) * 64;
            for j in 4 { b[j] += lins[vz + j] * w1 + lins[vy + j] * w0; let t = lins[vz + j] * w0 - lins[vy + j] * w1; if k & 1 == 0 { a[j] += t; } else { a[j] -= t; } }
        }
        ppcm[dr + (15 - i) * nch] = a[1] * sc; ppcm[dr + (17 + i) * nch] = b[1] * sc; ppcm[dl + (15 - i) * nch] = a[0] * sc; ppcm[dl + (17 + i) * nch] = b[0] * sc;
        ppcm[dr + (47 - i) * nch] = a[3] * sc; ppcm[dr + (49 + i) * nch] = b[3] * sc; ppcm[dl + (47 - i) * nch] = a[2] * sc; ppcm[dl + (49 + i) * nch] = b[2] * sc;
    }
}
fn granule_out(nch: i64, at_: i64) {
    for c in nch { dct2(c * 576); }
    for i in 960 { lins[i] = dec.qmf[i]; }
    for i in 960..2112 { lins[i] = 0.0; }
    var i = 0;
    while i < 18 { synth(i, at_ + 32 * nch * i, nch, i * 64); i += 2; }
    for k in 960 { if nch == 2 || k & 1 == 0 { dec.qmf[k] = lins[18 * 64 + k]; } }
}
const BR1: i64[15] = [0,32,40,48,56,64,80,96,112,128,160,192,224,256,320];
const BR2: i64[15] = [0,8,16,24,32,40,48,56,64,80,96,112,128,144,160];
const HZ: i64[3] = [44100, 48000, 32000];
fn mp3_header(p: const u8[:], i: i64) -> i64, i64 {    // frame size and rate, or 0
    if i + 4 > p.len || p[i] != 255 || p[i + 1] & 0xE0 != 0xE0 || p[i + 1] & 6 != 2 { return 0, 0; }
    let br = p[i + 2] >> 4; let sr = p[i + 2] >> 2 & 3; let v = p[i + 1] >> 3 & 3;
    if br == 15 || br == 0 || sr == 3 || v == 1 { return 0, 0; }
    let hz = HZ[sr] >> (match v { 3 => 0, 2 => 1, _ => 2 });
    let kb = if v == 3 { BR1[br] } else { BR2[br] };
    return (if v == 3 { 144000 } else { 72000 }) * kb / hz + (p[i + 2] >> 1 & 1), hz;
}
struct Mp3Info { rate: i64, channels: i64 }
// Decodes every frame in p, appending interleaved samples.
fn decode_mp3(p: const u8[:], out: f32[>..]&) -> Mp3Info {
    var info = Mp3Info { 44100, 1 };
    dec = default<Dec>();
    var i = 0;
    var first = true;
    while i + 4 < p.len {
        let n, hz = mp3_header(p, i);
        if n == 0 { i++; continue; }
        if i + n > p.len && first { break; }
        for k in 4 { dec.hdr[k] = p[i + k]; }
        let nch = if mono() { 1 } else { 2 };
        if first { info = Mp3Info { hz, nch }; first = false; }
        let e = min(p.len, i + n);
        var q = i + 4;
        if dec.hdr[1] & 1 == 0 { q += 2; }
        let fb_ = clamp(e - q, 0, 2048);
        // Side information, read from the frame alone.
        for k in fb_ { mbits[k] = p[q + k]; }
        mpos = 0; mlimit = fb_ * 8;
        let begin = side_info();
        i = e;
        let gn = if m1() { 2 } else { 1 };
        if begin < 0 { dec.nres = 0; for k in 576 * nch * gn { out.push(0.0); } continue; }
        let sb_ = mpos / 8;
        let have = min(dec.nres, begin);
        let ok = dec.nres >= begin;
        let skip = max(0, dec.nres - begin);
        for k in have { mbits[k] = dec.reserv[skip + k]; }
        let body = fb_ - sb_;
        for k in max(body, 0) { mbits[have + k] = p[q + sb_ + k]; }
        mpos = 0; mlimit = (have + max(body, 0)) * 8;
        for g in gn {
            for k in 1152 { grbuf[k] = 0.0; }
            if ok {
                for c in nch { let x = gr[g * nch + c]; gr_at = x; let lim = mpos + x.len23; scalefactors(gr_at, c); huffman(gr_at, c * 576, lim); }
                if nch == 2 {
                    if dec.hdr[3] & 0x10 != 0 { gr_at = gr[g * nch]; gr_next_comp = gr[g * nch + 1].scf_comp; intensity(); }
                    else if dec.hdr[3] & 0xE0 == 0x60 { midside(0, 576); }
                }
                for c in nch { gr_at = gr[g * nch + c]; hybrid(gr_at, c); }
            }
            granule_out(nch, 0);
            out.append(ppcm[..576 * nch]);
        }
        // What is left feeds later frames.
        var pos = (mpos + 7) / 8;
        var rem = mlimit / 8 - pos;
        if rem > 511 { pos += rem - 511; rem = 511; }
        rem = max(rem, 0);
        for k in rem { dec.reserv[k] = mbits[pos + k & 4095]; }
        dec.nres = rem;
    }
    return info;
}
