// Native methods of the ActionScript 3 library, part three: display objects,
// their containers, clips, buttons, drawing, transforms and events.
import std;
import shade2;
import math;
import swf;
import image;
import raster;
import strings;
import vm;
import display;
import draw;
import edit;
import classes;
import abc;
import avm2;
import run2;
import nat_core;
import stage2;

enum NatDisp {
    Event_init, Event_get_bubbles, Event_get_cancelable, Event_get_currentTarget, Event_get_eventPhase, Event_get_target, Event_get_type, Event_isDefaultPrevented, Event_preventDefault, Event_stopPropagation, Event_stopImmediatePropagation,
    EventDispatcher_addEventListener, EventDispatcher_removeEventListener, EventDispatcher_hasEventListener, EventDispatcher_dispatchEventFunction, EventDispatcher_willTrigger,
    MouseEvent_updateAfterEvent, MouseEvent_get_stageX, MouseEvent_get_stageY, GestureEvent_updateAfterEvent, GestureEvent_get_stageX, GestureEvent_get_stageY, KeyboardEvent_updateAfterEvent, TimerEvent_updateAfterEvent, TouchEvent_updateAfterEvent,
    PressAndTapGestureEvent_get_tapStageX, PressAndTapGestureEvent_get_tapStageY,
    DisplayObject_get_alpha, DisplayObject_set_alpha, DisplayObject_get_blendMode, DisplayObject_set_blendMode, DisplayObject_get_height, DisplayObject_set_height, DisplayObject_get_scaleY, DisplayObject_set_scaleY, DisplayObject_get_width,
    DisplayObject_set_width, DisplayObject_get_scaleX, DisplayObject_set_scaleX, DisplayObject_get_x, DisplayObject_set_x, DisplayObject_get_y, DisplayObject_set_y, DisplayObject_get_z, DisplayObject_set_z, DisplayObject_get_rotation,
    DisplayObject_set_rotation, DisplayObject_get_rotationX, DisplayObject_set_rotationX, DisplayObject_get_rotationY, DisplayObject_set_rotationY, DisplayObject_get_rotationZ, DisplayObject_set_rotationZ, DisplayObject_get_scaleZ,
    DisplayObject_set_scaleZ, DisplayObject_get_scale9Grid, DisplayObject_set_scale9Grid, DisplayObject_get_name, DisplayObject_set_name, DisplayObject_get_parent, DisplayObject_get_root, DisplayObject_get_stage, DisplayObject_get_visible,
    DisplayObject_set_visible, DisplayObject_get_metaData, DisplayObject_set_metaData, DisplayObject_get_mouseX, DisplayObject_get_mouseY, DisplayObject_get_loaderInfo, DisplayObject_get_filters, DisplayObject_set_filters,
    DisplayObject_get_transform, DisplayObject_set_transform, DisplayObject_get_scrollRect, DisplayObject_set_scrollRect, DisplayObject_get_mask, DisplayObject_set_mask, DisplayObject_get_opaqueBackground, DisplayObject_set_opaqueBackground,
    DisplayObject_get_cacheAsBitmap, DisplayObject_set_cacheAsBitmap, DisplayObject_hitTestPoint, DisplayObject_hitTestObject, DisplayObject_localToGlobal, DisplayObject_globalToLocal, DisplayObject_getBounds, DisplayObject_getRect, DisplayObject_set_blendShader,
    DisplayObjectContainer_get_numChildren, DisplayObjectContainer_get_mouseChildren, DisplayObjectContainer_set_mouseChildren, DisplayObjectContainer_get_tabChildren, DisplayObjectContainer_set_tabChildren, DisplayObjectContainer_addChild,
    DisplayObjectContainer_addChildAt, DisplayObjectContainer_contains, DisplayObjectContainer_getChildAt, DisplayObjectContainer_getChildByName, DisplayObjectContainer_getChildIndex, DisplayObjectContainer_removeChild, DisplayObjectContainer_removeChildAt,
    DisplayObjectContainer_removeChildren, DisplayObjectContainer_setChildIndex, DisplayObjectContainer_swapChildren, DisplayObjectContainer_swapChildrenAt, DisplayObjectContainer_stopAllMovieClips, DisplayObjectContainer_getObjectsUnderPoint,
    DisplayObjectContainer_areInaccessibleObjectsUnderPoint,
    InteractiveObject_get_mouseEnabled, InteractiveObject_set_mouseEnabled, InteractiveObject_get_doubleClickEnabled, InteractiveObject_set_doubleClickEnabled, InteractiveObject_get_contextMenu, InteractiveObject_set_contextMenu,
    InteractiveObject_get_tabEnabled, InteractiveObject_set_tabEnabled, InteractiveObject_get_tabIndex, InteractiveObject_set_tabIndex, InteractiveObject_get_focusRect, InteractiveObject_set_focusRect,
    Shape_get_graphics, Sprite_constructChildren, Sprite_get_graphics, Sprite_get_dropTarget, Sprite_get_soundTransform, Sprite_set_soundTransform, Sprite_get_buttonMode, Sprite_set_buttonMode, Sprite_get_useHandCursor, Sprite_set_useHandCursor,
    Sprite_startDrag, Sprite_stopDrag, Sprite_get_hitArea, Sprite_set_hitArea,
    MovieClip_get_currentFrame, MovieClip_get_currentFrameLabel, MovieClip_get_currentLabel, MovieClip_get_currentLabels, MovieClip_get_currentScene, MovieClip_get_enabled, MovieClip_set_enabled, MovieClip_get_framesLoaded, MovieClip_get_isPlaying,
    MovieClip_get_scenes, MovieClip_get_totalFrames, MovieClip_addFrameScript, MovieClip_gotoAndPlay, MovieClip_gotoAndStop, MovieClip_stop, MovieClip_play, MovieClip_prevFrame, MovieClip_nextFrame, MovieClip_prevScene, MovieClip_nextScene,
    Bitmap_get_bitmapData, Bitmap_set_bitmapData, Bitmap_get_pixelSnapping, Bitmap_set_pixelSnapping, Bitmap_get_smoothing, Bitmap_set_smoothing, Bitmap_init,
    SimpleButton_init, SimpleButton_get_downState, SimpleButton_set_downState, SimpleButton_get_enabled, SimpleButton_set_enabled, SimpleButton_get_hitTestState, SimpleButton_set_hitTestState, SimpleButton_get_overState, SimpleButton_set_overState,
    SimpleButton_get_trackAsMenu, SimpleButton_set_trackAsMenu, SimpleButton_get_upState, SimpleButton_set_upState, SimpleButton_get_useHandCursor, SimpleButton_set_useHandCursor, SimpleButton_get_soundTransform, SimpleButton_set_soundTransform,
    Graphics_beginBitmapFill, Graphics_beginFill, Graphics_beginGradientFill, Graphics_clear, Graphics_curveTo, Graphics_drawCircle, Graphics_drawEllipse, Graphics_drawRect, Graphics_drawRoundRect, Graphics_endFill, Graphics_lineStyle,
    Graphics_lineTo, Graphics_moveTo, Graphics_lineGradientStyle, Graphics_cubicCurveTo, Graphics_copyFrom, Graphics_drawPath, Graphics_drawRoundRectComplex, Graphics_drawTriangles, Graphics_drawGraphicsData, Graphics_lineBitmapStyle, Graphics_readGraphicsData,
    Transform_get_colorTransform, Transform_set_colorTransform, Transform_get_matrix, Transform_set_matrix, Transform_get_concatenatedMatrix, Transform_get_pixelBounds, Transform_get_matrix3D, Transform_set_matrix3D, Transform_get_perspectiveProjection,
    Transform_set_perspectiveProjection, Transform_getRelativeMatrix3D, StaticText_get_text, Video_init, Video_attachNetStream,
}
var nat_disp: NatDisp[>..];

// ---- objects of library classes ------------------------------------------------------------------------

recursive fn make1(t: i64, n: i64) -> V {      // new T(the n values on top of R), which are taken off
    let b = R.len - n;
    let v = construct2(otag(class_of_type(t)), b, n);
    R.resize(b);
    v
}
recursive fn rect2(r: Rect) -> V { let ok = valid(r); let z = if ok { r } else { Rect { 0.0, 0.0, 0.0, 0.0 } }; R.push(num(z.x0 / 20.0)); R.push(num(z.y0 / 20.0)); R.push(num((z.x1 - z.x0) / 20.0)); R.push(num((z.y1 - z.y0) / 20.0)); make1(lib_type("flash.geom", "Rectangle"), 4) }
recursive fn point2(x: f64, y: f64) -> V { R.push(num(x)); R.push(num(y)); make1(lib_type("flash.geom", "Point"), 2) }
recursive fn matrix2(m: Mat) -> V { R.push(num(m.a)); R.push(num(m.b)); R.push(num(m.c)); R.push(num(m.d)); R.push(num(m.tx / 20.0)); R.push(num(m.ty / 20.0)); make1(lib_type("flash.geom", "Matrix"), 6) }
fn fld(o: i64, n: const u8[:]) -> f64 { num_of(slot_named(o, n)) }
fn fin(x: f64) -> f64 { if is_finite(x) { x } else { 0.0 } }
fn twp(x: f64) -> f64 { if is_nan(x) { 0.0 } else { clamp(trunc(x * 20.0), -2147483648.0, 2147483647.0) } }
fn ob_matrix(v: V) -> Mat { if v.t != OBJ { return Mat {}; } let o = v.i; Mat { fin(fld(o, "a")), fin(fld(o, "b")), fin(fld(o, "c")), fin(fld(o, "d")), twp(fld(o, "tx")), twp(fld(o, "ty")) } }
fn ob_cx(v: V) -> Cx {
    if v.t != OBJ { return Cx {}; }
    let o = v.i;
    fn f8(x: f64) -> f64 { trunc(clamp(fin(x) * 256.0, -32768.0, 32767.0)) / 256.0 }
    fn i16_(x: f64) -> f64 { clamp(trunc(fin(x)), -32768.0, 32767.0) }
    Cx { f8(fld(o, "redMultiplier")), f8(fld(o, "greenMultiplier")), f8(fld(o, "blueMultiplier")), f8(fld(o, "alphaMultiplier")), i16_(fld(o, "redOffset")), i16_(fld(o, "greenOffset")), i16_(fld(o, "blueOffset")), i16_(fld(o, "alphaOffset")) }
}
recursive fn cx2(c: Cx) -> V { for x in [c.rm, c.gm, c.bm, c.am, c.ra, c.ga, c.ba, c.aa] { R.push(num(x)); } make1(lib_type("flash.geom", "ColorTransform"), 8) }
fn null_arg(v: V, name: const u8[:]) -> bool { if v.t <= NUL { err(ER_TYPE, 2007, name, "", ""); return true; } false }

// ---- making display objects --------------------------------------------------------------------------------

