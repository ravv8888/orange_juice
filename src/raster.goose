// The software renderer: anti-aliased paths, gradients, bitmaps, masks, blend
// modes and filters, on premultiplied 0xAARRGGBB surfaces.
//
// Coverage is exact area per pixel. The fills of one edge set tile the plane,
// so they are combined against the same backdrop, which leaves no seams.
import std;
import math;
import swf;
import image;
import shade;

struct Surf { off: i64, w: i64, h: i64 }
var fb: u32[>..];                              // a stack of surfaces
var fb_top = 0;
fn push_surf(w: i64, h: i64) -> Surf {
    let s = Surf { fb_top, w, h };
    let e = fb_top + w * h;
    let old = min(fb.len, e);
    for i in fb_top..old { fb[i] = 0; }
    if fb.len < e { fb.resize(e, 0); }
    fb_top = e;
    return s;
}
var T: Surf;                                   // the current target
var clip_x0 = 0; var clip_y0 = 0; var clip_x1 = 0; var clip_y1 = 0;
fn set_target(s: Surf) { T = s; clip_x0 = 0; clip_y0 = 0; clip_x1 = s.w; clip_y1 = s.h; }

// Masks: a stack of coverage planes the size of the target they were made for.
var masks: u8[>..<];
var mask_at = -1;

struct P2 { x: f32, y: f32 }
struct Ln { x0: f32, y0: f32, x1: f32, y1: f32 }
var lines: Ln[>..];
var lx0: f32 = 0.0; var ly0: f32 = 0.0; var lx1: f32 = 0.0; var ly1: f32 = 0.0;

