// Script strings: byte ranges (UTF-8) in one heap, named by index. Property
// names are interned, so that comparing two of them compares two indexes.
import std;
import math;
import swf;

// atom: the interned string with the same bytes, or -1 before anyone asked.
// fold: for an interned string, its lower-case form.
struct SE { off: i64, len: i32, atom: i32, fold: i32, ascii: i8, dead: bool }
var S: SE[>..];
var sheap: u8[>..<];
var s_free: i32[>..<];
var atab: i32[>..];                            // open addressing, index + 1
var acount = 0;
var s_perm = 0;                                // strings below this live forever
var smark: bool[>..];
var heap_high = 0;                             // heap size after the last collection

fn txt(s: i64) -> u8[:] { let e = S[s]; sheap[e.off..e.off + e.len] }
fn add_entry(off: i64, len: i64) -> i32 {
    let e = SE { off, len as! i32, -1, -1, -1, false };
    if s_free.len > 0 { let i = s_free.pop(); S[i] = e; return i; }
    S.push(e);
    return (S.len - 1) as! i32;
}
fn mk(b: const u8[:]) -> i32 {
    if b.len == 0 && S.len > 0 { return 0; }
    let o = sheap.len;
    sheap.append(b);
    add_entry(o, b.len)
}
fn atom(s: i64) -> i32 {
    if S[s].atom >= 0 { return S[s].atom; }
    if acount * 2 >= atab.len { rehash(max(4096, atab.len * 2)); }
    let b = txt(s);
    let mask = atab.len - 1;
    var i = ((hash(b) & 0x7FFFFFFF) as! i64) & mask;
    while atab[i] != 0 {
        let t = atab[i] - 1;
        if S[t].len == b.len && txt(t) == b { S[s].atom = t; return t; }
        i = (i + 1) & mask;
    }
    atab[i] = (s + 1) as! i32;
    acount++;
    S[s].atom = s as! i32;
    s as! i32
}
fn rehash(n: i64) {
    atab.clear();
    atab.resize(n, 0);
    acount = 0;
    for s in S.len {
        if S[s].dead || S[s].atom != s { continue; }
        var i = ((hash(txt(s)) & 0x7FFFFFFF) as! i64) & (n - 1);
        while atab[i] != 0 { i = (i + 1) & (n - 1); }
        atab[i] = (s + 1) as! i32;
        acount++;
    }
}
fn at(b: const u8[:]) -> i32 { atom(mk(b)) }
fn folded(a: i64) -> i32 {                     // of an atom
    if S[a].fold >= 0 { return S[a].fold; }
    var same = true;
    for c in txt(a) { if low(c) != c || c >= 0xC3 { same = false; break; } }
    let f = if same { a as! i32 } else { atom(lower(a)) };
    S[a].fold = f;
    f
}
// Case mapping as Flash does it: runs of first, last, step and distance.
const LOWS: i32[400] = [
    192, 214, 1, 32, 216, 222, 1, 32, 256, 302, 2, 1, 304, 304, 1, -199, 306, 310, 2, 1, 313, 327, 2, 1,
    330, 374, 2, 1, 376, 376, 1, -121, 377, 381, 2, 1, 385, 385, 1, 210, 386, 388, 2, 1, 390, 390, 1, 206,
    391, 391, 1, 1, 393, 394, 1, 205, 395, 395, 1, 1, 398, 398, 1, 79, 399, 399, 1, 202, 400, 400, 1, 203,
    401, 401, 1, 1, 403, 403, 1, 205, 404, 404, 1, 207, 406, 406, 1, 211, 407, 407, 1, 209, 408, 408, 1, 1,
    412, 412, 1, 211, 413, 413, 1, 213, 415, 415, 1, 214, 416, 420, 2, 1, 422, 422, 1, 218, 423, 423, 1, 1,
    425, 425, 1, 218, 428, 428, 1, 1, 430, 430, 1, 218, 431, 431, 1, 1, 433, 434, 1, 217, 435, 437, 2, 1,
    439, 439, 1, 219, 440, 440, 1, 1, 444, 444, 1, 1, 452, 452, 1, 2, 453, 453, 1, 1, 455, 455, 1, 2,
    456, 456, 1, 1, 458, 458, 1, 2, 459, 475, 2, 1, 478, 494, 2, 1, 497, 497, 1, 2, 498, 500, 2, 1,
    502, 502, 1, -97, 503, 503, 1, -56, 504, 542, 2, 1, 546, 562, 2, 1, 902, 902, 1, 38, 904, 906, 1, 37,
    908, 908, 1, 64, 910, 911, 1, 63, 913, 939, 1, 32, 984, 1006, 2, 1, 1012, 1012, 1, -60, 1024, 1039, 1, 80,
    1040, 1071, 1, 32, 1120, 1152, 2, 1, 1162, 1214, 2, 1, 1217, 1219, 2, 1, 1223, 1223, 1, 1, 1227, 1227, 1, 1,
    1232, 1272, 2, 1, 1329, 1366, 1, 48, 4256, 4293, 1, 48, 7680, 7828, 2, 1, 7840, 7928, 2, 1, 7944, 7951, 1, -8,
    7960, 7965, 1, -8, 7976, 7983, 1, -8, 7992, 7999, 1, -8, 8008, 8013, 1, -8, 8025, 8031, 2, -8, 8040, 8047, 1, -8,
    8072, 8079, 1, -8, 8088, 8095, 1, -8, 8104, 8111, 1, -8, 8120, 8121, 1, -8, 8122, 8123, 1, -74, 8124, 8124, 1, -9,
    8136, 8139, 1, -86, 8140, 8140, 1, -9, 8152, 8153, 1, -8, 8154, 8155, 1, -100, 8168, 8169, 1, -8, 8170, 8171, 1, -112,
    8172, 8172, 1, -7, 8184, 8185, 1, -128, 8186, 8187, 1, -126, 8188, 8188, 1, -9, 8486, 8486, 1, -7517, 8490, 8490, 1, -8383,
    8491, 8491, 1, -8262, 8544, 8559, 1, 16, 9398, 9423, 1, 26, 65313, 65338, 1, 32
];
const UPPS: i32[436] = [
    224, 246, 1, -32, 248, 254, 1, -32, 255, 255, 1, 121, 257, 303, 2, -1, 305, 305, 1, -232, 307, 311, 2, -1,
    314, 328, 2, -1, 331, 375, 2, -1, 378, 382, 2, -1, 383, 383, 1, -300, 387, 389, 2, -1, 392, 392, 1, -1,
    396, 396, 1, -1, 402, 402, 1, -1, 405, 405, 1, 97, 409, 409, 1, -1, 417, 421, 2, -1, 424, 424, 1, -1,
    429, 429, 1, -1, 432, 432, 1, -1, 436, 438, 2, -1, 441, 441, 1, -1, 445, 445, 1, -1, 447, 447, 1, 56,
    453, 453, 1, -1, 454, 454, 1, -2, 456, 456, 1, -1, 457, 457, 1, -2, 459, 459, 1, -1, 460, 460, 1, -2,
    462, 476, 2, -1, 477, 477, 1, -79, 479, 495, 2, -1, 498, 498, 1, -1, 499, 499, 1, -2, 501, 501, 1, -1,
    505, 543, 2, -1, 547, 563, 2, -1, 595, 595, 1, -210, 596, 596, 1, -206, 598, 599, 1, -205, 601, 601, 1, -202,
    603, 603, 1, -203, 608, 608, 1, -205, 611, 611, 1, -207, 616, 616, 1, -209, 617, 617, 1, -211, 623, 623, 1, -211,
    626, 626, 1, -213, 629, 629, 1, -214, 640, 640, 1, -218, 643, 643, 1, -218, 648, 648, 1, -218, 650, 651, 1, -217,
    658, 658, 1, -219, 837, 837, 1, 84, 940, 940, 1, -38, 941, 943, 1, -37, 945, 971, 1, -32, 972, 972, 1, -64,
    973, 974, 1, -63, 976, 976, 1, -62, 977, 977, 1, -57, 981, 981, 1, -47, 982, 982, 1, -54, 985, 1007, 2, -1,
    1008, 1008, 1, -86, 1009, 1009, 1, -80, 1010, 1010, 1, -79, 1013, 1013, 1, -96, 1072, 1103, 1, -32, 1104, 1119, 1, -80,
    1121, 1153, 2, -1, 1163, 1215, 2, -1, 1218, 1220, 2, -1, 1224, 1224, 1, -1, 1228, 1228, 1, -1, 1233, 1273, 2, -1,
    1377, 1414, 1, -48, 7681, 7829, 2, -1, 7835, 7835, 1, -59, 7841, 7929, 2, -1, 7936, 7943, 1, 8, 7952, 7957, 1, 8,
    7968, 7975, 1, 8, 7984, 7991, 1, 8, 8000, 8005, 1, 8, 8017, 8023, 2, 8, 8032, 8039, 1, 8, 8048, 8049, 1, 74,
    8050, 8053, 1, 86, 8054, 8055, 1, 100, 8056, 8057, 1, 128, 8058, 8059, 1, 112, 8060, 8061, 1, 126, 8064, 8071, 1, 8,
    8080, 8087, 1, 8, 8096, 8103, 1, 8, 8112, 8113, 1, 8, 8115, 8115, 1, 9, 8126, 8126, 1, -7205, 8131, 8131, 1, 9,
    8144, 8145, 1, 8, 8160, 8161, 1, 8, 8165, 8165, 1, 7, 8179, 8179, 1, 9, 8560, 8575, 1, -16, 9424, 9449, 1, -26,
    65345, 65370, 1, -32
];
fn mapped(t: const i32[:], c: i64) -> i64 {
    var a = 0; var b = t.len / 4;
    while a < b {
        let m = (a + b) / 2;
        if c < t[m * 4] { b = m; } else if c > t[m * 4 + 1] { a = m + 1; }
        else { return if (c - t[m * 4]) % t[m * 4 + 2] == 0 { c + t[m * 4 + 3] } else { c }; }
    }
    c
}
fn lower_cp(c: i64) -> i64 { if c < 128 { if c >= 'A' && c <= 'Z' { c + 32 } else { c } } else { mapped(LOWS, c) } }
fn upper_cp(c: i64) -> i64 { if c < 128 { if c >= 'a' && c <= 'z' { c - 32 } else { c } } else { mapped(UPPS, c) } }
fn lower(s: i64) -> i32 { var o: u8[>..] = []; each_utf8(txt(s)) { push_utf8(o, lower_cp(it)); }; return mk(o); }
fn upper(s: i64) -> i32 { var o: u8[>..] = []; each_utf8(txt(s)) { push_utf8(o, upper_cp(it)); }; return mk(o); }