recursive fn alloc_disp(o: i64, t: i64) {
    var c = t as i64;
    var ch = -1;
    while c >= 0 && c != t_sprite && c != t_shape && c != t_bitmap && c != t_button && c != t_text && c != t_video && c != t_loader && c != t_stage && c != t_morph && c != t_static && c != t_avm1movie && c != t_textline && c != t_displayobj {
        ch = symbol_of(c);
        if ch >= 0 { break; }
        c = tys[c].sup;
    }
    if c == t_stage || c == t_displayobj || c == t_morph && ch < 0 || c == t_static && ch < 0 || c == t_avm1movie || c == t_textline || t == t_interactive || t == t_container {
        let s = str(txt(tys[t].name), "$");
        err(ER_ARG, 2012, s, "", "");
        return;
    }
    var kind = C_SPRITE;
    if ch >= 0 && (chars[ch].kind == C_SHAPE || chars[ch].kind == C_FONT || chars[ch].kind == C_SOUND) { ch = -1; }
    if ch >= 0 { kind = chars[ch].kind; } else { kind = if c == t_shape { C_SHAPE } else if c == t_bitmap { C_BITMAP } else if c == t_button { C_BUTTON } else if c == t_text { C_EDIT } else if c == t_video { C_VIDEO } else { C_SPRITE }; }
    let mv = if ch >= 0 { chars[ch].movie as i64 } else { caller_movie() };
    let d = new_do2(kind, ch, mv);
    d2[d].script = true;
    d2[d].ty = t as! i32;
    obs[o].a = d as! i32;
    d2[d].o = o as! i32;
    if c == t_loader { d2[d].loader = o as! i32; dos[d].frame = 1; dos[d].playing = false; loader_made(d, o); }
    post_make(d);
    if kind == C_EDIT && ch < 0 { edits[dos[d].edit].bounds = Rect { 0.0, 0.0, 2000.0, 2000.0 }; }
    if kind == C_BUTTON && ch >= 0 { button_make(d); }
    if kind == C_BITMAP { bitmap_make(d); }
    if kind == C_SPRITE {
        add_orphan(d);
        if ch >= 0 { catch_up(d); }
        if !is_sub(t, t_movieclip) { stop2(d); }
        d2[d].inited = true;               // from now on what a jump places is made at once
    }
    d2[d].skip = true;
}
fn caller_movie() -> i64 { let d = caller_dom(); if d >= 0 && doms[d].movie >= 0 { doms[d].movie } else { main_movie } }
fn root_do(d0: i64) -> i64 { var d = d0; while d >= 0 { if d2[d].root || d == 0 { return d; } let p = dos[d].parent as i64; if p < 0 && d2[d].loader >= 0 && false { return d; } d = p; } -1 }
recursive fn bitmap_make(d: i64) {             // a bitmap symbol brings its picture as a BitmapData
    let c = dos[d].ch;
    if c < 0 || d2[d].bd >= 0 { return; }
    let k = char_bmp(c);
    if k < 0 { return; }
    let t = if c < chcls.len && chcls[c] >= 0 && is_sub(chcls[c], t_bmpdata) { chcls[c] } else { t_bmpdata };
    class_of_type(t);
    let o = new_ob(t);
    obs[o].a = copy_bmp(k) as! i32;
    d2[d].bd = o as! i32;
    dos[d].bmp = obs[o].a;
}

// ---- buttons ---------------------------------------------------------------------------------------------------

fn push_phase_kids(d: i64) {
    if dos[d].kind != C_BUTTON { push_kids(d); return; }
    for s in [d2[d].up, d2[d].over, d2[d].down, d2[d].hit] { if s >= 0 { il.push(s); } }
}
fn button_child(d: i64) -> i64 { match dos[d].state { 2 => d2[d].over, 4 => d2[d].down, _ => d2[d].up } }
// The states that do not show live on too: they enter frames and run scripts.
recursive fn button_enter(d: i64) { let l0 = il.len; for s in [d2[d].hit, d2[d].up, d2[d].down, d2[d].over] { if s >= 0 && dos[s].parent < 0 { il.push(s); } } let l1 = il.len; for k in l0..l1 { enter_frame2(il[k]); } il_drop(l0); }
var button_order = false;                      // up, over, down, hit: right after a button was made
recursive fn button_scripts(d: i64) {
    let l0 = il.len;
    if button_order { button_order = false; for s in [d2[d].up, d2[d].over, d2[d].down, d2[d].hit] { il.push(s); } } else { for s in [d2[d].hit, d2[d].up, d2[d].down, d2[d].over] { il.push(s); } }
    for k in 4 { let s = il[l0 + k]; if s >= 0 { run_scripts2(s); } }
    il_drop(l0);
}
// Whether the state that shows holds clips: then making it runs a frame of the whole stage.
recursive fn button_frame(d: i64) {
    if movies[dos[d].movie].ver <= 9 { return; }
    let u = d2[d].up;
    if u < 0 { return; }
    var clip = dos[u].kind == C_SPRITE && dos[u].ch >= 0;
    if dos[u].ch < 0 { var c = dos[u].first; while c >= 0 { if dos[c].kind == C_SPRITE { clip = true; } c = dos[c].next; } }
    if !clip { return; }
    construct2_(0);
    broadcast2("frameConstructed");
    button_order = true;
    run_scripts2(0);
    button_order = false;
    broadcast2("exitFrame");
}
fn button_show(d: i64, s: i64) {               // 1 up, 2 over, 4 down
    dos[d].state = s as! u8;
    let old = dos[d].first;
    if old >= 0 { unlink(old); dos[old].parent = -1; }
    let c = button_child(d);
    if c >= 0 { if dos[c].parent >= 0 { unlink(c); } link_before(d, c, -1); }
}
recursive fn button_state2(d: i64, mask: i64, multi: bool&) -> i64 {     // the display object of one state
    let l0 = il.len;
    let ch = chars[dos[d].ch];
    var r = rd(ch.off, ch.end);
    if ch.tag == 34 { let fl0 = u8r(r); if mask == 1 { dos[d].lockroot = fl0 & 1 != 0; } u16r(r); }
    loop {
        let f = u8r(r);
        if f == 0 || r.p > ch.end { break; }
        let id = u16r(r); let dp = u16r(r);
        let m = matr(r);
        var cx = Cx {}; var fl = -1; var bl = 1;
        if ch.tag == 34 { cx = cxr(r, true); if f & 16 != 0 { fl = filtersr(r); } if f & 32 != 0 { bl = u8r(r); } }
        if f & mask == 0 { continue; }
        let c = char_of(ch.movie, id);
        if c < 0 { continue; }
        let q = new_do2(chars[c].kind, c, ch.movie);
        dos[q].mat = m; dos[q].cached = false; dos[q].depth = dp;
        if mask != 8 { dos[q].cx = cx; dos[q].filters = fl as! i32; dos[q].blend = max(1, bl) as! u8; }
        il.push(q as! i32);
    }
    let n = il.len - l0;
    if n == 1 {
        let c = il[l0];
        dos[c].parent = d as! i32;
        post_make(c);
        catch_up(c);
        construct2_(c);
        dos[c].parent = -1;
        il_drop(l0);
        multi = false;
        return c;
    }
    let s = new_do2(C_SPRITE, -1, dos[d].movie);
    d2[s].ty = t_sprite;
    dos[s].parent = d as! i32;
    enter_frame2(s);
    for i in n {
        let c = il[l0 + i];
        link_before(s, c, -1);
        d2[c].in_depth = true;
        post_make(c);
        catch_up(c);
        construct2_(c);
    }
    construct2_(s);
    dos[s].parent = -1;
    il_drop(l0);
    multi = true;
    s
}
recursive fn button_make(d: i64) {
    if d2[d].inited || dos[d].ch < 0 { return; }
    d2[d].inited = true;
    var multi: bool[4] = [false; 4];
    for i in 4 {
        var mu = false;
        let s = button_state2(d, [1, 2, 4, 8][i], mu) as! i32;
        multi[i] = mu;
        match i { 0 => { d2[d].up = s; }, 1 => { d2[d].over = s; }, 2 => { d2[d].down = s; }, _ => { d2[d].hit = s; } }
    }
    let l0 = il.len;
    for s in [d2[d].up, d2[d].over, d2[d].down, d2[d].hit] { il.push(s); }
    for i in 4 {
        if !multi[i] { continue; }
        let s = il[l0 + i];
        post_make(s);
        let l1 = il.len;
        push_kids(s);
        let l2 = il.len;
        for k in l1..l2 { fire(d2[il[k]].o, "added", true, false); }
        il_drop(l1);
    }
    il_drop(l0);
    button_show(d, 1);
    if d2[d].up >= 0 { tell_added(d, d2[d].up, true); }
    if on_stage(d) { tell_added_stage(d); }
}
recursive fn button_set(d: i64, which: i64, c: i64) {
    let was = c >= 0 && on_stage(c);
    let old = match which { 1 => d2[d].up, 2 => d2[d].over, 4 => d2[d].down, _ => d2[d].hit };
    let cur = which == max(1, dos[d].state);
    if c >= 0 && dos[c].parent >= 0 { remove2(c); }
    match which { 1 => { d2[d].up = c as! i32; }, 2 => { d2[d].over = c as! i32; }, 4 => { d2[d].down = c as! i32; }, _ => { d2[d].hit = c as! i32; } }
    if !cur { return; }
    if old >= 0 && dos[old].parent == d { unlink(old); dos[old].parent = -1; }
    if c >= 0 { link_before(d, c, -1); tell_added(d, c, was); }
    if old >= 0 { fire(d2[old].o, "removed", true, false); }
    if c >= 0 { broadcast2("frameConstructed"); run_scripts2(c); broadcast2("exitFrame"); }
}

// ---- scenes and labels ---------------------------------------------------------------------------------------------

struct Scene { movie: i32, start: i32, len: i32, name: i32 }
var scenes: Scene[>..];
fn load_scenes(m: i64) {                       // DefineSceneAndFrameLabelData
    let mv = movies[m];
    var p = mv.tags;
    let s0 = scenes.len;
    loop {
        let t = next_tag(p, mv.end);
        if t.code == 0 { break; }
        p = t.end;
        if t.code != 86 { continue; }
        var r = rd(t.p, t.end);
        let n = varu32r(r);
        for i in n { let off = varu32r(r); let nm = cstr(r); if r.p > t.end { break; } scenes.push(Scene { m as! i32, (off + 1) as! i32, 0, mk(D[nm.a..nm.b]) }); }
        let nl = varu32r(r);
        let root = mv.root;
        for i in nl {
            let f = varu32r(r); let nm = cstr(r);
            if r.p > t.end { break; }
            var have = false;
            for l in labels { if l.ch == root && l.frame == f + 1 && D[l.s.a..l.s.b] == D[nm.a..nm.b] { have = true; break; } }
            if !have { labels.push(Label { root, (f + 1) as! i32, nm }); }
        }
    }
    let total = max(1, chars[mv.root].n);
    for i in s0..scenes.len { let e = if i + 1 < scenes.len { scenes[i + 1].start as i64 } else { total + 1 }; scenes[i].len = (e - scenes[i].start) as! i32; }
}
fn scene_at(d: i64, f: i64) -> i64 { if !d2[d].root { return -1; } var b = -1; for s, i in scenes { if s.movie == dos[d].movie && s.start <= f { b = i; } } b }
fn scene_named(d: i64, name: i64) -> i64 { if d2[d].root { for s, i in scenes { if s.movie == dos[d].movie && seq(s.name, name) { return i; } } } -1 }
fn sorted_labels(d: i64, a: i64, b: i64) {     // on `il`: label indexes for frames a <= f < b, by frame
    let l0 = il.len;
    if dos[d].ch < 0 { return; }
    for l, i in labels {
        if l.ch != dos[d].ch || l.frame < a || l.frame >= b { continue; }
        // Of labels with one name the first counts.
        var again = false;
        for j in i { if labels[j].ch == l.ch && D[labels[j].s.a..labels[j].s.b] == D[l.s.a..l.s.b] { again = true; break; } }
        if !again { il.push(i as! i32); }
    }
    for i in l0 + 1..il.len { var j = i; while j > l0 && labels[il[j]].frame < labels[il[j - 1]].frame { let t = il[j]; il[j] = il[j - 1]; il[j - 1] = t; j--; } }
}
recursive fn label_array(d: i64, a: i64, b: i64) -> V {
    let l0 = il.len;
    sorted_labels(d, a, b);
    let l1 = il.len;
    let r = new_arr();
    for k in l0..l1 { let l = labels[il[k]]; R.push(st(from_file(l.s, movies[dos[d].movie].ver))); R.push(ival(l.frame - a + 1)); let v = make1(lib_type("flash.display", "FrameLabel"), 2); arr_push(r, v); }
    il_drop(l0);
    otag(r)
}
recursive fn scene_ob(d: i64, s: i64) -> V {
    let nm = if s >= 0 { scenes[s].name } else { a_empty };
    let a = if s >= 0 { scenes[s].start as i64 } else { 1 };
    let n = if s >= 0 { scenes[s].len as i64 } else { real_frames(d) };
    let ls = label_array(d, a, a + n);
    R.push(st(nm)); R.push(ls); R.push(ival(n));
    make1(lib_type("flash.display", "Scene"), 3)
}
fn label_text(d: i64, exact: bool) -> V {
    let sc = scene_at(d, dos[d].frame);
    let from = if sc >= 0 { scenes[sc].start as i64 } else { 1 };
    let l0 = il.len;
    sorted_labels(d, from, dos[d].frame + 1);
    let r = if il.len > l0 && (!exact || labels[il[il.len - 1]].frame == dos[d].frame) {
        // Of several labels on one frame, the first.
        var k = il.len - 1;
        while k > l0 && labels[il[k - 1]].frame == labels[il[k]].frame { k--; }
        st(from_file(labels[il[k]].s, movies[dos[d].movie].ver))
    } else { nul() };
    il_drop(l0);
    r
}
recursive fn goto_value2(d: i64, v0: V, sv_: V, pl: bool) {
    let sc = if sv_.t == STR { scene_named(d, sv_.i) } else { scene_at(d, dos[d].frame) };
    let off = if sc >= 0 { scenes[sc].start as i64 - 1 } else { 0 };
    var f = 0;
    if v0.t == INT || v0.t == NUM && v0.n == trunc(v0.n) && abs(v0.n) < 2147483648.0 { f = to_i2(v0) + off; }
    else {
        let s = to_s2(v0);
        if thrown { return; }
        let x = strict_int(txt(s));
        if !is_nan(x) { f = to_i32(x) + off; }
        else {
            var l = -1;
            if dos[d].ch >= 0 { l = find_label(dos[d].ch, txt(s), false); }
            if l > 0 && sv_.t == STR && sc >= 0 && !(l >= scenes[sc].start && l < scenes[sc].start + scenes[sc].len) { err(ER_ARG, 2109, txt(s), txt(sv_.i), ""); return; }
            if l <= 0 {
                if sv_.t == STR { err(ER_ARG, 2109, txt(s), txt(sv_.i), ""); return; }
                if movies[caller_movie()].ver >= 11 { err(ER_ARG, 2109, txt(s), txt(s), ""); return; }
                l = 0;
            }
            f = l;
        }
    }
    if f == 0 && d2[d].running { return; }
    goto2(d, max(1, f) & 0xFFFF, pl);
}
fn strict_int(b: const u8[:]) -> f64 { var i = skip_wide(b, 0); let s = i; if i < b.len && (b[i] == '-' || b[i] == '+') { i++; } let k = i; while i < b.len && ascii::is_digit(b[i]) { i++; } if i == k || skip_wide(b, i) < b.len { return NAN; } parse_int2(b[s..i], 10) }

