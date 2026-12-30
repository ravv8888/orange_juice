// The SWF container: tag stream, characters, shapes, fonts, and the global
// tables that every other module reads. Offsets are positions in `D`, one
// array that holds the uncompressed bytes of every loaded movie.
import std;
import math;
import unpack;

var D: u8[>..];

struct Rd { p: i64, bit: i64, end: i64 }

fn rd(p: i64, end: i64) -> Rd { Rd { p: p, bit: 0, end: min(end, D.len) } }
fn u8r(r: Rd&) -> i64 {
    r.bit = 0;
    if r.p >= r.end { r.p++; return 0; }
    let v = D[r.p];
    r.p++;
    v
}
fn u16r(r: Rd&) -> i64 { let a = u8r(r); a | u8r(r) << 8 }
fn i16r(r: Rd&) -> i64 { u16r(r) as! i16 }
fn u32r(r: Rd&) -> i64 { let a = u16r(r); a | u16r(r) << 16 }
fn i32r(r: Rd&) -> i64 { u32r(r) as! i32 }
fn fixed8r(r: Rd&) -> f64 { i16r(r) / 256.0 }
fn varu32r(r: Rd&) -> i64 {
    var v = 0;
    for i in 5 {
        let b = u8r(r);
        v |= (b & 127) << (i * 7);
        if b < 128 { break; }
    }
    v
}
// bit is the number of bits still unread in the byte before p.
fn ub(r: Rd&, n: i64) -> i64 {
    var v = 0;
    var left = n;
    while left > 0 {
        if r.bit == 0 { let q = r.p; r.p = q + 1; r.bit = 8; }
        let cur: i64 = if r.p - 1 < r.end && r.p >= 1 { D[r.p - 1] } else { 0 };
        let k = min(left, r.bit);
        v = (v << k) | ((cur >> (r.bit - k)) & ((1 << k) - 1));
        r.bit -= k;
        left -= k;
    }
    v
}
fn sb(r: Rd&, n: i64) -> i64 {
    if n == 0 { return 0; }
    let v = ub(r, n);
    if (v >> (n - 1)) & 1 == 1 { v - (1 << n) } else { v }
}
fn fb(r: Rd&, n: i64) -> f64 { sb(r, n) / 65536.0 }

struct Rect { x0: f64, y0: f64, x1: f64, y1: f64 }
let NORECT = 1.0e30;
fn norect() -> Rect { Rect { NORECT, NORECT, -NORECT, -NORECT } }
fn valid(r: Rect) -> bool { r.x0 <= r.x1 && r.y0 <= r.y1 }
fn grow(r: Rect&, x: f64, y: f64) {
    if x < r.x0 { r.x0 = x; }
    if y < r.y0 { r.y0 = y; }
    if x > r.x1 { r.x1 = x; }
    if y > r.y1 { r.y1 = y; }
}
fn join_rect(a: Rect&, b: Rect) { if valid(b) { grow(a, b.x0, b.y0); grow(a, b.x1, b.y1); } }

struct Mat { a: f64 = 1.0, b: f64 = 0.0, c: f64 = 0.0, d: f64 = 1.0, tx: f64 = 0.0, ty: f64 = 0.0 }
fn mul(m: Mat, n: Mat) -> Mat {              // apply n first, then m
    Mat { a: m.a * n.a + m.c * n.b, b: m.b * n.a + m.d * n.b,
          c: m.a * n.c + m.c * n.d, d: m.b * n.c + m.d * n.d,
          tx: m.a * n.tx + m.c * n.ty + m.tx, ty: m.b * n.tx + m.d * n.ty + m.ty }
}
fn det(m: Mat) -> f64 { m.a * m.d - m.b * m.c }
fn invert(m: Mat) -> Mat, bool {
    let e = det(m);
    if e == 0.0 || !is_finite(e) { return Mat {}, false; }
    return Mat { a: m.d / e, b: -m.b / e, c: -m.c / e, d: m.a / e,
                 tx: (m.c * m.ty - m.d * m.tx) / e, ty: (m.b * m.tx - m.a * m.ty) / e }, true;
}
fn px(m: Mat, x: f64, y: f64) -> f64 { m.a * x + m.c * y + m.tx }
fn py(m: Mat, x: f64, y: f64) -> f64 { m.b * x + m.d * y + m.ty }
fn map_rect(m: Mat, r: Rect) -> Rect {
    var o = norect();
    if !valid(r) { return o; }
    grow(o, px(m, r.x0, r.y0), py(m, r.x0, r.y0));
    grow(o, px(m, r.x1, r.y0), py(m, r.x1, r.y0));
    grow(o, px(m, r.x0, r.y1), py(m, r.x0, r.y1));
    grow(o, px(m, r.x1, r.y1), py(m, r.x1, r.y1));
    return o;
}

struct Cx { rm: f64 = 1.0, gm: f64 = 1.0, bm: f64 = 1.0, am: f64 = 1.0,
            ra: f64 = 0.0, ga: f64 = 0.0, ba: f64 = 0.0, aa: f64 = 0.0 }
fn mulcx(p: Cx, c: Cx) -> Cx {
    Cx { rm: p.rm * c.rm, gm: p.gm * c.gm, bm: p.bm * c.bm, am: p.am * c.am,
         ra: p.rm * c.ra + p.ra, ga: p.gm * c.ga + p.ga, ba: p.bm * c.ba + p.ba, aa: p.am * c.aa + p.aa }
}

