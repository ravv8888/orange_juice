// Decompression: zlib/deflate (CWS files, lossless bitmaps) and raw LZMA (ZWS files).
import std;

struct Bits { p: i64, buf: u64, n: i64 }

fn need(b: Bits&, s: const u8[:], n: i64) {
    while b.n < n {
        let v: u64 = if b.p < s.len { s[b.p] } else { 0 };
        b.p++;
        b.buf |= v << b.n;
        b.n += 8;
    }
}
fn take_bits(b: Bits&, s: const u8[:], n: i64) -> i64 {
    if n == 0 { return 0; }
    need(b, s, n);
    let v = (b.buf & ((1 << n) - 1)) as! i64;
    b.buf >>= n;
    b.n -= n;
    v
}

// Canonical Huffman decoding by code length counts.
struct Huff { count: u16[16], sym: u16[320] }
fn make_huff(lens: const u8[:]) -> Huff {
    var h = Huff { count: [0; 16], sym: [0; 320] };
    for l in lens { h.count[l & 15] += 1; }
    h.count[0] = 0;
    var offs: u16[16] = [0; 16];
    for i in 1..16 { offs[i] = offs[i - 1] + h.count[i - 1]; }
    for l, i in lens {
        if l != 0 { h.sym[offs[l & 15] % 320] = i as! u16; offs[l & 15] += 1; }
    }
    return h;
}
fn decode(b: Bits&, s: const u8[:], h: Huff&) -> i64 {
    need(b, s, 15);
    var code = 0;
    var first = 0;
    var index = 0;
    var bits = b.buf;
    for l in 1..16 {
        code |= (bits & 1) as! i64;
        bits >>= 1;
        let c: i64 = h.count[l];
        if code - c < first {
            b.buf >>= l;
            b.n -= l;
            return h.sym[(index + code - first) % 320];
        }
        index += c;
        first = (first + c) << 1;
        code <<= 1;
    }
    return -1;
}

const LEN_BASE: u16[29] = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
const LEN_EXTRA: u8[29] = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
const DIST_BASE: u16[30] = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
const DIST_EXTRA: u8[30] = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
const CL_ORDER: u8[19] = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15];

// Appends the inflated bytes to out; stops quietly at damaged or missing data.
fn inflate_raw(s: const u8[:], out: u8[>..]&) -> bool {
    var b = Bits { p: 0, buf: 0, n: 0 };
    let base = out.len;
    loop { let r = inflate_block(b, s, out, base); if r != 0 { return r > 0; } }
}
// One block of it: 0 if there are more, 1 after the last, -1 at damage.
fn inflate_block(b: Bits&, s: const u8[:], out: u8[>..]&, base: i64) -> i64 {
    if b.p > s.len + 8 { return -1; }
    let last = take_bits(b, s, 1);
    let kind = take_bits(b, s, 2);
    if kind == 0 {
        b.p -= b.n / 8;
        b.n = 0;
        b.buf = 0;
        if b.p + 4 > s.len { return -1; }
        let n = s[b.p] as i64 | (s[b.p + 1] as i64) << 8;
        b.p += 4;
        let e = min(s.len, b.p + n);
        out.append(s[b.p..e]);
        b.p += n;
    } else if kind == 3 {
        return -1;
    } else {
        var lens: u8[320] = [0; 320];
        var nl = 288;
        var nd = 30;
        if kind == 1 {
            for i in 288 { lens[i] = if i < 144 { 8 } else if i < 256 { 9 } else if i < 280 { 7 } else { 8 }; }
            for i in 30 { lens[288 + i] = 5; }
        } else {
            nl = take_bits(b, s, 5) + 257;
            nd = take_bits(b, s, 5) + 1;
            let nc = take_bits(b, s, 4) + 4;
            var cl: u8[19] = [0; 19];
            for i in nc { cl[CL_ORDER[i % 19]] = take_bits(b, s, 3) as! u8; }
            var ch = make_huff(cl);
            var i = 0;
            while i < nl + nd {
                let c = decode(b, s, ch);
                if c < 0 { return -1; }
                if c < 16 { lens[i % 320] = c as! u8; i++; continue; }
                var prev: u8 = 0;
                var rep = 0;
                if c == 16 {
                    if i > 0 { prev = lens[(i - 1) % 320]; }
                    rep = 3 + take_bits(b, s, 2);
                } else if c == 17 { rep = 3 + take_bits(b, s, 3); }
                else { rep = 11 + take_bits(b, s, 7); }
                for k in rep { if i < 320 { lens[i] = prev; } i++; }
            }
        }
        var lh = make_huff(lens[..min(nl, 288)]);
        var dh = make_huff(lens[min(nl, 288)..min(nl + nd, 320)]);
        loop {
            let c = decode(b, s, lh);
            if c < 0 || b.p > s.len + 8 { return -1; }
            if c < 256 { out.push(c as! u8); continue; }
            if c == 256 { break; }
            if c > 285 { return -1; }
            let len = LEN_BASE[c - 257] + take_bits(b, s, LEN_EXTRA[c - 257]);
            let d = decode(b, s, dh);
            if d < 0 || d > 29 { return -1; }
            let dist = DIST_BASE[d] + take_bits(b, s, DIST_EXTRA[d]);
            if out.len - base < dist { return -1; }
            for k in len { let v = out[out.len - dist]; out.push(v); }
        }
    }
    if last == 1 { 1 } else { 0 }
}
fn inflate_zlib(s: const u8[:], out: u8[>..]&) -> bool {
    if s.len < 2 { return false; }
    inflate_raw(s[2..], out)
}