fn path_begin() { lines.clear(); lx0 = 1.0e9; ly0 = 1.0e9; lx1 = -1.0e9; ly1 = -1.0e9; }
fn path_line(x0: f32, y0: f32, x1: f32, y1: f32) {
    lx0 = min(lx0, min(x0, x1)); lx1 = max(lx1, max(x0, x1));
    ly0 = min(ly0, min(y0, y1)); ly1 = max(ly1, max(y0, y1));
    if y0 != y1 { lines.push(Ln { x0, y0, x1, y1 }); }
}
fn curve_steps(ax: f32, ay: f32, cx: f32, cy: f32, bx: f32, by: f32) -> i64 {
    let dx = ax - 2.0 * cx + bx; let dy = ay - 2.0 * cy + by;
    let d = sqrt(dx * dx + dy * dy);
    clamp((sqrt(d * 2.0) as i64) + 1, 1, 40)
}
fn lerp_seg(a: Seg, b: Seg, t: f32) -> Seg {
    let u: f32 = 1.0 - t;
    Seg { a.x0 * u + b.x0 * t, a.y0 * u + b.y0 * t, a.cx * u + b.cx * t, a.cy * u + b.cy * t, a.x1 * u + b.x1 * t, a.y1 * u + b.y1 * t, a.curve || b.curve }
}
fn path_segs(first: i64, n: i64, seg2: i64, t: f32, m: Mat) {
    let a = m.a as f32; let b = m.b as f32; let c = m.c as f32; let d = m.d as f32; let e = m.tx as f32; let f = m.ty as f32;
    for i in n {
        var s = segs[first + i];
        if seg2 >= 0 { s = lerp_seg(s, segs[seg2 + i], t); }
        let x0 = a * s.x0 + c * s.y0 + e; let y0 = b * s.x0 + d * s.y0 + f;
        let x1 = a * s.x1 + c * s.y1 + e; let y1 = b * s.x1 + d * s.y1 + f;
        if !s.curve { path_line(x0, y0, x1, y1); continue; }
        let qx = a * s.cx + c * s.cy + e; let qy = b * s.cx + d * s.cy + f;
        let k = curve_steps(x0, y0, qx, qy, x1, y1);
        var ox = x0; var oy = y0;
        for j in 1..k + 1 {
            let u = j as f32 / (k as f32); let v: f32 = 1.0 - u;
            let nx = if j == k { x1 } else { v * v * x0 + 2.0 * u * v * qx + u * u * x1 };
            let ny = if j == k { y1 } else { v * v * y0 + 2.0 * u * v * qy + u * u * y1 };
            path_line(ox, oy, nx, ny);
            ox = nx; oy = ny;
        }
    }
}
fn poly(ps: P2[:]) {
    var area: f32 = 0.0;
    for p, i in ps { let q = ps[(i + 1) % ps.len]; area += p.x * q.y - q.x * p.y; }
    for p, i in ps {
        let q = ps[(i + 1) % ps.len];
        if area >= 0.0 { path_line(p.x, p.y, q.x, q.y); } else { path_line(q.x, q.y, p.x, p.y); }
    }
}
fn disc(x: f32, y: f32, r: f32) {
    let n = clamp((sqrt(r) * 5.0) as i64, 6, 48);
    var ox = x + r; var oy = y;
    for i in 1..n + 1 {
        let t = i as f32 / (n as f32) * 6.2831853;
        let nx = if i == n { x + r } else { x + r * cos(t) };
        let ny = if i == n { y } else { y + r * sin(t) };
        path_line(ox, oy, nx, ny);
        ox = nx; oy = ny;
    }
}
var chain: P2[>..];
fn stroke_chain(w: f32, st: Style) {
    // Drops repeated points, then lays down a box per segment plus joins and caps.
    if chain.len == 0 { return; }
    var k = 1;
    for i in 1..chain.len {
        let p = chain[i]; let q = chain[k - 1];
        if abs(p.x - q.x) + abs(p.y - q.y) > 0.001 { chain[k] = p; k++; }
    }
    chain.resize(k);
    let h = w * 0.5;
    if chain.len == 1 {
        let p = chain[0];
        if st.cap0 == 0 { disc(p.x, p.y, h); }
        else if st.cap0 == 2 { poly([P2 { p.x - h, p.y - h }, P2 { p.x + h, p.y - h }, P2 { p.x + h, p.y + h }, P2 { p.x - h, p.y + h }]); }
        return;
    }
    let n = chain.len;
    let closed = !st.noclose && n > 2 && abs(chain[0].x - chain[n - 1].x) + abs(chain[0].y - chain[n - 1].y) < 0.01;
    for i in n - 1 {
        var a = chain[i]; var b = chain[i + 1];
        var dx = b.x - a.x; var dy = b.y - a.y;
        let l = sqrt(dx * dx + dy * dy);
        dx = dx / l * h; dy = dy / l * h;
        if !closed && i == 0 { if st.cap0 == 2 { a.x -= dx; a.y -= dy; } else if st.cap0 == 0 { disc(a.x, a.y, h); } }
        if !closed && i == n - 2 { if st.cap1 == 2 { b.x += dx; b.y += dy; } else if st.cap1 == 0 { disc(b.x, b.y, h); } }
        poly([P2 { a.x - dy, a.y + dx }, P2 { b.x - dy, b.y + dx }, P2 { b.x + dy, b.y - dx }, P2 { a.x + dy, a.y - dx }]);
        if i == n - 2 && !closed { continue; }
        let c = chain[if i == n - 2 { 1 } else { i + 2 }];
        var ex = c.x - b.x; var ey = c.y - b.y;
        let m = sqrt(ex * ex + ey * ey);
        ex = ex / m * h; ey = ey / m * h;
        let cr = dx * ey - dy * ex;
        if h < 0.75 || abs(cr) < 0.02 * h * h && dx * ex + dy * ey > 0.0 { if h >= 0.75 { poly([P2 { b.x, b.y }, P2 { b.x - dy, b.y + dx }, P2 { b.x - ey, b.y + ex }]); poly([P2 { b.x, b.y }, P2 { b.x + dy, b.y - dx }, P2 { b.x + ey, b.y - ex }]); } continue; }
        if st.join == 0 { disc(b.x, b.y, h); continue; }
        let s: f32 = if cr > 0.0 { 1.0 } else { -1.0 };
        let p = P2 { b.x + s * dy, b.y - s * dx }; let q = P2 { b.x + s * ey, b.y - s * ex };
        if st.join == 2 {
            let mx = p.x + q.x - 2.0 * b.x; let my = p.y + q.y - 2.0 * b.y;
            let mm = mx * mx + my * my;
            if mm > 0.0001 {
                let f = 2.0 * h * h / mm;
                if f * f * mm <= st.miter * st.miter * h * h { poly([P2 { b.x, b.y }, p, P2 { b.x + mx * f, b.y + my * f }, q]); continue; }
            }
        }
        poly([P2 { b.x, b.y }, p, q]);
    }
}
fn stroke_segs(first: i64, n: i64, seg2: i64, t: f32, m: Mat, st: Style, unit: f64) {
    var sc = sqrt(abs(det(m)));
    if st.noscale_h && st.noscale_v { sc = unit; }
    else if st.noscale_h { sc = sqrt(m.c * m.c + m.d * m.d); }
    else if st.noscale_v { sc = sqrt(m.a * m.a + m.b * m.b); }
    let w = max(st.width * sc, 1.0) as f32;
    chain.clear();
    var ex: f32 = 0.0; var ey: f32 = 0.0;
    let a = m.a as f32; let b = m.b as f32; let c = m.c as f32; let d = m.d as f32; let e = m.tx as f32; let f = m.ty as f32;
    for i in n {
        var s = segs[first + i];
        if seg2 >= 0 { s = lerp_seg(s, segs[seg2 + i], t); }
        let x0 = a * s.x0 + c * s.y0 + e; let y0 = b * s.x0 + d * s.y0 + f;
        let x1 = a * s.x1 + c * s.y1 + e; let y1 = b * s.x1 + d * s.y1 + f;
        if chain.len > 0 && abs(x0 - ex) + abs(y0 - ey) > 0.01 { stroke_chain(w, st); chain.clear(); }
        if chain.len == 0 { chain.push(P2 { x0, y0 }); }
        if s.curve {
            let qx = a * s.cx + c * s.cy + e; let qy = b * s.cx + d * s.cy + f;
            let k = curve_steps(x0, y0, qx, qy, x1, y1) + (if w > 6.0 { 4 } else { 0 });
            for j in 1..k {
                let u = j as f32 / (k as f32); let v: f32 = 1.0 - u;
                chain.push(P2 { v * v * x0 + 2.0 * u * v * qx + u * u * x1, v * v * y0 + 2.0 * u * v * qy + u * u * y1 });
            }
        }
        chain.push(P2 { x1, y1 });
        ex = x1; ey = y1;
    }
    stroke_chain(w, st);
}

// ---- coverage ----------------------------------------------------------------