fn rectr(r: Rd&) -> Rect {
    r.bit = 0;
    let n = ub(r, 5);
    let x0 = sb(r, n); let x1 = sb(r, n); let y0 = sb(r, n); let y1 = sb(r, n);
    r.bit = 0;
    Rect { x0: x0 as f64, y0: y0 as f64, x1: x1 as f64, y1: y1 as f64 }
}
fn matr(r: Rd&) -> Mat {
    r.bit = 0;
    var m = Mat {};
    if ub(r, 1) == 1 { let n = ub(r, 5); m.a = fb(r, n); m.d = fb(r, n); }
    if ub(r, 1) == 1 { let n = ub(r, 5); m.b = fb(r, n); m.c = fb(r, n); }
    let n = ub(r, 5);
    m.tx = sb(r, n) as f64;
    m.ty = sb(r, n) as f64;
    r.bit = 0;
    return m;
}
fn cxr(r: Rd&, alpha: bool) -> Cx {
    r.bit = 0;
    let add = ub(r, 1) == 1;
    let mult = ub(r, 1) == 1;
    let n = ub(r, 4);
    var c = Cx {};
    if mult { c.rm = sb(r, n) / 256.0; c.gm = sb(r, n) / 256.0; c.bm = sb(r, n) / 256.0; if alpha { c.am = sb(r, n) / 256.0; } }
    if add { c.ra = sb(r, n) as f64; c.ga = sb(r, n) as f64; c.ba = sb(r, n) as f64; if alpha { c.aa = sb(r, n) as f64; } }
    r.bit = 0;
    return c;
}
// Colours are 0xAARRGGBB.
fn rgbr(r: Rd&) -> u32 { let a = u8r(r); let b = u8r(r); let c = u8r(r); (0xFF000000 | a << 16 | b << 8 | c) as! u32 }
fn rgbar(r: Rd&) -> u32 { let c = rgbr(r); (c & 0xFFFFFF) | (u8r(r) << 24) as! u32 }

// Moves r past a zero-terminated string and returns it as a range of D.
struct Span { a: i64, b: i64 }
fn cstr(r: Rd&) -> Span {
    let a = r.p;
    while r.p < r.end && D[r.p] != 0 { r.p++; }
    let e = min(r.p, D.len);
    r.p++;
    r.bit = 0;
    Span { a: min(a, e), b: e }
}

// ---- movies and characters --------------------------------------------------

struct Movie { ver: i64, base: i64, end: i64, size: Rect, fps: f64, frames: i64, bg: u32, has_bg: bool, as3: bool, root: i32, raw_len: i64, url: i32, tags: i64 }
var movies: Movie[>..];
var script_limit = 256;                        // how deep calls may go, from ScriptLimits

let C_NONE = 0; let C_SHAPE = 1; let C_MORPH = 2; let C_BITMAP = 3; let C_SPRITE = 4; let C_BUTTON = 5;
let C_FONT = 6; let C_TEXT = 7; let C_EDIT = 8; let C_SOUND = 9; let C_VIDEO = 10; let C_DRAWING = 11; let C_BINARY = 12;

// `a`, `b` and `n` mean different things by kind:
//   shape, morph: items a..a+n     sprite: frame start table a, frames n
//   font: index into fonts         sound: index into sounds
//   button: record offset, `b` = action offset
struct Char { kind: i64, id: i32, movie: i32, off: i64, end: i64, tag: i64, a: i64, b: i64, n: i64, bounds: Rect, bounds2: Rect, done: bool, init: i32, name: i32, noend: bool }
var chars: Char[>..];
var char_key: i32[>..];                       // movie-major table of 65536 ids each
fn char_of(movie: i64, id: i64) -> i64 {
    let k = movie * 65536 + (id & 65535);
    if k < char_key.len { char_key[k] - 1 } else { -1 }
}
fn add_char(movie: i64, id: i64, kind: i64, off: i64, end: i64, tag: i64) -> i64 {
    let k = movie * 65536 + (id & 65535);
    if char_key.len <= k { char_key.resize((movie + 1) * 65536, 0); }
    if char_key[k] != 0 { return -1; }
    let c = new_char(movie, id, kind, off, end, tag);
    char_key[k] = (c + 1) as! i32;
    c
}
fn new_char(movie: i64, id: i64, kind: i64, off: i64, end: i64, tag: i64) -> i64 {
    chars.push(Char { kind: kind, id: id as! i32, movie: movie as! i32, off: off, end: end, tag: tag, bounds: norect(), bounds2: norect(), init: -1, name: -1, .. });
    chars.len - 1
}

struct Label { ch: i32, frame: i32, s: Span }
var labels: Label[>..];
var frame_pos: i64[>..];

struct Tag { code: i64, p: i64, end: i64 }
fn next_tag(p: i64, end: i64) -> Tag {
    var r = rd(p, end);
    let h = u16r(r);
    var n = h & 63;
    if n == 63 { n = u32r(r); }
    if r.p > end { return Tag { 0, end, end }; }
    Tag { h >> 6, r.p, min(end, r.p + n) }
}

// ---- shapes ------------------------------------------------------------------

struct Seg { x0: f32, y0: f32, cx: f32, cy: f32, x1: f32, y1: f32, curve: bool }
var segs: Seg[>..];

let F_SOLID = 0; let F_LINEAR = 1; let F_RADIAL = 2; let F_BITMAP = 3;
struct Fill { kind: u8, color: u32, mat: Mat, grad: i32, ngrad: i32, spread: u8, linear_rgb: bool, focal: f32, bmp: i32, repeat: bool, smooth: bool, is_bmpdata: bool }
struct Stop { pos: u8, color: u32 }
var stops: Stop[>..];
struct Style { fill: Fill, width: f32, cap0: u8, cap1: u8, join: u8, miter: f32, noscale_h: bool, noscale_v: bool, noclose: bool }
var styles: Style[>..];
// One fill or stroke of a shape. Items with the same `group` were drawn from
// one set of edges, so their fills tile the plane without overlapping.
struct Item { style: i32, style2: i32, seg: i32, n: i32, seg2: i32, group: i32, line: bool, nz: bool }
var items: Item[>..];

