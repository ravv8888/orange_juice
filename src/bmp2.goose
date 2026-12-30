// BitmapData for ActionScript 3. The work is done by the functions that serve
// ActionScript 2, on arguments put into that machine's objects for the call.
import std;
import math;
import swf;
import image;
import raster;
import png;
import strings;
import vm;
import display;
import draw;
import natives;
import classes;
import abc;
import avm2;
import nat_core;
import bytes2;
import stage2;
import disp2;

enum NatBmp {
    BitmapData_init, BitmapData_get_height, BitmapData_get_width, BitmapData_get_rect, BitmapData_get_transparent, BitmapData_copyPixelsToByteArray, BitmapData_getPixel, BitmapData_setPixel, BitmapData_getPixel32, BitmapData_setPixel32,
    BitmapData_getPixels, BitmapData_setPixels, BitmapData_getVector, BitmapData_setVector, BitmapData_copyChannel, BitmapData_floodFill, BitmapData_noise, BitmapData_colorTransform, BitmapData_getColorBoundsRect, BitmapData_scroll,
    BitmapData_lock, BitmapData_hitTest, BitmapData_unlock, BitmapData_copyPixels, BitmapData_draw, BitmapData_drawWithQuality, BitmapData_fillRect, BitmapData_dispose, BitmapData_applyFilter, BitmapData_clone, BitmapData_paletteMap,
    BitmapData_perlinNoise, BitmapData_threshold, BitmapData_compare, BitmapData_pixelDissolve, BitmapData_merge, BitmapData_generateFilterRect, BitmapData_encode,
}
var nat_bmp: NatBmp[>..];
fn size_ok(w: i64, h: i64) -> bool {
    if w <= 0 || h <= 0 { return false; }
    let v = movies[main_movie].ver;
    if v <= 9 { return w <= 2880 && h <= 2880; }
    if v <= 12 { return w <= 8191 && h <= 8191 && w * h <= 16777215; }
    w < 65536 && h < 65536 && w * h <= 0x10000000
}
recursive fn bmp_ob(b: i64) -> V { class_of_type(t_bmpdata); let o = new_ob(t_bmpdata); obs[o].a = b as! i32; otag(o) }
struct IR2 { x: i64, y: i64, w: i64, h: i64 }
fn rect_ints(v: V) -> IR2 { let o = v.i; let x = fld(o, "x"); let y = fld(o, "y"); let a = r2i(x); let b = r2i(y); IR2 { a, b, r2i(x + fld(o, "width")) - a, r2i(y + fld(o, "height")) - b } }
fn r2i(x: f64) -> i64 { if is_nan(x) { 0 } else { clamp(round_even(x), -2147483648.0, 2147483647.0) as i64 } }
var bridge = false;
fn put(o: i64, n: i64, x: f64) { def(o, n, num(x), 0); }
fn old_rect(r: IR2) -> V { let o = new_obj(K_PLAIN, un()); put(o, a_x, r.x as f64); put(o, a_y, r.y as f64); put(o, a_width, r.w as f64); put(o, a_height, r.h as f64); ob(o) }
recursive fn old_v(v: V) -> V {                // an argument for the old functions
    match v.t {
        UND, NUL, BOO, STR, NUM => { return v; }, INT => { return num(v.i as f64); }, _ => {},
    }
    let k = obs[v.i].kind;
    if k == O_BMPDATA { let o = new_obj(K_BMPDATA, un()); objs[o].a = obs[v.i].a; return ob(o); }
    if k == O_ARRAY { let r = new_array(); for i in arr_len(v.i) { let x = old_v(arr_val(v.i, i)); apush(r, x); } return ob(r); }
    let n = txt(tys[obs[v.i].ty].name);
    if n == "Rectangle" { return old_rect(rect_ints(v)); }
    if n == "ColorTransform" { let o = new_obj(K_CXFORM, un()); cxs.push(ob_cx(v)); objs[o].a = (cxs.len - 1) as! i32; return ob(o); }
    if is_sub(obs[v.i].ty, lib_type("flash.filters", "BitmapFilter")) { let f = filter_from(v); filters.push(f); let o = new_obj(K_FILTER, un()); objs[o].a = (filters.len - 1) as! i32; return ob(o); }
    let o = new_obj(K_PLAIN, un());
    put(o, a_x, fin(num_of(slot_named(v.i, "x")))); put(o, a_y, fin(num_of(slot_named(v.i, "y"))));
    ob(o)
}
recursive fn old_call(k: i64, o: i64, b: i64, n: i64) -> V {
    let no = objs.len; let ns = stk.len; let nc = cxs.len; let nf = filters.len;
    let t = old_v(otag(o));
    // Arguments lie on the stack from the last to the first.
    var i = n - 1;
    while i >= 0 { let x = old_v(R[b + i]); if thrown { stk.resize(ns); return un(); } push(x); i--; }
    let ar = mark_args(n);
    let r = bitmap_fn(k, t, ar);
    var v = un();
    if r.t == NUM || r.t == BOO { v = r; }
    else if r.t == OBJ {
        if objs[r.i].kind == K_BMPDATA { let q = objs[r.i].a; v = bmp_ob(q); }
        else { let q = r4(r); v = V { t: HOLE, .. }; bridge_r = Rect { q.x * 20.0, q.y * 20.0, (q.x + q.w) * 20.0, (q.y + q.h) * 20.0 }; }
    }
    stk.resize(ns);
    while objs.len > no { let z = objs.len - 1; while objs[z].first >= 0 { drop_prop(objs[z].first); } objs.pop(); } while cxs.len > nc { cxs.pop(); } while filters.len > nf { filters.pop(); }
    alloced = 0;
    if v.t == HOLE { return rect2(bridge_r); }
    v
}
var bridge_r: Rect = Rect { 0.0, 0.0, 0.0, 0.0 };
recursive fn draw2(b: i64, bs: i64, n: i64) -> V {
    let src = R[bs];
    let m = ob_matrix(aa(bs, n, 1));
    let c = if aa(bs, n, 2).t == OBJ { ob_cx(R[bs + 2]) } else { Cx {} };
    var mode = 1;
    if aa(bs, n, 3).t == STR { mode = -1; for i in 15 { if i > 0 && BLENDS[i] == txt(R[bs + 3].i) { mode = i; } } if txt(R[bs + 3].i) == "shader" { mode = 1; } if mode < 0 { return err(ER_ARG, 2008, "blendMode", "", ""); } }
    if null_arg(src, "source") { return un(); }
    if bmps[b].dead { return err0(ER_ARG, 2015); }
    var clip = IR { 0, 0, -1, -1 };
    if aa(bs, n, 4).t == OBJ { let r = rect_ints(R[bs + 4]); clip = clip_ir(IR { r.x, r.y, r.x + r.w, r.y + r.h }, b); }
    let s = if obs[src.i].kind == O_BMPDATA { obs[src.i].a as i64 } else { -1 };
    let d = if s < 0 { ob_do(src) } else { -1 };
    if s >= 0 && bmps[s].dead || s < 0 && d < 0 { return un(); }
    let q0 = quality;
    if n > 6 && R[bs + 6].t == STR { for i in 4 { if same_fold(txt(R[bs + 6].i), QUALITIES[i]) { quality = i; } } }
    draw_source(b, s, d, m, c, mode, clip, n > 5 && ab(bs, 5));
    quality = q0;
    un()
}
recursive fn native_bmp(k: i64, this: V, b: i64, n: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    if o < 0 { return un(); }
    let z = nat_bmp[k];
    match z {
        BitmapData_init => {
            var t = obs[o].ty as i64;
            let c = symbol_of(t);
            if c >= 0 && char_bmp(c) >= 0 { obs[o].a = copy_bmp(char_bmp(c)) as! i32; return un(); }
            let w = ai(b, 0); let h = ai(b, 1);
            if !size_ok(w, h) { return err0(ER_ARG, 2015); }
            let al = ab(b, 2); let col = au(b, 3) as! u32;
            obs[o].a = new_bmp(w, h, al, premul(if al { col } else { col | 0xFF000000 })) as! i32;
            return un();
        },
        BitmapData_lock, BitmapData_unlock => { return un(); },
        _ => {},
    }
    let i = obs[o].a as i64;
    let dead = i < 0 || bmps[i].dead;
    match z {
        BitmapData_dispose => { if !dead { free_bmp(i); } return un(); },
        BitmapData_floodFill, BitmapData_colorTransform, BitmapData_getColorBoundsRect => { if dead { return un(); } },
        BitmapData_hitTest => { if dead { return boo(false); } },
        BitmapData_setPixel => { if dead { return un(); } },
        BitmapData_get_rect => { return rect2(Rect { 0.0, 0.0, if dead { 0.0 } else { bmps[i].w * 20.0 }, if dead { 0.0 } else { bmps[i].h * 20.0 } }); },
        BitmapData_draw, BitmapData_drawWithQuality => { return draw2(max(0, i), b, n); },
        _ => { if dead { return err0(ER_ARG, 2015); } },
    }
    let q = bmps[i];
    match z {
        BitmapData_get_width => { return ival(q.w); }, BitmapData_get_height => { return ival(q.h); }, BitmapData_get_transparent => { return boo(q.alpha); },
        BitmapData_getPixel, BitmapData_getPixel32 => { let x = ai(b, 0); let y = ai(b, 1); if x < 0 || y < 0 || x >= q.w || y >= q.h { return uval(0); } let c = unpremul(pix[q.off + y * q.w + x]); let all_ = match z { BitmapData_getPixel => false, _ => true }; return uval((if all_ { c } else { c & 0xFFFFFF }) as i64); },
        BitmapData_setPixel, BitmapData_setPixel32 => {
            let x = ai(b, 0); let y = ai(b, 1);
            if x < 0 || y < 0 || x >= q.w || y >= q.h { return un(); }
            let c = au(b, 2) as! u32; let p .= pix[q.off + y * q.w + x];
            let rgb = match z { BitmapData_setPixel => true, _ => false };
            p = premul(if rgb { c & 0xFFFFFF | (p >> 24) << 24 } else if q.alpha { c } else { c | 0xFF000000 });
            return un();
        },
        BitmapData_clone => { return bmp_ob(copy_bmp(i)); },
        BitmapData_fillRect => { if null_arg(R[b], "rect") { return un(); } let r0 = rect_ints(R[b]); let r = clip_ir(IR { r0.x, r0.y, r0.x + r0.w, r0.y + r0.h }, i); let c0 = au(b, 1) as! u32; let c = premul(if q.alpha { c0 } else { c0 | 0xFF000000 }); for y in r.y..r.y1 { let p = q.off + y * q.w; for x in r.x..r.x1 { pix[p + x] = c; } } return un(); },
        BitmapData_copyPixels => {
            for k2 in 3 { if null_arg(R[b + k2], ["sourceBitmapData", "sourceRect", "destPoint"][k2]) { return un(); } }
            let s = obs[R[b].i].a as i64;
            if s < 0 || bmps[s].dead { return err0(ER_ARG, 2015); }
            let r = rect_ints(R[b + 1]);
            let dx = to_i32(fld(R[b + 2].i, "x")); let dy = to_i32(fld(R[b + 2].i, "y"));
            let al = if aa(b, n, 3).t == OBJ { obs[R[b + 3].i].a as i64 } else { -1 };
            var ax = 0; var ay = 0;
            if al >= 0 && aa(b, n, 4).t == OBJ { ax = to_i32(fld(R[b + 4].i, "x")); ay = to_i32(fld(R[b + 4].i, "y")); }
            copy_pixels(i, s, IR { r.x, r.y, r.x + r.w, r.y + r.h }, dx, dy, if al >= 0 && !bmps[al].dead { al } else { -1 }, ax, ay, n > 5 && ab(b, 5) || !q.alpha);
            return un();
        },
        BitmapData_getPixels, BitmapData_copyPixelsToByteArray => {
            if null_arg(R[b], "rect") { return un(); }
            let into = match z { BitmapData_getPixels => false, _ => true };
            var a = -1; var ret = un();
            if into { if null_arg(R[b + 1], "data") { return un(); } a = obs[R[b + 1].i].a; } else { let t = lib_type("flash.utils", "ByteArray"); class_of_type(t); let x = alloc_ob(t); a = obs[x].a; ret = otag(x); }
            let r0 = rect_ints(R[b]); let r = clip_ir(IR { r0.x, r0.y, r0.x + r0.w, r0.y + r0.h }, i);
            for y in r.y..r.y1 { for x in r.x..r.x1 { ba_put(a, unpremul(pix[q.off + y * q.w + x]), 4); if thrown { return un(); } } }
            if !into { bas[a].pos = 0; }
            return ret;
        },
        BitmapData_setPixels => {
            if null_arg(R[b], "rect") || null_arg(R[b + 1], "inputByteArray") { return un(); }
            let a = obs[R[b + 1].i].a;
            let r0 = rect_ints(R[b]); let r = clip_ir(IR { r0.x, r0.y, r0.x + r0.w, r0.y + r0.h }, i);
            for y in r.y..r.y1 { for x in r.x..r.x1 { let c = ba_num(a, 4) as! u32; if thrown { return un(); } pix[q.off + y * q.w + x] = premul(if q.alpha { c } else { c | 0xFF000000 }); } }
            return un();
        },
        BitmapData_getVector => { if null_arg(R[b], "rect") { return un(); } let v = new_vector(t_uint); let r0 = rect_ints(R[b]); let r = clip_ir(IR { r0.x, r0.y, r0.x + r0.w, r0.y + r0.h }, i); for y in r.y..r.y1 { for x in r.x..r.x1 { vec_push(v, uval(unpremul(pix[q.off + y * q.w + x]) as i64)); } } return otag(v); },
        BitmapData_setVector => {
            if null_arg(R[b], "rect") || null_arg(R[b + 1], "inputVector") { return un(); }
            let ro = R[b].i; let v = R[b + 1].i;
            fn cl(x: f64, lo: f64, hi: f64) -> f64 { if is_nan(x) { lo } else { clamp(x, lo, hi) } }
            let x0 = cl(fld(ro, "x"), 0.0, q.w as f64); let y0 = cl(fld(ro, "y"), 0.0, q.h as f64); let x1 = cl(fld(ro, "x") + fld(ro, "width"), x0, q.w as f64); let y1 = cl(fld(ro, "y") + fld(ro, "height"), y0, q.h as f64);
            var k2 = 0;
            for y in (y0 as i64)..(y1 as i64) { for x in (x0 as i64)..(x1 as i64) { if k2 >= item_count(v) { return err0(ER_RANGE, 2006); } let c = (to_i2(item_at(v, k2)) & 0xFFFFFFFF) as! u32; k2++; pix[q.off + y * q.w + x] = premul(if q.alpha { c } else { c | 0xFF000000 }); } }
            return un();
        },
        BitmapData_scroll => { let r = old_call(19, o, b, 2); return un(); }, BitmapData_floodFill => { let r = old_call(8, o, b, 3); return un(); }, BitmapData_noise => { let r = old_call(15, o, b, n); return un(); },
        BitmapData_colorTransform => { if null_arg(R[b], "rect") || null_arg(R[b + 1], "colorTransform") { return un(); } let r = old_call(2, o, b, n); return un(); },
        BitmapData_getColorBoundsRect => { return old_call(10, o, b, 3); },
        BitmapData_copyChannel, BitmapData_merge, BitmapData_paletteMap, BitmapData_threshold, BitmapData_pixelDissolve, BitmapData_applyFilter => {
            for k2 in 3 { if null_arg(R[b + k2], ["sourceBitmapData", "sourceRect", "destPoint"][k2]) { return un(); } }
            let s = obs[R[b].i].a; if s < 0 || bmps[s].dead { return err0(ER_ARG, 2015); }
            let code = match z { BitmapData_copyChannel => 3, BitmapData_merge => 14, BitmapData_paletteMap => 16, BitmapData_threshold => 22, BitmapData_pixelDissolve => 18, _ => 0 };
            if code == 22 { let op = txt(as_(b, 3)); if !(op == "<" || op == "<=" || op == ">" || op == ">=" || op == "==" || op == "!=") { return err(ER_ARG, 2008, "operation", "", ""); } }
            if code == 18 && ai(b, 4) < 0 { let a1 = num_s(ai(b, 4) as f64); return err(ER_TYPE, 2027, "numPixels", txt(a1), ""); }
            if code == 0 && null_arg(R[b + 3], "filter") { return un(); }
            let r = old_call(code, o, b, n);
            return if code == 22 { uval(num_of(r) as i64) } else if code == 18 { ival(num_of(r) as i64) } else { un() };
        },
        BitmapData_perlinNoise => { let r = old_call(17, o, b, n); return un(); },
        BitmapData_hitTest => {
            if null_arg(R[b], "firstPoint") { return un(); }
            var c = R[b + 2];
            if c.t != OBJ { return err(ER_TYPE, 2005, "0", "BitmapData", ""); }
            if obs[c.i].kind == O_DISP { let d = ob_do(c); if dos[d].kind == C_BITMAP && d2[d].bd >= 0 { c = otag(d2[d].bd); R[b + 2] = c; } else { return err(ER_TYPE, 2005, "0", "BitmapData", ""); } }
            let bm = obs[c.i].kind == O_BMPDATA;
            if !bm { let nm = txt(tys[obs[c.i].ty].name); if nm != "Point" && nm != "Rectangle" { return err(ER_TYPE, 2005, "0", "BitmapData", ""); } }
            else { if bmps[obs[c.i].a].dead { return err0(ER_ARG, 2015); } if null_arg(R[b + 3], "secondBitmapDataPoint") { return un(); } }
            { let z_ = ival(min(255, au(b, 1))); R[b + 1] = z_; }
            { let z_ = ival(min(255, au(b, 4))); R[b + 4] = z_; }
            return old_call(13, o, b, if bm { 5 } else { 3 });
        },
        BitmapData_compare => {
            if null_arg(R[b], "otherBitmapData") { return un(); }
            let s = obs[R[b].i].a;
            if s < 0 || bmps[s].dead { return err0(ER_ARG, 2015); }
            let r = old_call(23, o, b, 1);
            return if r.t == NUM { ival(r.n as i64) } else { r };
        },
        BitmapData_generateFilterRect => { if null_arg(R[b], "sourceRect") || null_arg(R[b + 1], "filter") { return un(); } if txt(tys[obs[R[b + 1].i].ty].name) == "ShaderFilter" { let q = bmps[obs[o].a]; return rect2(Rect { 0.0, 0.0, q.w * 20.0, q.h * 20.0 }); } return old_call(9, o, b, 2); },
        BitmapData_encode => {
            if null_arg(R[b], "rect") { return un(); }
            var a = aa(b, n, 2);
            if a.t != OBJ { let t = lib_type("flash.utils", "ByteArray"); class_of_type(t); let x = alloc_ob(t); a = otag(x); }
            if null_arg(aa(b, n, 1), "compressor") { return un(); }
            let nm = txt(tys[obs[R[b + 1].i].ty].name);
            if nm != "PNGEncoderOptions" { return nul(); }
            let r0 = rect_ints(R[b]); let r = clip_ir(IR { r0.x, r0.y, r0.x + r0.w, r0.y + r0.h }, i);
            var o2: u8[>..] = [];
            var px_: u32[>..] = [];
            for y in r.y..r.y1 { for x in r.x..r.x1 { px_.push(unpremul(pix[q.off + y * q.w + x])); } }
            png_bytes(o2, px_, r.x1 - r.x, r.y1 - r.y);
            ba_write(obs[a.i].a, o2);
            return a;
        },
        _ => {},
    }
    un()
}
fn png_bytes(o: u8[>..]&, px_: const u32[:], w: i64, h: i64) {
    var raw_: u8[>..] = [];
    for y in h { raw_.push(0); for x in w { let c = px_[y * w + x]; raw_.push((c >> 16) as! u8); raw_.push((c >> 8 & 255) as! u8); raw_.push((c & 255) as! u8); raw_.push((c >> 24) as! u8); } }
    var z: u8[>..] = [0x78, 1];
    deflate(raw_, z);
    var a: u32 = 1; var b: u32 = 0;
    for x in raw_ { a = (a + x) % 65521; b = (b + a) % 65521; }
    for k in [8, 0] { z.push((b >> k) as! u8); }
    for k in [8, 0] { z.push((a >> k) as! u8); }
    wrap_png(o, z, w, h, 6);
}