var acc: f32[>..];
struct Box { x: i64, y: i64, w: i64, h: i64 }
// Rasterizes the lines into signed area per pixel; the box is empty if nothing shows.
fn rasterize() -> Box {
    if lx1 < lx0 { return Box { 0, 0, 0, 0 }; }
    let bx = clamp(floor(lx0) as i64, clip_x0, clip_x1);
    let by = clamp(floor(ly0) as i64, clip_y0, clip_y1);
    let ex = clamp(ceil(lx1) as i64, clip_x0, clip_x1);
    let ey = clamp(ceil(ly1) as i64, clip_y0, clip_y1);
    if ex <= bx || ey <= by { return Box { 0, 0, 0, 0 }; }
    let w = ex - bx; let h = ey - by;
    let st = w + 2;
    if acc.len < st * h { acc.resize(st * h, 0.0); }
    let buf = acc[..st * h];
    for &v in buf { v = 0.0; }
    let fw = w as f32; let fh = h as f32;
    let ox = bx as f32; let oy = by as f32;
    for &l in lines {
        var x0 = l.x0 - ox; var y0 = l.y0 - oy; var x1 = l.x1 - ox; var y1 = l.y1 - oy;
        var dir: f32 = 1.0;
        if y0 > y1 { let a = x0; x0 = x1; x1 = a; let b = y0; y0 = y1; y1 = b; dir = -1.0; }
        if y1 <= 0.0 || y0 >= fh { continue; }
        let k = (x1 - x0) / (y1 - y0);
        if y0 < 0.0 { x0 -= y0 * k; y0 = 0.0; }
        if y1 > fh { x1 -= (y1 - fh) * k; y1 = fh; }
        if x0 >= fw && x1 >= fw { continue; }
        var y = y0 as i64;
        var x = x0;
        var cy = y0;
        while cy < y1 && y < h {
            let ny = min(y1, (y + 1) as f32);
            let dy = ny - cy;
            let nx = if ny == y1 { x1 } else { x + k * dy };
            let row = y * st;
            let d = dy * dir;
            let a = clamp(min(x, nx), 0.0, fw); let b = clamp(max(x, nx), 0.0, fw);
            let ia = a as i64;
            let fa = a - (ia as f32);
            if b <= (ia + 1) as f32 {
                let m = 1.0 - (fa + (b - (ia as f32))) * 0.5;
                buf[row + ia] += d * m;
                buf[row + ia + 1] += d * (1.0 - m);
            } else {
                // The line crosses several pixels of this row.
                let s = 1.0 / (b - a);
                let ib = ceil(b) as i64;
                let a0 = 0.5 * s * (1.0 - fa) * (1.0 - fa);
                buf[row + ia] += d * a0;
                var prev = a0;
                for i in ia + 1..ib {
                    let q = b - (i as f32);
                    let c = if i == ib - 1 { 1.0 - s * q * q * 0.5 } else { s * ((i as f32) + 0.5 - a) };
                    buf[row + i] += d * (c - prev);
                    prev = c;
                }
                buf[row + ib] += d * (1.0 - prev);
            }
            x = nx; cy = ny; y++;
        }
    }
    // Integrate along each row.
    for y in h {
        let row = buf[y * st..y * st + st];
        var s: f32 = 0.0;
        for &v in row { s += v; v = s; }
    }
    return Box { bx, by, w, h };
}
inline fn cover(v: f32, evenodd: bool) -> i64 {
    var a = abs(v);
    if evenodd && a > 1.0 { a = a % 2.0; if a > 1.0 { a = 2.0 - a; } }
    (min(a, 1.0) * 256.0 + 0.5) as i64
}

// ---- paint -------------------------------------------------------------------

fn is_ident(c: Cx) -> bool { c.rm == 1.0 && c.gm == 1.0 && c.bm == 1.0 && c.am == 1.0 && c.ra == 0.0 && c.ga == 0.0 && c.ba == 0.0 && c.aa == 0.0 }
// Straight alpha in, straight alpha out.
fn cx_color(c: u32, x: Cx) -> u32 {
    let a = clamp((c >> 24) * x.am + x.aa, 0.0, 255.0) as! u32;
    let r = clamp((c >> 16 & 255) * x.rm + x.ra, 0.0, 255.0) as! u32;
    let g = clamp((c >> 8 & 255) * x.gm + x.ga, 0.0, 255.0) as! u32;
    let b = clamp((c & 255) * x.bm + x.ba, 0.0, 255.0) as! u32;
    a << 24 | r << 16 | g << 8 | b
}
inline fn scale_px(c: u32, m: u32) -> u32 {            // m is 0..256
    (((c & 0xFF00FF) * m + 0x800080) >> 8 & 0xFF00FF) | (((c >> 8 & 0xFF00FF) * m + 0x800080) & 0xFF00FF00)
}
inline fn over(d: u32, s: u32) -> u32 {
    let ia = 255 - (s >> 24);
    if ia == 0 { return s; }
    let m = ia + (ia >> 7);
    let q = scale_px(d, m);
    // Per-channel sums cannot overflow for premultiplied colours, bar rounding.
    let lo = (q & 0xFF00FF) + (s & 0xFF00FF);
    let hi = (q >> 8 & 0xFF00FF) + (s >> 8 & 0xFF00FF);
    let cl = (lo & 0x1000100) - ((lo & 0x1000100) >> 8);
    let ch = (hi & 0x1000100) - ((hi & 0x1000100) >> 8);
    (lo | cl) & 0xFF00FF | ((hi | ch) & 0xFF00FF) << 8
}