fn solid(c: u32) -> Fill { Fill { kind: 0, color: c, mat: Mat {}, smooth: true, .. } }
fn line_style(w: f32, f: Fill) -> Style { Style { fill: f, width: w, miter: 3.0, .. } }

fn gradr(r: Rd&, f: Fill&, ver: i64, focal: bool, morph: bool, second: bool) {
    let flags = u8r(r);
    f.spread = (flags >> 6) as! u8;
    f.linear_rgb = (flags >> 4) & 3 == 1;
    let n = flags & 15;
    f.grad = stops.len as! i32;
    f.ngrad = n as! i32;
    for i in n {
        var pos = u8r(r);
        var c = if ver >= 3 || morph { rgbar(r) } else { rgbr(r) };
        if morph { let p2 = u8r(r); let c2 = rgbar(r); if second { pos = p2; c = c2; } }
        stops.push(Stop { pos as! u8, c });
    }
    if focal { f.focal = fixed8r(r) as f32; if morph { let g = fixed8r(r); if second { f.focal = g as f32; } } }
}
fn fillr(r: Rd&, ver: i64, movie: i64, morph: bool, second: bool) -> Fill {
    let t = u8r(r);
    var f = solid(0);
    if t == 0 {
        f.color = if ver >= 3 || morph { rgbar(r) } else { rgbr(r) };
        if morph { let c = rgbar(r); if second { f.color = c; } }
    } else if t == 0x10 || t == 0x12 || t == 0x13 {
        f.mat = matr(r);
        if morph { let m = matr(r); if second { f.mat = m; } }
        f.kind = if t == 0x10 { 1 } else { 2 };
        gradr(r, f, ver, t == 0x13, morph, second);
    } else if t >= 0x40 && t <= 0x43 {
        let id = u16r(r);
        f.bmp = char_of(movie, id) as! i32;
        f.mat = matr(r);
        if morph { let m = matr(r); if second { f.mat = m; } }
        f.kind = F_BITMAP;
        f.repeat = t == 0x40 || t == 0x42;
        f.smooth = t < 0x42;
        if movies[movie].ver < 8 { f.smooth = true; }
    }
    return f;
}
fn liner(r: Rd&, ver: i64, movie: i64, morph: bool, second: bool) -> Style {
    var w = u16r(r);
    if morph { let w2 = u16r(r); if second { w = w2; } }
    var s = line_style(w as f32, solid(0));
    if ver >= 4 {
        let a = u8r(r);
        let b = u8r(r);
        s.cap0 = (a >> 6) as! u8;
        s.join = ((a >> 4) & 3) as! u8;
        s.noscale_h = a & 4 != 0;
        s.noscale_v = a & 2 != 0;
        s.noclose = b & 4 != 0;
        s.cap1 = (b & 3) as! u8;
        if s.join == 2 { s.miter = fixed8r(r) as f32; }
        if a & 8 != 0 { s.fill = fillr(r, ver, movie, morph, second); return s; }
        s.fill.color = rgbar(r);
        if morph { let c = rgbar(r); if second { s.fill.color = c; } }
    } else {
        s.fill.color = if ver >= 3 || morph { rgbar(r) } else { rgbr(r) };
        if morph { let c = rgbar(r); if second { s.fill.color = c; } }
    }
    return s;
}
struct StyleSet { fill0: i64, nfill: i64, line0: i64, nline: i64 }
fn stylesr(r: Rd&, ver: i64, movie: i64, morph: bool, second: bool) -> StyleSet {
    var s = StyleSet { styles.len, 0, 0, 0 };
    var n = u8r(r);
    if n == 255 && ver >= 2 { n = u16r(r); }
    for i in n { if r.p > r.end { break; } let f = fillr(r, ver, movie, morph, second); styles.push(line_style(0.0, f)); s.nfill++; }
    s.line0 = styles.len;
    n = u8r(r);
    if n == 255 { n = u16r(r); }
    for i in n { if r.p > r.end { break; } let l = liner(r, ver, movie, morph, second); styles.push(l); s.nline++; }
    return s;
}

struct Edge { s: Seg, f0: i32, f1: i32, ln: i32 }
var edges: Edge[>..];

fn flip(s: Seg) -> Seg { Seg { s.x1, s.y1, s.cx, s.cy, s.x0, s.y0, s.curve } }

// Turns the edges read since the last style change into items, one per style.
fn flush_edges(ss: StyleSet, group: i64) {
    if edges.len == 0 { return; }
    for i in ss.nfill + 1 {
        if i == 0 { continue; }
        let st = segs.len;
        for &e in edges {
            if e.f0 == e.f1 { continue; }
            if e.f1 == i { segs.push(e.s); } else if e.f0 == i { segs.push(flip(e.s)); }
        }
        if segs.len > st { items.push(Item { style: (ss.fill0 + i - 1) as! i32, style2: -1, seg: st as! i32, n: (segs.len - st) as! i32, seg2: -1, group: group as! i32, line: false, nz: shape_nz }); }
    }
    for i in ss.nline + 1 {
        if i == 0 { continue; }
        let st = segs.len;
        for &e in edges { if e.ln == i { segs.push(e.s); } }
        if segs.len > st { items.push(Item { style: (ss.line0 + i - 1) as! i32, style2: -1, seg: st as! i32, n: (segs.len - st) as! i32, seg2: -1, group: group as! i32, line: true, nz: false }); }
    }
    edges.clear();
}