// LZMA1, as the SWF header stores it: 5 property bytes, then the range coder.
struct Rc { p: i64, range: u32, code: u32 }
fn rc_norm(r: Rc&, s: const u8[:]) {
    if r.range < 0x1000000 {
        r.range <<= 8;
        let v: u32 = if r.p < s.len { s[r.p] } else { 0 };
        r.code = (r.code << 8) | v;
        r.p++;
    }
}
fn rc_bit(r: Rc&, s: const u8[:], p: u16&) -> i64 {
    let bound = (r.range >> 11) * p;
    var bit = 0;
    if r.code < bound { r.range = bound; p += (2048 - p) >> 5; }
    else { r.range -= bound; r.code -= bound; p -= p >> 5; bit = 1; }
    rc_norm(r, s);
    bit
}
fn rc_tree(r: Rc&, s: const u8[:], probs: u16[:], bits: i64) -> i64 {
    var m = 1;
    for i in bits { m = (m << 1) | rc_bit(r, s, probs[m]); }
    m - (1 << bits)
}
fn rc_rtree(r: Rc&, s: const u8[:], probs: u16[:], base: i64, bits: i64) -> i64 {
    var m = 1;
    var v = 0;
    for i in bits {
        let b = rc_bit(r, s, probs[base + m]);
        m = (m << 1) | b;
        v |= b << i;
    }
    v
}
fn rc_len(r: Rc&, s: const u8[:], pr: u16[:], ps: i64) -> i64 {
    if rc_bit(r, s, pr[0]) == 0 { return rc_tree(r, s, pr[2 + ps * 8..2 + ps * 8 + 8], 3); }
    if rc_bit(r, s, pr[1]) == 0 { return 8 + rc_tree(r, s, pr[130 + ps * 8..130 + ps * 8 + 8], 3); }
    16 + rc_tree(r, s, pr[258..514], 8)
}
struct Lzma { is_match: u16[192], is_rep: u16[12], g0: u16[12], g1: u16[12], g2: u16[12], rep0l: u16[192], slot: u16[256], pos_dec: u16[160], align: u16[16], len_p: u16[514], rep_p: u16[514], r: Rc, r0: i64, r1: i64, r2: i64, r3: i64, st: i64, lc: i64, lp: i64, pb: i64, base: i64, size: i64, lit: u16[>..] }
fn lzma_begin(z: Lzma&, s: const u8[:], size: i64, base: i64) -> bool {
    if s.len < 10 { return false; }
    var d: i64 = s[0];
    z.lc = d % 9; d /= 9;
    z.lp = d % 5;
    z.pb = d / 5;
    z.base = base; z.size = size;
    z.lit.clear(); z.lit.resize(0x300 << (z.lc + z.lp), 1024);
    z.is_match = [1024; 192];
    z.is_rep = [1024; 12];
    z.g0 = [1024; 12];
    z.g1 = [1024; 12];
    z.g2 = [1024; 12];
    z.rep0l = [1024; 192];
    z.slot = [1024; 256];
    z.pos_dec = [1024; 160];
    z.align = [1024; 16];
    z.len_p = [1024; 514];
    z.rep_p = [1024; 514];
    z.r = Rc { p: 6, range: 0xFFFFFFFF, code: 0 };
    for i in 4 { z.r.code = (z.r.code << 8) | s[z.r.p]; z.r.p++; }
    z.r0 = 0; z.r1 = 0; z.r2 = 0; z.r3 = 0; z.st = 0;
    true
}
// Goes on until out holds `upto` bytes of it: 0 if there are more, 1 at the end, -1 at damage.
fn lzma_some(z: Lzma&, s: const u8[:], out: u8[>..]&, most: i64) -> i64 {
    let upto = min(most, z.size);
    while out.len - z.base < upto {
        if z.r.p > s.len + 8 { return -1; }
        let pos = out.len - z.base;
        let ps = pos & ((1 << z.pb) - 1);
        if rc_bit(z.r, s, z.is_match[z.st * 16 + ps]) == 0 {
            let prev: i64 = if pos > 0 { out[out.len - 1] } else { 0 };
            let ls = ((pos & ((1 << z.lp) - 1)) << z.lc) + (prev >> (8 - z.lc));
            let pr = z.lit[0x300 * ls..0x300 * ls + 0x300];
            var sym = 1;
            if z.st >= 7 {
                var mb: i64 = out[out.len - z.r0 - 1];
                while sym < 0x100 {
                    let mbit = (mb >> 7) & 1;
                    mb <<= 1;
                    let bit = rc_bit(z.r, s, pr[((1 + mbit) << 8) + sym]);
                    sym = (sym << 1) | bit;
                    if mbit != bit { break; }
                }
            }
            while sym < 0x100 { sym = (sym << 1) | rc_bit(z.r, s, pr[sym]); }
            out.push(sym as! u8);
            z.st = if z.st < 4 { 0 } else if z.st < 10 { z.st - 3 } else { z.st - 6 };
            continue;
        }
        var len = 0;
        if rc_bit(z.r, s, z.is_rep[z.st]) == 0 {
            z.r3 = z.r2; z.r2 = z.r1; z.r1 = z.r0;
            len = rc_len(z.r, s, z.len_p, ps);
            z.st = if z.st < 7 { 7 } else { 10 };
            let ls = min(len, 3) * 64;
            let sl = rc_tree(z.r, s, z.slot[ls..ls + 64], 6);
            if sl < 4 { z.r0 = sl; }
            else {
                let nb = (sl >> 1) - 1;
                z.r0 = (2 | (sl & 1)) << nb;
                if sl < 14 { z.r0 += rc_rtree(z.r, s, z.pos_dec, z.r0 - sl, nb); }
                else {
                    var v = 0;
                    for i in nb - 4 {
                        z.r.range >>= 1;
                        var t = 0;
                        if z.r.code >= z.r.range { z.r.code -= z.r.range; t = 1; }
                        rc_norm(z.r, s);
                        v = (v << 1) | t;
                    }
                    z.r0 += (v << 4) + rc_rtree(z.r, s, z.align, 0, 4);
                }
            }
            if z.r0 == 0xFFFFFFFF { return 1; }
        } else {
            if rc_bit(z.r, s, z.g0[z.st]) == 0 {
                if rc_bit(z.r, s, z.rep0l[z.st * 16 + ps]) == 0 {
                    z.st = if z.st < 7 { 9 } else { 11 };
                    if z.r0 >= pos { return -1; }
                    let v = out[out.len - z.r0 - 1];
                    out.push(v);
                    continue;
                }
            } else {
                var dist = 0;
                if rc_bit(z.r, s, z.g1[z.st]) == 0 { dist = z.r1; }
                else {
                    if rc_bit(z.r, s, z.g2[z.st]) == 0 { dist = z.r2; }
                    else { dist = z.r3; z.r3 = z.r2; }
                    z.r2 = z.r1;
                }
                z.r1 = z.r0;
                z.r0 = dist;
            }
            len = rc_len(z.r, s, z.rep_p, ps);
            z.st = if z.st < 7 { 8 } else { 11 };
        }
        if z.r0 >= pos { return -1; }
        for k in len + 2 { let v = out[out.len - z.r0 - 1]; out.push(v); }
    }
    if out.len - z.base >= z.size { 1 } else { 0 }
}
fn unlzma(s: const u8[:], size: i64, out: u8[>..]&) -> bool {
    var z = Lzma { .. };
    lzma_begin(z, s, size, out.len) && lzma_some(z, s, out, size) > 0
}