var lut: u32[256];
fn make_lut(f: Fill, f2: Fill, t: f64, x: Cx) {
    let n = f.ngrad;
    if n == 0 { for i in 256 { lut[i] = 0; } return; }
    fn stop(f: Fill, f2: Fill, t: f64, i: i64) -> Stop {
        let a = stops[f.grad + i];
        if t <= 0.0 || i >= f2.ngrad { return a; }
        let b = stops[f2.grad + i];
        Stop { lerp(a.pos as f64, b.pos as f64, t) as! u8, mix(a.color, b.color, t) }
    }
    var k = 0;
    for i in 256 {
        while k < n && stop(f, f2, t, k).pos < i { k++; }
        var c = 0 as u32;
        if k == 0 { c = stop(f, f2, t, 0).color; }
        else if k == n { c = stop(f, f2, t, n - 1).color; }
        else {
            let a = stop(f, f2, t, k - 1); let b = stop(f, f2, t, k);
            let u = if b.pos > a.pos { (i - a.pos) as f64 / (b.pos - a.pos) } else { 1.0 };
            c = if f.linear_rgb { mix_linear(a.color, b.color, u) } else { mix(a.color, b.color, u) };
        }
        lut[i] = premul(cx_color(c, x));
    }
}
fn mix(a: u32, b: u32, t: f64) -> u32 {
    var o: u32 = 0;
    for s in 4 { let k = s * 8; o |= (lerp((a >> k & 255) as f64, (b >> k & 255) as f64, t) + 0.5) as! u32 << k; }
    o
}
fn mix_linear(a: u32, b: u32, t: f64) -> u32 {
    var o: u32 = (lerp((a >> 24) as f64, (b >> 24) as f64, t) + 0.5) as! u32 << 24;
    for s in 3 {
        let k = s * 8;
        let p = pow((a >> k & 255) / 255.0, 2.2); let q = pow((b >> k & 255) / 255.0, 2.2);
        o |= (pow(lerp(p, q, t), 1.0 / 2.2) * 255.0 + 0.5) as! u32 << k;
    }
    o
}
inline fn texel(b: Bmp&, x: i64, y: i64, rep: bool) -> u32 {
    if rep { pix[b.off + (y % b.h) * b.w + x % b.w] }
    else { pix[b.off + clamp(y, 0, b.h - 1) * b.w + clamp(x, 0, b.w - 1)] }
}
fn mix4(a: u32, b: u32, c: u32, d: u32, fx: u32, fy: u32) -> u32 {
    if a == b && b == c && c == d { return a; }
    let gx: u32 = 256 - fx; let gy: u32 = 256 - fy;
    var o: u32 = 0;
    for s in 4 {
        let k = s * 8;
        let t = (a >> k & 255) * gx + (b >> k & 255) * fx;
        let u = (c >> k & 255) * gx + (d >> k & 255) * fx;
        o |= ((t * gy + u * fy + 32768) >> 16) << k;
    }
    o
}
fn sample(b: Bmp&, u: f64, v: f64, rep: bool, smooth: bool) -> u32 {
    if !smooth { return texel(b, floor(u) as i64, floor(v) as i64, rep); }
    let a = floor((u - 0.5) * 256.0 + 0.5) as i64; let c = floor((v - 0.5) * 256.0 + 0.5) as i64;
    let x = a >> 8; let y = c >> 8;
    let fx = (a & 255) as! u32; let fy = (c & 255) as! u32;
    if fx == 0 && fy == 0 { return texel(b, x, y, rep); }
    mix4(texel(b, x, y, rep), texel(b, x + 1, y, rep), texel(b, x, y + 1, rep), texel(b, x + 1, y + 1, rep), fx, fy)
}

var saved: u32[>..];                           // the backdrop of a group of fills
var smoothing = true;
// Paints the rasterized path. With `shared`, colours add up against `saved`.
fn paint(bx: Box, evenodd: bool, f: Fill, f2: Fill, t: f64, m: Mat, x: Cx, shared: bool) {
    if bx.w <= 0 { return; }
    let st = bx.w + 2;
    let id = is_ident(x);
    var kind: i64 = f.kind;
    var color: u32 = 0;
    var bm = Bmp { 0, 0, 0, false, true };
    var inv = Mat {};
    if kind == 0 { color = premul(cx_color(if t > 0.0 { mix(f.color, f2.color, t) } else { f.color }, x)); if color == 0 && !shared { return; } }
    else {
        var fm = f.mat;
        if t > 0.0 { let g = f2.mat; fm = Mat { lerp(fm.a, g.a, t), lerp(fm.b, g.b, t), lerp(fm.c, g.c, t), lerp(fm.d, g.d, t), lerp(fm.tx, g.tx, t), lerp(fm.ty, g.ty, t) }; }
        let iv, ok = invert(mul(m, fm));
        if !ok { return; }
        inv = iv;
        if kind == F_BITMAP {
            let b = if f.is_bmpdata { f.bmp } else { char_bmp(f.bmp) };
            if b < 0 { return; }
            bm = bmps[b];
            if bm.w == 0 || bm.h == 0 { return; }
        } else { make_lut(f, f2, t, x); }
    }
    let focal = (if t > 0.0 { lerp(f.focal, f2.focal, t) } else { f.focal }) as f64;
    for y in bx.h {
        let row = acc[y * st..y * st + st];
        let d0 = T.off + (bx.y + y) * T.w + bx.x;
        let cy = (bx.y + y) as f64 + 0.5;
        for i in bx.w {
            var cv = cover(row[i], evenodd);
            if cv == 0 { continue; }
            if mask_at >= 0 { cv = cv * masks[mask_at + (bx.y + y) * T.w + bx.x + i] / 255; if cv == 0 { continue; } }
            var c = color;
            if kind != 0 {
                let cx = (bx.x + i) as f64 + 0.5;
                let u = inv.a * cx + inv.c * cy + inv.tx; let v = inv.b * cx + inv.d * cy + inv.ty;
                if kind == F_BITMAP {
                    c = sample(bm, u, v, f.repeat, f.smooth && smoothing);
                    if !id { c = premul(cx_color(unpremul(c), x)); }
                } else {
                    var p = 0.0;
                    if kind == F_LINEAR { p = (u / 32768.0 + 0.5) * 255.0; }
                    else if focal == 0.0 { p = sqrt(u * u + v * v) / 16384.0 * 255.0; }
                    else {
                        let fo = clamp(focal, -0.99, 0.99);
                        let gx = u / 16384.0; let gy = v / 16384.0;
                        let dx = fo - gx; let dy = -gy;
                        let aa = dx * dx + dy * dy;
                        let l = sqrt(aa);
                        if l > 0.0 { let ux = dx / l; let uy = dy / l; let g = 1.0 - fo * fo * uy * uy; p = l / (sqrt(max(g, 0.0)) + fo * ux) * 255.0; }
                    }
                    var k = floor(p + 0.5) as i64;
                    if f.spread == 1 { k = k % 512; if k > 255 { k = 511 - k; } }
                    else if f.spread == 2 { k = k % 256; }
                    else { k = clamp(k, 0, 255); }
                    c = lut[k & 255];
                }
            }
            let d .= fb[d0 + i];
            if shared {
                let b = saved[y * bx.w + i];
                let sa = (c >> 24) as i64;
                var o: u32 = 0;
                for s in 4 {
                    let k = s * 8;
                    let q = (d >> k & 255) as i64 * 65280 + cv * ((c >> k & 255) as i64 * 255 - (b >> k & 255) as i64 * sa) ;
                    o |= clamp((q + 32640) / 65280, 0, 255) as! u32 << k;
                }
                d = o;
            } else { d = over(d, if cv >= 256 { c } else { scale_px(c, cv as! u32) }); }
        }
    }
}