// ---- drawing ------------------------------------------------------------------------------------------------------------

fn argb2(c: i64, al: f64) -> u32 { ((clamp((if is_nan(al) { 0.0 } else { al }) * 255.0, 0.0, 255.0) as i64) << 24 | c & 0xFFFFFF) as! u32 }
fn fill_with(w: i64, f: Fill) { add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1); add_dc(w, DC_FILL, 0.0, 0.0, 0.0, 0.0, add_style(line_style(0.0, f))); }
recursive fn gradient2(b: i64, n: i64, ok: bool&) -> Fill {      // type, colors, alphas, ratios, matrix, spread, interpolation, focal
    var f = solid(0);
    ok = false;
    let k = R[b];
    if k.t != STR { err(ER_TYPE, 2007, "type", "", ""); return f; }
    let t = txt(k.i);
    if t == "linear" { f.kind = 1; } else if t == "radial" { f.kind = 2; } else { err(ER_ARG, 2008, "type", "", ""); return f; }
    let cs = R[b + 1]; let as2 = aa(b, n, 2); let rs = aa(b, n, 3);
    if cs.t != OBJ { err(ER_TYPE, 2007, "colors", "", ""); return f; }
    let cnt = arr_len(cs.i);
    if as2.t == OBJ && arr_len(as2.i) != cnt || rs.t == OBJ && arr_len(rs.i) != cnt { return f; }
    let g0 = stops.len;
    for i in min(cnt, 15) {
        let c = to_i2(arr_val(cs.i, i));
        let a = if as2.t == OBJ { to_n2(arr_val(as2.i, i)) } else { 1.0 };
        let r = if rs.t == OBJ { to_i2(arr_val(rs.i, i)) } else if cnt > 1 { i * 255 / (cnt - 1) } else { 0 };
        stops.push(Stop { clamp(r, 0, 255) as! u8, argb2(c, a) });
    }
    f.grad = g0 as! i32; f.ngrad = (stops.len - g0) as! i32;
    if aa(b, n, 4).t == OBJ { f.mat = ob_matrix(R[b + 4]); } else { f.mat = Mat { 0.1220703125, 0.0, 0.0, 0.1220703125, 0.0, 0.0 }; }
    let sp = aa(b, n, 5); let ip = aa(b, n, 6);
    if sp.t == STR { f.spread = if txt(sp.i) == "reflect" { 1 } else if txt(sp.i) == "repeat" { 2 } else { 0 }; }
    if ip.t == STR { f.linear_rgb = txt(ip.i) == "linearRGB"; }
    if f.kind == 2 && n > 7 { f.focal = clamp(fin(to_n2(R[b + 7])), -1.0, 1.0) as f32; }
    ok = true;
    f
}
fn bitmap_fill(v: V, m: V, rep: bool, smooth: bool) -> Fill {
    var f = solid(0);
    f.kind = F_BITMAP; f.bmp = obs[v.i].a; f.is_bmpdata = true;
    f.mat = mul(ob_matrix(m), Mat { a: 20.0, d: 20.0 });
    f.repeat = rep; f.smooth = smooth;
    f
}
fn curve2(w: i64, cx: f64, cy: f64, x: f64, y: f64) { add_dc(w, DC_CURVE, twp(x), twp(y), twp(cx), twp(cy), -1); }
fn line2(w: i64, x: f64, y: f64) { add_dc(w, DC_TO, twp(x), twp(y), 0.0, 0.0, -1); }
fn move2(w: i64, x: f64, y: f64) { add_dc(w, DC_MOVE, twp(x), twp(y), 0.0, 0.0, -1); }
fn round_rect(g: i64, x: f64, y: f64, w: f64, h: f64, tlw0: f64, tlh0: f64, trw0: f64, trh0: f64, blw0: f64, blh0: f64, brw0: f64, brh0: f64) {
    let hw = w / 2.0; let hh = h / 2.0;
    let tlw = min(tlw0, hw); let tlh = min(tlh0, hh); let trw = min(trw0, hw); let trh = min(trh0, hh); let blw = min(blw0, hw); let blh = min(blh0, hh); let brw = min(brw0, hw); let brh = min(brh0, hh);
    let t = 0.41421356237309503; let s = 0.7071067811865476;
    let bx = x + w - brw; let by = y + h - brh; let lx = x + blw; let ly = y + h - blh; let ax = x + tlw; let ay = y + tlh; let rx = x + w - trw; let ry = y + trh;
    move2(g, bx + brw * s, by + brh * s);
    curve2(g, bx + brw * t, by + brh, bx, by + brh);
    line2(g, lx, ly + blh);
    curve2(g, lx - blw * t, ly + blh, lx - blw * s, ly + blh * s);
    curve2(g, lx - blw, ly + blh * t, lx - blw, ly);
    line2(g, ax - tlw, ay);
    curve2(g, ax - tlw, ay - tlh * t, ax - tlw * s, ay - tlh * s);
    curve2(g, ax - tlw * t, ay - tlh, ax, ay - tlh);
    line2(g, rx, ry - trh);
    curve2(g, rx + trw * t, ry - trh, rx + trw * s, ry - trh * s);
    curve2(g, rx + trw, ry - trh * t, rx + trw, ry);
    line2(g, bx + brw, by);
    curve2(g, bx + brw, by + brh * t, bx + brw * s, by + brh * s);
}
// A cubic as quadratics, halved until they lie close.
recursive fn cubic(w: i64, x0: f64, y0: f64, ax: f64, ay: f64, bx: f64, by: f64, x1: f64, y1: f64, d: i64) {
    let ex = 3.0 * bx - x1 - 3.0 * ax + x0; let ey = 3.0 * by - y1 - 3.0 * ay + y0;
    if d >= 6 || ex * ex + ey * ey < 0.04 { curve2(w, (3.0 * (ax + bx) - x0 - x1) / 4.0, (3.0 * (ay + by) - y0 - y1) / 4.0, x1, y1); return; }
    let px1 = (x0 + ax) / 2.0; let py1 = (y0 + ay) / 2.0; let mx = (ax + bx) / 2.0; let my = (ay + by) / 2.0; let qx = (bx + x1) / 2.0; let qy = (by + y1) / 2.0;
    let l2x = (px1 + mx) / 2.0; let l2y = (py1 + my) / 2.0; let r2x = (mx + qx) / 2.0; let r2y = (my + qy) / 2.0;
    let cx = (l2x + r2x) / 2.0; let cy = (l2y + r2y) / 2.0;
    cubic(w, x0, y0, px1, py1, l2x, l2y, cx, cy, d + 1);
    cubic(w, cx, cy, r2x, r2y, qx, qy, x1, y1, d + 1);
}
fn set_line(w: i64, s: Style) { draws[w].half = s.width * 0.5; add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, add_style(s)); }
recursive fn seq_at(o: i64, i: i64) -> f64 { to_n2(item_at(o, i)) }
recursive fn draw_path(w: i64, cv: V, dv: V, rule: V) {
    if rule.t != STR || txt(rule.i) != "nonZero" && txt(rule.i) != "evenOdd" { err(ER_ARG, 2008, "winding", "", ""); return; }
    if cv.t != OBJ || dv.t != OBJ { return; }
    let nd = item_count(dv.i);
    var k = 0;
    for i in item_count(cv.i) {
        let c = to_i2(item_at(cv.i, i));
        let need = match c { 1, 2 => 2, 3 => 4, 4, 5 => 4, 6 => 6, _ => 0 };
        if need == 0 { continue; }
        if k + need > nd { return; }
        match c {
            1 => { move2(w, seq_at(dv.i, k), seq_at(dv.i, k + 1)); }, 2 => { line2(w, seq_at(dv.i, k), seq_at(dv.i, k + 1)); },
            3 => { curve2(w, seq_at(dv.i, k), seq_at(dv.i, k + 1), seq_at(dv.i, k + 2), seq_at(dv.i, k + 3)); },
            4 => { move2(w, seq_at(dv.i, k + 2), seq_at(dv.i, k + 3)); }, 5 => { line2(w, seq_at(dv.i, k + 2), seq_at(dv.i, k + 3)); },
            _ => { let x0 = draws[w].x / 20.0; let y0 = draws[w].y / 20.0; cubic(w, x0, y0, seq_at(dv.i, k), seq_at(dv.i, k + 1), seq_at(dv.i, k + 2), seq_at(dv.i, k + 3), seq_at(dv.i, k + 4), seq_at(dv.i, k + 5), 0); },
        }
        k += need;
    }
}
fn last_fill(w: i64) -> i64 { var c = draws[w].first; var r = -1; while c >= 0 { if dcs[c].op == DC_FILL { r = dcs[c].style; } else if dcs[c].op == DC_END { r = -1; } c = dcs[c].next; } r }
recursive fn draw_triangles(w: i64, vv: V, iv: V, uv: V, cull: V) {
    if vv.t != OBJ { return; }
    let cu = if cull.t == STR { txt(cull.i) } else { "none" };
    let mode = if cu == "positive" { 1 } else if cu == "negative" { 2 } else if cu == "none" { 0 } else { -1 };
    if mode < 0 { err(ER_ARG, 2008, "culling", "", ""); return; }
    let nv = item_count(vv.i) / 2;
    let n = if iv.t == OBJ { item_count(iv.i) } else { nv };
    if n % 3 != 0 || iv.t != OBJ && item_count(vv.i) % 6 != 0 { err0(ER_ARG, 2004); return; }
    let fs = last_fill(w);
    let bmpfill = fs >= 0 && styles[fs].fill.kind == F_BITMAP && uv.t == OBJ;
    let ns = if uv.t == OBJ && nv > 0 { item_count(uv.i) / nv } else { 0 };
    var i = 0;
    while i + 2 < n {
        var x: f64[3] = [0.0; 3]; var y: f64[3] = [0.0; 3]; var u: f64[3] = [0.0; 3]; var v: f64[3] = [0.0; 3];
        var bad = false;
        for j in 3 {
            let q = if iv.t == OBJ { to_i2(item_at(iv.i, i + j)) } else { i + j };
            if q < 0 || q >= nv { bad = true; break; }
            x[j] = seq_at(vv.i, q * 2); y[j] = seq_at(vv.i, q * 2 + 1);
            if bmpfill && ns >= 2 { u[j] = seq_at(uv.i, q * ns); v[j] = seq_at(uv.i, q * ns + 1); }
        }
        i += 3;
        if bad { continue; }
        let area = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0]);
        if mode == 1 && area > 0.0 || mode == 2 && area < 0.0 { continue; }
        if bmpfill && ns >= 2 {
            // The affine map that takes the picture's corners to the triangle's.
            let k = styles[fs].fill.bmp;
            let bw = bmps[k].w as f64; let bh_ = bmps[k].h as f64;
            let m1 = Mat { (u[1] - u[0]) * bw, (v[1] - v[0]) * bh_, (u[2] - u[0]) * bw, (v[2] - v[0]) * bh_, u[0] * bw, v[0] * bh_ };
            let inv, ok = invert(m1);
            if !ok { continue; }
            let m2 = Mat { (x[1] - x[0]) * 20.0, (y[1] - y[0]) * 20.0, (x[2] - x[0]) * 20.0, (y[2] - y[0]) * 20.0, x[0] * 20.0, y[0] * 20.0 };
            var f = styles[fs].fill;
            f.mat = mul(m2, inv);
            fill_with(w, f);
        }
        move2(w, x[0], y[0]); line2(w, x[1], y[1]); line2(w, x[2], y[2]); line2(w, x[0], y[0]);
    }
}
fn caps_of(v: V, dflt: u8) -> u8 { if v.t != STR { return dflt; } let s = txt(v.i); if s == "none" { 1 } else if s == "square" { 2 } else { 0 } }
fn style2(th: f64, f: Fill, hint: V, sm: V, caps_: V, joint: V, miter: f64) -> Style {
    var s = line_style((clamp(th, 0.0, 255.0) * 20.0) as f32, f);
    if sm.t == STR { let m = txt(sm.i); s.noscale_h = m == "none" || m == "horizontal"; s.noscale_v = m == "none" || m == "vertical"; }
    s.cap0 = caps_of(caps_, 0); s.cap1 = s.cap0;
    if joint.t == STR { let j = txt(joint.i); s.join = if j == "bevel" { 1 } else if j == "miter" { 2 } else { 0 }; }
    s.miter = clamp(if is_nan(miter) { 3.0 } else { miter }, 1.0, 255.0) as f32;
    s
}
recursive fn graphics_data(w: i64, v: V) {     // one IGraphicsData object
    if v.t != OBJ { return; }
    let o = v.i as i64;
    let n = txt(tys[obs[o].ty].name);
    if n == "GraphicsSolidFill" { fill_with(w, solid(argb2(to_i2(slot_named(o, "color")), fld(o, "alpha")))); }
    else if n == "GraphicsEndFill" { add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1); }
    else if n == "GraphicsBitmapFill" { let b = slot_named(o, "bitmapData"); if b.t == OBJ { fill_with(w, bitmap_fill(b, slot_named(o, "matrix"), to_b2(slot_named(o, "repeat")), to_b2(slot_named(o, "smooth")))); } }
    else if n == "GraphicsGradientFill" { var ok = false; let f = gradient_ob(v, ok); if ok { fill_with(w, f); } }
    else if n == "GraphicsPath" { let r = get_name(v, "winding"); draw_path(w, slot_named(o, "commands"), slot_named(o, "data"), if r.t == STR { r } else { sval("evenOdd") }); }
    else if n == "GraphicsTrianglePath" { let c = get_name(v, "culling"); draw_triangles(w, slot_named(o, "vertices"), slot_named(o, "indices"), slot_named(o, "uvtData"), c); }
    else if n == "GraphicsStroke" {
        let th = fld(o, "thickness");
        if is_nan(th) { add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, -1); draws[w].half = 0.0; return; }
        let fl = slot_named(o, "fill");
        var f = solid(0);
        if fl.t == OBJ {
            let k = txt(tys[obs[fl.i].ty].name);
            if k == "GraphicsSolidFill" { f = solid(argb2(to_i2(slot_named(fl.i, "color")), fld(fl.i, "alpha"))); }
            else if k == "GraphicsGradientFill" { var ok = false; let g = gradient_ob(fl, ok); if ok { f = g; } }
            else if k == "GraphicsBitmapFill" { let b = slot_named(fl.i, "bitmapData"); if b.t == OBJ { f = bitmap_fill(b, slot_named(fl.i, "matrix"), to_b2(slot_named(fl.i, "repeat")), to_b2(slot_named(fl.i, "smooth"))); } }
        }
        let sm = get_name(v, "scaleMode"); let cp = get_name(v, "caps"); let jn = get_name(v, "joints");
        set_line(w, style2(th, f, un(), sm, cp, jn, fld(o, "miterLimit")));
    }
}
const GRAD_PARTS = ["type", "colors", "alphas", "ratios", "matrix", "spreadMethod", "interpolationMethod", "focalPointRatio"];
recursive fn gradient_ob(v: V, ok: bool&) -> Fill {
    let b = R.len;
    for i in 8 { let x = get_name(v, GRAD_PARTS[i]); R.push(x); }
    let f = gradient2(b, 8, ok);
    R.resize(b);
    f
}
recursive fn graphics_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let d = obs[o].a as i64;
    if d < 0 { return un(); }
    let w = drawing_of(d);
    match nat_disp[k] {
        Graphics_beginFill => { fill_with(w, solid(argb2(au(b, 0), an(b, 1)))); },
        Graphics_beginBitmapFill => { if null_arg(R[b], "bitmap") { return un(); } if bmps[obs[R[b].i].a].dead { return un(); } fill_with(w, bitmap_fill(R[b], R[b + 1], ab(b, 2), ab(b, 3))); },
        Graphics_beginGradientFill => { var ok = false; let f = gradient2(b, n, ok); if ok { fill_with(w, f); } },
        Graphics_lineGradientStyle => { var ok = false; let f = gradient2(b, n, ok); if ok { add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, add_style(line_style((draws[w].half * 2.0) as f32, f))); } },
        Graphics_lineBitmapStyle => { if null_arg(R[b], "bitmap") { return un(); } add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, add_style(line_style((draws[w].half * 2.0) as f32, bitmap_fill(R[b], R[b + 1], ab(b, 2), ab(b, 3))))); },
        Graphics_clear => { clear_drawing(w); },
        Graphics_endFill => { add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1); },
        Graphics_curveTo => { curve2(w, an(b, 0), an(b, 1), an(b, 2), an(b, 3)); },
        Graphics_cubicCurveTo => { cubic(w, draws[w].x / 20.0, draws[w].y / 20.0, an(b, 0), an(b, 1), an(b, 2), an(b, 3), an(b, 4), an(b, 5), 0); },
        Graphics_lineTo => { line2(w, an(b, 0), an(b, 1)); }, Graphics_moveTo => { move2(w, an(b, 0), an(b, 1)); },
        Graphics_drawRect => { let x = twp(an(b, 0)); let y = twp(an(b, 1)); let x1 = x + twp(an(b, 2)); let y1 = y + twp(an(b, 3)); add_dc(w, DC_MOVE, x, y, 0.0, 0.0, -1); add_dc(w, DC_TO, x1, y, 0.0, 0.0, -1); add_dc(w, DC_TO, x1, y1, 0.0, 0.0, -1); add_dc(w, DC_TO, x, y1, 0.0, 0.0, -1); add_dc(w, DC_TO, x, y, 0.0, 0.0, -1); },
        Graphics_drawCircle => { let r = an(b, 2); round_rect(w, an(b, 0) - r, an(b, 1) - r, r * 2.0, r * 2.0, r, r, r, r, r, r, r, r); },
        Graphics_drawEllipse => { let ew = an(b, 2) / 2.0; let eh = an(b, 3) / 2.0; round_rect(w, an(b, 0), an(b, 1), ew * 2.0, eh * 2.0, ew, eh, ew, eh, ew, eh, ew, eh); },
        Graphics_drawRoundRect => { let ew = an(b, 4) / 2.0; let eh = if is_nan(an(b, 5)) { ew } else { an(b, 5) / 2.0 }; round_rect(w, an(b, 0), an(b, 1), an(b, 2), an(b, 3), ew, eh, ew, eh, ew, eh, ew, eh); },
        Graphics_drawRoundRectComplex => { let a1 = an(b, 4); let a2 = an(b, 5); let a3 = an(b, 6); let a4 = an(b, 7); round_rect(w, an(b, 0), an(b, 1), an(b, 2), an(b, 3), a1, a1, a2, a2, a3, a3, a4, a4); },
        Graphics_lineStyle => {
            let t = an(b, 0);
            if is_nan(t) { add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, -1); draws[w].half = 0.0; return un(); }
            set_line(w, style2(t, solid(argb2(au(b, 1), an(b, 2))), R[b + 3], aa(b, n, 4), aa(b, n, 5), aa(b, n, 6), if n > 7 { an(b, 7) } else { 3.0 }));
        },
        Graphics_copyFrom => { if null_arg(R[b], "sourceGraphics") { return un(); } let s = obs[R[b].i].a; if s >= 0 && s != d { let sw = drawing_of(s); clear_drawing(w); draw_free.push(w as! i32); draws[w].live = false; dos[d].draw = copy_drawing(sw) as! i32; } },
        Graphics_drawPath => { draw_path(w, R[b], R[b + 1], aa(b, n, 2)); },
        Graphics_drawTriangles => { if null_arg(R[b], "vertices") { return un(); } draw_triangles(w, R[b], R[b + 1], R[b + 2], aa(b, n, 3)); },
        Graphics_drawGraphicsData => { if R[b].t == OBJ { for i in item_count(R[b].i) { graphics_data(w, item_at(R[b].i, i)); if thrown { return un(); } } } },
        Graphics_readGraphicsData => { let t = lib_type("flash.display", "IGraphicsData"); return otag(new_vector(t)); },
        _ => {},
    }
    un()
}
fn graphics_ob(d: i64) -> V {
    let o = d2[d].o;
    if obs[o].b < 0 { let t = lib_type("flash.display", "Graphics"); let g = new_ob(t); obs[g].a = d as! i32; obs[o].b = g as! i32; }
    otag(obs[o].b)
}