// Reads shape records into items; glyphs and morphs pass keep = true and
// take the raw edges instead.
fn recordsr(r: Rd&, first: StyleSet, ver: i64, movie: i64, keep: bool) {
    var ss = first;
    r.bit = 0;
    var nf = ub(r, 4);
    var nl = ub(r, 4);
    var x = 0.0; var y = 0.0;
    var f0 = 0; var f1 = 0; var ln = 0;
    var group = 0;
    edges.clear();
    while r.p <= r.end {
        if ub(r, 1) == 0 {
            let fl = ub(r, 5);
            if fl == 0 { break; }
            if fl & 1 != 0 { let n = ub(r, 5); x = sb(r, n) as f64; y = sb(r, n) as f64; }
            if fl & 2 != 0 { f0 = ub(r, nf); }
            if fl & 4 != 0 { f1 = ub(r, nf); }
            if fl & 8 != 0 { ln = ub(r, nl); }
            if fl & 16 != 0 && ver >= 2 {
                if !keep { flush_edges(ss, group); }
                group++;
                r.bit = 0;
                ss = stylesr(r, ver, movie, false, false);
                r.bit = 0;
                nf = ub(r, 4);
                nl = ub(r, 4);
            }
        } else {
            let line = ub(r, 1) == 1;
            let n = ub(r, 4) + 2;
            let ox = x; let oy = y;
            var cx = 0.0; var cy = 0.0;
            if line {
                if ub(r, 1) == 1 { x += sb(r, n); y += sb(r, n); }
                else if ub(r, 1) == 1 { y += sb(r, n); }
                else { x += sb(r, n); }
                cx = (ox + x) * 0.5; cy = (oy + y) * 0.5;
            } else {
                cx = x + sb(r, n); cy = y + sb(r, n);
                x = cx + sb(r, n); y = cy + sb(r, n);
            }
            edges.push(Edge { s: Seg { ox as f32, oy as f32, cx as f32, cy as f32, x as f32, y as f32, !line }, f0: f0 as! i32, f1: f1 as! i32, ln: ln as! i32 });
        }
    }
    if !keep { flush_edges(ss, group); }
}

var shape_nz = false;                          // fills by winding number, not even-odd
fn parse_shape(c: i64) {
    let ch = chars[c];
    chars[c].done = true;
    var r = rd(ch.off, ch.end);
    let ver = match ch.tag { 2 => 1, 22 => 2, 32 => 3, _ => 4 };
    rectr(r);
    shape_nz = false;
    if ver == 4 { rectr(r); shape_nz = u8r(r) & 4 != 0; }
    let ss = stylesr(r, ver, ch.movie, false, false);
    let i0 = items.len;
    recordsr(r, ss, ver, ch.movie, false);
    chars[c].a = i0;
    chars[c].n = items.len - i0;
}
// A morph keeps the end shape's segments in a second run, matched one to one.
fn parse_morph(c: i64) {
    let ch = chars[c];
    chars[c].done = true;
    var r = rd(ch.off, ch.end);
    rectr(r); rectr(r);
    let v2 = ch.tag == 84;
    if v2 { rectr(r); rectr(r); u8r(r); }
    let off = u32r(r);
    let e = r.p + off;
    let save = r;
    let ver = if v2 { 4 } else { 3 };
    let s1 = stylesr(r, ver, ch.movie, true, false);
    let shape1 = r;
    r = save;
    let s2 = stylesr(r, ver, ch.movie, true, true);
    r = shape1;
    let i0 = items.len;
    recordsr(r, s1, 1, ch.movie, true);
    let from: Edge[] = copy(edges);
    var q = rd(e, ch.end);
    recordsr(q, s2, 1, ch.movie, true);
    let to: Edge[] = copy(edges);
    let n = min(from.len, to.len);
    for line in 2 {
        let cnt = if line == 0 { s1.nfill } else { s1.nline };
        for i in 1..cnt + 1 {
            let st = segs.len;
            for pass in 2 {
                for k in n {
                    let a = from[k];
                    var s = if pass == 0 { a.s } else { to[k].s };
                    if line == 1 { if a.ln == i { segs.push(s); } continue; }
                    if a.f0 == a.f1 { continue; }
                    if a.f1 == i { segs.push(s); } else if a.f0 == i { segs.push(flip(s)); }
                }
            }
            let m = (segs.len - st) / 2;
            if m == 0 { continue; }
            let b1 = if line == 0 { s1.fill0 } else { s1.line0 };
            let b2 = if line == 0 { s2.fill0 } else { s2.line0 };
            for k in m { if segs[st + k].curve || segs[st + m + k].curve { segs[st + k].curve = true; } }
            items.push(Item { style: (b1 + i - 1) as! i32, style2: (b2 + i - 1) as! i32, seg: st as! i32, n: m as! i32, seg2: (st + m) as! i32, group: 0, line: line == 1, nz: false });
        }
    }
    edges.clear();
    chars[c].a = i0;
    chars[c].n = items.len - i0;
}

// ---- fonts -------------------------------------------------------------------

struct Font { glyph: i64, n: i64, em: f64, ascent: f64, descent: f64, leading: f64, layout: bool, bold: bool, italic: bool, name: Span, movie: i32 }
struct Glyph { code: i32, seg: i32, n: i32, adv: f32, off: i32, end: i32 }
var fonts: Font[>..];
var glyphs: Glyph[>..];

fn load_glyph(g: i64) {
    let q = glyphs[g];
    if q.n >= 0 { return; }
    var r = rd(q.off, q.end);
    recordsr(r, StyleSet { 0, 0, 0, 0 }, 1, 0, true);
    glyphs[g].seg = segs.len as! i32;
    for &e in edges {
        // Glyphs use one fill, on either side.
        if e.f0 != 0 && e.f1 == 0 { segs.push(flip(e.s)); } else { segs.push(e.s); }
    }
    glyphs[g].n = edges.len as! i32;
    edges.clear();
}

