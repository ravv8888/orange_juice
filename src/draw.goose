// The drawing API's paths, hit tests against shapes, and painting the display
// list onto a surface.
import std;
import math;
import swf;
import image;
import video;
import raster;
import vm;
import display;

// ---- drawings: command lists that scripts build --------------------------------------

struct DC { op: u8, x: f64, y: f64, cx: f64, cy: f64, style: i32, next: i32 }
let DC_FILL = 0; let DC_END = 1; let DC_LINE = 2; let DC_MOVE = 3; let DC_TO = 4; let DC_CURVE = 5;
struct Drawing { first: i32, last: i32, x: f64, y: f64, bounds: Rect, half: f64, live: bool }
var dcs: DC[>..];
var dc_free = -1;
var st_free: i32[>..<];
var draws: Drawing[>..];
var draw_free: i32[>..<];

fn new_drawing() -> i64 {
    let q = Drawing { -1, -1, 0.0, 0.0, norect(), 0.0, true };
    if draw_free.len > 0 { let i = draw_free.pop(); draws[i] = q; return i; }
    draws.push(q);
    draws.len - 1
}
fn drawing_of(d: i64) -> i64 { if dos[d].draw < 0 { dos[d].draw = new_drawing() as! i32; } dos[d].draw }
fn clear_drawing(k: i64) {
    var c = draws[k].first;
    while c >= 0 {
        let n = dcs[c].next;
        if dcs[c].style >= 0 { st_free.push(dcs[c].style); }
        dcs[c].next = dc_free as! i32;
        dc_free = c;
        c = n;
    }
    draws[k] = Drawing { -1, -1, 0.0, 0.0, norect(), 0.0, true };
}
fn add_dc(k: i64, op: i64, x: f64, y: f64, cx: f64, cy: f64, style: i64) {
    let q = DC { op as! u8, x, y, cx, cy, style as! i32, -1 };
    var i = dc_free as i64;
    if i >= 0 { dc_free = dcs[i].next; dcs[i] = q; } else { dcs.push(q); i = dcs.len - 1; }
    if draws[k].last >= 0 { dcs[draws[k].last].next = i as! i32; } else { draws[k].first = i as! i32; }
    draws[k].last = i as! i32;
    let w .= draws[k];
    if op == DC_MOVE { w.x = x; w.y = y; }
    else if op == DC_TO { grow_by(w.bounds, w.x, w.y, w.half); grow_by(w.bounds, x, y, w.half); w.x = x; w.y = y; }
    else if op == DC_CURVE {
        grow_by(w.bounds, w.x, w.y, w.half); grow_by(w.bounds, x, y, w.half);
        // The extremes of a quadratic, where its derivative is zero.
        let tx = (w.x - cx) / (w.x - 2.0 * cx + x); let ty = (w.y - cy) / (w.y - 2.0 * cy + y);
        if tx > 0.0 && tx < 1.0 { grow_by(w.bounds, quad(w.x, cx, x, tx), quad(w.y, cy, y, tx), w.half); }
        if ty > 0.0 && ty < 1.0 { grow_by(w.bounds, quad(w.x, cx, x, ty), quad(w.y, cy, y, ty), w.half); }
        w.x = x; w.y = y;
    }
}
fn quad(a: f64, c: f64, b: f64, t: f64) -> f64 { let u = 1.0 - t; u * u * a + 2.0 * u * t * c + t * t * b }
fn grow_by(r: Rect&, x: f64, y: f64, h: f64) { grow(r, x - h, y - h); grow(r, x + h, y + h); }
fn add_style(s: Style) -> i64 { if st_free.len > 0 { let i = st_free.pop(); styles[i] = s; return i; } styles.push(s); styles.len - 1 }
fn draw_bounds(k: i64) -> Rect { draws[k].bounds }
fn copy_drawing(k: i64) -> i64 {
    let n = new_drawing();
    var c = draws[k].first;
    while c >= 0 { let q = dcs[c]; add_dc(n, q.op, q.x, q.y, q.cx, q.cy, if q.style >= 0 { add_style(styles[q.style]) } else { -1 }); c = q.next; }
    draws[n].bounds = draws[k].bounds;
    draws[n].half = draws[k].half;
    n
}
// Turns the commands into items at the end of the shape tables; the caller
// drops them again with `undo`.
struct Built { item: i64, n: i64, seg: i64 }
fn build_drawing(k: i64) -> Built {
    let out = Built { items.len, 0, segs.len };
    var c = draws[k].first as i64;
    var group = 0;
    var fill = -1;
    var line = -1;
    var back_x = 0.0; var back_y = 0.0;
    var x = 0.0; var y = 0.0;
    while c >= 0 {
        // One run: up to the next fill change. Its fill goes under its lines.
        var e = c;
        while e >= 0 && dcs[e].op > DC_END { e = dcs[e].next; }
        if fill >= 0 {
            let s0 = segs.len;
            var px_ = x; var py_ = y; var sx = x; var sy = y;
            var q = c;
            while q != e {
                let o = dcs[q];
                if o.op == DC_MOVE { close_seg(px_, py_, sx, sy); sx = o.x; sy = o.y; px_ = o.x; py_ = o.y; }
                else if o.op >= DC_TO { put_seg(px_, py_, o); px_ = o.x; py_ = o.y; }
                q = o.next;
            }
            close_seg(px_, py_, sx, sy);
            back_x = sx; back_y = sy;
            if segs.len > s0 { items.push(Item { fill as! i32, -1, s0 as! i32, (segs.len - s0) as! i32, -1, group as! i32, false, false }); group++; }
        }
        var s0 = segs.len;
        while c != e {
            let o = dcs[c];
            if o.op == DC_LINE {
                if segs.len > s0 && line >= 0 { items.push(Item { line as! i32, -1, s0 as! i32, (segs.len - s0) as! i32, -1, group as! i32, true, false }); group++; }
                s0 = segs.len;
                line = o.style;
            } else if o.op == DC_MOVE { x = o.x; y = o.y; }
            else { if line >= 0 { put_seg(x, y, o); } x = o.x; y = o.y; }
            c = o.next;
        }
        if e >= 0 && fill >= 0 {
            // Ending a fill closes its outline too.
            if line >= 0 { close_seg(x, y, back_x, back_y); }
            x = back_x; y = back_y;
        }
        if segs.len > s0 && line >= 0 { items.push(Item { line as! i32, -1, s0 as! i32, (segs.len - s0) as! i32, -1, group as! i32, true, false }); group++; }
        if e >= 0 { fill = if dcs[e].op == DC_FILL { dcs[e].style } else { -1 }; c = dcs[e].next; }
    }
    return Built { out.item, items.len - out.item, out.seg };
}
fn put_seg(x: f64, y: f64, o: DC) { segs.push(Seg { x as f32, y as f32, o.cx as f32, o.cy as f32, o.x as f32, o.y as f32, o.op == DC_CURVE }); }
fn close_seg(x: f64, y: f64, sx: f64, sy: f64) { if x != sx || y != sy { segs.push(Seg { x as f32, y as f32, x as f32, y as f32, sx as f32, sy as f32, false }); } }
fn undo(b: Built) { items.resize(b.item); segs.resize(b.seg); }