// ---- filters -------------------------------------------------------------------------------------------------------------

fn sf32(o: i64, n: const u8[:], lo: f64, hi: f64) -> f32 { clamp(fin(fld(o, n)), lo, hi) as f32 }
fn sf_bool(o: i64, n: const u8[:]) -> bool { let v = slot_named(o, n); v.t == BOO && v.i != 0 }
const EXTENSIONS = ["_leftExtension", "_rightExtension", "_topExtension", "_bottomExtension"];
recursive fn filter_from(v: V) -> Filter {     // for drawing; kinds as in SWF files
    let o = v.i as i64;
    let n = txt(tys[obs[o].ty].name);
    var f = Filter { kind: 5, strength: 1.0, quality: 1, mat: [0.0; 20], next: -1, .. };
    fn g(v: V, nm: const u8[:]) -> f64 { 0.0 }
    if n == "BlurFilter" { f.kind = 1; f.bx = get_f(v, "blurX", 0.0, 255.0); f.by = get_f(v, "blurY", 0.0, 255.0); f.quality = get_f(v, "quality", 0.0, 15.0) as! u8; }
    else if n == "GlowFilter" || n == "DropShadowFilter" {
        f.kind = if n == "GlowFilter" { 2 } else { 0 };
        f.bx = get_f(v, "blurX", 0.0, 255.0); f.by = get_f(v, "blurY", 0.0, 255.0); f.quality = get_f(v, "quality", 0.0, 15.0) as! u8; f.strength = get_f(v, "strength", 0.0, 255.0);
        f.color = argb2(to_i2(get_name(v, "color")), get_f(v, "alpha", 0.0, 1.0));
        f.inner = to_b2(get_name(v, "inner")); f.knockout = to_b2(get_name(v, "knockout"));
        if n != "GlowFilter" { f.angle = radians(to_n2(get_name(v, "angle"))) as f32; f.dist = get_f(v, "distance", -1000.0, 1000.0); f.hide = to_b2(get_name(v, "hideObject")); }
    } else if n == "BevelFilter" {
        f.kind = 3;
        f.bx = get_f(v, "blurX", 0.0, 255.0); f.by = get_f(v, "blurY", 0.0, 255.0); f.quality = get_f(v, "quality", 0.0, 15.0) as! u8; f.strength = get_f(v, "strength", 0.0, 255.0);
        f.color = argb2(to_i2(get_name(v, "shadowColor")), get_f(v, "shadowAlpha", 0.0, 1.0)); f.color2 = argb2(to_i2(get_name(v, "highlightColor")), get_f(v, "highlightAlpha", 0.0, 1.0));
        f.angle = radians(to_n2(get_name(v, "angle"))) as f32; f.dist = get_f(v, "distance", -1000.0, 1000.0); f.knockout = to_b2(get_name(v, "knockout"));
        let t = to_s2(get_name(v, "type")); f.inner = txt(t) == "inner"; f.ontop = txt(t) == "full";
    } else if n == "GradientGlowFilter" || n == "GradientBevelFilter" {
        // Drawn with the outer colours of the gradient.
        let glow = n == "GradientGlowFilter";
        f.kind = if glow { 2 } else { 3 };
        f.bx = get_f(v, "blurX", 0.0, 255.0); f.by = get_f(v, "blurY", 0.0, 255.0); f.quality = get_f(v, "quality", 0.0, 15.0) as! u8; f.strength = get_f(v, "strength", 0.0, 255.0);
        f.angle = radians(to_n2(get_name(v, "angle"))) as f32; f.dist = get_f(v, "distance", -1000.0, 1000.0); f.knockout = to_b2(get_name(v, "knockout"));
        let t = to_s2(get_name(v, "type")); f.inner = txt(t) == "inner"; f.ontop = txt(t) == "full";
        let c = get_name(v, "colors"); let a = get_name(v, "alphas");
        if is_arr(c) && is_arr(a) && arr_len(c.i) > 0 && arr_len(a.i) == arr_len(c.i) {
            let z = arr_len(c.i) - 1;
            let last = argb2(to_i2(arr_val(c.i, z)), to_n2(arr_val(a.i, z))); let first = argb2(to_i2(arr_val(c.i, 0)), to_n2(arr_val(a.i, 0)));
            if glow { f.color = last; } else { f.color = first; f.color2 = last; }
        }
    } else if n == "ShaderFilter" {
        let sh = slot_named(o, "_shader");
        if sh.t == OBJ {
            let r = shader_run(sh, 1);
            if r >= 0 { f.kind = 8; f.color = r as! u32; var e = 0; for i in 4 { e = max(e, to_i2(slot_named(o, EXTENSIONS[i]))); } f.dist = min(e, 500) as f32; }
        }
    } else if n == "DisplacementMapFilter" {
        let map = get_name(v, "mapBitmap");
        if map.t == OBJ && obs[map.i].kind == O_BMPDATA && obs[map.i].a >= 0 && !bmps[obs[map.i].a].dead {
            let q = bmps[obs[map.i].a];
            f.kind = 9; f.color2 = q.off as! u32;
            f.mat[0] = get_f(v, "scaleX", -65280.0, 65280.0); f.mat[1] = get_f(v, "scaleY", -65280.0, 65280.0);
            f.mat[2] = (to_i2(get_name(v, "componentX")) & 255) as f32; f.mat[3] = (to_i2(get_name(v, "componentY")) & 255) as f32;
            let m = to_s2(get_name(v, "mode")); let z = txt(m);
            f.mat[4] = if z == "clamp" { 1.0 } else if z == "ignore" { 2.0 } else if z == "color" { 3.0 } else { 0.0 };
            let p = get_name(v, "mapPoint");
            if p.t == OBJ { f.mat[5] = get_f(p, "x", -100000.0, 100000.0); f.mat[6] = get_f(p, "y", -100000.0, 100000.0); }
            f.mat[7] = q.w as f32; f.mat[8] = q.h as f32;
            f.color = argb2(to_i2(get_name(v, "color")), get_f(v, "alpha", 0.0, 1.0));
        }
    } else if n == "ConvolutionFilter" {
        let m = get_name(v, "matrix");
        let w = to_i2(get_name(v, "matrixX")); let h = to_i2(get_name(v, "matrixY"));
        if is_arr(m) && w > 0 && h > 0 && w <= 20 && h <= 20 && w * h <= 20 {
            f.bx = w as f32; f.by = h as f32;
            for i in w * h { f.mat[i] = if i < arr_len(m.i) { fin(to_n2(arr_val(m.i, i))) as f32 } else { 0.0 }; }
            f.dist = get_f(v, "divisor", -1.0e9, 1.0e9); f.strength = get_f(v, "bias", -1.0e6, 1.0e6);
            f.inner = to_b2(get_name(v, "preserveAlpha")); f.ontop = to_b2(get_name(v, "clamp"));
            f.color = argb2(to_i2(get_name(v, "color")), get_f(v, "alpha", 0.0, 1.0));
        }
    } else if n == "ColorMatrixFilter" { f.kind = 6; let m = get_name(v, "matrix"); if is_arr(m) { for i in 20 { f.mat[i] = fin(to_n2(arr_val(m.i, i))) as f32; } } }
    f
}
fn fx16(x: f64) -> f64 { trunc(fin(x) * 65536.0) / 65536.0 }
fn u8f(x: f64) -> f64 { trunc(clamp(fin(x) * 255.0, 0.0, 255.0)) / 255.0 }
fn whole_i32(x: f64) -> f64 { to_i32(x) as f64 }
// A filter keeps its numbers as a SWF file would; this is what scripts read back.
recursive fn tidy_filter(v: V) {
    let n = txt(tys[obs[v.i].ty].name);
    let grad = n == "GradientBevelFilter" || n == "GradientGlowFilter";
    if n == "ShaderFilter" || n == "DisplacementMapFilter" { return; }
    if n == "ColorMatrixFilter" || n == "ConvolutionFilter" {
        let m = get_name(v, "matrix");
        let r = new_arr();
        var cnt = 20;
        if n == "ConvolutionFilter" { cnt = clamp(to_i2(get_name(v, "matrixX")) * to_i2(get_name(v, "matrixY")), 0, 65025); set_name(v, "bias", num((to_n2(get_name(v, "bias")) as f32) as f64)); set_name(v, "divisor", num((to_n2(get_name(v, "divisor")) as f32) as f64)); let a = to_n2(get_name(v, "alpha")); set_name(v, "alpha", num(u8f(a))); let c = to_i2(get_name(v, "color")); set_name(v, "color", uval(c & 0xFFFFFF)); }
        for i in cnt { arr_push(r, num(if is_arr(m) && i < arr_len(m.i) { (fin(to_n2(arr_val(m.i, i))) as f32) as f64 } else { 0.0 })); }
        set_name(v, "matrix", otag(r));
        return;
    }
    for i in 2 { let k = if i == 0 { "blurX" } else { "blurY" }; let x = to_n2(get_name(v, k)); set_name(v, k, num(fx16(max(0.0, fin(x))))); }
    let q = to_i2(get_name(v, "quality"));
    set_name(v, "quality", ival(clamp(q, 0, 15)));
    if n == "BlurFilter" { return; }
    let s = to_n2(get_name(v, "strength"));
    set_name(v, "strength", num(trunc(clamp(fin(s), 0.0, 255.0) * 256.0) / 256.0));
    if n != "GlowFilter" { let a = to_n2(get_name(v, "angle")); set_name(v, "angle", num(degrees(fx16(radians(fin(a)))))); let d = to_n2(get_name(v, "distance")); set_name(v, "distance", num(fx16(d))); }
    if n == "BevelFilter" || grad { let t = to_s2(get_name(v, "type")); let z = txt(t); if z != "inner" && z != "outer" { set_name(v, "type", sval("full")); } }
    if n == "BevelFilter" { for i in 2 { let k = if i == 0 { "highlightAlpha" } else { "shadowAlpha" }; let x = to_n2(get_name(v, k)); set_name(v, k, num(u8f(x))); let k2 = if i == 0 { "highlightColor" } else { "shadowColor" }; let c = to_i2(get_name(v, k2)); set_name(v, k2, uval(c & 0xFFFFFF)); } return; }
    if grad {
        let c = get_name(v, "colors"); let a = get_name(v, "alphas"); let r = get_name(v, "ratios");
        let c2 = new_arr(); let a2 = new_arr(); let r2 = new_arr();
        let cnt = if is_arr(c) { arr_len(c.i) } else { 0 };
        for i in cnt {
            arr_push(c2, uval(to_i2(arr_val(c.i, i)) & 0xFFFFFF));
            arr_push(a2, num(if is_arr(a) && i < arr_len(a.i) { u8f(to_n2(arr_val(a.i, i))) } else { 1.0 }));
            arr_push(r2, uval(if is_arr(r) && i < arr_len(r.i) { clamp(to_i2(arr_val(r.i, i)), 0, 255) } else if cnt > 1 { i * 255 / (cnt - 1) } else { 0 }));
        }
        set_name(v, "colors", otag(c2)); set_name(v, "alphas", otag(a2)); set_name(v, "ratios", otag(r2));
        return;
    }
    let x = to_n2(get_name(v, "alpha"));
    set_name(v, "alpha", num(u8f(x)));
    let col = to_i2(get_name(v, "color"));
    set_name(v, "color", uval(col & 0xFFFFFF));
}
recursive fn get_f(v: V, n: const u8[:], lo: f64, hi: f64) -> f32 { let x = to_n2(get_name(v, n)); clamp(fin(x), lo, hi) as f32 }
recursive fn set_filters2(d: i64, v: V) {
    if v.t != OBJ { dos[d].filters = -1; set_kept(d, "filters", -1); return; }
    if obs[v.i].kind != O_ARRAY { return; }
    let t = lib_type("flash.filters", "BitmapFilter");
    let keep = new_arr();
    var head = -1; var tail = -1;
    for i in arr_len(v.i) {
        let e = arr_get(v.i, i);
        if e.t == HOLE { continue; }
        if !is_type(e, t) { err(ER_ARG, 2005, "0", "Filter", ""); return; }
        let c = call_name(e, "clone", 0, 0);
        if thrown { return; }
        if c.t == OBJ { tidy_filter(c); if thrown { return; } }
        arr_push(keep, if c.t == OBJ { c } else { e });
        let f = filter_from(if c.t == OBJ { c } else { e });
        filters.push(f);
        let n = filters.len - 1;
        if head < 0 { head = n; } else { filters[tail].next = n as! i32; }
        tail = n;
    }
    dos[d].filters = head as! i32;
    set_kept(d, "filters", keep);
}
fn set_kept(d: i64, name: const u8[:], o: i64) { if d2[d].o < 0 { return; } let k = 2 * (KEY_BOUND as i64) + (at(name) as i64); if o < 0 { ddel(d2[d].o, k); } else { dhide(d2[d].o, k, otag(o)); } }
fn kept(d: i64, name: const u8[:]) -> V { if d2[d].o < 0 { return un(); } let i = dfind(d2[d].o, 2 * (KEY_BOUND as i64) + (at(name) as i64)); if i >= 0 { dps[i].val } else { un() } }
recursive fn filter_ob(f: Filter) -> V {
    let nm = match f.kind { 0 => "DropShadowFilter", 1 => "BlurFilter", 2 => "GlowFilter", 3 => "BevelFilter", 6 => "ColorMatrixFilter", 5 => "ConvolutionFilter", 4 => "GradientGlowFilter", _ => "GradientBevelFilter" };
    let v = make1(lib_type("flash.filters", nm), 0);
    if thrown || v.t != OBJ { return v; }
    if f.kind <= 3 { set_name(v, "blurX", num(f.bx as f64)); set_name(v, "blurY", num(f.by as f64)); set_name(v, "quality", ival(f.quality)); }
    if f.kind == 0 || f.kind == 2 { set_name(v, "color", uval((f.color as i64) & 0xFFFFFF)); set_name(v, "alpha", num((f.color >> 24) / 255.0)); set_name(v, "strength", num(f.strength as f64)); set_name(v, "inner", boo(f.inner)); set_name(v, "knockout", boo(f.knockout)); }
    if f.kind == 0 || f.kind == 3 { set_name(v, "angle", num(degrees(f.angle as f64))); set_name(v, "distance", num(f.dist as f64)); }
    if f.kind == 0 { set_name(v, "hideObject", boo(f.hide)); }
    if f.kind == 3 { set_name(v, "strength", num(f.strength as f64)); set_name(v, "knockout", boo(f.knockout)); set_name(v, "shadowColor", uval((f.color as i64) & 0xFFFFFF)); set_name(v, "shadowAlpha", num((f.color >> 24) / 255.0)); set_name(v, "highlightColor", uval((f.color2 as i64) & 0xFFFFFF)); set_name(v, "highlightAlpha", num((f.color2 >> 24) / 255.0)); set_name(v, "type", sval(if f.ontop { "full" } else if f.inner { "inner" } else { "outer" })); }
    if f.kind == 6 { let m = new_arr(); for i in 20 { arr_push(m, num(f.mat[i] as f64)); } set_name(v, "matrix", otag(m)); }
    v
}
recursive fn get_filters2(d: i64) -> V {
    let r = new_arr();
    let k = kept(d, "filters");
    if k.t == OBJ { for i in arr_len(k.i) { let c = call_name(arr_val(k.i, i), "clone", 0, 0); if thrown { return un(); } arr_push(r, if c.t == OBJ { c } else { arr_val(k.i, i) }); } return otag(r); }
    var f = dos[d].filters as i64;
    while f >= 0 { let o = filter_ob(filters[f]); if thrown { return un(); } arr_push(r, o); f = filters[f].next; }
    otag(r)
}