fn parse_font(movie: i64, tag: i64, p: i64, end: i64) {
    var r = rd(p, end);
    let id = u16r(r);
    let c = add_char(movie, id, C_FONT, p, end, tag);
    if c < 0 { return; }
    var f = Font { glyph: glyphs.len, em: 1024.0, movie: movie as! i32, .. };
    if tag == 10 {
        let base = r.p;
        let n = u16r(r) / 2;
        f.n = n;
        for i in n {
            var q = rd(base + i * 2, end);
            let o = u16r(q);
            let e = if i + 1 < n { base + u16r(q) } else { end };
            glyphs.push(Glyph { code: -1, seg: 0, n: -1, adv: 0.0, off: (base + o) as! i32, end: e as! i32 });
        }
    } else {
        let fl = u8r(r);
        u8r(r);
        let nl = u8r(r);
        f.name = Span { r.p, min(end, r.p + nl) };
        while f.name.b > f.name.a && D[f.name.b - 1] == 0 { f.name.b--; }
        r.p += nl;
        f.bold = fl & 1 != 0;
        f.italic = fl & 2 != 0;
        if tag == 75 { f.em = 20480.0; }
        let n = u16r(r);
        f.n = n;
        let base = r.p;
        let wide = fl & 8 != 0;
        let sz = if wide { 4 } else { 2 };
        for i in n {
            var q = rd(base + i * sz, end);
            let o = if wide { u32r(q) } else { u16r(q) };
            let e = if wide { u32r(q) } else { u16r(q) };
            glyphs.push(Glyph { code: 0, seg: 0, n: -1, adv: 0.0, off: (base + o) as! i32, end: min(end, base + e) as! i32 });
        }
        var q = rd(base + n * sz, end);
        let co = if n == 0 && q.p + 1 >= end { 0 } else if wide { u32r(q) } else { u16r(q) };
        q.p = base + co;
        for i in n { glyphs[f.glyph + i].code = (if fl & 4 != 0 || tag == 75 { u16r(q) } else { u8r(q) }) as! i32; }
        if fl & 128 != 0 {
            f.layout = true;
            f.ascent = u16r(q) as f64;
            f.descent = u16r(q) as f64;
            f.leading = i16r(q) as f64;
            for i in n { glyphs[f.glyph + i].adv = i16r(q) as f32; }
        }
    }
    fonts.push(f);
    chars[c].a = fonts.len - 1;
}
fn parse_font_info(movie: i64, tag: i64, p: i64, end: i64) {
    var r = rd(p, end);
    let c = char_of(movie, u16r(r));
    if c < 0 || chars[c].kind != C_FONT { return; }
    let f .= fonts[chars[c].a];
    let nl = u8r(r);
    f.name = Span { r.p, min(end, r.p + nl) };
    r.p += nl;
    let fl = u8r(r);
    f.bold = fl & 2 != 0;
    f.italic = fl & 4 != 0;
    if tag == 62 { u8r(r); }
    for i in f.n { glyphs[f.glyph + i].code = (if fl & 1 != 0 || tag == 62 { u16r(r) } else { u8r(r) }) as! i32; }
}
// Which glyph of font f draws a character, or -1.
fn find_glyph(f: i64, code: i64) -> i64 {
    let o = fonts[f];
    // Codes are sorted in files that Flash wrote; fall back to a scan.
    var lo = 0;
    var hi = o.n;
    while lo < hi {
        let m = (lo + hi) / 2;
        if glyphs[o.glyph + m].code < code { lo = m + 1; } else { hi = m; }
    }
    if lo < o.n && glyphs[o.glyph + lo].code == code { return o.glyph + lo; }
    for i in o.n { if glyphs[o.glyph + i].code == code { return o.glyph + i; } }
    -1
}