// Characters are UTF-16 units to a script; only text beyond ASCII pays for it.
fn is_ascii(s: i64) -> bool {
    if S[s].ascii < 0 {
        var a: i8 = 1;
        for c in txt(s) { if c >= 128 { a = 0; break; } }
        S[s].ascii = a;
    }
    S[s].ascii == 1
}
fn slen(s: i64) -> i64 {
    if is_ascii(s) { return S[s].len; }
    ulen(txt(s))
}
fn ulen(b: const u8[:]) -> i64 {
    var n = 0;
    for c in b { if c & 0xC0 != 0x80 { n += if c >= 0xF0 { 2 } else { 1 }; } }
    n
}
// The byte offset of character i.
fn uoff(b: const u8[:], i: i64) -> i64 {
    var n = 0;
    for c, k in b { if c & 0xC0 != 0x80 { if n >= i { return k; } n += if c >= 0xF0 { 2 } else { 1 }; } }
    b.len
}
fn ssub(s: i64, a: i64, b: i64) -> i32 {
    let n = slen(s);
    let x = clamp(a, 0, n); let y = clamp(b, x, n);
    if x == 0 && y == n { return s as! i32; }
    let o = S[s].off;
    if is_ascii(s) { return if y > x { add_entry(o + x, y - x) } else { 0 }; }
    let t = txt(s);
    let i = uoff(t, x); let j = uoff(t, y);
    if j > i { add_entry(o + i, j - i) } else { 0 }
}
fn char_at(s: i64, i: i64) -> i64 {            // -1 outside
    if i < 0 || i >= slen(s) { return -1; }
    let t = txt(s);
    if is_ascii(s) { return t[i]; }
    let c, k = decode_utf8(t[uoff(t, i)..]);
    c
}
fn mk_char(c: i64) -> i32 { var o: u8[..4] = []; utf8_small(o, c); mk(o) }
fn utf8_small(o: u8[..4]&, c: i64) {
    if c < 0x80 { o.push(c as! u8); }
    else if c < 0x800 { o.push((0xC0 | c >> 6) as! u8); o.push((0x80 | c & 63) as! u8); }
    else if c < 0x10000 { o.push((0xE0 | c >> 12) as! u8); o.push((0x80 | c >> 6 & 63) as! u8); o.push((0x80 | c & 63) as! u8); }
    else { o.push((0xF0 | c >> 18) as! u8); o.push((0x80 | c >> 12 & 63) as! u8); o.push((0x80 | c >> 6 & 63) as! u8); o.push((0x80 | c & 63) as! u8); }
}
fn sfind(s: i64, sub: i64, from: i64) -> i64 {
    let t = txt(s);
    let st = if is_ascii(s) { min(from, t.len) } else { uoff(t, from) };
    let k = find(t[st..], txt(sub));
    if k < 0 { return -1; }
    if is_ascii(s) { st + k } else { ulen(t[..st + k]) }
}
fn scat(a: i64, b: i64) -> i32 {
    if S[a].len == 0 { return b as! i32; }
    if S[b].len == 0 { return a as! i32; }
    // s += t in a loop extends in place when s is the newest string.
    var o = S[a].off;
    let n = S[a].len;
    if o + n != sheap.len { o = sheap.len; sheap.append(txt(a)); }
    sheap.append(txt(b));
    add_entry(o, n + S[b].len)
}
fn seq(a: i64, b: i64) -> bool { a == b || S[a].len == S[b].len && txt(a) == txt(b) }