// ---- DisplayObject -----------------------------------------------------------------------------------------------------------

fn space_bounds(d: i64, t: i64) -> Rect { let own = bounds_in(d, Mat {}); if d == t || !valid(own) { return own; } let i, ok = invert(to_stage(t)); map_twips(mul(if ok { i } else { Mat {} }, to_stage(d)), own) }
fn mouse_in(d: i64) -> Mat { let i, ok = invert(to_stage(d)); if ok { i } else { Mat {} } }
fn moved2(d: i64) { dos[d].moved = true; }
recursive fn disp_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let d = obs[o].a as i64;
    if d < 0 { return un(); }
    match nat_disp[k] {
        DisplayObject_get_alpha => { return num(dos[d].cx.am); },
        DisplayObject_set_alpha => { let x = an(b, 0); dos[d].cx.am = trunc(clamp(fin(x) * 256.0, -32768.0, 32767.0)) / 256.0; moved2(d); },
        DisplayObject_get_blendMode => { return sval(if dos[d].blend == 15 { "shader" } else { BLENDS[min(dos[d].blend, 14)] }); },
        DisplayObject_set_blendMode => { if null_arg(R[b], "blendMode") { return un(); } let s = txt(as_(b, 0)); if s == "shader" { if dos[d].bsh > 0 { dos[d].blend = 15; } return un(); } for i in 15 { if i > 0 && BLENDS[i] == s { dos[d].blend = i as! u8; return un(); } } return err(ER_ARG, 2008, "blendMode", "", ""); },
        DisplayObject_get_width => { let r = bounds_in(d, dos[d].mat); return num(if valid(r) { (r.x1 - r.x0) / 20.0 } else { 0.0 }); },
        DisplayObject_get_height => { let r = bounds_in(d, dos[d].mat); return num(if valid(r) { (r.y1 - r.y0) / 20.0 } else { 0.0 }); },
        DisplayObject_set_width => { if an(b, 0) >= 0.0 { set_prop(d, 8, num(an(b, 0))); } }, DisplayObject_set_height => { if an(b, 0) >= 0.0 { set_prop(d, 9, num(an(b, 0))); } },
        DisplayObject_get_scaleX => { cache_rot(d); return num(dos[d].sx / 100.0); }, DisplayObject_get_scaleY => { cache_rot(d); return num(dos[d].sy / 100.0); },
        DisplayObject_set_scaleX => { cache_rot(d); let x = an(b, 0) * 100.0; if dos[d].sx != x { dos[d].sx = if is_nan(x) { 0.0 } else { x }; from_rot(d); } moved2(d); }, DisplayObject_set_scaleY => { cache_rot(d); let x = an(b, 0) * 100.0; if dos[d].sy != x { dos[d].sy = if is_nan(x) { 0.0 } else { x }; from_rot(d); } moved2(d); },
        DisplayObject_get_x => { return num(dos[d].mat.tx / 20.0); }, DisplayObject_get_y => { return num(dos[d].mat.ty / 20.0); }, DisplayObject_set_x => { dos[d].mat.tx = twp(an(b, 0)); moved2(d); }, DisplayObject_set_y => { dos[d].mat.ty = twp(an(b, 0)); moved2(d); },
        DisplayObject_get_z => { return num(d2[d].z); }, DisplayObject_set_z => { d2[d].z = an(b, 0); d2[d].m3 = 1; },
        DisplayObject_get_rotation, DisplayObject_get_rotationZ => { cache_rot(d); return num(norm_deg(dos[d].rot)); }, DisplayObject_set_rotation, DisplayObject_set_rotationZ => { cache_rot(d); let x = an(b, 0); if is_nan(x) { return un(); } if dos[d].rot != x { dos[d].rot = norm_deg(x); from_rot(d); } moved2(d); },
        DisplayObject_get_rotationX, DisplayObject_get_rotationY => { return num(0.0); }, DisplayObject_get_scaleZ => { return num(1.0); },
        DisplayObject_get_scale9Grid => { if !d2[d].has_grid { return nul(); } return rect2(d2[d].grid); },
        DisplayObject_set_scale9Grid => { let r = R[b]; d2[d].has_grid = r.t == OBJ; if r.t == OBJ { d2[d].grid = Rect { twp(fld(r.i, "x")), twp(fld(r.i, "y")), twp(fld(r.i, "x") + fld(r.i, "width")), twp(fld(r.i, "y") + fld(r.i, "height")) }; } },
        DisplayObject_get_name => { return if dos[d].name >= 0 { st(dos[d].name) } else { nul() }; },
        DisplayObject_set_name => { if d2[d].timeline || d == 0 { return err0(ER_ILLEGAL, 2078); } dos[d].name = atom(as_str(R[b])); },
        DisplayObject_get_parent => { let p = dos[d].parent as i64; if p < 0 || dos[p].kind == C_BUTTON { return nul(); } return do_v(p); },
        DisplayObject_get_root => { return do_v(root_do(d)); },
        DisplayObject_get_stage => { return if on_stage(d) { do_v(0) } else { nul() }; },
        DisplayObject_get_visible => { return boo(dos[d].visible); }, DisplayObject_set_visible => { dos[d].visible = ab(b, 0); if !ab(b, 0) && focus == d { focus = -1; } },
        DisplayObject_get_metaData => { return d2[d].meta; }, DisplayObject_set_metaData => { if null_arg(R[b], "metaData") { return un(); } d2[d].meta = R[b]; },
        DisplayObject_get_mouseX => { return num(trunc(px(mouse_in(d), mouse_x, mouse_y)) / 20.0); }, DisplayObject_get_mouseY => { return num(trunc(py(mouse_in(d), mouse_x, mouse_y)) / 20.0); },
        DisplayObject_get_loaderInfo => { let r = root_do(d); if r < 0 { return nul(); } let q = if r == 0 { root_clip(main_movie) } else { r }; return if q >= 0 && d2[q].li >= 0 && (r != 0 || d == 0 || true) { otag(d2[q].li) } else { nul() }; },
        DisplayObject_get_filters => { return get_filters2(d); }, DisplayObject_set_filters => { set_filters2(d, R[b]); },
        DisplayObject_get_transform => { R.push(otag(o)); return make1(lib_type("flash.geom", "Transform"), 1); },
        DisplayObject_set_transform => { if null_arg(R[b], "transform") { return un(); } let s = ob_do(slot_named(R[b].i, "displayObject")); if s >= 0 { dos[d].mat = dos[s].mat; dos[d].cached = false; dos[d].cx = dos[s].cx; moved2(d); } },
        DisplayObject_get_scrollRect => { return if dos[d].has_scroll { rect2(dos[d].scroll) } else { nul() }; },
        DisplayObject_set_scrollRect => { let r = R[b]; dos[d].has_scroll = r.t == OBJ; if r.t == OBJ { let x = fld(r.i, "x"); let y = fld(r.i, "y"); dos[d].scroll = Rect { round_even(fin(x)) * 20.0, round_even(fin(y)) * 20.0, round_even(fin(x + fld(r.i, "width"))) * 20.0, round_even(fin(y + fld(r.i, "height"))) * 20.0 }; } },
        DisplayObject_get_mask => { return if dos[d].mask >= 0 { do_v(dos[d].mask) } else { nul() }; },
        DisplayObject_set_mask => { let q = ob_do(R[b]); if dos[d].mask >= 0 { dos[dos[d].mask].maskee = -1; dos[d].mask = -1; } dos[d].clip_depth = 0; if q >= 0 { if dos[q].maskee >= 0 { dos[dos[q].maskee].mask = -1; } dos[q].clip_depth = 0; dos[q].maskee = d as! i32; dos[d].mask = q as! i32; } },
        DisplayObject_get_opaqueBackground => { return if dos[d].opaque >= 0 { uval(dos[d].opaque & 0xFFFFFF) } else { nul() }; },
        DisplayObject_set_opaqueBackground => { let v = R[b]; dos[d].opaque = if v.t <= NUL { -1 } else { to_i2(v) & 0xFFFFFF | 0xFF000000 }; },
        DisplayObject_get_cacheAsBitmap => { return boo(dos[d].cab || dos[d].filters >= 0); }, DisplayObject_set_cacheAsBitmap => { dos[d].cab = ab(b, 0); },
        DisplayObject_hitTestPoint => {
            var x = twp(an(b, 0)); var y = twp(an(b, 1));
            let r = root_do(d);
            if r > 0 && r == root_clip(main_movie) { let m = to_stage(r); let nx = px(m, x, y); y = py(m, x, y); x = nx; }
            if ab(b, 2) { return boo(on_stage(d) && hit_shape(d, x, y, false)); }
            return boo(hit_bounds(d, x, y));
        },
        DisplayObject_hitTestObject => { if null_arg(R[b], "obj") { return un(); } let q = ob_do(R[b]); let r = bounds_in(d, to_stage(d)); let s = bounds_in(q, to_stage(q)); return boo(valid(r) && valid(s) && r.x0 <= s.x1 && r.x1 >= s.x0 && r.y0 <= s.y1 && r.y1 >= s.y0); },
        DisplayObject_localToGlobal, DisplayObject_globalToLocal => {
            if null_arg(R[b], "point") { return un(); }
            let to = match nat_disp[k] { DisplayObject_localToGlobal => true, _ => false };
            let m = if to { to_stage(d) } else { mouse_in(d) };
            let x = twp(fld(R[b].i, "x")); let y = twp(fld(R[b].i, "y"));
            return point2(round_even(px(m, x, y)) / 20.0, round_even(py(m, x, y)) / 20.0);
        },
        DisplayObject_getBounds, DisplayObject_getRect => { let t = ob_do(R[b]); return rect2(space_bounds(d, if t >= 0 { t } else { d })); },
        _ => {},
    }
    un()
}
fn kid_arg(v: V) -> i64 { if v.t != OBJ { err(ER_TYPE, 2007, "child", "", ""); return -1; } ob_do(v) }
fn can_add(p: i64, c: i64, i: i64) -> bool {
    if c == 0 { err0(ER_ARG, 3783); return false; }
    if c == p { err0(ER_ARG, 2024); return false; }
    var q = p;
    while q >= 0 { if q == c { err0(ER_ARG, 2150); return false; } q = dos[q].parent; }
    if i < 0 || i > child_count(p) { err0(ER_RANGE, 2006); return false; }
    true
}
recursive fn take_off(c: i64) {
    if d2[c].removing { err0(ER_ILLEGAL, 2094); return; }
    if dos[c].parent < 0 { return; }
    d2[c].script = true;
    d2[c].removing = true;
    remove2(c);
    d2[c].removing = false;
}
fn swap_kids(p: i64, a: i64, b: i64) {
    d2[a].script = true; d2[b].script = true;
    if a == b { return; }
    let ia = index_of(a); let ib = index_of(b);
    let x = if ia < ib { a } else { b }; let y = if ia < ib { b } else { a };
    let ynext = dos[y].next as i64;
    let xnext = dos[x].next as i64;
    unlink(x); unlink(y);
    if xnext == y { link_before(p, x, ynext); link_before(p, y, x); }
    else { link_before(p, y, xnext); link_before(p, x, ynext); }
}
recursive fn stop_all(d: i64) { if dos[d].kind == C_SPRITE && d > 0 { stop2(d); } let l0 = il.len; push_kids(d); let l1 = il.len; for k in l0..l1 { stop_all(il[k]); } il_drop(l0); }
recursive fn under_point(d: i64, x: f64, y: f64, r: i64) {
    var c = dos[d].first;
    while c >= 0 {
        if dos[c].visible && dos[c].maskee < 0 {
            if dos[c].first >= 0 || dos[c].kind == C_SPRITE { let own = dos[c].draw >= 0 && hit_own(c, x, y); if own { arr_push(r, do_v(c)); } under_point(c, x, y, r); }
            else if hit_shape(c, x, y, false) { arr_push(r, do_v(c)); }
        }
        c = dos[c].next;
    }
}
recursive fn cont_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let d = obs[o].a as i64;
    if d < 0 { return un(); }
    let z = nat_disp[k];
    match z {
        DisplayObjectContainer_get_numChildren => { return ival(child_count(d)); }, DisplayObjectContainer_get_mouseChildren => { return boo(d2[d].mouse_kids); }, DisplayObjectContainer_set_mouseChildren => { d2[d].mouse_kids = ab(b, 0); },
        DisplayObjectContainer_get_tabChildren => { return boo(d2[d].tab_kids); }, DisplayObjectContainer_set_tabChildren => { d2[d].tab_kids = ab(b, 0); },
        DisplayObjectContainer_addChild, DisplayObjectContainer_addChildAt => {
            let c = kid_arg(R[b]);
            if c < 0 { return nul(); }
            var i = match z { DisplayObjectContainer_addChild => child_count(d), _ => ai(b, 1) };
            if !can_add(d, c, i) { return un(); }
            if d2[d].loader >= 0 { return err0(ER_ILLEGAL, 2069); }
            d2[c].script = true;
            if dos[c].parent == d { i = min(i, child_count(d)); }
            insert_child(d, c, i);
            return R[b];
        },
        DisplayObjectContainer_contains => { let c = kid_arg(R[b]); var q = c; while q >= 0 { if q == d { return boo(true); } q = dos[q].parent; } return boo(false); },
        DisplayObjectContainer_getChildAt => { let c = child_no(d, ai(b, 0)); if c < 0 { return err0(ER_RANGE, 2006); } return do_v(c); },
        DisplayObjectContainer_getChildByName => { let nm = atom(as_(b, 0)); var c = dos[d].first; while c >= 0 { if dos[c].name == nm { return do_v(c); } c = dos[c].next; } return nul(); },
        DisplayObjectContainer_getChildIndex => { let c = kid_arg(R[b]); if thrown { return un(); } if c < 0 || dos[c].parent != d { return err0(ER_ARG, 2025); } return ival(index_of(c)); },
        DisplayObjectContainer_removeChild => { let c = kid_arg(R[b]); if thrown { return un(); } if c < 0 || dos[c].parent != d { return err0(ER_ARG, 2025); } take_off(c); return R[b]; },
        DisplayObjectContainer_removeChildAt => { let c = child_no(d, ai(b, 0)); if c < 0 { return err0(ER_RANGE, 2006); } take_off(c); return do_v(c); },
        DisplayObjectContainer_removeChildren => {
            let i0 = ai(b, 0); let i1 = ai(b, 1); let c = child_count(d); let all_ = i1 == 2147483647;
            if (i0 >= c || i0 < 0) && !all_ || (i1 >= c || i1 < 0) && !all_ || i0 > i1 { return err0(ER_RANGE, 2006); }
            let l0 = il.len;
            var i = 0; var q = dos[d].first;
            while q >= 0 { if i >= i0 && i <= i1 { il.push(q); } i++; q = dos[q].next; }
            let l1 = il.len;
            for z2 in l0..l1 { take_off(il[z2]); if thrown { break; } }
            il_drop(l0);
        },
        DisplayObjectContainer_setChildIndex => { let c = kid_arg(R[b]); if thrown { return un(); } if c < 0 || dos[c].parent != d { return err0(ER_ARG, 2025); } let i = ai(b, 1); if i < 0 || i >= child_count(d) { return err0(ER_RANGE, 2006); } d2[c].script = true; insert_child(d, c, i); },
        DisplayObjectContainer_swapChildren => { let x = kid_arg(R[b]); if thrown { return un(); } let y = kid_arg(R[b + 1]); if thrown { return un(); } if dos[x].parent != d || dos[y].parent != d { return err0(ER_ARG, 2025); } swap_kids(d, x, y); },
        DisplayObjectContainer_swapChildrenAt => { let x = child_no(d, ai(b, 0)); let y = child_no(d, ai(b, 1)); if x < 0 || y < 0 { return err0(ER_RANGE, 2006); } swap_kids(d, x, y); },
        DisplayObjectContainer_stopAllMovieClips => { stop_all(d); },
        DisplayObjectContainer_getObjectsUnderPoint => { if null_arg(R[b], "point") { return un(); } let r = new_arr(); under_point(d, twp(fld(R[b].i, "x")), twp(fld(R[b].i, "y")), r); return otag(r); },
        DisplayObjectContainer_areInaccessibleObjectsUnderPoint => { return boo(false); },
        InteractiveObject_get_mouseEnabled => { return boo(d2[d].mouse_on); }, InteractiveObject_set_mouseEnabled => { d2[d].mouse_on = ab(b, 0); }, InteractiveObject_get_doubleClickEnabled => { return boo(d2[d].dbl); }, InteractiveObject_set_doubleClickEnabled => { d2[d].dbl = ab(b, 0); },
        InteractiveObject_get_contextMenu => { return d2[d].menu; }, InteractiveObject_set_contextMenu => { d2[d].menu = R[b]; },
        InteractiveObject_get_tabEnabled => { return boo(if d2[d].tab_on >= 0 { d2[d].tab_on == 1 } else { d2[d].btn || dos[d].kind == C_BUTTON || dos[d].kind == C_EDIT && dos[d].edit >= 0 && !edits[dos[d].edit].readonly }); }, InteractiveObject_set_tabEnabled => { d2[d].tab_on = if ab(b, 0) { 1 } else { 0 }; },
        InteractiveObject_get_tabIndex => { return ival(d2[d].tab_index); }, InteractiveObject_set_tabIndex => { if ai(b, 0) < -1 { return err(ER_RANGE, 2027, "tabIndex", txt(num_s(ai(b, 0) as f64)), ""); } d2[d].tab_index = ai(b, 0) as! i32; },
        InteractiveObject_get_focusRect => { return if dos[d].focus_rect < 0 { nul() } else { boo(dos[d].focus_rect == 1) }; }, InteractiveObject_set_focusRect => { let v = R[b]; dos[d].focus_rect = if v.t <= NUL { -1 } else if to_b2(v) { 1 } else { 0 }; },
        _ => {},
    }
    un()
}
recursive fn clip2_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let d = obs[o].a as i64;
    if d < 0 { return un(); }
    let z = nat_disp[k];
    match z {
        Sprite_constructChildren => { d2[d].constructing = true; let l0 = il.len; push_kids(d); let l1 = il.len; for i in l0..l1 { construct2_(il[i]); } il_drop(l0); d2[d].constructing = false; },
        Sprite_get_graphics, Shape_get_graphics => { return graphics_ob(d); },
        Sprite_get_dropTarget => { return if dos[d].drop >= 0 { do_v(dos[d].drop) } else { nul() }; },
        Sprite_get_buttonMode => { return boo(d2[d].btn); }, Sprite_set_buttonMode => { d2[d].btn = ab(b, 0); }, Sprite_get_useHandCursor => { return boo(d2[d].hand); }, Sprite_set_useHandCursor => { d2[d].hand = ab(b, 0); },
        Sprite_startDrag => { let r = R[b + 1]; var q = norect(); if r.t == OBJ { q = Rect { twp(fld(r.i, "x")), twp(fld(r.i, "y")), twp(fld(r.i, "x") + fld(r.i, "width")), twp(fld(r.i, "y") + fld(r.i, "height")) }; } start_drag(d, ab(b, 0), q); },
        Sprite_stopDrag => { drag = -1; }, Sprite_get_hitArea => { return if d2[d].hitarea >= 0 { do_v(d2[d].hitarea) } else { nul() }; }, Sprite_set_hitArea => { d2[d].hitarea = ob_do(R[b]) as! i32; },
        Sprite_get_soundTransform, SimpleButton_get_soundTransform => { return sound_tr_of(d); }, Sprite_set_soundTransform, SimpleButton_set_soundTransform => { set_sound_tr(d, R[b]); },
        MovieClip_get_currentFrame => { let s = scene_at(d, dos[d].frame); return ival(max(0, if s >= 0 { dos[d].frame + 1 - scenes[s].start } else { dos[d].frame })); },
        MovieClip_get_currentFrameLabel => { return label_text(d, true); }, MovieClip_get_currentLabel => { return label_text(d, false); },
        MovieClip_get_currentLabels => { let s = scene_at(d, dos[d].frame); return if s >= 0 { label_array(d, scenes[s].start, scenes[s].start + scenes[s].len) } else { label_array(d, 1, real_frames(d) + 1) }; },
        MovieClip_get_currentScene => { return scene_ob(d, scene_at(d, dos[d].frame)); },
        MovieClip_get_scenes => { let r = new_arr(); if d2[d].root { for i in scenes.len { if scenes[i].movie == dos[d].movie { let v = scene_ob(d, i); arr_push(r, v); } } } if arr_len(r) == 0 { let v = scene_ob(d, -1); arr_push(r, v); } return otag(r); },
        MovieClip_get_enabled, SimpleButton_get_enabled => { return boo(d2[d].enabled); }, MovieClip_set_enabled, SimpleButton_set_enabled => { d2[d].enabled = ab(b, 0); },
        MovieClip_get_framesLoaded, MovieClip_get_totalFrames => { return ival(real_frames(d)); }, MovieClip_get_isPlaying => { return boo(d2[d].prog && dos[d].playing); },
        MovieClip_addFrameScript => {
            if n == 0 || n % 2 != 0 { let s = num_s(n as f64); return err(ER_ARG, 2001, "2", txt(s), ""); }
            var i = 0;
            while i + 1 < n {
                let f = (to_i2(R[b + i]) & 0xFFFF) + 1; let v = R[b + i + 1];
                var j = d2[d].scripts; var prev = -1;
                while j >= 0 { if fscripts[j].frame == f { break; } prev = j; j = fscripts[j].next; }
                if j >= 0 { fscripts[j].f = if v.t == OBJ { v.i } else { -1 }; }
                else if v.t == OBJ { fscripts.push(Fs { f as! i32, v.i, d2[d].scripts }); d2[d].scripts = (fscripts.len - 1) as! i32; }
                if f == dos[d].frame && v.t == OBJ { if phase == FP_SCRIPTS { cleanup.push(d as! i32); } else { d2[d].last_q = -1; d2[d].pending = true; } }
                i += 2;
            }
        },
        MovieClip_gotoAndPlay => { if real_frames(d) > 1 { d2[d].prog = true; } goto_value2(d, R[b], aa(b, n, 1), true); }, MovieClip_gotoAndStop => { goto_value2(d, R[b], aa(b, n, 1), false); },
        MovieClip_stop => { stop2(d); }, MovieClip_play => { if real_frames(d) > 1 { d2[d].prog = true; dos[d].playing = true; } },
        MovieClip_prevFrame => { if dos[d].frame > 1 { goto2(d, dos[d].frame - 1, false); } else { stop2(d); } }, MovieClip_nextFrame => { if dos[d].frame < real_frames(d) { goto2(d, dos[d].frame + 1, false); } else { stop2(d); } },
        MovieClip_prevScene => { let s = scene_at(d, dos[d].frame); if s > 0 && scenes[s - 1].movie == dos[d].movie { goto2(d, scenes[s - 1].start, true); } },
        MovieClip_nextScene => { let s = scene_at(d, dos[d].frame); if s >= 0 && s + 1 < scenes.len && scenes[s + 1].movie == dos[d].movie { goto2(d, scenes[s + 1].start, true); } },
        Bitmap_init => { let v = R[b]; if v.t == OBJ { set_picture(d, v); } else if d2[d].bd < 0 { dos[d].bmp = -1; } d2[d].smooth = ab(b, 2); let s = txt(as_(b, 1)); let q = snap_no(s); if q < 0 { return err(ER_ARG, 2008, "pixelSnapping", "", ""); } d2[d].snap = q as! u8; },
        Bitmap_get_bitmapData => { return if d2[d].bd >= 0 { otag(d2[d].bd) } else { nul() }; }, Bitmap_set_bitmapData => { set_picture(d, R[b]); },
        Bitmap_get_pixelSnapping => { return sval(["auto", "always", "never"][d2[d].snap]); }, Bitmap_set_pixelSnapping => { if null_arg(R[b], "pixelSnapping") { return un(); } let q = snap_no(txt(as_(b, 0))); if q < 0 { return err(ER_ARG, 2008, "pixelSnapping", "", ""); } d2[d].snap = q as! u8; },
        Bitmap_get_smoothing => { return boo(d2[d].smooth); }, Bitmap_set_smoothing => { d2[d].smooth = ab(b, 0); },
        SimpleButton_init => { dos[d].state = max(1, dos[d].state) as! u8; for i in 4 { let c = ob_do(R[b + i]); if c >= 0 { button_set(d, [1, 2, 4, 8][i], c); } } d2[d].inited = true; },
        SimpleButton_get_upState => { return if d2[d].up >= 0 { do_v(d2[d].up) } else { nul() }; }, SimpleButton_get_overState => { return if d2[d].over >= 0 { do_v(d2[d].over) } else { nul() }; }, SimpleButton_get_downState => { return if d2[d].down >= 0 { do_v(d2[d].down) } else { nul() }; }, SimpleButton_get_hitTestState => { return if d2[d].hit >= 0 { do_v(d2[d].hit) } else { nul() }; },
        SimpleButton_set_upState => { button_set(d, 1, ob_do(R[b])); }, SimpleButton_set_overState => { button_set(d, 2, ob_do(R[b])); }, SimpleButton_set_downState => { button_set(d, 4, ob_do(R[b])); }, SimpleButton_set_hitTestState => { button_set(d, 8, ob_do(R[b])); },
        SimpleButton_get_trackAsMenu => { return boo(d2[d].tab_kids && false || dos[d].lockroot); }, SimpleButton_set_trackAsMenu => { dos[d].lockroot = ab(b, 0); }, SimpleButton_get_useHandCursor => { return boo(d2[d].hand); }, SimpleButton_set_useHandCursor => { d2[d].hand = ab(b, 0); },
        StaticText_get_text => { return st(static_text(d)); },
        Video_init => { let w = max(0, ai(b, 0)); let h = max(0, ai(b, 1)); if dos[d].ch < 0 { d2[d].grid = Rect { 0.0, 0.0, w * 20.0, h * 20.0 }; } },
        _ => {},
    }
    un()
}
fn snap_no(s: const u8[:]) -> i64 { if s == "auto" { 0 } else if s == "always" { 1 } else if s == "never" { 2 } else { -1 } }
fn set_picture(d: i64, v: V) { d2[d].bd = if v.t == OBJ { v.i } else { -1 }; dos[d].bmp = if v.t == OBJ { obs[v.i].a } else { -1 }; }
fn static_text(d: i64) -> i32 {
    if dos[d].ch < 0 { return a_empty; }
    let ch = chars[dos[d].ch];
    var o: u8[>..] = [];
    var r = rd(ch.off, ch.end);
    rectr(r); matr(r);
    let gb = u8r(r); let ab_ = u8r(r);
    var font = -1;
    loop {
        r.bit = 0;
        let f = u8r(r);
        if f == 0 || r.p > ch.end { break; }
        if f & 8 != 0 { let q = char_of(ch.movie, u16r(r)); font = if q >= 0 && chars[q].kind == C_FONT { chars[q].a } else { -1 }; }
        if f & 4 != 0 { r.p += if ch.tag == 33 { 4 } else { 3 }; }
        if f & 1 != 0 { r.p += 2; } if f & 2 != 0 { r.p += 2; } if f & 8 != 0 { r.p += 2; }
        for i in u8r(r) { let g = ub(r, gb); sb(r, ab_); if font >= 0 && g < fonts[font].n { push_utf8(o, glyphs[fonts[font].glyph + g].code); } }
    }
    mk(o)
}
recursive fn trans2_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let d = ob_do(slot_named(o, "displayObject"));
    if d < 0 { return un(); }
    match nat_disp[k] {
        Transform_get_matrix => { if d2[d].m3 >= 0 { return nul(); } return matrix2(dos[d].mat); },
        Transform_set_matrix => { let v = R[b]; if v.t != OBJ { d2[d].m3 = 1; return un(); } dos[d].mat = ob_matrix(v); dos[d].cached = false; d2[d].m3 = -1; moved2(d); },
        Transform_get_colorTransform => { return cx2(dos[d].cx); },
        Transform_set_colorTransform => { if null_arg(R[b], "colorTransform") { return un(); } dos[d].cx = ob_cx(R[b]); moved2(d); },
        Transform_get_concatenatedMatrix => { if on_stage(d) && d != 0 { return matrix2(to_stage(d)); } var m = dos[d].mat; let s = if quality == 0 { 20.0 } else if quality == 1 { 10.0 } else { 5.0 }; m.a *= s; m.d *= s; return matrix2(m); },
        Transform_get_pixelBounds => { let r = bounds_in(d, to_stage(d)); return rect2(if valid(r) { Rect { floor(r.x0 / 20.0) * 20.0, floor(r.y0 / 20.0) * 20.0, ceil(r.x1 / 20.0) * 20.0, ceil(r.y1 / 20.0) * 20.0 } } else { r }); },
        Transform_get_matrix3D => { if d2[d].m3 < 0 { return nul(); } let k2 = kept(d, "matrix3D"); if k2.t == OBJ { return k2; } return make1(lib_type("flash.geom", "Matrix3D"), 0); },
        Transform_set_matrix3D => { let v = R[b]; if v.t == OBJ { d2[d].m3 = 1; set_kept(d, "matrix3D", v.i); } else { d2[d].m3 = -1; set_kept(d, "matrix3D", -1); } },
        Transform_get_perspectiveProjection => { let k2 = kept(d, "projection"); if k2.t == OBJ { return k2; } if d2[d].root || d == 0 { let p = make1(lib_type("flash.geom", "PerspectiveProjection"), 0); if p.t == OBJ { set_slot_named(p.i, "displayObject", do_v(d)); if d > 0 { let c = point2(stage_w / 40.0, stage_h / 40.0); set_slot_named(p.i, "center", c); } set_kept(d, "projection", p.i); } return p; } return nul(); },
        Transform_set_perspectiveProjection => { let v = R[b]; set_kept(d, "projection", if v.t == OBJ { v.i as i64 } else { -1 }); },
        _ => {},
    }
    nul()
}
recursive fn event_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    match nat_disp[k] {
        Event_init => { obs[o].a = atom(as_str(R[b])); obs[o].d = (if ab(b, 1) { EF_BUB } else { 0 }) | (if ab(b, 2) { EF_CAN } else { 0 }) | PH_AT << 8; obs[o].b = -1; obs[o].c = -1; },
        Event_get_type => { return if obs[o].a >= 0 { st(obs[o].a) } else { nul() }; }, Event_get_bubbles => { return boo(obs[o].d > 0 && obs[o].d & EF_BUB != 0); }, Event_get_cancelable => { return boo(obs[o].d > 0 && obs[o].d & EF_CAN != 0); },
        Event_get_target => { return if obs[o].b >= 0 { otag(obs[o].b) } else { nul() }; }, Event_get_currentTarget => { return if obs[o].c >= 0 { otag(obs[o].c) } else { nul() }; }, Event_get_eventPhase => { return ival(max(0, obs[o].d >> 8)); },
        Event_isDefaultPrevented => { return boo(obs[o].d > 0 && obs[o].d & EF_PREV != 0); }, Event_preventDefault => { if obs[o].d & EF_CAN != 0 { obs[o].d |= EF_PREV; } }, Event_stopPropagation => { obs[o].d |= EF_STOP; }, Event_stopImmediatePropagation => { obs[o].d |= EF_STOP | EF_STOPNOW; },
        EventDispatcher_addEventListener => { if R[b + 1].t != OBJ { return err(ER_TYPE, 2007, "listener", "", ""); } listen(o, atom(as_str(R[b])), R[b + 1].i, ab(b, 2), ai(b, 3)); },
        EventDispatcher_removeEventListener => { if R[b + 1].t != OBJ { return err(ER_TYPE, 2007, "listener", "", ""); } unlisten(o, atom(as_str(R[b])), R[b + 1].i, ab(b, 2)); },
        EventDispatcher_hasEventListener => { return boo(has_listener(o, atom(as_str(R[b])))); },
        EventDispatcher_willTrigger => {
            let nm = atom(as_str(R[b]));
            if has_listener(o, nm) { return boo(true); }
            var d = ob_do(otag(target_of(o)));
            while d >= 0 { if d2[d].o >= 0 && has_listener(d2[d].o, nm) { return boo(true); } d = dos[d].parent; }
            return boo(false);
        },
        EventDispatcher_dispatchEventFunction => { let e = R[b]; if e.t != OBJ { return err(ER_TYPE, 2007, "event", "", ""); } if obs[e.i].d < 0 { obs[e.i].d = PH_AT << 8; } dispatch2(o, e.i); return boo(obs[e.i].d & EF_PREV == 0); },
        MouseEvent_get_stageX, MouseEvent_get_stageY => {
            let lx = fld(o, "_localX"); let ly = fld(o, "_localY");
            let y = match nat_disp[k] { MouseEvent_get_stageY => true, _ => false };
            if is_nan(lx) || is_nan(ly) { return num(NAN); }
            let d = if obs[o].b >= 0 { ob_do(otag(obs[o].b)) } else { -1 };
            if d < 0 { return num(if y { ly } else { lx }); }
            let m = to_stage(d);
            return num(round_even(if y { py(m, lx * 20.0, ly * 20.0) } else { px(m, lx * 20.0, ly * 20.0) }) / 20.0);
        },
        GestureEvent_get_stageX, GestureEvent_get_stageY, PressAndTapGestureEvent_get_tapStageX, PressAndTapGestureEvent_get_tapStageY => { return num(NAN); },
        _ => {},
    }
    un()
}
recursive fn native_disp(k: i64, this: V, b: i64, n: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    if o < 0 { return un(); }
    match obs[o].kind {
        O_GRAPHICS => { return graphics_fn(k, o, b, n); }, O_TRANSFORM => { return trans2_fn(k, o, b, n); }, _ => {},
    }
    let z = nat_disp[k];
    match z {
        DisplayObject_get_alpha, DisplayObject_set_alpha => { return disp_fn(k, o, b, n); },
        _ => {},
    }
    if k < 27 { return event_fn(k, o, b, n); }
    if k < disp_end { return disp_fn(k, o, b, n); }
    if k < cont_end { return cont_fn(k, o, b, n); }
    clip2_fn(k, o, b, n)
}
var disp_end = 0; var cont_end = 0;
fn disp_ranges() { for q, i in nat_disp { match q { DisplayObjectContainer_get_numChildren => { disp_end = i; }, Shape_get_graphics => { cont_end = i; }, _ => {} } } }
// A child of a clip that its class does not declare.
fn disp_child(o: i64, name: i64) -> V { hole() }