// ---- hit tests ------------------------------------------------------------------------

fn ready_shape(c: i64) { if c < 0 { return; } if !chars[c].done { if chars[c].kind == C_SHAPE { parse_shape(c); } else if chars[c].kind == C_MORPH { parse_morph(c); } } }
// Whether (x, y), in the shape's own twips, is on a fill or a line.
fn hit_items(a: i64, n: i64, x: f64, y: f64, t: f64) -> bool {
    for i in a..a + n {
        let q = items[i];
        var inside = false; var wind = 0;
        let w = if q.line { max(styles[q.style].width * 0.5, 10.0) as f64 } else { 0.0 };
        for k in q.n {
            var s = segs[q.seg + k];
            if q.seg2 >= 0 { s = lerp_seg(s, segs[q.seg2 + k], t as f32); }
            let steps = if s.curve { 8 } else { 1 };
            var ax = s.x0 as f64; var ay = s.y0 as f64;
            for j in 1..steps + 1 {
                let u = j as f64 / steps;
                let bx = if j == steps { s.x1 as f64 } else { quad(s.x0, s.cx, s.x1, u) };
                let by = if j == steps { s.y1 as f64 } else { quad(s.y0, s.cy, s.y1, u) };
                if q.line {
                    let dx = bx - ax; let dy = by - ay;
                    let l = dx * dx + dy * dy;
                    let g = if l > 0.0 { clamp(((x - ax) * dx + (y - ay) * dy) / l, 0.0, 1.0) } else { 0.0 };
                    let ex = ax + dx * g - x; let ey = ay + dy * g - y;
                    if ex * ex + ey * ey <= w * w { return true; }
                } else if (ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax { inside = !inside; wind += if by > ay { 1 } else { -1 }; }
                ax = bx; ay = by;
            }
        }
        if (if q.nz { wind != 0 } else { inside }) { return true; }
    }
    false
}
fn in_rect(r: Rect, x: f64, y: f64) -> bool { x >= r.x0 && x <= r.x1 && y >= r.y0 && y <= r.y1 }
// Shape-accurate test of an object at stage point (x, y).
recursive fn hit_shape(d: i64, x: f64, y: f64, skip_hidden: bool) -> bool {
    let o = dos[d];
    if skip_hidden && !o.visible { return false; }
    let m, ok = invert(to_stage(d));
    if !ok { return false; }
    let lx = px(m, x, y); let ly = py(m, x, y);
    if o.draw >= 0 { let b = build_drawing(o.draw); let h = hit_items(b.item, b.n, lx, ly, 0.0); undo(b); if h { return true; } }
    match o.kind {
        C_SHAPE, C_MORPH => { if o.ch < 0 { return false; } ready_shape(o.ch); return in_rect(own_bounds(d), lx, ly) && hit_items(chars[o.ch].a, chars[o.ch].n, lx, ly, o.ratio / 65535.0); },
        C_BITMAP, C_EDIT, C_VIDEO, C_TEXT => { return in_rect(own_bounds(d), lx, ly); },
        C_BUTTON => {
            var c = o.first;
            while c >= 0 { if (dos[c].hit_only || as3_on) && hit_shape(c, x, y, false) { return true; } c = dos[c].next; }
            return false;
        },
        _ => {},
    }
    // Clips: children, minding their masks.
    var c = o.first;
    var clip = 0; var clipped = false;
    while c >= 0 {
        let q = dos[c];
        if q.clip_depth > 0 && !q.hit_only { clip = q.clip_depth; clipped = !hit_shape(c, x, y, false); }
        else if !(clipped && q.depth <= clip) && !q.hit_only && q.maskee < 0 {
            if hit_shape(c, x, y, skip_hidden) && (q.mask < 0 || hit_shape(q.mask, x, y, false)) { return true; }
        }
        c = q.next;
    }
    false
}
fn hit_bounds(d: i64, x: f64, y: f64) -> bool { engine_bounds = true; let b = bounds_in(d, to_stage(d)); engine_bounds = false; valid(b) && x >= b.x0 && x <= b.x1 && y >= b.y0 && y <= b.y1 }

// ---- painting ---------------------------------------------------------------------------

var unit = 0.05;                               // stage scale: target pixels per twip
fn push_mask() -> i64 {                        // renders nothing itself: turns the current target's alpha into a mask
    let at_ = masks.len;
    let n = T.w * T.h;
    masks.resize(at_ + n, 0);
    for i in n { masks[at_ + i] = (fb[T.off + i] >> 24) as! u8; }
    if mask_at >= 0 { for i in n { masks[at_ + i] = ((masks[at_ + i] as i64) * masks[mask_at + i] / 255) as! u8; } }
    at_
}
// A mask is the outline of what it draws, however transparent; only where both it
// and what it masks are cached as bitmaps do its alpha values count.
fn soft(d: i64) -> bool { dos[d].cab || dos[d].filters >= 0 }
recursive fn make_mask(d: i64, m: Mat, alpha: bool) -> i64 {
    let old = T;
    let cx0 = clip_x0; let cy0 = clip_y0; let cx1 = clip_x1; let cy1 = clip_y1;
    let om = mask_at;
    let top = fb_top;
    let s = push_surf(old.w, old.h);
    set_target(s);
    clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1;
    mask_at = -1;
    masking++;
    draw_content(d, m, if alpha { dos[d].cx } else { Cx { am: 0.0, aa: 255.0 } });
    masking--;
    mask_at = om;
    let r = push_mask();
    fb_top = top;
    T = old;
    clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1;
    return r;
}
var masking = 0;
// Draws d under parent transform pm and colours pc.
recursive fn draw_do(d: i64, pm: Mat, pc: Cx) {
    let o = dos[d];
    if masking == 0 && (!o.visible || o.maskee >= 0) || o.hit_only || o.pending { return; }
    let m = mul(pm, o.mat);
    let x = mulcx(pc, o.cx);
    if masking == 0 && x.am <= 0.0 && x.aa <= 0.0 { return; }
    // Alpha and erase only work on a layer of their own.
    if masking == 0 && (o.blend == 11 || o.blend == 12) && (o.parent < 0 || dos[o.parent].blend <= 1) { return; }
    let mt = masks.len; let om = mask_at;
    if o.mask >= 0 && !dos[o.mask].removed && masking == 0 { mask_at = make_mask(o.mask, mul(stage_mat, to_stage(o.mask)), soft(d) && soft(o.mask)); }
    let layered = masking == 0 && (o.blend > 1 || o.filters >= 0 && has_drawn_filter(o.filters));
    if !layered { draw_scrolled(d, m, x); }
    else {
        // Render apart, filter, then blend back.
        var sc = sqrt(abs(det(m))) * 20.0;
        let ps = unit * 20.0;
        var padd = 0.0;
        var f = o.filters;
        while f >= 0 { padd += filter_pad(filters[f]) * ps; f = filters[f].next; }
        let b = bounds_in(d, m);
        if valid(b) {
            let x0 = max(floor(b.x0 - padd) as i64, -(padd as i64)); let y0 = max(floor(b.y0 - padd) as i64, -(padd as i64));
            let x1 = min(ceil(b.x1 + padd) as i64, T.w + padd as i64); let y1 = min(ceil(b.y1 + padd) as i64, T.h + padd as i64);
            if x1 > x0 && y1 > y0 {
                let old = T;
                let cx0 = clip_x0; let cy0 = clip_y0; let cx1 = clip_x1; let cy1 = clip_y1;
                let keep = mask_at;
                let top = fb_top;
                let s = push_surf(x1 - x0, y1 - y0);
                set_target(s);
                mask_at = -1;
                var m2 = m;
                m2.tx -= x0; m2.ty -= y0;
                let om2 = stage_mat;
                stage_mat.tx -= x0; stage_mat.ty -= y0;
                draw_scrolled(d, m2, x);
                stage_mat = om2;
                shade_ox = b.x0 - x0; shade_oy = b.y0 - y0;
                f = o.filters;
                while f >= 0 { apply_filter(s, filters[f], ps); f = filters[f].next; }
                T = old;
                clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1;
                mask_at = keep;
                if o.blend == 15 { composite_shader(s, x0, y0, o.bsh as i64 - 1, b.x0 - x0, b.y0 - y0, ps); } else { composite(s, x0, y0, o.blend, Cx {}); }
                fb_top = top;
            }
        }
    }
    mask_at = om;
    if masks.len > mt { masks.resize(mt); }
}
fn has_drawn_filter(f0: i64) -> bool { var f = f0; while f >= 0 { if filters[f].kind != 5 || filters[f].bx >= 1.0 { return true; } f = filters[f].next; } false }
recursive fn draw_scrolled(d: i64, m: Mat, x: Cx) {
    let o = dos[d];
    if o.opaque >= 0 {
        let b = bounds_in(d, m);
        if valid(b) { fill_rect_px(b.x0, b.y0, b.x1, b.y1, Mat {}, (o.opaque & 0xFFFFFF | 0xFF000000) as! u32); }
    }
    if !o.has_scroll || masking > 0 { draw_content(d, m, x); return; }
    let cx0 = clip_x0; let cy0 = clip_y0; let cx1 = clip_x1; let cy1 = clip_y1;
    let w = o.scroll.x1 - o.scroll.x0; let h = o.scroll.y1 - o.scroll.y0;
    let r = map_rect(m, Rect { 0.0, 0.0, w, h });
    clip_x0 = max(clip_x0, floor(r.x0 + 0.5) as i64); clip_y0 = max(clip_y0, floor(r.y0 + 0.5) as i64);
    clip_x1 = min(clip_x1, floor(r.x1 + 0.5) as i64); clip_y1 = min(clip_y1, floor(r.y1 + 0.5) as i64);
    if clip_x1 > clip_x0 && clip_y1 > clip_y0 { draw_content(d, mul(m, Mat { tx: -o.scroll.x0, ty: -o.scroll.y0 }), x); }
    clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1;
}
recursive fn draw_content(d: i64, m: Mat, x: Cx) {
    let o = dos[d];
    if o.draw >= 0 { let b = build_drawing(o.draw); draw_items(b.item, b.n, m, x, 0.0, unit); undo(b); }
    match o.kind {
        C_SHAPE, C_MORPH => { if o.ch >= 0 { ready_shape(o.ch); draw_items(chars[o.ch].a, chars[o.ch].n, m, x, o.ratio / 65535.0, unit); } },
        C_BITMAP => { let k = if o.bmp >= 0 { o.bmp as i64 } else { char_bmp(o.ch) }; if k >= 0 && !bmps[k].dead { draw_bitmap(k, mul(m, Mat { a: 20.0, d: 20.0 }), x, true); } },
        C_TEXT => { draw_text(o.ch, m, x); },
        C_EDIT => { draw_edit(d, m, x); },
        C_VIDEO => { if o.ch >= 0 { let k = video_bmp(o.ch, o.ratio as i64); if k >= 0 { let b = chars[o.ch].bounds; draw_bitmap(k, mul(m, Mat { a: b.x1 / bmps[k].w, d: b.y1 / bmps[k].h }), x, chars[o.ch].a & 1 != 0); } } },
        _ => {},
    }
    var c = o.first;
    // Timeline masks nest by depth: a clip at depth n masks everything up to its clip depth.
    let mt = masks.len;
    let om = mask_at;
    var ends: i64[16] = [0; 16];
    var prev: i64[16] = [0; 16];
    var n = 0;
    while c >= 0 {
        while n > 0 && dos[c].depth > ends[n - 1] { n--; mask_at = prev[n]; }
        if dos[c].clip_depth > 0 && !dos[c].hit_only && masking == 0 && !(dos[c].kind == C_SPRITE && dos[c].first < 0 && dos[c].draw < 0) {
            if n < 16 { ends[n] = dos[c].clip_depth; prev[n] = mask_at; n++; mask_at = make_mask(c, mul(m, dos[c].mat), false); }
        } else { draw_do(c, m, x); }
        c = dos[c].next;
    }
    mask_at = om;
    if masks.len > mt { masks.resize(mt); }
}
var stage_mat = Mat {};
fn render_stage(s: Surf, m: Mat) {
    set_target(s);
    fb_top = s.off + s.w * s.h;
    mask_at = -1;
    masks.clear();
    masking = 0;
    smoothing = quality > 0;
    unit = sqrt(abs(det(m)));
    stage_mat = m;
    for i in s.w * s.h { fb[s.off + i] = background | 0xFF000000; }
    var c = dos[0].first;
    while c >= 0 { draw_do(c, m, Cx {}); c = dos[c].next; }
    if highlight && focus >= 0 && !dos[focus].removed && dos[focus].kind != C_EDIT { draw_focus_rect(m); }
}
var highlight = false;                         // the focus came from the keyboard
fn draw_focus_rect(m: Mat) {
    let own = dos[focus].focus_rect;
    if own == 0 || own < 0 && !focus_rects { return; }
    engine_bounds = true;
    let b = bounds_in(focus, mul(m, to_stage(focus)));
    engine_bounds = false;
    if !valid(b) { return; }
    let t = 60.0 * unit;
    let y0 = b.y0 + t; let y1 = b.y1 - t;
    fill_rect_px(b.x0, b.y0, b.x1, y0, Mat {}, 0xFFFFFF00);
    fill_rect_px(b.x0, y1, b.x1, b.y1, Mat {}, 0xFFFFFF00);
    fill_rect_px(b.x0, y0, b.x0 + t, y1, Mat {}, 0xFFFFFF00);
    fill_rect_px(b.x1 - t, y0, b.x1, y1, Mat {}, 0xFFFFFF00);
}
// Static text: glyph runs straight from the file.
fn draw_text(c: i64, m0: Mat, x: Cx) {
    let ch = chars[c];
    var r = rd(ch.off, ch.end);
    rectr(r);
    let m = mul(m0, matr(r));
    let gb = u8r(r); let ab = u8r(r);
    var font = -1; var color: u32 = 0xFF000000; var h = 0.0; var tx = 0.0; var ty = 0.0;
    loop {
        r.bit = 0;
        let f = u8r(r);
        if f == 0 || r.p > ch.end { break; }
        if f & 8 != 0 { let q = char_of(ch.movie, u16r(r)); font = if q >= 0 && chars[q].kind == C_FONT { chars[q].a } else { -1 }; }
        if f & 4 != 0 { color = if ch.tag == 33 { rgbar(r) } else { rgbr(r) }; }
        if f & 1 != 0 { tx = i16r(r) as f64; }
        if f & 2 != 0 { ty = i16r(r) as f64; }
        if f & 8 != 0 { h = u16r(r) as f64; }
        let n = u8r(r);
        for i in n {
            let g = ub(r, gb);
            let adv = sb(r, ab);
            if font >= 0 && g < fonts[font].n { draw_glyph(fonts[font].glyph + g, h / fonts[font].em, tx, ty, m, color, x, 0.0); }
            tx += adv as f64;
        }
    }
}
fn draw_glyph(g: i64, s: f64, tx: f64, ty: f64, m: Mat, c: u32, x: Cx, slant: f64) {
    glyph_segs(g);
    if glyphs[g].n == 0 { return; }
    path_begin();
    path_segs(glyphs[g].seg, glyphs[g].n, -1, 0.0, mul(m, Mat { a: s, b: 0.0, c: -slant * s, d: s, tx: tx, ty: ty }));
    let f = solid(c);
    paint(rasterize(), false, f, f, 0.0, m, x, false);
}