// The device font, a TrueType file built into the program.
var ttf_base = 0;
struct Table { off: i64, len: i64 }
fn be16(p: i64) -> i64 { if p + 1 < D.len && p >= 0 { D[p] as i64 << 8 | D[p + 1] } else { 0 } }
fn be32(p: i64) -> i64 { be16(p) << 16 | be16(p + 2) }
fn ttf_table(name: const u8[:]) -> i64 {
    let n = be16(ttf_base + 4);
    for i in n { let e = ttf_base + 12 + i * 16; if D[e..e + 4] == name { return ttf_base + be32(e + 8); } }
    -1
}
var ttf_glyf = 0; var ttf_loca = 0; var ttf_long = false;
fn load_ttf(data: const u8[:]) -> i64 {
    ttf_base = D.len;
    D.append(data);
    let head = ttf_table("head");
    let hhea = ttf_table("hhea");
    let hmtx = ttf_table("hmtx");
    let cmap = ttf_table("cmap");
    let maxp = ttf_table("maxp");
    ttf_glyf = ttf_table("glyf");
    ttf_loca = ttf_table("loca");
    if head < 0 || hhea < 0 || hmtx < 0 || cmap < 0 || ttf_glyf < 0 || ttf_loca < 0 { return -1; }
    ttf_long = be16(head + 50) == 1;
    var f = Font { glyph: glyphs.len, em: be16(head + 18) as f64, ascent: (be16(hhea + 4) as! i16) as f64, descent: -((be16(hhea + 6) as! i16) as f64), leading: 0.0, layout: true, movie: -1, .. };
    let nh = be16(hhea + 34);
    let ng = be16(maxp + 4);
    var sub = -1;
    for i in be16(cmap + 2) {
        let e = cmap + 4 + i * 8;
        let o = cmap + be32(e + 4);
        if be16(o) == 4 { sub = o; }
    }
    if sub < 0 { return -1; }
    let sc = be16(sub + 6) / 2;
    for s in sc {
        let endc = be16(sub + 14 + s * 2);
        let start = be16(sub + 16 + sc * 2 + s * 2);
        let delta = be16(sub + 16 + sc * 4 + s * 2);
        let ra = sub + 16 + sc * 6 + s * 2;
        let ro = be16(ra);
        if start == 0xFFFF { break; }
        for ch in start..endc + 1 {
            var g = if ro == 0 { (ch + delta) & 0xFFFF } else { be16(ra + ro + (ch - start) * 2) };
            if ro != 0 && g != 0 { g = (g + delta) & 0xFFFF; }
            if g == 0 || g >= ng { continue; }
            let adv = be16(hmtx + min(g, nh - 1) * 4);
            glyphs.push(Glyph { code: ch as! i32, seg: 0, n: -1, adv: adv as f32, off: (-1 - g) as! i32, end: 0 });
            f.n++;
        }
    }
    fonts.push(f);
    fonts.len - 1
}
recursive fn ttf_outline(g: i64, a: f64, b: f64, c: f64, d: f64, e: f64, f: f64, depth: i64) {
    let lo = if ttf_long { be32(ttf_loca + g * 4) } else { be16(ttf_loca + g * 2) * 2 };
    let hi = if ttf_long { be32(ttf_loca + g * 4 + 4) } else { be16(ttf_loca + g * 2 + 2) * 2 };
    if hi <= lo || depth > 5 { return; }
    var p = ttf_glyf + lo;
    let nc = be16(p) as! i16;
    p += 10;
    if nc < 0 {
        loop {
            let fl = be16(p);
            let sub = be16(p + 2);
            p += 4;
            var dx = 0.0; var dy = 0.0;
            if fl & 1 != 0 { dx = (be16(p) as! i16) as f64; dy = (be16(p + 2) as! i16) as f64; p += 4; }
            else { dx = (D[p] as! i8) as f64; dy = (D[p + 1] as! i8) as f64; p += 2; }
            var m0 = 1.0; var m1 = 0.0; var m2 = 0.0; var m3 = 1.0;
            if fl & 8 != 0 { m0 = (be16(p) as! i16) / 16384.0; m3 = m0; p += 2; }
            else if fl & 0x40 != 0 { m0 = (be16(p) as! i16) / 16384.0; m3 = (be16(p + 2) as! i16) / 16384.0; p += 4; }
            else if fl & 0x80 != 0 { m0 = (be16(p) as! i16) / 16384.0; m1 = (be16(p + 2) as! i16) / 16384.0; m2 = (be16(p + 4) as! i16) / 16384.0; m3 = (be16(p + 6) as! i16) / 16384.0; p += 8; }
            ttf_outline(sub, a * m0 + c * m1, b * m0 + d * m1, a * m2 + c * m3, b * m2 + d * m3, a * dx + c * dy + e, b * dx + d * dy + f, depth + 1);
            if fl & 0x20 == 0 { break; }
        }
        return;
    }
    {
        var ends: i64[>..] = [];
        for i in nc as i64 { ends.push(be16(p)); p += 2; }
        let np = if ends.len > 0 { ends[ends.len - 1] + 1 } else { 0 };
        p += 2 + be16(p);
        var fl: u8[>..] = [];
        while fl.len < np && p < D.len {
            let v = D[p]; p++;
            fl.push(v);
            if v & 8 != 0 { let k = D[p]; p++; for j in k { fl.push(v); } }
        }
        var xs: f64[>..] = [];
        var ys: f64[>..] = [];
        for axis in 2 {
            var v = 0;
            let sh: u8 = if axis == 0 { 2 } else { 4 };
            let sm: u8 = if axis == 0 { 16 } else { 32 };
            for i in np {
                let w = fl[i];
                if w & sh != 0 { let q: i64 = D[p]; p++; v += if w & sm != 0 { q } else { -q }; }
                else if w & sm == 0 { v += be16(p) as! i16; p += 2; }
                if axis == 0 { xs.push(v as f64); } else { ys.push(v as f64); }
            }
        }
        var s0 = 0;
        for en in ends {
            let n = en - s0 + 1;
            if n >= 2 {
                // Start on an on-curve point, or halfway between two that are not.
                var st = 0;
                while st < n && fl[s0 + st] & 1 == 0 { st++; }
                var x0 = 0.0; var y0 = 0.0;
                if st == n { st = 0; x0 = (xs[s0] + xs[en]) * 0.5; y0 = (ys[s0] + ys[en]) * 0.5; st = -1; }
                else { x0 = xs[s0 + st]; y0 = ys[s0 + st]; }
                let fx = x0; let fy = y0;
                var have = false;
                var qx = 0.0; var qy = 0.0;
                for k in 1..n + 1 {
                    let i = s0 + (st + k) % n;
                    let last = k == n && st >= 0;
                    let on = fl[i] & 1 != 0 || last;
                    let tx = if last { fx } else { xs[i] };
                    let ty = if last { fy } else { ys[i] };
                    if on { ttf_seg(a, b, c, d, e, f, x0, y0, if have { qx } else { (x0 + tx) * 0.5 }, if have { qy } else { (y0 + ty) * 0.5 }, tx, ty, have); x0 = tx; y0 = ty; have = false; }
                    else {
                        if have { let mx = (qx + tx) * 0.5; let my = (qy + ty) * 0.5; ttf_seg(a, b, c, d, e, f, x0, y0, qx, qy, mx, my, true); x0 = mx; y0 = my; }
                        qx = tx; qy = ty; have = true;
                    }
                }
                if have { ttf_seg(a, b, c, d, e, f, x0, y0, qx, qy, fx, fy, true); }
            }
            s0 = en + 1;
        }
    }
}
fn ttf_seg(a: f64, b: f64, c: f64, d: f64, e: f64, f: f64, x0: f64, y0: f64, cx: f64, cy: f64, x1: f64, y1: f64, curve: bool) {
    segs.push(Seg { (a * x0 + c * y0 + e) as f32, -(b * x0 + d * y0 + f) as f32, (a * cx + c * cy + e) as f32, -(b * cx + d * cy + f) as f32,
                    (a * x1 + c * y1 + e) as f32, -(b * x1 + d * y1 + f) as f32, curve });
}
fn glyph_segs(g: i64) {
    let q = glyphs[g];
    if q.n >= 0 { return; }
    if q.off < 0 {
        glyphs[g].seg = segs.len as! i32;
        ttf_outline(-1 - q.off, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0);
        glyphs[g].n = segs.len as! i32 - glyphs[g].seg;
    } else { load_glyph(g); }
}