// Draws items [a, a + n) of the shape table. m maps twips to target pixels.
fn draw_items(a: i64, n: i64, m: Mat, x: Cx, ratio: f64, unit: f64) {
    var i = a;
    while i < a + n {
        let g = items[i].group;
        var e = i;
        var fills = 0;
        while e < a + n && items[e].group == g { if !items[e].line { fills++; } e++; }
        if fills > 1 {
            // Save the backdrop of the whole group once, then add each fill to it.
            path_begin();
            for k in i..e { let q = items[k]; if !q.line { path_segs(q.seg, q.n, q.seg2, ratio as f32, m); } }
            let x0 = clamp(floor(lx0) as i64, clip_x0, clip_x1); let y0 = clamp(floor(ly0) as i64, clip_y0, clip_y1);
            let x1 = clamp(ceil(lx1) as i64, clip_x0, clip_x1); let y1 = clamp(ceil(ly1) as i64, clip_y0, clip_y1);
            if x1 > x0 && y1 > y0 {
                let gb = Box { x0, y0, x1 - x0, y1 - y0 };
                if saved.len < gb.w * gb.h * 2 { saved.resize(gb.w * gb.h * 2, 0); }
                let whole = gb.w * gb.h;
                for y in gb.h { for xx in gb.w { saved[whole + y * gb.w + xx] = fb[T.off + (y0 + y) * T.w + x0 + xx]; } }
                for k in i..e {
                    let q = items[k];
                    if q.line { continue; }
                    path_begin();
                    path_segs(q.seg, q.n, q.seg2, ratio as f32, m);
                    let b = rasterize();
                    if b.w == 0 { continue; }
                    // paint() reads the backdrop packed to its own box.
                    for y in b.h { for xx in b.w { saved[y * b.w + xx] = saved[whole + (b.y - y0 + y) * gb.w + b.x - x0 + xx]; } }
                    paint(b, !q.nz, styles[q.style].fill, styles[if q.style2 >= 0 { q.style2 } else { q.style }].fill, if q.style2 >= 0 { ratio } else { 0.0 }, m, x, true);
                }
            }
        }
        for k in i..e {
            let q = items[k];
            if !q.line && fills > 1 { continue; }
            let s1 = styles[q.style];
            var s2 = s1;
            let t = if q.style2 >= 0 { ratio } else { 0.0 };
            if q.style2 >= 0 { s2 = styles[q.style2]; }
            path_begin();
            if q.line {
                var st = s1;
                st.width = lerp(s1.width, s2.width, t as f32);
                stroke_segs(q.seg, q.n, q.seg2, ratio as f32, m, st, unit);
            } else { path_segs(q.seg, q.n, q.seg2, ratio as f32, m); }
            paint(rasterize(), !q.line && !q.nz, s1.fill, s2.fill, t, m, x, false);
        }
        i = e;
    }
}