// Text in files before version 6 is in the Windows code page.
fn from_file(sp: Span, ver: i64) -> i32 {
    let b = D[sp.a..max(sp.a, sp.b)];
    if ver >= 6 { return mk(b); }
    decode_latin(b)
}
fn decode_latin(b: const u8[:]) -> i32 {
    var wide = false;
    for c in b { if c >= 128 { wide = true; break; } }
    if !wide { return mk(b); }
    var o: u8[>..] = [];
    for c in b { push_utf8(o, if c >= 0x80 && c < 0xA0 { CP1252[c - 0x80] } else { c as i64 }); }
    return mk(o);
}
const CP1252: i64[32] = [0x20AC,0x81,0x201A,0x192,0x201E,0x2026,0x2020,0x2021,0x2C6,0x2030,0x160,0x2039,0x152,0x8D,0x17D,0x8F,0x90,0x2018,0x2019,0x201C,0x201D,0x2022,0x2013,0x2014,0x2DC,0x2122,0x161,0x203A,0x153,0x9D,0x17E,0x178];

// ---- numbers -------------------------------------------------------------------

fn dec_shift(n: f64, e: i64) -> f64 {
    if e < 0 { n / pow(10.0, -e as f64) } else { n * pow(10.0, e as f64) }
}
// 15 significant digits, as the player prints them.
fn num_text(o: u8[>..]&, n: f64) {
    if is_nan(n) { o.append("NaN"); return; }
    if n == INF { o.append("Infinity"); return; }
    if n == -INF { o.append("-Infinity"); return; }
    if n == 0.0 { o.push('0'); return; }
    if n == trunc(n) && abs(n) < 1.0e15 { format_int(o, n as i64); return; }
    if n < 0.0 { o.push('-'); }
    let v = abs(n);
    // Digits d[0..15] and exponent e with v = 0.d0d1... * 10^(e+1).
    var t: u8[>..] = [];
    format_flt(t, 0.0, 0);
    t.clear();
    var e = floor(log10(v)) as i64;
    var m = if e < -300 { v * 1.0e300 / pow(10.0, (e + 300) as f64) } else { dec_shift(v, -e) };
    if m < 1.0 { e--; m *= 10.0; }
    if m >= 10.0 { e++; m /= 10.0; }
    for i in 15 { let d = clamp(m as i64, 0, 9); t.push((d + '0') as! u8); m = (m - d) * 10.0; }
    if m >= 5.0 {
        var i = 14;
        while i >= 0 { if t[i] == '9' { t[i] = '0'; i--; } else { t[i] += 1; break; } }
        if i < 0 { t.clear(); t.push('1'); for k in 14 { t.push('0'); } e++; }
    }
    var k = 15;
    while k > 1 && t[k - 1] == '0' { k--; }
    if e >= 15 || e < -5 {
        o.push(t[0]);
        if k > 1 { o.push('.'); o.append(t[1..k]); }
        o.push('e');
        o.push(if e < 0 { '-' } else { '+' });
        format_int(o, abs(e));
    } else if e < 0 {
        o.append("0.");
        for i in -e - 1 { o.push('0'); }
        o.append(t[..k]);
    } else {
        for i in e + 1 { o.push(if i < k { t[i] } else { '0' }); }
        if k > e + 1 { o.push('.'); o.append(t[e + 1..k]); }
    }
}
fn num_str(n: f64) -> i32 { var o: u8[>..] = []; num_text(o, n); return mk(o); }