// ---- sounds ------------------------------------------------------------------

struct SoundC { fmt: i64, rate: i64, bits16: bool, stereo: bool, samples: i64, off: i64, end: i64, pcm: i64, npcm: i64, handle: u64, delay: i64 }
var sounds: SoundC[>..];
let RATES = [5512, 11025, 22050, 44100];
fn parse_sound(movie: i64, p: i64, end: i64) {
    var r = rd(p, end);
    let id = u16r(r);
    let c = add_char(movie, id, C_SOUND, p, end, 14);
    if c < 0 { return; }
    let f = u8r(r);
    let n = u32r(r);
    var delay = 0;
    if f >> 4 == 2 { delay = i16r(r); }
    sounds.push(SoundC { fmt: f >> 4, rate: RATES[(f >> 2) & 3], bits16: f & 2 != 0, stereo: f & 1 != 0, samples: n, off: r.p, end: end, pcm: -1, delay: delay, .. });
    chars[c].a = sounds.len - 1;
}

// ---- loading -----------------------------------------------------------------

struct VFrame { ch: i32, num: i32, off: i64, end: i64 }
var vframes: VFrame[>..];                      // pictures of embedded video, in file order
struct InitAct { ch: i32, off: i64, end: i64 }
struct Export { movie: i32, id: i32, name: Span }
struct Import { movie: i32, url: Span, id: i32, name: Span }
var exports: Export[>..];
var imports: Import[>..];
var init_acts: InitAct[>..];
struct Scale9 { ch: i32, r: Rect }
var jpeg_tables: Span[>..];                    // one per movie

fn scan_timeline(c: i64, p0: i64, end: i64) {
    let l0 = labels.len;
    let f0 = frame_pos.len;
    var p = p0;
    var frames = 0;
    var ended_ = false;
    frame_pos.push(p);
    while p < end {
        let t = next_tag(p, end);
        if t.code == 0 { ended_ = true; break; }
        if t.code == 1 { frames++; frame_pos.push(t.end); }
        if t.code == 61 { var r = rd(t.p, t.end); let v = char_of(chars[c].movie, u16r(r)); let n = u16r(r); if v >= 0 { vframes.push(VFrame { v as! i32, n as! i32, r.p, t.end }); } }
        if t.code == 43 { var r = rd(t.p, t.end); labels.push(Label { c as! i32, (frames + 1) as! i32, cstr(r) }); }
        p = t.end;
    }
    chars[c].off = p0;
    chars[c].end = end;
    chars[c].a = f0;
    chars[c].n = frames;
    chars[c].noend = !ended_;
    chars[c].b = l0;
}
fn find_label(c: i64, name: const u8[:], fold: bool) -> i64 {
    var i = chars[c].b;
    while i < labels.len && labels[i].ch == c {
        let s = labels[i].s;
        if (if fold { same_fold(D[s.a..s.b], name) } else { D[s.a..s.b] == name }) { return labels[i].frame; }
        i++;
    }
    -1
}
fn low(c: u8) -> u8 { if c >= 'A' && c <= 'Z' { c + 32 } else { c } }
fn same_fold(a: const u8[:], b: const u8[:]) -> bool {
    if a.len != b.len { return false; }
    for i in a.len { if low(a[i]) != low(b[i]) { return false; } }
    true
}