fn fill_rect_px(x0: f64, y0: f64, x1: f64, y1: f64, m: Mat, c: u32) {
    path_begin();
    let ax = px(m, x0, y0) as f32; let ay = py(m, x0, y0) as f32; let bx = px(m, x1, y0) as f32; let by = py(m, x1, y0) as f32;
    let cx = px(m, x1, y1) as f32; let cy = py(m, x1, y1) as f32; let dx = px(m, x0, y1) as f32; let dy = py(m, x0, y1) as f32;
    path_line(ax, ay, bx, by); path_line(bx, by, cx, cy); path_line(cx, cy, dx, dy); path_line(dx, dy, ax, ay);
    let f = solid(c);
    paint(rasterize(), false, f, f, 0.0, m, Cx {}, false);
}
fn draw_bitmap(b: i64, m: Mat, x: Cx, smooth: bool) {
    let w = bmps[b].w as f64; let h = bmps[b].h as f64;
    path_begin();
    let ax = px(m, 0.0, 0.0) as f32; let ay = py(m, 0.0, 0.0) as f32; let bx = px(m, w, 0.0) as f32; let by = py(m, w, 0.0) as f32;
    let cx = px(m, w, h) as f32; let cy = py(m, w, h) as f32; let dx = px(m, 0.0, h) as f32; let dy = py(m, 0.0, h) as f32;
    path_line(ax, ay, bx, by); path_line(bx, by, cx, cy); path_line(cx, cy, dx, dy); path_line(dx, dy, ax, ay);
    var f = solid(0);
    f.kind = F_BITMAP; f.bmp = b as! i32; f.is_bmpdata = true; f.smooth = smooth;
    paint(rasterize(), false, f, f, 0.0, m, x, false);
}

// ---- layers: blend modes and filters ------------------------------------------

let B_NORMAL = 1;
fn blend_ch(mode: i64, s: i64, d: i64) -> i64 {          // straight channels, 0..255
    match mode {
        3 => s * d / 255,
        4 => 255 - (255 - s) * (255 - d) / 255,
        5 => max(s, d),
        6 => min(s, d),
        7 => abs(s - d),
        8 => min(255, s + d),
        9 => max(0, d - s),
        10 => 255 - d,
        13 => if d < 128 { 2 * s * d / 255 } else { 255 - 2 * (255 - s) * (255 - d) / 255 },
        14 => if s < 128 { 2 * s * d / 255 } else { 255 - 2 * (255 - s) * (255 - d) / 255 },
        _ => s,
    }
}
// Composites layer s onto T with its top left at (x, y).
fn composite(s: Surf, x: i64, y: i64, mode: i64, cx: Cx) {
    let id = is_ident(cx);
    for j in s.h {
        let ty = y + j;
        if ty < clip_y0 || ty >= clip_y1 { continue; }
        for i in s.w {
            let tx = x + i;
            if tx < clip_x0 || tx >= clip_x1 { continue; }
            var c = fb[s.off + j * s.w + i];
            if c == 0 && (id || cx.aa == 0.0) { continue; }
            if !id { c = premul(cx_color(unpremul(c), cx)); }
            if mask_at >= 0 { let k = masks[mask_at + ty * T.w + tx]; if k != 255 { c = scale_px(c, k as u32 + (k >> 7)); } }
            let d .= fb[T.off + ty * T.w + tx];
            if mode <= 2 { d = over(d, c); continue; }
            let sa = (c >> 24) as i64; let da = (d >> 24) as i64;
            if mode == 11 || mode == 12 {
                let k = (if mode == 11 { sa } else { 255 - sa }) as! u32;
                d = scale_px(d, k + (k >> 7));
                continue;
            }
            let us = unpremul(c); let ud = unpremul(d);
            var o: u32 = min(255, sa + da - sa * da / 255) as! u32 << 24;
            for q in 3 {
                let k = q * 8;
                let sc = (us >> k & 255) as i64; let dc = (ud >> k & 255) as i64;
                let r = (sa * (255 - da) * sc + da * (255 - sa) * dc + sa * da * blend_ch(mode, sc, dc)) / 65025;
                o |= clamp(r, 0, 255) as! u32 << k;
            }
            d = o;
        }
    }
}

// Puts the layer s on the target through a shader, which gets both.
fn composite_shader(s: Surf, x: i64, y: i64, run: i64, ox: f64, oy: f64, sc: f64) {
    lay_px.resize(0); back_px.resize(0);
    for j in s.h { for i in s.w {
        let c = fb[s.off + j * s.w + i]; lay_px.push(c);
        let tx = x + i; let ty = y + j;
        let d: u32 = if tx >= 0 && ty >= 0 && tx < T.w && ty < T.h { fb[T.off + ty * T.w + tx] } else { 0 };
        back_px.push(d);
    } }
    lay_at = Layer { s.w, s.h, ox, oy, sc };
    var o: u32[>..] = [];
    pb_picture(run, s.w, s.h, false, o);
    for j in s.h { for i in s.w {
        let tx = x + i; let ty = y + j;
        if tx < clip_x0 || ty < clip_y0 || tx >= clip_x1 || ty >= clip_y1 { continue; }
        let k = if mask_at >= 0 { masks[mask_at + ty * T.w + tx] as u32 } else { 255 };
        let c = o[j * s.w + i];
        let d .= fb[T.off + ty * T.w + tx];
        d = if k == 255 { c } else { scale_px(c, k + (k >> 7)) + scale_px(d, 256 - k - (k >> 7)) };
    } }
}

// One filter, as the display object or the file gave it.
let FL_SHADOW = 0; let FL_BLUR = 1; let FL_GLOW = 2; let FL_BEVEL = 3; let FL_GRADGLOW = 4; let FL_CONV = 5; let FL_MATRIX = 6; let FL_GRADBEVEL = 7; let FL_SHADER = 8; let FL_DISP = 9;   // 5 and 9 with their numbers in mat, see filter_from
struct Filter { kind: u8, color: u32, color2: u32, bx: f32, by: f32, angle: f32, dist: f32, strength: f32, inner: bool, knockout: bool, hide: bool, ontop: bool, quality: u8, mat: f32[20], next: i32 }
var filters: Filter[>..];