fn blank(c: u8) -> bool { c == ' ' || c >= 9 && c <= 13 }
// The number that a prefix of b spells, and how far it reaches; NaN if none.
fn parse_num(b: const u8[:]) -> f64, i64 {
    var i = 0;
    while i < b.len && blank(b[i]) { i++; }
    let st = i;
    if i < b.len && (b[i] == '-' || b[i] == '+') { i++; }
    let d0 = i;
    while i < b.len && ascii::is_digit(b[i]) { i++; }
    var digits = i - d0;
    if i < b.len && b[i] == '.' { i++; let k = i; while i < b.len && ascii::is_digit(b[i]) { i++; } digits += i - k; if digits == 0 { return 0.0, i; } }
    if digits == 0 { return NAN, 0; }
    var ex: i32 = 0;
    if i < b.len && (b[i] == 'e' || b[i] == 'E') {
        i++;
        var neg = false;
        if i < b.len && (b[i] == '-' || b[i] == '+') { neg = b[i] == '-'; i++; }
        while i < b.len && ascii::is_digit(b[i]) { ex = ((ex as i64) * 10 + (b[i] - '0')) as! i32; i++; }
        if neg { ex = -ex; }
    }
    // Digits up to the next letter count, past further dots too, as in the player.
    var t: u8[>..] = [];
    if b[st] == '-' { t.push('-'); }
    var whole = 0;
    var e = d0;
    while e < b.len && ascii::is_digit(b[e]) { t.push(b[e]); e++; whole++; }
    if whole == 0 { t.push('0'); }
    var dot = false;
    while e < b.len && (ascii::is_digit(b[e]) || b[e] == '.') { if b[e] != '.' { if !dot { t.push('.'); dot = true; } t.push(b[e]); } e++; }
    format(t, "e", ex);
    let v, ok = parse_flt(t);
    return if ok { v } else { NAN }, i;
}
fn to_i32(n: f64) -> i64 {
    if !is_finite(n) { return 0; }
    if abs(n) < 9.0e18 { return (n as i64) as! i32; }
    let m = trunc(n) % 4294967296.0;
    (m as i64) as! i32
}
fn str_num(s: i64, ver: i64) -> f64 {
    let b = txt(s);
    if ver >= 6 {
        var i = 0;
        if b.len > 0 && (b[0] == '-' || b[0] == '+') { i = 1; }
        if i + 1 < b.len && b[i] == '0' {
            let hex = b[i + 1] == 'x' || b[i + 1] == 'X';
            var ok = true;
            if !hex { for c in b[i + 1..] { if c < '0' || c > '7' { ok = false; } } }
            if hex || ok {
                // "0x" text skips two characters even after a sign, as the player does.
                var t = b[(if hex { 2 } else { 0 })..];
                var neg = false;
                if t.len > 0 && (t[0] == '-' || t[0] == '+') { neg = t[0] == '-'; t = t[1..]; }
                if t.len == 0 { return NAN; }
                var v = 0;
                for c in t {
                    let d = ascii::hex_value(c);
                    if d < 0 || !hex && d > 7 { return NAN; }
                    v = (v * (if hex { 16 } else { 8 }) + d) & 0xFFFFFFFF;
                }
                return ((if neg { -v } else { v }) as! i32) as f64;
            }
        }
    }
    let v, e = parse_num(b);
    if ver >= 5 {
        if e != b.len || e == 0 { return NAN; }
        if b.len > 0 && blank(b[b.len - 1]) { return NAN; }
        return v;
    }
    if is_nan(v) { 0.0 } else { v }
}