// Reads the file header and every definition. Returns the movie's index, or -1.
// Loading goes in steps, so that a window can show how far it is.
struct Load { phase: i64, sig: u8, ver: i64, size: i64, base: i64, m: i64, start: i64, p: i64, root: i64, bits: Bits, z: Lzma }
fn swf_begin(q: Load&, file: const u8[:]) -> bool {
    q.phase = 0;
    if file.len < 8 { return false; }
    q.sig = file[0];
    if file[1] != 'W' || file[2] != 'S' || q.sig != 'F' && q.sig != 'C' && q.sig != 'Z' { return false; }
    q.ver = file[3];
    q.size = file[4] as i64 | (file[5] as i64) << 8 | (file[6] as i64) << 16 | (file[7] as i64) << 24;
    q.base = D.len;
    q.bits = Bits { p: 0, buf: 0, n: 0 };
    if q.sig == 'Z' { return file.len >= 18 && lzma_begin(q.z, file[12..], q.size - 8, q.base); }
    true
}
// Works until the clock passes `until`: true once the movie is all there, as q.m.
fn swf_step(q: Load&, file: const u8[:], until: f64) -> bool {
    while q.phase == 0 {                       // unpacking
        var r: i64 = 1;
        match q.sig {
            'F' => { D.append(file[8..]); },
            'C' => { r = if file.len < 10 { -1 } else { inflate_block(q.bits, file[10..], D, q.base) }; },
            _ => { r = lzma_some(q.z, file[12..], D, D.len - q.base + 65536); },
        }
        if r != 0 { q.phase = 1; }             // damaged files play as far as they go
        if clock() > until { return false; }
    }
    if q.phase == 1 {
        q.phase = 2;
        q.z.lit.clear();
        let end = D.len;
        var r = rd(q.base, end);
        let m = movies.len;
        movies.push(Movie { ver: q.ver, base: q.base, end: end, size: rectr(r), fps: 0.0, frames: 0, bg: 0xFFFFFFFF, has_bg: false, as3: false, root: -1, raw_len: q.size, url: -1, tags: 0 });
        jpeg_tables.push(Span { 0, 0 });
        let mv .= movies[m];
        mv.fps = u16r(r) / 256.0;
        if mv.fps <= 0.0 { mv.fps = 0.01; }
        mv.frames = u16r(r);
        mv.tags = r.p;
        let root = new_char(m, 0, C_SPRITE, r.p, end, 0);
        chars[root].done = true;
        mv.root = root as! i32;
        q.m = m; q.root = root; q.start = r.p; q.p = r.p;
    }
    let end = movies[q.m].end;
    var n = 0;
    while q.p < end {
        let t = next_tag(q.p, end);
        if t.code == 0 { break; }
        define_tag(q.m, t);
        q.p = t.end;
        n++;
        if n & 15 == 0 && clock() > until { return false; }
    }
    scan_timeline(q.root, q.start, end);
    true
}
fn load_part(q: Load&) -> f64 {                // how much of it is done, 0 to 1
    if q.phase == 0 { 0.7 * clamp((D.len - q.base) as f64 / max(1, q.size), 0.0, 1.0) }
    else if q.phase == 1 { 0.7 }
    else { 0.7 + 0.3 * clamp((q.p - q.start) as f64 / max(1, movies[q.m].end - q.start), 0.0, 1.0) }
}
fn load_swf(file: const u8[:]) -> i64 {
    var q = Load { .. };
    if !swf_begin(q, file) { return -1; }
    while !swf_step(q, file, 1.0e300) {}
    // Header frame counts win for _totalframes, but never reach past the tags.
    return q.m;
}
fn define_tag(m: i64, t: Tag) {
    var r = rd(t.p, t.end);
    match t.code {
        2, 22, 32, 83 => {
            let c = add_char(m, u16r(r), C_SHAPE, r.p, t.end, t.code);
            if c >= 0 { chars[c].bounds = rectr(r); }
        },
        46, 84 => {
            let c = add_char(m, u16r(r), C_MORPH, r.p, t.end, t.code);
            if c >= 0 { chars[c].bounds = rectr(r); chars[c].bounds2 = rectr(r); }
        },
        6, 21, 35, 90, 20, 36 => { add_char(m, u16r(r), C_BITMAP, r.p, t.end, t.code); },
        8 => { jpeg_tables[m] = Span { t.p, t.end }; },
        10, 48, 75 => { parse_font(m, t.code, t.p, t.end); },
        13, 62 => { parse_font_info(m, t.code, t.p, t.end); },
        11, 33 => {
            let c = add_char(m, u16r(r), C_TEXT, r.p, t.end, t.code);
            if c >= 0 { chars[c].bounds = rectr(r); }
        },
        37 => {
            let c = add_char(m, u16r(r), C_EDIT, r.p, t.end, t.code);
            if c >= 0 { chars[c].bounds = rectr(r); }
        },
        39 => {
            let c = add_char(m, u16r(r), C_SPRITE, r.p, t.end, t.code);
            if c >= 0 { u16r(r); scan_timeline(c, r.p, t.end); }
        },
        7, 34 => { add_char(m, u16r(r), C_BUTTON, r.p, t.end, t.code); },
        14 => { parse_sound(m, t.p, t.end); },
        60 => {
            let c = add_char(m, u16r(r), C_VIDEO, r.p, t.end, t.code);
            if c >= 0 { u16r(r); let w = u16r(r) * 20; let h = u16r(r) * 20; chars[c].bounds = Rect { 0.0, 0.0, w as f64, h as f64 }; chars[c].a = u8r(r); chars[c].b = u8r(r); }
        },
        56 => {
            let n = u16r(r);
            for i in n { let id = u16r(r); let s = cstr(r); exports.push(Export { m as! i32, id as! i32, s }); }
        },
        57, 71 => {
            let url = cstr(r);
            if t.code == 71 { u16r(r); }
            let n = u16r(r);
            for i in n { let id = u16r(r); let s = cstr(r); imports.push(Import { m as! i32, url, id as! i32, s }); }
        },
        59 => { let c = char_of(m, u16r(r)); init_acts.push(InitAct { c as! i32, r.p, t.end }); },
        87, 91 => { let id = u16r(r); if t.code == 87 { u32r(r); } add_char(m, id, C_BINARY, min(r.p, t.end), t.end, t.code); },
        9 => { if !movies[m].has_bg { movies[m].bg = rgbr(r); movies[m].has_bg = true; } },
        65 => { let n = u16r(r); if m == 0 { script_limit = n; } },
        69 => { movies[m].as3 = u8r(r) & 8 != 0; },
        _ => {},
    }
}
fn find_export(m: i64, name: const u8[:], fold: bool) -> i64 {
    var i = exports.len;
    while i > 0 {
        i--;
        let e = exports[i];
        if e.movie != m { continue; }
        let s = D[e.name.a..e.name.b];
        if (if fold { same_fold(s, name) } else { s == name }) { return char_of(m, e.id); }
    }
    -1
}