var tmp_a: f32[>..];
// A box blur, `q` passes each way, over n values apart by st.
fn blur_line(p: f32[:], o: i64, st: i64, n: i64, size: f32) {
    if size <= 1.0 || n == 0 { return; }
    let r = (size - 1.0) * 0.5;
    let ri = floor(r) as i64;
    let fr = r - (ri as f32);
    let inv: f32 = 1.0 / size;
    var line: f32[>..] = [];
    line.resize(n + 2 * ri + 4, 0.0);
    for i in n { line[ri + 2 + i] = p[o + i * st]; }
    var s: f32 = 0.0;
    for i in 2 * ri + 1 { s += line[i + 2]; }
    for i in n {
        let c = ri + 2 + i;
        p[o + i * st] = (s + (line[c - ri - 1] + line[c + ri + 1]) * fr) * inv;
        s += line[c + ri + 1] - line[c - ri];
    }
}
fn blur_plane(p: f32[:], w: i64, h: i64, bx: f32, by: f32, q: i64) {
    for pass in q {
        for y in h { blur_line(p, y * w, 1, w, bx); }
        for x in w { blur_line(p, x, w, h, by); }
    }
}
fn filter_pad(f: Filter) -> f64 {
    let b = max(f.bx, f.by) * max(1.0, f.quality as f64);
    if f.kind == FL_SHADER { return f.dist as f64; }
    if f.kind == 6 || f.kind == 5 || f.kind == FL_DISP { return 0.0; }
    b + abs(f.dist) + 2.0
}
var shade_ox = 0.0; var shade_oy = 0.0;         // where in the layer the filtered object starts
fn channel(c: u32, k: i64) -> f64 { match k { 1 => (c >> 16 & 255) as f64, 2 => (c >> 8 & 255) as f64, 4 => (c & 255) as f64, 8 => (c >> 24) as f64, _ => 128.0 } }
fn wrap_at(v: i64, n: i64) -> i64 { let r = v % n; if r < 0 { r + n } else { r } }
// Moves pixels by what a map picture says. mat: scales, components, mode, point, map size and place.
fn displace(s: Surf, f: Filter, sc: f64) {
    let mw = f.mat[7] as i64; let mh = f.mat[8] as i64;
    if mw < 1 || mh < 1 || s.w < 1 || s.h < 1 { return; }
    let map = f.color2 as i64;
    let kx = f.mat[0] * sc / 256.0; let ky = f.mat[1] * sc / 256.0;
    let cx = f.mat[2] as i64; let cy = f.mat[3] as i64; let mode = f.mat[4] as i64;
    var o: u32[>..] = [];
    for i in s.w * s.h { let c = fb[s.off + i]; o.push(c); }
    let fill = premul(f.color);
    for y in s.h { for x in s.w {
        let u = floor((x + 0.5 - shade_ox) / sc - f.mat[5]) as i64; let v = floor((y + 0.5 - shade_oy) / sc - f.mat[6]) as i64;
        var dx = x + 0.5; var dy = y + 0.5;
        if u >= 0 && v >= 0 && u < mw && v < mh { let c = pix[map + v * mw + u]; dx += (channel(c, cx) - 128.0) * kx; dy += (channel(c, cy) - 128.0) * ky; }
        if dx < 0.0 || dy < 0.0 || dx > s.w as f64 || dy > s.h as f64 {
            if mode == 3 { fb[s.off + y * s.w + x] = fill; continue; }
            if mode == 1 { dx = clamp(dx, 0.0, s.w as f64); dy = clamp(dy, 0.0, s.h as f64); } else if mode == 2 { dx = x + 0.5; dy = y + 0.5; }
        }
        // Between four pixels, going round at the edges.
        let fx = floor((dx - 0.5) * 256.0 + 0.5) as i64; let fy = floor((dy - 0.5) * 256.0 + 0.5) as i64;
        let ax = fx & 255; let ay = fy & 255;
        let x0 = wrap_at(fx >> 8, s.w); let y0 = wrap_at(fy >> 8, s.h); let x1 = if x0 + 1 == s.w { 0 } else { x0 + 1 }; let y1 = if y0 + 1 == s.h { 0 } else { y0 + 1 };
        let p = o[y0 * s.w + x0]; let q = o[y0 * s.w + x1]; let r = o[y1 * s.w + x0]; let t = o[y1 * s.w + x1];
        var c: u32 = 0;
        for k in 4 {
            let h = k * 8;
            let m = ((p >> h & 255) as i64 * (256 - ax) + (q >> h & 255) as i64 * ax) * (256 - ay) + ((r >> h & 255) as i64 * (256 - ax) + (t >> h & 255) as i64 * ax) * ay;
            c |= ((m + 32768) >> 16) as! u32 << h;
        }
        fb[s.off + y * s.w + x] = c;
    } }
}
// A convolution of up to 20 numbers. bx and by: its size; dist: divisor; strength: bias; inner: alpha stays; ontop: edges repeat.
fn convolve(s: Surf, f: Filter) {
    let mw = f.bx as i64; let mh = f.by as i64;
    if mw < 1 || mh < 1 || mw * mh > 20 { return; }
    let div = if f.dist == 0.0 { 1.0 } else { f.dist as f64 };
    var o: u32[>..] = [];
    for i in s.w * s.h { let c = fb[s.off + i]; o.push(c); }
    let out = premul(f.color);
    for y in s.h { for x in s.w {
        var sum: f64[4] = [0.0; 4];
        for j in mh { for i in mw {
            let k = f.mat[j * mw + i] as f64;
            if k == 0.0 { continue; }
            var u = x + i - mw / 2; var v = y + j - mh / 2;
            var c = out;
            if f.ontop || u >= 0 && v >= 0 && u < s.w && v < s.h { u = clamp(u, 0, s.w - 1); v = clamp(v, 0, s.h - 1); c = o[v * s.w + u]; }
            for h in 4 { sum[h] += k * (c >> (h * 8) & 255); }
        } }
        let own = o[y * s.w + x];
        let a = if f.inner { (own >> 24) as f64 } else { clamp(sum[3] / div + f.strength, 0.0, 255.0) };
        var c = floor(a + 0.5) as! u32 << 24;
        for h in 3 { c |= floor(clamp(sum[h] / div + f.strength * a / 255.0, 0.0, a) + 0.5) as! u32 << (h * 8); }
        fb[s.off + y * s.w + x] = c;
    } }
}
fn apply_filter(s: Surf, f: Filter, sc: f64) {
    let n = s.w * s.h;
    if f.kind == FL_SHADER {
        lay_px.resize(0);
        for i in n { let c = fb[s.off + i]; lay_px.push(c); }
        lay_at = Layer { s.w, s.h, shade_ox, shade_oy, sc };
        var o: u32[>..] = [];
        pb_picture(f.color as i64, s.w, s.h, true, o);
        for i in n { fb[s.off + i] = o[i]; }
        return;
    }
    let bx = f.bx * sc as f32; let by = f.by * sc as f32;
    let q = clamp(f.quality as i64, 1, 15);
    if f.kind == FL_BLUR {
        var p: f32[>..] = [];
        for ch in 4 {
            p.clear();
            let k = ch * 8;
            for i in n { p.push((fb[s.off + i] >> k & 255) as f32); }
            blur_plane(p, s.w, s.h, bx, by, q);
            for i in n { let d .= fb[s.off + i]; d = d & ~(0xFF as u32 << k) | clamp(p[i] + 0.5, 0.0, 255.0) as! u32 << k; }
        }
        for i in n { let d .= fb[s.off + i]; d = clamp_pm(d); }
        return;
    }
    if f.kind == FL_MATRIX {
        for i in n {
            let c = unpremul(fb[s.off + i]);
            let v: f32[4] = [(c >> 16 & 255) as f32, (c >> 8 & 255) as f32, (c & 255) as f32, (c >> 24) as f32];
            var o: u32 = 0;
            for r in 4 {
                var t = f.mat[r * 5 + 4];
                for k in 4 { t += f.mat[r * 5 + k] * v[k]; }
                o |= clamp(t + 0.5, 0.0, 255.0) as! u32 << (match r { 0 => 16, 1 => 8, 2 => 0, _ => 24 });
            }
            fb[s.off + i] = premul(o);
        }
        return;
    }
    if f.kind == FL_CONV { convolve(s, f); return; }
    if f.kind == FL_DISP { displace(s, f, sc); return; }
    let dx = cos(f.angle as f64) * f.dist * sc; let dy = sin(f.angle as f64) * f.dist * sc;
    let ox = floor(dx + 0.5) as i64; let oy = floor(dy + 0.5) as i64;
    var a: f32[>..] = [];
    for i in n { let v = (fb[s.off + i] >> 24) as f32 / 255.0; a.push(if f.inner && f.kind != FL_BEVEL { 1.0 - v } else { v }); }
    blur_plane(a, s.w, s.h, bx, by, q);
    fn at(a: f32[:], s: Surf, x: i64, y: i64, out: f32) -> f32 { if x < 0 || y < 0 || x >= s.w || y >= s.h { out } else { a[y * s.w + x] } }
    let ca = (f.color >> 24) as f32 / 255.0;
    let cb = (f.color2 >> 24) as f32 / 255.0;
    for y in s.h { for x in s.w {
        let d .= fb[s.off + y * s.w + x];
        let src = d;
        let sa = (src >> 24) as f32 / 255.0;
        if f.kind == FL_BEVEL || f.kind == FL_GRADBEVEL {
            let v = (at(a, s, x + ox, y + oy, 0.0) - at(a, s, x - ox, y - oy, 0.0)) * f.strength;
            let hi = clamp(v, 0.0, 1.0); let lo = clamp(-v, 0.0, 1.0);
            let k = if f.inner { sa } else if f.ontop { 1.0 } else { 1.0 - sa };
            // Light where the lit edge falls off, shadow opposite.
            let c = if hi > lo { premul(f.color & 0xFFFFFF | (hi * ca * k * 255.0) as! u32 << 24) } else { premul(f.color2 & 0xFFFFFF | (lo * cb * k * 255.0) as! u32 << 24) };
            d = if f.knockout { c } else { over(src, c) };
            continue;
        }
        var v = clamp(at(a, s, x - ox, y - oy, if f.inner { 1.0 } else { 0.0 }) * f.strength, 0.0, 1.0) * ca;
        if f.inner { v *= sa; }
        let c = premul(f.color & 0xFFFFFF | (v * 255.0 + 0.5) as! u32 << 24);
        if f.inner { d = if f.knockout || f.hide { c } else { over(src, c) }; }
        else if f.knockout { d = scale_px(c, ((1.0 - sa) * 256.0) as! u32); }
        else if f.hide { d = c; }
        else { d = over(c, src); }
    } }
}
