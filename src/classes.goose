// The classes tied to the player: MovieClip, TextField, Sound, Key, Stage,
// XML, LoadVars, SharedObject, flash.geom, BitmapData, filters.
import std;
import math;
import os;
import path;
import swf;
import image;
import raster;
import strings;
import vm;
import display;
import draw;
import edit;
import natives;
import sound;
import loader;

fn package(root: i64, name: const u8[:]) -> i64 {
    let h = raw(root, at(name));
    if h.t == OBJ { return h.i; }
    let o = new_proto();
    def(root, at(name), ob(o), F_HIDE);
    o
}
fn init_classes() {
    let g = global_obj;
    let mc = new_proto();
    let cmc = class_at(g, "MovieClip", CL_CLIP, PR_CLIP, mc);
    methods(mc, CL_CLIP, 0, "attachMovie createEmptyMovieClip createTextField duplicateMovieClip removeMovieClip swapDepths getDepth getNextHighestDepth getInstanceAtDepth gotoAndPlay gotoAndStop play stop nextFrame prevFrame beginFill beginGradientFill beginBitmapFill endFill lineStyle moveTo lineTo curveTo clear getBounds getRect hitTest globalToLocal localToGlobal startDrag stopDrag setMask attachBitmap attachAudio getURL loadMovie unloadMovie loadVariables getBytesLoaded getBytesTotal getSWFVersion lineGradientStyle getTextSnapshot");
    def(mc, at("useHandCursor"), boo(true), F_HIDE); def(mc, at("enabled"), boo(true), F_HIDE);
    let bt = new_proto();
    class_at(g, "Button", CL_BUTTON, PR_BUTTON, bt);
    methods(bt, CL_BUTTON, 0, "getDepth");
    def(bt, at("useHandCursor"), boo(true), F_HIDE); def(bt, at("enabled"), boo(true), F_HIDE);
    let tf = new_proto();
    let ctf = class_at(g, "TextField", CL_TEXT, PR_TEXT, tf);
    methods(tf, CL_TEXT, 0, "getDepth getNewTextFormat setNewTextFormat getTextFormat setTextFormat removeTextField replaceSel replaceText");
    methods(ctf, CL_TEXT, 8, "getFontList");
    let fm = new_proto();
    class_at(g, "TextFormat", CL_FORMAT, PR_FORMAT, fm);
    methods(fm, CL_FORMAT, 100, "getTextExtent");
    accessors(fm, CL_FORMAT, 0, "font size color bold italic underline url target align leftMargin rightMargin indent leading blockIndent tabStops bullet letterSpacing kerning");
    let vd = new_proto();
    class_at(g, "Video", CL_MISC, PR_VIDEO, vd);
    methods(vd, CL_MISC, 0, "attachVideo clear");
    let cl = new_proto();
    class_at(g, "Color", CL_COLOR, -1, cl);
    methods(cl, CL_COLOR, 0, "getRGB getTransform setRGB setTransform");
    let sn = new_proto();
    class_at(g, "Sound", CL_SOUND, -1, sn);
    methods(sn, CL_SOUND, 0, "attachSound getBytesLoaded getBytesTotal getPan getTransform getVolume loadSound setPan setTransform setVolume start stop");
    accessors(sn, CL_SOUND, 20, "duration position");
    methods(sn, CL_SOUND, 24, "getDuration getPosition setDuration setPosition");
    let ky = new_proto();
    def(g, at("Key"), ob(ky), F_HIDE);
    methods(ky, CL_KEY, 0, "getAscii getCode isDown isToggled isAccessible");
    consts(ky, "ALT=18 BACKSPACE=8 CAPSLOCK=20 CONTROL=17 DELETEKEY=46 DOWN=40 END=35 ENTER=13 ESCAPE=27 HOME=36 INSERT=45 LEFT=37 PGDN=34 PGUP=33 RIGHT=39 SHIFT=16 SPACE=32 TAB=9 UP=38");
    make_caster(ky, false);
    key_obj = ky;
    let ms = new_proto();
    def(g, at("Mouse"), ob(ms), F_HIDE);
    methods(ms, CL_MOUSE, 0, "show hide");
    make_caster(ms, false);
    mouse_obj = ms;
    let sg = new_proto();
    def(g, at("Stage"), ob(sg), F_HIDE);
    accessors(sg, CL_STAGE, 0, "align height scaleMode showMenu width displayState");
    make_caster(sg, false);
    stage_obj = sg;
    let sl = new_proto();
    def(g, at("Selection"), ob(sl), F_HIDE);
    methods(sl, CL_SEL, 0, "getBeginIndex getEndIndex getCaretIndex getFocus setFocus setSelection");
    make_caster(sl, false);
    sel_obj = sl;
    let ab = new_proto();
    let cab = class_at(g, "AsBroadcaster", CL_CAST, -1, ab);
    methods(cab, CL_CAST, 0, "initialize addListener removeListener broadcastMessage");
    init_system(g);
    // XML
    let xn = new_proto();
    class_at(g, "XMLNode", CL_XML, PR_NODE, xn);
    objs[raw(g, at("XMLNode")).i].b = CL_XML * 256 + 254;
    methods(xn, CL_XML, 0, "appendChild cloneNode getNamespaceForPrefix getPrefixForNamespace hasChildNodes insertBefore removeNode toString");
    accessors(xn, CL_XML, 20, "attributes childNodes firstChild lastChild localName namespaceURI nextSibling nodeName nodeType nodeValue parentNode prefix previousSibling");
    let xm = new_obj(K_PLAIN, ob(xn));
    class_at(g, "XML", CL_XML, PR_XML, xm);
    methods(xm, CL_XML, 8, "createElement createTextNode parseXML load send sendAndLoad getBytesLoaded getBytesTotal onLoad onData addRequestHeader");
    def(xm, at("ignoreWhite"), boo(false), F_HIDE); def(xm, at("contentType"), txtv("application/x-www-form-urlencoded"), F_HIDE);
    accessors(xm, CL_XML, 60, "docTypeDecl xmlDecl");
    let lv = new_proto();
    class_at(g, "LoadVars", CL_VARS, -1, lv);
    methods(lv, CL_VARS, 0, "load send sendAndLoad decode getBytesLoaded getBytesTotal toString onLoad onData addRequestHeader");
    def(lv, at("contentType"), txtv("application/x-www-form-urlencoded"), F_HIDE);
    let so = new_proto();
    let cso = class_at(g, "SharedObject", CL_SO, PR_SO, so);
    methods(so, CL_SO, 0, "clear close connect flush getSize send setFps");
    methods(cso, CL_SO, 7, "getLocal getRemote getMaxSize deleteAll getDiskUsage");
    let ml = new_proto();
    let cml = class_at(g, "MovieClipLoader", CL_LOADER, -1, ml);
    methods(ml, CL_LOADER, 0, "loadClip unloadClip getProgress");
    make_caster(ml, true);
    // flash.*
    let fl = package(g, "flash");
    let geom = package(fl, "geom");
    let pt = new_proto();
    let cpt = class_at(geom, "Point", CL_POINT, PR_POINT, pt);
    methods(pt, CL_POINT, 0, "clone offset equals subtract add normalize toString");
    methods(cpt, CL_POINT, 7, "distance polar interpolate");
    accessors(pt, CL_POINT, 20, "length");
    let rc = new_proto();
    class_at(geom, "Rectangle", CL_RECT, PR_RECT, rc);
    methods(rc, CL_RECT, 0, "clone setEmpty isEmpty inflate inflatePoint offset offsetPoint contains containsPoint containsRectangle intersection intersects union equals toString");
    accessors(rc, CL_RECT, 20, "left right top bottom size topLeft bottomRight");
    let mx = new_proto();
    class_at(geom, "Matrix", CL_MATRIX, PR_MATRIX, mx);
    methods(mx, CL_MATRIX, 0, "concat invert identity createBox createGradientBox rotate translate scale transformPoint deltaTransformPoint clone toString");
    let ct = new_proto();
    class_at(geom, "ColorTransform", CL_CXFORM, PR_CXFORM, ct);
    methods(ct, CL_CXFORM, 0, "concat toString");
    accessors(ct, CL_CXFORM, 20, "redMultiplier greenMultiplier blueMultiplier alphaMultiplier redOffset greenOffset blueOffset alphaOffset rgb");
    reveal(pt, "clone offset equals subtract add normalize length toString");
    reveal(rc, "clone setEmpty isEmpty left right top bottom topLeft bottomRight size inflate inflatePoint offset offsetPoint contains containsPoint containsRectangle intersection intersects union equals toString");
    reveal(mx, "concat invert createBox createGradientBox clone identity rotate translate scale deltaTransformPoint transformPoint toString");
    reveal(ct, "alphaMultiplier redMultiplier greenMultiplier blueMultiplier alphaOffset redOffset greenOffset blueOffset rgb concat toString");
    let tr = new_proto();
    class_at(geom, "Transform", CL_TRANS, PR_TRANSFORM, tr);
    accessors(tr, CL_TRANS, 0, "matrix concatenatedMatrix colorTransform concatenatedColorTransform pixelBounds");
    let disp = package(fl, "display");
    let bd = new_proto();
    let cbd = class_at(disp, "BitmapData", CL_BITMAP, PR_BMPDATA, bd);
    methods(bd, CL_BITMAP, 0, "applyFilter clone colorTransform copyChannel copyPixels dispose draw fillRect floodFill generateFilterRect getColorBoundsRect getPixel getPixel32 hitTest merge noise paletteMap perlinNoise pixelDissolve scroll setPixel setPixel32 threshold compare");
    methods(cbd, CL_BITMAP, 24, "loadBitmap");
    accessors(bd, CL_BITMAP, 40, "width height rectangle transparent");
    reveal(bd, "width height rectangle transparent getPixel setPixel fillRect copyPixels applyFilter scroll threshold draw pixelDissolve getPixel32 setPixel32 floodFill getColorBoundsRect perlinNoise colorTransform hitTest paletteMap merge noise copyChannel clone dispose generateFilterRect compare");
    def(cbd, at("RED_CHANNEL"), int(1), 0); def(cbd, at("GREEN_CHANNEL"), int(2), 0); def(cbd, at("BLUE_CHANNEL"), int(4), 0); def(cbd, at("ALPHA_CHANNEL"), int(8), 0);
    let fi = package(fl, "filters");
    let bf = new_proto();
    let cbf = class_at(fi, "BitmapFilter", CL_MISC, PR_FILTER, bf);
    methods(bf, CL_FILTER, 0, "clone");
    var k = 0;
    each_split("DropShadowFilter BlurFilter GlowFilter BevelFilter ColorMatrixFilter", ' ') {
        let p = new_obj(K_PLAIN, ob(bf));
        let c = class_at(fi, it, CL_FILTER, PR_FILTER + 1 + k, p);
        objs[c].a = (CL_FILTER * 256 + 240 + k) as! i32; objs[c].b = (CL_FILTER * 256 + 240 + k) as! i32;
        accessors(p, CL_FILTER, 10 + k * 30, FILTER_PROPS[k]);
        k++;
    };
    let ext = package(fl, "external");
    let ei = new_native(CL_EXT * 256 + CTOR, -1);
    def(ext, at("ExternalInterface"), ob(ei), F_HIDE);
    methods(ei, CL_EXT, 0, "addCallback call");
    def(ei, at("available"), boo(false), F_HIDE);
    init_stubs(g);
    // What only newer movies can see.
    gate(mc, "createEmptyMovieClip beginFill beginGradientFill moveTo lineTo curveTo lineStyle endFill clear setMask getDepth", 128);
    gate(mc, "getNextHighestDepth getInstanceAtDepth", 1024);
    gate(mc, "attachBitmap getRect lineGradientStyle beginBitmapFill", 4096);
    gate(bt, "getDepth", 128); gate(tf, "getDepth", 128);
    gate(sn, "duration position loadSound getBytesLoaded getBytesTotal", 128);
    gate(so, "clear close connect flush getSize send setFps", 128);
    gate(protos[PR_OBJECT], "watch unwatch addProperty hasOwnProperty isPrototypeOf isPropertyEnumerable", 128);
    init_props();
}
fn gate(o: i64, names: const u8[:], flag: i64) { each_split(names, ' ') { let p = find_prop(o, at(it), true); if p >= 0 { props[p].flags |= flag as! i32; } }; }
// Classes that movies expect to find, though little or nothing stands behind them here.
fn init_stubs(g: i64) {
    let names = ["Camera", "Microphone", "ContextMenu", "ContextMenuItem", "LocalConnection", "NetConnection", "NetStream", "PrintJob", "TextSnapshot", "XMLSocket"];
    let fns = ["setMode setQuality setLoopback setMotionLevel", "setGain setRate setSilenceLevel setUseEchoSuppression", "hideBuiltInItems copy", "copy", "connect send close domain isPerUser",
               "connect close call addHeader", "play pause seek close setBufferTime", "start addPage send", "getCount getText findText setSelected getSelected getSelectedText setSelectColor", "connect send close"];
    for i in 10 {
        let p = new_proto();
        let c = class_at(g, names[i], CL_STUB, -1, p);
        objs[c].a = (CL_STUB * 256 + 240 + i) as! i32; objs[c].b = objs[c].a;
        methods(p, CL_STUB, i * 16, fns[i]);
        if i < 2 { methods(c, CL_STUB, 160, "get"); }
    }
    let ac = new_proto();
    def(g, at("Accessibility"), ob(ac), F_HIDE);
    methods(ac, CL_STUB, 161, "isActive sendEvent updateProperties");
}
fn stub_fn(k: i64, this: V, a: Ar) -> V {
    let o = me_of(this);
    match k {
        242 => {
            let b = new_proto();
            each_split("print forward_back rewind loop play quality zoom save", ' ') { def(b, at(it), boo(true), 0); };
            if o >= 0 { if arg(a, 0).t == OBJ { set(o, at("onSelect"), arg(a, 0)); } set(o, at("builtInItems"), ob(b)); set(o, at("customItems"), ob(new_array())); }
            this
        },
        243 => {
            if o >= 0 {
                set(o, at("caption"), if a.n > 0 { let s = ns(a, 0); st(s) } else { txtv("") }); set(o, at("onSelect"), arg(a, 1));
                set(o, at("separatorBefore"), boo(a.n > 2 && to_bool(arg(a, 2)))); set(o, at("enabled"), boo(a.n < 4 || to_bool(arg(a, 3)))); set(o, at("visible"), boo(a.n < 5 || to_bool(arg(a, 4))));
            }
            this
        },
        32 => { if o >= 0 { let b = getn(o, "builtInItems"); if b.t == OBJ { each_split("print forward_back rewind loop play quality zoom save", ' ') { set(b.i, at(it), boo(false)); }; } } un() },
        33, 48 => {
            // A copy with the same fields and class.
            if o < 0 { return un(); }
            let c = new_obj(K_PLAIN, objs[o].proto);
            let b = stk.len;
            let n = push_keys(o, false);
            for i in n { let nm = stk[b + n - 1 - i].i; let v = get(o, nm); set(c, nm, v); }
            stk.resize(b);
            ob(c)
        },
        64, 65 => boo(a.n > 0),
        67 => txtv("localhost"),
        68 => boo(false),
        80 => boo(nullish(arg(a, 0))),
        144, 112 => boo(false),
        128 => int(0), 129 => txtv(""),
        160 => nul(),
        161 => boo(false),
        _ => if k >= 240 { this } else { un() },
    }
}
const FILTER_PROPS = ["distance angle color alpha quality inner knockout blurX blurY strength hideObject", "blurX blurY quality", "color alpha quality inner knockout blurX blurY strength",
                      "distance angle highlightColor highlightAlpha shadowColor shadowAlpha quality strength knockout blurX blurY type", "matrix"];
var key_obj = -1; var mouse_obj = -1; var stage_obj = -1; var sel_obj = -1;

fn init_system(g: i64) {
    let sy = package(g, "System");
    methods(sy, CL_SYSTEM, 0, "setClipboard showSettings");
    def(sy, at("exactSettings"), boo(true), 0); def(sy, at("useCodepage"), boo(false), 0);
    let ca = package(sy, "capabilities");
    each_split("hasAudio hasMP3 hasStreamingAudio hasStreamingVideo hasEmbeddedVideo hasPrinting hasAccessibility hasAudioEncoder hasVideoEncoder", ' ') { def(ca, at(it), boo(true), 0); };
    def(ca, at("version"), txtv(VERSION), 0); def(ca, at("os"), txtv("Linux"), 0); def(ca, at("language"), txtv("en"), 0); def(ca, at("manufacturer"), txtv("Gander"), 0);
    def(ca, at("playerType"), txtv("StandAlone"), 0); def(ca, at("screenColor"), txtv("color"), 0); def(ca, at("screenDPI"), int(72), 0); def(ca, at("pixelAspectRatio"), int(1), 0);
    def(ca, at("screenResolutionX"), int(1920), 0); def(ca, at("screenResolutionY"), int(1080), 0); def(ca, at("isDebugger"), boo(false), 0);
    let se = package(sy, "security");
    methods(se, CL_SYSTEM, 2, "allowDomain allowInsecureDomain loadPolicyFile");
    def(se, at("sandboxType"), txtv("localTrusted"), 0);
}
let VERSION = "LNX 11,2,202,644";

fn make_caster(o: i64, own: bool) {
    methods(o, CL_CAST, 1, "addListener removeListener broadcastMessage");
    def(o, at("_listeners"), ob(new_array()), F_HIDE);
}
// Tells every listener of a broadcaster; b is only passed when n is 2.
fn broadcast(o: i64, name: const u8[:], x: V, y: V, n: i64) {
    let l = level_clip(0);
    if l < 0 { return; }
    let nm = at(name);
    let ls = raw(o, at("_listeners"));
    if ls.t != OBJ { return; }
    let k = alen(ls.i);
    let old = enter(l);
    script_start = clock() * 1000.0;
    halted = false;
    let c = new_array();
    for i in k { apush(c, aget(ls.i, i)); }
    for i in k {
        let v = aget(c, i);
        if v.t != OBJ { continue; }
        let b = stk.len;
        push(y); push(x);
        call_method(live(v.i), nm, Ar { stk.len - 1, n }, 0);
        if exc { let e = to_s(exv); exc = false; trace(e, false); }
        stk.resize(b);
    }
    finish_script(old);
}

recursive fn native(id: i64, this: V, a: Ar, ctor: bool, f: i64) -> V {
    if id < 0 { return un(); }
    let class = id >> 8;
    let k = id & 255;
    if class <= CL_DATE || class == CL_ERROR { return native_core(class, k, this, a, ctor, f); }
    match class {
        CL_CLIP => clip_fn(k, this, a),
        CL_BUTTON => { let d = obj_disp(me_of(this)); if k == 0 && d >= 0 { int(dos[d].depth - BIAS) } else { un() } },
        CL_TEXT => text_fn(k, this, a),
        CL_FORMAT => format_fn(k, this, a, ctor),
        CL_COLOR => color_fn(k, this, a),
        CL_SOUND => sound_fn(k, this, a, ctor),
        CL_KEY => match k {
            0 => int(last_ascii), 1 => int(last_key),
            2 => { let c = ni(a, 0); boo(c >= 0 && c < 256 && keys_down[c & 255]) },
            3 => boo(false),
            _ => un(),
        },
        CL_MOUSE => { let was = cursor_on; cursor_on = k == 0; int(if was { 0 } else { 1 }) },
        CL_STAGE => stage_fn(k, a),
        CL_SEL => sel_fn(k, a),
        CL_CAST => cast_fn(k, this, a),
        CL_XML => xml_fn(k, this, a, ctor),
        CL_VARS => vars_fn(k, this, a, ctor),
        CL_SO => so_fn(k, this, a),
        CL_STUB => stub_fn(k, this, a),
        CL_LOADER => loader_fn(k, this, a, ctor),
        CL_POINT => point_fn(k, this, a),
        CL_RECT => rect_fn(k, this, a),
        CL_MATRIX => matrix_fn(k, this, a),
        CL_CXFORM => cxform_fn(k, this, a, ctor),
        CL_TRANS => trans_fn(k, this, a),
        CL_BITMAP => bitmap_fn(k, this, a),
        CL_FILTER => filter_fn(k, this, a),
        CL_EXT => if k == 0 { boo(false) } else { nul() },
        CL_SYSTEM => { if k == 0 { let s = ns(a, 0); clip_text.clear(); clip_text.append(txt(s)); clip_dirty = true; } un() },
        _ => if k == CTOR { this } else { un() },
    }
}

// ---- MovieClip -------------------------------------------------------------------------------

fn rect_obj(b: Rect) -> V {
    let o = new_proto();
    let ok = valid(b);
    let z = if movies[main_movie].ver >= 8 || A.ver >= 8 { 6710886.4 } else { 6710886.35 };                        // what an empty clip reports
    def(o, at("xMin"), num(if ok { b.x0 / 20.0 } else { z }), 0); def(o, at("xMax"), num(if ok { b.x1 / 20.0 } else { z }), 0);
    def(o, at("yMin"), num(if ok { b.y0 / 20.0 } else { z }), 0); def(o, at("yMax"), num(if ok { b.y1 / 20.0 } else { z }), 0);
    ob(o)
}
fn rgb_alpha(c: V, al: V) -> u32 {
    let rgb = if nullish(c) { 0 } else { to_int(c) & 0xFFFFFF };
    let x = if al.t == UND { 100.0 } else { to_num(al) };
    let a8 = clamp((if is_nan(x) { 0.0 } else { x }) * 255.0 / 100.0 + 0.0, 0.0, 255.0) as i64;
    (a8 << 24 | rgb) as! u32
}
fn mat_of(v: V) -> Mat {                       // pixels to twips where the offset is concerned
    let o = deref(v);
    if o < 0 { return Mat {}; }
    let t = getn(o, "matrixType");
    if t.t == STR && txt(t.i) == "box" {
        let x = to_num(get(o, a_x)); let y = to_num(get(o, a_y)); let w = to_num(getn(o, "w")); let h = to_num(getn(o, "h")); let r = to_num(getn(o, "r"));
        let c = cos(r); let s = sin(r);
        return Mat { c * w / 1638.4, s * h / 1638.4, -s * w / 1638.4, c * h / 1638.4, (x + w * 0.5) * 20.0, (y + h * 0.5) * 20.0 };
    }
    fn part(o: i64, n: const u8[:]) -> f64 { let v = to_num(getn(o, n)); if is_finite(v) { v } else { 0.0 } }
    let m = Mat { part(o, "a"), part(o, "b"), part(o, "c"), part(o, "d"), part(o, "tx") * 20.0, part(o, "ty") * 20.0 };
    return m;
}
fn gradient_style(a: Ar) -> Fill, bool {
    let k = ns(a, 0);
    var f = solid(0);
    f.kind = if txt(k) == "linear" { 1 } else if txt(k) == "radial" { 2 } else { return f, false; };
    let cs_ = deref(arg(a, 1)); let as_ = deref(arg(a, 2)); let rs = deref(arg(a, 3));
    if cs_ < 0 || as_ < 0 || rs < 0 { return f, false; }
    let n = alen(cs_);
    if n != alen(as_) || n != alen(rs) { return f, false; }
    let g0 = stops.len;
    for i in min(n, 15) { let r = clamp(to_int(aget(rs, i)), 0, 255); let c = rgb_alpha(aget(cs_, i), aget(as_, i)); stops.push(Stop { r as! u8, c }); }
    f.grad = g0 as! i32;
    f.ngrad = (stops.len - g0) as! i32;
    let m = mat_of(arg(a, 4));
    f.mat = m;
    // Script matrices map the gradient square in pixels; the file's are in twips.
    if a.n > 5 { let s = ns(a, 5); f.spread = if txt(s) == "reflect" { 1 } else if txt(s) == "repeat" { 2 } else { 0 }; }
    if a.n > 6 { let s = ns(a, 6); f.linear_rgb = txt(s) == "linearRGB"; }
    if a.n > 7 && f.kind == 2 { f.focal = clamp(nn(a, 7), -1.0, 1.0) as f32; }
    return f, true;
}
fn tw(v: f64) -> f64 { if is_finite(v) { trunc(clamp(v, -1.0e7, 1.0e7) * 20.0) } else { 0.0 } }
let AVM_MAX = 2130706428;
fn clip_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { return un(); }
    let o = me_of(this);
    let d = obj_disp(o);
    if d < 0 || dos[d].kind != C_SPRITE { return un(); }
    match k {
        0 => {                                 // attachMovie(id, name, depth, init)
            if a.n < 3 { return un(); }
            let id = ns(a, 0); let name = ns(a, 1); let dp = ni(a, 2);
            let c = find_export(dos[d].movie, txt(id), true);
            if c < 0 || !(chars[c].kind == C_SPRITE || chars[c].kind == C_BUTTON || chars[c].kind == C_EDIT) { return un(); }
            let n = attach(d, c, name, dp + BIAS, deref(arg(a, 3)));
            if n >= 0 { ob(dos[n].obj) } else { un() }
        },
        1 => { if a.n < 2 { return un(); } let name = ns(a, 0); let dp = ni(a, 1); let n = attach(d, -1, name, dp + BIAS, -1); if n >= 0 { ob(dos[n].obj) } else { un() } },
        2 => {
            let name = ns(a, 0); let dp = ni(a, 1); let x = ni(a, 2) as f64; let y = ni(a, 3) as f64; let w = ni(a, 4) as f64; let h = ni(a, 5) as f64;
            let n = new_do(C_EDIT, -1, dos[d].movie);
            replace_at(d, n, dp + BIAS);
            dos[n].name = atom(name);
            dos[n].mat.tx = tw(x); dos[n].mat.ty = tw(y);
            finish_new(n, -1, true, false);
            edits[dos[n].edit].bounds = Rect { 0.0, 0.0, max(0.0, tw(w)), max(0.0, tw(h)) };
            if A.ver >= 8 { ob(dos[n].obj) } else { un() }
        },
        3 => { if a.n < 2 { return un(); } let name = ns(a, 0); let dp = ni(a, 1); let n = duplicate_clip(d, name, dp + BIAS, deref(arg(a, 2))); if n >= 0 { ob(dos[n].obj) } else { un() } },
        4 => { remove_by_script(d); if A.target >= 0 && dos[A.target].removed { A.target = if dos[A.base].removed { -1 } else { A.base }; } un() },
        5 => {
            if dos[d].parent <= 0 || dos[d].pending { return un(); }
            let v = arg(a, 0);
            if v.t == NUM { let n = to_i32(v.n); if n + BIAS >= 0 && n + BIAS <= AVM_MAX { swap_depth(d, n + BIAS); } return un(); }
            let q = find_target(v, d, true);
            if q >= 0 && dos[q].parent == dos[d].parent && q != d { swap_depth(d, dos[q].depth); }
            un()
        },
        6 => int(dos[d].depth - BIAS + (if dos[d].parent == 0 { BIAS - BIAS } else { 0 })),
        7 => { let c = dos[d].last; let m = if c >= 0 { dos[c].depth - BIAS + 1 } else { 0 }; int(max(0, m)) },
        8 => { if a.n == 0 { return un(); } let c = child_at(d, ni(a, 0) + BIAS); if c < 0 || dos[c].pending { un() } else if dos[c].obj >= 0 { ob(dos[c].obj) } else { ob(o) } },
        9, 10 => { if a.n > 0 { goto_value(d, arg(a, 0), k == 9, 0); } un() },
        11 => { play(d); un() }, 12 => { stop(d); un() }, 13 => { next_frame(d); un() }, 14 => { prev_frame(d); un() },
        15 => { let w = drawing_of(d); add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1); if a.n > 0 && arg(a, 0).t != UND { let c = rgb_alpha(arg(a, 0), arg(a, 1)); add_dc(w, DC_FILL, 0.0, 0.0, 0.0, 0.0, add_style(line_style(0.0, solid(c)))); } un() },
        16 => { let f, ok = gradient_style(a); if ok { let w = drawing_of(d); add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1); add_dc(w, DC_FILL, 0.0, 0.0, 0.0, 0.0, add_style(line_style(0.0, f))); } un() },
        17 => {
            let b = bmp_of(arg(a, 0));
            if b < 0 { return un(); }
            var f = solid(0);
            f.kind = F_BITMAP; f.bmp = b as! i32; f.is_bmpdata = true;
            f.mat = mul(mat_of(arg(a, 1)), Mat { a: 20.0, d: 20.0 });
            f.repeat = a.n < 3 || to_bool(arg(a, 2)); f.smooth = a.n > 3 && to_bool(arg(a, 3));
            let w = drawing_of(d);
            add_dc(w, DC_END, 0.0, 0.0, 0.0, 0.0, -1);
            add_dc(w, DC_FILL, 0.0, 0.0, 0.0, 0.0, add_style(line_style(0.0, f)));
            un()
        },
        18 => { add_dc(drawing_of(d), DC_END, 0.0, 0.0, 0.0, 0.0, -1); un() },
        19 => {
            let w = drawing_of(d);
            if a.n == 0 || arg(a, 0).t == UND { add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, -1); draws[w].half = 0.0; return un(); }
            let t = nn(a, 0);
            var s = line_style((clamp(if is_nan(t) { 0.0 } else { t }, 0.0, 255.0) * 20.0) as f32, solid(rgb_alpha(arg(a, 1), arg(a, 2))));
            if a.n > 4 { let m = ns(a, 4); s.noscale_h = txt(m) == "none" || txt(m) == "horizontal"; s.noscale_v = txt(m) == "none" || txt(m) == "vertical"; }
            if a.n > 5 { let c = ns(a, 5); let v: u8 = if txt(c) == "none" { 1 } else if txt(c) == "square" { 2 } else { 0 }; s.cap0 = v; s.cap1 = v; }
            if a.n > 6 { let j = ns(a, 6); s.join = if txt(j) == "bevel" { 1 } else if txt(j) == "miter" { 2 } else { 0 }; }
            if a.n > 7 { s.miter = clamp(nn(a, 7), 1.0, 255.0) as f32; }
            draws[w].half = s.width * 0.5;
            add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, add_style(s));
            un()
        },
        20 => { let x = nn(a, 0); let y = nn(a, 1); add_dc(drawing_of(d), DC_MOVE, tw(x), tw(y), 0.0, 0.0, -1); un() },
        21 => { let x = nn(a, 0); let y = nn(a, 1); if is_nan(x) || is_nan(y) { return un(); } add_dc(drawing_of(d), DC_TO, tw(x), tw(y), 0.0, 0.0, -1); un() },
        22 => { let cx = nn(a, 0); let cy = nn(a, 1); let x = nn(a, 2); let y = nn(a, 3); add_dc(drawing_of(d), DC_CURVE, tw(x), tw(y), tw(cx), tw(cy), -1); un() },
        23 => { if dos[d].draw >= 0 { clear_drawing(dos[d].draw); } un() },
        24, 25 => {
            var q = d;
            if a.n > 0 { q = find_target(arg(a, 0), d, false); if q < 0 { return un(); } }
            var m = Mat {};
            if q != d { let i, ok = invert(to_stage(q)); m = mul(i, to_stage(d)); }
            { let own = bounds_in(d, Mat {}); rect_obj(if q != d { map_twips(m, own) } else { own }) }
        },
        26 => {
            if a.n > 1 {
                let x0 = nn(a, 0) * 20.0; let y0 = nn(a, 1) * 20.0;
                if !is_finite(x0) || !is_finite(y0) { return boo(false); }
                var rt = d; while dos[rt].parent > 0 { rt = dos[rt].parent; }
                let rm = to_stage(rt); let x = px(rm, x0, y0); let y = py(rm, x0, y0);
                return boo(if a.n > 2 && to_bool(arg(a, 2)) { hit_shape(d, x, y, false) } else { hit_bounds(d, x, y) });
            }
            if a.n == 0 { return boo(false); }
            let q = find_target(arg(a, 0), d, false);
            if q < 0 { return boo(false); }
            let r = bounds_in(d, to_stage(d)); let s = bounds_in(q, to_stage(q));
            boo(valid(r) && valid(s) && r.x0 <= s.x1 && r.x1 >= s.x0 && r.y0 <= s.y1 && r.y1 >= s.y0)
        },
        27, 28 => {
            let p = deref(arg(a, 0));
            if p < 0 { return un(); }
            let xv = raw(p, a_x); let yv = raw(p, a_y);
            if xv.t != NUM || yv.t != NUM { return un(); }
            var m = to_stage(d);
            if k == 27 { let i, ok = invert(m); m = i; }
            let x = tw(xv.n); let y = tw(yv.n);
            set(p, a_x, num(round_even(px(m, x, y)) / 20.0)); set(p, a_y, num(round_even(py(m, x, y)) / 20.0));
            un()
        },
        29 => {
            let lock = a.n > 0 && to_bool(arg(a, 0));
            var b = norect();
            if a.n > 1 { let x0 = tw(nn(a, 1)); let y0 = tw(nn(a, 2)); let x1 = tw(nn(a, 3)); let y1 = tw(nn(a, 4)); grow(b, x0, y0); grow(b, x1, y1); }
            start_drag(d, lock, b);
            un()
        },
        30 => { drag = -1; un() },
        31 => {
            if a.n == 0 { return un(); }
            let v = arg(a, 0);
            var q = -1;
            if !nullish(v) { q = find_target(v, target_or_root(), false); if q < 0 { return boo(false); } }
            if dos[d].mask >= 0 { dos[dos[d].mask].maskee = -1; dos[d].mask = -1; }
            if q < 0 { return boo(true); }
            if dos[q].maskee >= 0 { dos[dos[q].maskee].mask = -1; }
            dos[d].mask = q as! i32; dos[q].maskee = d as! i32;
            dos[q].clip_depth = 0; dos[d].clip_depth = 0;
            boo(true)
        },
        32 => {
            let b = bmp_of(arg(a, 0)); let dp = ni(a, 1);
            if b < 0 { return un(); }
            let n = new_do(C_BITMAP, -1, dos[d].movie);
            dos[n].bmp = b as! i32;
            replace_at(d, n, dp + BIAS);
            un()
        },
        34 => { let u = ns(a, 0); let t = if a.n > 1 { ns(a, 1) } else { 0 }; get_url(u, st(t), 0); un() },
        35 => { let u = ns(a, 0); request(LD_CLIP, d, -1, u); un() },
        36 => { unload_clip(d); un() },
        37 => { let u = ns(a, 0); request(LD_VARS, -1, dos[d].obj, u); un() },
        38, 39 => int(if dos[d].parent == 0 || dos[d].ch < 0 { movies[dos[d].movie].raw_len } else { chars[dos[d].ch].end - chars[dos[d].ch].off }),
        40 => int(if dos[d].ch < 0 { -1 } else { movies[dos[d].movie].ver }),
        41 => { let f, ok = gradient_style(a); if ok && dos[d].draw >= 0 { let w = dos[d].draw; add_dc(w, DC_LINE, 0.0, 0.0, 0.0, 0.0, add_style(line_style((draws[w].half * 2.0) as f32, f))); } un() },
        _ => un(),
    }
}

// ---- TextField --------------------------------------------------------------------------------

fn boff(e: i64, i: i64) -> i64 { let s = edits[e].text; let n = clamp(i, 0, slen(s)); if is_ascii(s) { n } else { uoff(txt(s), n) } }
fn uidx(e: i64, b: i64) -> i64 { ulen(txt(edits[e].text)[..min(b, S[edits[e].text].len)]) }
fn text_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { return un(); }
    if k == 8 { let r = new_array(); return ob(r); }
    let o = me_of(this);
    let d = obj_disp(o);
    if d < 0 || dos[d].edit < 0 || dos[d].removed { return un(); }
    let e = dos[d].edit;
    match k {
        0 => int(dos[d].depth - BIAS),
        1 => format_obj(edits[e].fmt),
        2 => { let f = deref(arg(a, 0)); if f >= 0 && objs[f].kind == K_FORMAT { edits[e].fmt = merge_tf(edits[e].fmt, fmts[objs[f].a]); edits[e].fmt.has = H_ALL; } un() },
        3 => {
            let n = slen(edits[e].text);
            if a.n == 0 { return format_obj(range_format(e, 0, S[edits[e].text].len)); }
            let x = ni(a, 0); let y = if a.n > 1 { ni(a, 1) } else { x + 1 };
            format_obj(range_format(e, boff(e, x), boff(e, y)))
        },
        4 => {
            let f = deref(arg(a, a.n - 1));
            if f < 0 || objs[f].kind != K_FORMAT { return un(); }
            var x = 0; var y = slen(edits[e].text);
            if a.n == 2 { x = ni(a, 0); y = x + 1; } else if a.n >= 3 { x = ni(a, 0); y = ni(a, 1); }
            if x < 0 || y <= x { return un(); }
            format_range(e, boff(e, x), boff(e, y), fmts[objs[f].a]);
            fit(e);
            un()
        },
        5 => { let dp = dos[d].depth; if dp >= BIAS { remove_child(d); } un() },
        6 => { let s = ns(a, 0); let q = edits[e]; let x = min(q.sel0, q.sel1); let y = max(q.sel0, q.sel1); replace_range(e, x, y, txt(s), format_at(e, x)); edits[e].sel0 = x + S[s].len; edits[e].sel1 = edits[e].sel0; text_changed(e); un() },
        7 => { let x = ni(a, 0); let y = ni(a, 1); let s = ns(a, 2); if x >= 0 && y >= x { let p = boff(e, x); replace_range(e, p, boff(e, y), txt(s), format_at(e, p)); text_changed(e); } un() },
        _ => un(),
    }
}
const EDIT_PROPS = ["text", "htmlText", "html", "type", "length", "textColor", "background", "backgroundColor", "border", "borderColor", "multiline", "wordWrap", "password", "selectable",
    "autoSize", "embedFonts", "maxChars", "restrict", "variable", "scroll", "maxscroll", "bottomScroll", "hscroll", "maxhscroll", "textWidth", "textHeight", "condenseWhite", "mouseWheelEnabled",
    "antiAliasType", "gridFitType", "sharpness", "thickness", "styleSheet", "filters", "blendMode", "cacheAsBitmap"];
var edit_atoms: i32[36] = [-1; 36];
fn edit_prop(name: i64) -> i64 {
    if edit_atoms[0] < 0 { for i in 36 { edit_atoms[i] = at(EDIT_PROPS[i]); } }
    let f = folded(name);
    for i in 36 { if edit_atoms[i] == name || A.ver <= 6 && folded(edit_atoms[i]) == f { return i; } }
    -1
}
fn edit_get(d: i64, name: i64) -> bool, V {
    let i = dos[d].edit;
    let k = edit_prop(name);
    if i < 0 || k < 0 { return false, un(); }
    let e = edits[i];
    if k >= 19 && k <= 25 { layout(i); }
    let v = match k {
        0 => st(edits[i].text),
        1 => st(if e.html { html_of(i) } else { e.text }),
        2 => boo(e.html), 3 => txtv(if e.readonly { "dynamic" } else { "input" }), 4 => int(slen(e.text)), 5 => int(e.fmt.color & 0xFFFFFF),
        6 => boo(e.bg), 7 => int(e.bg_color & 0xFFFFFF), 8 => boo(e.border), 9 => int(e.border_color & 0xFFFFFF), 10 => boo(e.multiline), 11 => boo(e.wrap), 12 => boo(e.password), 13 => boo(e.select),
        14 => txtv(match e.autosize { 0 => "none", 1 => "left", 2 => "right", _ => "center" }), 15 => boo(e.embed),
        16 => if e.max > 0 { int(e.max) } else { nul() }, 17 => if e.restrict >= 0 { st(e.restrict) } else { nul() }, 18 => if e.var_name >= 0 { st(e.var_name) } else { nul() },
        19 => int(e.scroll), 20 => int(max_scroll(i)), 21 => int(min(lay_l.len, e.scroll - 1 + visible_lines(i, clamp(e.scroll - 1, 0, max(0, lay_l.len - 1))))),
        22 => num(e.hscroll), 23 => num(max(0.0, ceil((lay_w - (e.bounds.x1 - e.bounds.x0 - 80.0)) / 20.0))),
        24 => num(if S[e.text].len == 0 { 0.0 } else { floor(lay_tw / 20.0) }), 25 => num(if S[e.text].len == 0 { 0.0 } else { floor(lay_h / 20.0) }),
        26 => boo(e.condense), 27 => boo(e.wheel), 28 => txtv("normal"), 29 => txtv("pixel"), 30 => int(0), 31 => int(0),
        33 => filter_array(dos[d].filters), 34 => txtv(BLENDS[min(dos[d].blend, 14)]), 35 => boo(dos[d].cab),
        _ => un(),
    };
    return true, v;
}
fn edit_set(d: i64, name: i64, v: V) -> bool {
    let i = dos[d].edit;
    let k = edit_prop(name);
    if i < 0 || k < 0 { return false; }
    if k >= 33 { return clip_extra_set(d, edit_atoms[k], v); }
    match k {
        0 => { let s = to_s(v); set_plain(i, s); text_changed(i); return true; },
        1 => { let s = to_s(v); if edits[i].html { set_html(i, txt(s)); } else { set_plain(i, s); } text_changed(i); return true; },
        5 => { let c = to_num(v); if !is_nan(c) { let f = TF { color: (to_i32(c) & 0xFFFFFF | 0xFF000000) as! u32, has: H_COLOR, .. }; edits[i].fmt = merge_tf(edits[i].fmt, f); edits[i].fmt.has = H_ALL; format_range(i, 0, S[edits[i].text].len, f); } return true; },
        3 => { let s = to_s(v); if same_fold(txt(s), "input") { edits[i].readonly = false; } else if same_fold(txt(s), "dynamic") { edits[i].readonly = true; } return true; },
        14 => {
            var m: u8 = 0;
            if v.t == BOO { m = if v.i != 0 { 1 } else { 0 }; } else { let s = to_s(v); m = if same_fold(txt(s), "left") { 1 } else if same_fold(txt(s), "right") { 2 } else if same_fold(txt(s), "center") { 3 } else { 0 }; }
            edits[i].autosize = m;
            fit(i);
            return true;
        },
        17 => { if nullish(v) { edits[i].restrict = -1; } else { let s = to_s(v); edits[i].restrict = if S[s].len > 0 { s } else { -1 }; } return true; },
        18 => { if nullish(v) { edits[i].var_name = -1; } else { let s = to_s(v); edits[i].var_name = if S[s].len > 0 { s } else { -1 }; edits[i].bound = false; if S[s].len > 0 { bind_edit(i); if !edits[i].bound { bind_later = true; } } } return true; },
        4, 20, 21, 23, 24, 25, 28, 29, 30, 31, 32 => { return true; },
        _ => {},
    }
    let e .= edits[i];
    match k {
        2 => { e.html = to_bool(v); }, 6 => { e.bg = to_bool(v); }, 8 => { e.border = to_bool(v); }, 10 => { e.multiline = to_bool(v); }, 11 => { e.wrap = to_bool(v); },
        12 => { e.password = to_bool(v); }, 13 => { e.select = to_bool(v); }, 15 => { e.embed = to_bool(v); }, 26 => { e.condense = to_bool(v); }, 27 => { e.wheel = to_bool(v); },
        7 => { let n = to_num(v); if !is_nan(n) { e.bg_color = (to_i32(n) & 0xFFFFFF) as! u32; } }, 9 => { let n = to_num(v); if !is_nan(n) { e.border_color = (to_i32(n) & 0xFFFFFF) as! u32; } },
        16 => { e.max = if nullish(v) { 0 } else { max(0, to_int(v)) }; },
        19 => { let n = to_num(v); if !is_nan(n) { layout(i); e.scroll = clamp(to_i32(n), 1, max_scroll(i)); } },
        22 => { let n = to_num(v); layout(i); e.hscroll = clamp(if is_nan(n) { 0.0 } else { trunc(n) }, 0.0, max(0.0, ceil((lay_w - (e.bounds.x1 - e.bounds.x0 - 80.0)) / 20.0))); },
        _ => {},
    }
    if k == 11 || k == 10 || k == 15 { fit(i); }
    true
}
fn format_obj(f: TF) -> V {
    let o = new_obj(K_FORMAT, ob(protos[PR_FORMAT]));
    fmts.push(f);
    objs[o].a = (fmts.len - 1) as! i32;
    ob(o)
}
fn format_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        if this.t != OBJ { return un(); }
        let o = this.i;
        var f = default_tf();
        f.has = 0;
        fmts.push(f);
        objs[o].kind = K_FORMAT;
        objs[o].a = (fmts.len - 1) as! i32;
        // TextFormat(font, size, color, bold, italic, underline, url, target, align, left, right, indent, leading)
        for i in min(a.n, 13) { let v = arg(a, i); if !nullish(v) { format_set(objs[o].a, i, v); } }
        return this;
    }
    if this.t != OBJ || objs[this.i].kind != K_FORMAT { return un(); }
    let q = objs[this.i].a;
    if k == 100 {
        let s = ns(a, 0);
        let i = scratch_edit();
        edits[i].fmt = merge_tf(default_tf(), fmts[q]);
        edits[i].fmt.has = H_ALL;
        edits[i].wrap = a.n > 1;
        edits[i].multiline = true;
        if a.n > 1 { let w = nn(a, 1); edits[i].bounds.x1 = w * 20.0 + 80.0; }
        set_plain(i, s);
        layout(i);
        let r = new_proto();
        let e = lay_l[0];
        def(r, at("ascent"), num(floor(e.asc / 20.0)), 0); def(r, at("descent"), num(floor(e.desc / 20.0)), 0);
        def(r, at("width"), num(floor(lay_w / 20.0)), 0); def(r, at("height"), num(floor(lay_h / 20.0)), 0);
        def(r, at("textFieldWidth"), num(if a.n > 1 { nn(a, 1) } else { floor(lay_w / 20.0) + 4.0 }), 0); def(r, at("textFieldHeight"), num(floor(lay_h / 20.0) + 4.0), 0);
        edits[i].live = false;
        return ob(r);
    }
    if k & 1 == 1 { format_set(q, k / 2, arg(a, 0)); return un(); }
    let f = fmts[q];
    fn when(f: TF, bit: i64, v: V) -> V { if f.has & bit != 0 { v } else { nul() } }
    match k / 2 {
        0 => when(f, H_FONT, st(f.font)), 1 => when(f, H_SIZE, num(f.size)), 2 => when(f, H_COLOR, int(f.color & 0xFFFFFF)), 3 => when(f, H_BOLD, boo(f.bold)), 4 => when(f, H_ITALIC, boo(f.italic)),
        5 => when(f, H_UNDER, boo(f.under)), 6 => when(f, H_URL, st(f.url)), 7 => when(f, H_TARGET, st(f.target)), 8 => when(f, H_ALIGN, txtv(ALIGNS[f.align & 3])), 9 => when(f, H_LEFT, num(f.left)),
        10 => when(f, H_RIGHT, num(f.right)), 11 => when(f, H_INDENT, num(f.indent)), 12 => when(f, H_LEADING, num(f.leading)), 13 => when(f, H_BLOCK, num(f.binden)), 14 => nul(),
        15 => when(f, H_BULLET, boo(f.bullet)), 16 => when(f, H_LETTER, num(f.letter)), 17 => when(f, H_KERN, boo(f.kern)), _ => un(),
    }
}
fn scratch_edit() -> i64 {
    for i in edits.len { if !edits[i].live && edits[i].d == 0 { free_spans(edits[i].spans); edits[i] = blank_edit(0); return i; } }
    edits.push(blank_edit(0));
    edits.len - 1
}
const FORMAT_BITS: i64[18] = [1, 2, 4, 8, 16, 32, 32768, 65536, 64, 128, 256, 512, 1024, 8192, 0, 4096, 2048, 16384];
fn format_set(q: i64, i: i64, v: V) {
    let bit = FORMAT_BITS[i];
    if nullish(v) { fmts[q].has &= ~bit; return; }
    var s = 0; var n = 0.0;
    if i == 0 || i == 6 || i == 7 || i == 8 { s = to_s(v); } else if i != 3 && i != 4 && i != 5 && i != 15 && i != 17 { n = to_num(v); n = if is_finite(n) { round_even(n) } else { 0.0 }; }
    let f .= fmts[q];
    f.has |= bit;
    match i {
        0 => { f.font = s as! i32; }, 1 => { f.size = n; }, 2 => { f.color = (to_i32(n) & 0xFFFFFF | 0xFF000000) as! u32; }, 3 => { f.bold = to_bool(v); }, 4 => { f.italic = to_bool(v); }, 5 => { f.under = to_bool(v); },
        6 => { f.url = s as! i32; }, 7 => { f.target = s as! i32; },
        8 => { let t = txt(s); if same_fold(t, "left") || same_fold(t, "right") || same_fold(t, "center") || same_fold(t, "justify") { f.align = align_of(t); } else { f.has &= ~bit; } },
        9 => { f.left = max(0.0, n); }, 10 => { f.right = max(0.0, n); }, 11 => { f.indent = n; }, 12 => { f.leading = n; }, 13 => { f.binden = max(0.0, n); }, 15 => { f.bullet = to_bool(v); },
        16 => { f.letter = n; }, 17 => { f.kern = to_bool(v); }, _ => {},
    }
}

// ---- Color, Stage, Selection, broadcasting ----------------------------------------------------------

fn color_fn(k: i64, this: V, a: Ar) -> V {
    if this.t != OBJ { return un(); }
    if k == CTOR { def(this.i, at("target"), arg(a, 0), F_HIDE | F_KEEP); return this; }
    let t = getn(this.i, "target");
    let d = find_target(t, target_or_root(), false);
    if d < 0 { return un(); }
    let c = dos[d].cx;
    match k {
        0 => int((c.ra as i64) << 16 | (c.ga as i64) << 8 | c.ba as i64),
        1 => {
            let o = new_proto();
            def(o, at("ra"), num(c.rm * 100.0), 0); def(o, at("rb"), num(c.ra), 0); def(o, at("ga"), num(c.gm * 100.0), 0); def(o, at("gb"), num(c.ga), 0);
            def(o, at("ba"), num(c.bm * 100.0), 0); def(o, at("bb"), num(c.ba), 0); def(o, at("aa"), num(c.am * 100.0), 0); def(o, at("ab"), num(c.aa), 0);
            ob(o)
        },
        2 => {
            let v = ni(a, 0);
            dos[d].cx = Cx { rm: 0.0, gm: 0.0, bm: 0.0, am: c.am, ra: (v >> 16 & 255) as f64, ga: (v >> 8 & 255) as f64, ba: (v & 255) as f64, aa: c.aa };
            dos[d].moved = true;
            un()
        },
        3 => {
            let o = deref(arg(a, 0));
            if o < 0 { return un(); }
            fn part(o: i64, n: const u8[:], old: f64, mult: bool) -> f64 { let nm = at(n); if find_prop(o, nm, A.ver > 6) < 0 { return old; } let v = to_num(get(o, nm)); if mult { ((to_i32(v * 256.0 / 100.0) as! i16) as f64) / 256.0 } else { (to_i32(v) as! i16) as f64 } }
            let m0 = part(o, "ra", c.rm, true); let m1 = part(o, "ga", c.gm, true); let m2 = part(o, "ba", c.bm, true); let m3 = part(o, "aa", c.am, true);
            let b0 = part(o, "rb", c.ra, false); let b1 = part(o, "gb", c.ga, false); let b2 = part(o, "bb", c.ba, false); let b3 = part(o, "ab", c.aa, false);
            dos[d].cx = Cx { m0, m1, m2, m3, b0, b1, b2, b3 };
            dos[d].moved = true;
            un()
        },
        _ => un(),
    }
}
var scale_mode = 0;                            // showAll, exactFit, noBorder, noScale
var stage_align: u8[..4] = [];
var view_w = 0.0; var view_h = 0.0;            // window pixels
var fullscreen_on = false;
let MODES = ["showAll", "exactFit", "noBorder", "noScale"];
fn stage_fn(k: i64, a: Ar) -> V {
    match k {
        0 => txtv(stage_align),
        1 => {
            let s = ns(a, 0);
            stage_align.clear();
            for c in "LTRB" { for x in txt(s) { if low(x) == low(c) { stage_align.push(c); break; } } }
            un()
        },
        2 => num(if scale_mode == 3 { floor(view_h) } else { floor(stage_h / 20.0) }),
        4 => txtv(MODES[scale_mode]),
        5 => { let s = ns(a, 0); let old = scale_mode; scale_mode = 0; for i in 4 { if same_fold(txt(s), MODES[i]) { scale_mode = i; } } if old != scale_mode && (scale_mode == 3 || old == 3) && (view_w != stage_w / 20.0 || view_h != stage_h / 20.0) { stage_resized = true; } un() },
        6 => boo(show_menu), 7 => { show_menu = to_bool(arg(a, 0)); un() },
        8 => num(if scale_mode == 3 { floor(view_w) } else { floor(stage_w / 20.0) }),
        10 => txtv(if fullscreen_on { "fullScreen" } else { "normal" }),
        11 => { let s = ns(a, 0); let was = fullscreen_on; if same_fold(txt(s), "fullScreen") { fullscreen_on = true; } else if same_fold(txt(s), "normal") { fullscreen_on = false; } if was != fullscreen_on { broadcast(stage_obj, "onFullScreen", boo(fullscreen_on), un(), 1); } un() },
        _ => un(),
    }
}
var show_menu = true;
var stage_resized = false;
fn sel_fn(k: i64, a: Ar) -> V {
    let e = if focus >= 0 { dos[focus].edit as i64 } else { -1 };
    match k {
        0 => int(if e >= 0 { uidx(e, min(edits[e].sel0, edits[e].sel1)) } else { -1 }),
        1 => int(if e >= 0 { uidx(e, max(edits[e].sel0, edits[e].sel1)) } else { -1 }),
        2 => int(if e >= 0 { uidx(e, edits[e].sel1) } else { -1 }),
        3 => if focus >= 0 { st(path_of(focus)) } else { nul() },
        4 => {
            if a.n != 1 { return boo(false); }
            let v = arg(a, 0);
            if nullish(v) { set_focus(-1); return boo(true); }
            let d = find_target(v, target_or_root(), false);
            if d < 0 || !can_focus(d) { return boo(false); }
            set_focus(d);
            if dos[d].edit >= 0 { let i = dos[d].edit; edits[i].sel0 = 0; edits[i].sel1 = S[edits[i].text].len; }
            boo(true)
        },
        5 => { if e >= 0 && a.n >= 2 { let x = ni(a, 0); let y = ni(a, 1); edits[e].sel0 = boff(e, x); edits[e].sel1 = boff(e, y); } un() },
        _ => un(),
    }
}
fn can_focus(d: i64) -> bool {
    if dos[d].kind == C_EDIT { return !edits[dos[d].edit].readonly || edits[dos[d].edit].select; }
    if dos[d].kind == C_BUTTON { return true; }
    if dos[d].kind == C_SPRITE { let v = getn(dos[d].obj, "focusEnabled"); return clip_parent(d) >= 0 && (to_bool(v) || button_mode(d)); }
    false
}
fn set_focus(d: i64) {
    if focus == d { return; }
    let old = focus;
    focus = d;
    blink = 0;
    highlight = d >= 0;
    // The keyboard's object takes the place of the one under the mouse.
    let was = over;
    over = d;
    if was >= 0 && !dos[was].removed { tell_button(was, E_OUT); }
    if d >= 0 { tell_button(d, E_OVER); }
    let x = if old >= 0 { ob(dos[old].obj) } else { nul() }; let y = if d >= 0 { ob(dos[d].obj) } else { nul() };
    if old >= 0 && !dos[old].removed { let s = enter(old); let b = stk.len; push(y); call_method(dos[old].obj, at("onKillFocus"), mark_args(1), 0); stk.resize(min(stk.len, b)); A = s; }
    if d >= 0 { let s = enter(d); let b = stk.len; push(x); call_method(dos[d].obj, at("onSetFocus"), mark_args(1), 0); stk.resize(min(stk.len, b)); A = s; }
    let s = A;
    let b = stk.len;
    push(y); push(x);
    cast_all(sel_obj, at("onSetFocus"), 2);
    stk.resize(min(stk.len, b));
}
// Calls a method on each listener with the top n stack values as arguments.
fn cast_all(o: i64, name: i64, n: i64) -> bool {
    let ls = getn(o, "_listeners");
    if ls.t != OBJ { return false; }
    let ar = mark_args(n);
    let k = alen(ls.i);
    for i in k {
        let v = aget(ls.i, i);
        if v.t == OBJ { let l = live(v.i); if l >= 0 { call_method(l, name, ar, 0); } }
        if exc { break; }
    }
    k > 0
}
fn cast_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { return this; }
    if k == 0 {
        let o = deref(arg(a, 0));
        if o < 0 { return un(); }
        let c = raw(global_obj, at("AsBroadcaster"));
        each_split("addListener removeListener broadcastMessage", ' ') { def(o, at(it), if c.t == OBJ { raw(c.i, at(it)) } else { un() }, F_HIDE | F_KEEP); };
        def(o, at("_listeners"), ob(new_array()), F_HIDE);
        return un();
    }
    let o = me_of(this);
    if o < 0 { return un(); }
    let v = arg(a, 0);
    let ls = getn(o, "_listeners");
    match k {
        1 => {
            if ls.t != OBJ { return boo(true); }
            drop_listener(ls.i, v);
            set(ls.i, int_name(alen(ls.i)), v);
            boo(true)
        },
        2 => if ls.t != OBJ { boo(false) } else { boo(drop_listener(ls.i, v)) },
        3 => { let n = ns(a, 0); if ls.t != OBJ { return un(); }
            let ar = Ar { a.b - 1, max(0, a.n - 1) };
            let m = alen(ls.i);
            for i in m { let e = aget(ls.i, i); if e.t == OBJ { let l = live(e.i); if l >= 0 { call_method(l, atom(n), ar, 0); } } if exc { break; } }
            if m > 0 { boo(true) } else { un() } },
        _ => un(),
    }
}
fn drop_listener(l: i64, v: V) -> bool {
    let n = alen(l);
    for i in n {
        if strict(aget(l, i), v) { for j in i + 1..n { let x = aget(l, j); set(l, int_name(j - 1), x); } trim_array(l, n - 1); set_len(l, n - 1); return true; }
    }
    false
}

// ---- Sound --------------------------------------------------------------------------------------------

fn sound_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if this.t != OBJ { return un(); }
    let o = this.i;
    if k == CTOR {
        // a: sound character, b: owner clip, c: index of the voice
        objs[o].kind = K_SOUND; objs[o].a = -1; objs[o].c = -1;
        objs[o].b = if a.n > 0 && arg(a, 0).t == OBJ { obj_disp(deref(arg(a, 0))) as! i32 } else { -1 };
        return this;
    }
    if objs[o].kind != K_SOUND { return un(); }
    let owner = objs[o].b;
    match k {
        0 => {
            let n = ns(a, 0);
            let m = if owner >= 0 { dos[owner].movie } else { dos[A.base].movie };
            let c = find_export(m, txt(n), true);
            if c >= 0 && chars[c].kind == C_SOUND { objs[o].a = chars[c].a as! i32; } else { warn(str("attachSound: no sound named ", txt(n))); }
            un()
        },
        1, 2 => if objs[o].a >= 0 { int(sounds[objs[o].a].end - sounds[objs[o].a].off) } else { un() },
        3 => num(if owner >= 0 { dos[owner].pan } else { master_pan }),
        5 => num(if owner >= 0 { dos[owner].vol } else { master_vol }),
        4 => {
            let r = new_proto();
            let p = if owner >= 0 { dos[owner].pan } else { master_pan };
            def(r, at("ll"), num(if p > 0.0 { 100.0 - p } else { 100.0 }), 0); def(r, at("lr"), int(0), 0); def(r, at("rr"), num(if p < 0.0 { 100.0 + p } else { 100.0 }), 0); def(r, at("rl"), int(0), 0);
            ob(r)
        },
        6 => { let u = ns(a, 0); request(LD_SOUND, -1, o, u); un() },
        7 => { let v = ni(a, 0) as f64; if owner >= 0 { dos[owner].pan = v; } else { master_pan = v; } refresh_voices(); un() },
        8 => {
            let t = deref(arg(a, 0));
            if t < 0 { return un(); }
            let l = to_num(getn(t, "ll")); let r = to_num(getn(t, "rr"));
            let v = max(l, r); let p = if v > 0.0 { (r - l) / v * 100.0 } else { 0.0 };
            if is_finite(v) { if owner >= 0 { dos[owner].vol = v; dos[owner].pan = p; } else { master_vol = v; master_pan = p; } }
            refresh_voices();
            un()
        },
        9 => { let v = ni(a, 0) as f64; if owner >= 0 { dos[owner].vol = v; } else { master_vol = v; } refresh_voices(); un() },
        10 => {
            if objs[o].a < 0 { return un(); }
            let at_ = if a.n > 0 { nn(a, 0) } else { 0.0 }; let loops = if a.n > 1 { max(1, ni(a, 1)) } else { 1 };
            objs[o].c = play_sound(objs[o].a, owner, o, if is_finite(at_) { at_ } else { 0.0 }, loops, -1) as! i32;
            un()
        },
        11 => {
            if a.n > 0 && arg(a, 0).t != UND { let n = ns(a, 0); let c = find_export(dos[A.base].movie, txt(n), true); if c >= 0 && chars[c].kind == C_SOUND { stop_sound(chars[c].a); } }
            else if objs[o].c >= 0 && voice_of(objs[o].c, o) { stop_index(objs[o].c); } else if owner < 0 && objs[o].a < 0 { stop_all_sounds(); }
            un()
        },
        20, 24 => if objs[o].a >= 0 { num(floor(sounds[objs[o].a].samples * 1000.0 / sounds[objs[o].a].rate + 0.5)) } else { un() },
        22, 25 => if objs[o].a < 0 { un() } else if objs[o].c >= 0 && voice_of(objs[o].c, o) { num(floor(voice_time(objs[o].c))) } else { int(0) },
        _ => un(),
    }
}

fn raw_chain(o0: i64, name: const u8[:]) -> V {      // a stored value, without running getters
    let n = at(name);
    var o = o0;
    for i in 256 { let p = find_prop(o, n, A.ver > 6); if p >= 0 { return if props[p].virt { un() } else { props[p].val }; } if objs[o].proto.t != OBJ { break; } o = objs[o].proto.i; }
    un()
}
// ---- XML ---------------------------------------------------------------------------------------------------

struct XN { kind: i64, name: i32, value: i32, attrs: i32, parent: i32, first: i32, last: i32, next: i32, prev: i32, obj: i32, live: bool, mark: bool, decl: i32, doct: i32 }
var nodes: XN[>..];
var n_free: i32[>..<];
fn new_node(kind: i64, name: i64, value: i64) -> i64 {
    let q = XN { kind, name as! i32, value as! i32, -1, -1, -1, -1, -1, -1, -1, true, false, -1, -1 };
    if n_free.len > 0 { let i = n_free.pop(); nodes[i] = q; return i; }
    nodes.push(q);
    nodes.len - 1
}
fn node_obj(n: i64) -> V {
    if n < 0 { return nul(); }
    if nodes[n].obj < 0 { let o = new_obj(K_NODE, ob(protos[PR_NODE])); objs[o].a = n as! i32; nodes[n].obj = o; }
    ob(nodes[n].obj)
}
fn node_attrs(n: i64) -> i64 { if nodes[n].attrs < 0 { let o = new_obj(K_PLAIN, un()); objs[o].has_proto = false; nodes[n].attrs = o; } nodes[n].attrs }
fn detach(n: i64) {
    let q = nodes[n];
    if q.parent < 0 { return; }
    if q.prev >= 0 { nodes[q.prev].next = q.next; } else { nodes[q.parent].first = q.next; }
    if q.next >= 0 { nodes[q.next].prev = q.prev; } else { nodes[q.parent].last = q.prev; }
    nodes[n].parent = -1; nodes[n].next = -1; nodes[n].prev = -1;
}
fn put_node(p: i64, n: i64, before: i64) {
    detach(n);
    nodes[n].parent = p as! i32;
    nodes[n].next = before as! i32;
    let prev = if before >= 0 { nodes[before].prev } else { nodes[p].last };
    nodes[n].prev = prev;
    if prev >= 0 { nodes[prev].next = n as! i32; } else { nodes[p].first = n as! i32; }
    if before >= 0 { nodes[before].prev = n as! i32; } else { nodes[p].last = n as! i32; }
}
recursive fn clone_node(n: i64, deep: bool) -> i64 {
    let c = new_node(nodes[n].kind, nodes[n].name, nodes[n].value);
    if nodes[n].attrs >= 0 { let t = node_attrs(c); var p = objs[nodes[n].attrs].first; while p >= 0 { add_prop(t, props[p].name, props[p].val, 0); p = props[p].next; } }
    if deep { var k = nodes[n].first; while k >= 0 { put_node(c, clone_node(k, true), -1); k = nodes[k].next; } }
    c
}
fn xml_escape(o: u8[>..]&, b: const u8[:]) {
    for c in b { if c == '<' { o.append("&lt;"); } else if c == '>' { o.append("&gt;"); } else if c == '&' { o.append("&amp;"); } else if c == '"' { o.append("&quot;"); } else if c == '\'' { o.append("&apos;"); } else { o.push(c); } }
}
fn xml_unescape(b: const u8[:]) -> i32 {
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len { if b[i] == '&' { let c, n = entity(b[i..]); push_utf8(o, c); i += n; } else { o.push(b[i]); i++; } }
    return mk(o);
}
var xout: u8[>..];
recursive fn write_node(n: i64) {
    let q = nodes[n];
    if q.kind == 3 { if q.value >= 0 { xml_escape(xout, txt(q.value)); } return; }
    if q.name >= 0 {
        xout.push('<');
        xout.append(txt(q.name));
        if q.attrs >= 0 {
            var p = objs[q.attrs].last;
            while p >= 0 { let v = to_s(props[p].val); xout.push(' '); xout.append(txt(props[p].name)); xout.append("=\""); xml_escape(xout, txt(v)); xout.push('"'); p = props[p].prev; }
        }
        if q.first < 0 { xout.append(" />"); return; }
        xout.push('>');
    }
    var k = q.first;
    while k >= 0 { write_node(k); k = nodes[k].next; }
    if q.name >= 0 { xout.append("</"); xout.append(txt(q.name)); xout.push('>'); }
}
fn node_text(n: i64) -> i32 {
    xout.clear();
    if nodes[n].parent < 0 && nodes[n].decl >= 0 { xout.append(txt(nodes[n].decl)); }
    if nodes[n].parent < 0 && nodes[n].doct >= 0 { xout.append(txt(nodes[n].doct)); }
    write_node(n);
    return mk(xout);
}
// Builds the tree below `root`; returns the status code scripts see.
fn parse_xml(root: i64, s: i64, ignore_white: bool) -> i64 {
    let b = txt(s);
    while nodes[root].first >= 0 { detach(nodes[root].first); }
    nodes[root].decl = -1; nodes[root].doct = -1;
    var cur = root;
    var i = 0;
    while i < b.len {
        if b[i] != '<' {
            var e = i;
            while e < b.len && b[e] != '<' { e++; }
            let t = b[i..e];
            if !(ignore_white && trim(t).len == 0) { put_node(cur, new_node(3, -1, xml_unescape(t)), -1); }
            i = e;
            continue;
        }
        let r = b[i..];
        if starts_with(r, "<!--") { let e = find(r, "-->"); if e < 0 { return -5; } i += e + 3; continue; }
        if starts_with(r, "<![CDATA[") { let e = find(r, "]]>"); if e < 0 { return -2; } put_node(cur, new_node(3, -1, mk(r[9..e])), -1); i += e + 3; continue; }
        if starts_with(r, "<?") { let e = find(r, "?>"); if e < 0 { return -3; } let d = mk(r[..e + 2]); nodes[root].decl = if nodes[root].decl >= 0 { scat(nodes[root].decl, d) } else { d }; i += e + 2; continue; }
        if starts_with(r, "<!") { var e = 2; var dp = 0; while e < r.len && !(r[e] == '>' && dp == 0) { if r[e] == '<' { dp++; } else if r[e] == '>' { dp--; } e++; } if e >= r.len { return -4; } nodes[root].doct = mk(r[..e + 1]); i += e + 1; continue; }
        // A tag, minding '>' inside quotes.
        var e = 1; var q: u8 = 0;
        while e < r.len && (q != 0 || r[e] != '>') { if q != 0 { if r[e] == q { q = 0; } } else if r[e] == '"' || r[e] == '\'' { q = r[e]; } e++; }
        if e >= r.len { return if q != 0 { -8 } else { -6 }; }
        var t = r[1..e];
        i += e + 1;
        if t.len > 0 && t[0] == '/' {
            let nm = trim(t[1..]);
            if cur == root { return -10; }
            if txt(nodes[cur].name) != nm { return -10; }
            cur = nodes[cur].parent;
            continue;
        }
        let single = t.len > 0 && t[t.len - 1] == '/';
        if single { t = t[..t.len - 1]; }
        var n = 0;
        while n < t.len && !blank(t[n]) { n++; }
        let nd = new_node(1, mk(t[..n]), -1);
        put_node(cur, nd, -1);
        while n < t.len {
            while n < t.len && blank(t[n]) { n++; }
            let a0 = n;
            while n < t.len && t[n] != '=' && !blank(t[n]) { n++; }
            let an = t[a0..n];
            while n < t.len && t[n] != '"' && t[n] != '\'' { n++; }
            if n >= t.len { break; }
            let qc = t[n]; n++;
            let v0 = n;
            while n < t.len && t[n] != qc { n++; }
            let at_ = node_attrs(nd); let nm = at(an);
            if find_prop(at_, nm, true) < 0 { add_prop(at_, nm, st(xml_unescape(t[v0..min(n, t.len)])), 0); }
            n++;
        }
        // Loops over attributes find the first one first.
        if nodes[nd].attrs >= 0 {
            let ao = nodes[nd].attrs;
            let id = find_prop(ao, at("id"), true);
            if id >= 0 && nodes[root].obj >= 0 { let m = raw(nodes[root].obj, at("idMap")); if m.t == OBJ { let k = to_s(props[id].val); let v = node_obj(nd); def(m.i, atom(k), v, 0); } }
            var p = objs[ao].first;
            while p >= 0 { let nx = props[p].next; props[p].next = props[p].prev; props[p].prev = nx; p = nx; }
            let f = objs[ao].first; objs[ao].first = objs[ao].last; objs[ao].last = f;
        }
        if !single { cur = nd; }
    }
    if cur != root { -9 } else { 0 }
}
fn node_of(v: V) -> i64 { let o = deref(v); if o >= 0 && objs[o].kind == K_NODE { objs[o].a } else { -1 } }
recursive fn xml_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if this.t != OBJ { return un(); }
    if k == 254 || k == CTOR {
        let o = this.i;
        var n = 0;
        if k == 254 { let kind = ni(a, 0); let v = ns(a, 1); n = if kind == 1 { new_node(1, v, -1) } else { new_node(max(1, kind), -1, v) }; }
        else { n = new_node(1, -1, -1); }
        objs[o].kind = K_NODE; objs[o].a = n as! i32; objs[o].b = if k == CTOR { 1 } else { 0 };
        nodes[n].obj = o;
        if k == CTOR { def(o, at("status"), int(0), F_HIDE); def(o, at("loaded"), un(), F_HIDE); def(o, at("idMap"), ob(new_proto()), F_HIDE); if a.n > 0 && !nullish(arg(a, 0)) { let s = ns(a, 0); let w = raw_chain(o, "ignoreWhite"); def(o, at("status"), int(parse_xml(n, s, to_bool(w))), F_HIDE); } }
        return this;
    }
    if k == 16 { return un(); }
    let o = me_of(this);
    if k == 17 {                               // onData(text): the default parses and reports
        let v = arg(a, 0);
        if v.t == UND { set(o, at("loaded"), boo(false)); push(boo(false)); let r = call_method(o, at("onLoad"), mark_args(1), 0); return un(); }
        let s = to_s(v);
        let w = raw_chain(o, "ignoreWhite");
        if objs[o].kind == K_NODE { let r = parse_xml(objs[o].a, s, to_bool(w)); set(o, at("status"), int(r)); }
        set(o, at("loaded"), boo(true));
        push(boo(true));
        call_method(o, at("onLoad"), mark_args(1), 0);
        return un();
    }
    let n = node_of(this);
    if n < 0 { return un(); }
    let q = nodes[n];
    match k {
        0 => { let c = node_of(arg(a, 0)); if c >= 0 && c != n && nodes[c].parent != n && !is_ancestor(c, n) { put_node(n, c, -1); } un() },
        1 => node_obj(clone_node(n, to_bool(arg(a, 0)))),
        2, 3 => {
            let s = ns(a, 0);
            var p = n;
            while p >= 0 {
                if nodes[p].attrs >= 0 {
                    var i = objs[nodes[p].attrs].first;
                    while i >= 0 {
                        let nm = txt(props[i].name);
                        if nm == "xmlns" || starts_with(nm, "xmlns:") {
                            let pre = if nm.len > 6 { nm[6..] } else { nm[..0] };
                            if k == 2 && pre == txt(s) { return props[i].val; }
                            if k == 3 && props[i].val.t == STR && txt(props[i].val.i) == txt(s) { return st(mk(pre)); }
                        }
                        i = props[i].next;
                    }
                }
                p = nodes[p].parent;
            }
            if k == 2 && S[s].len > 0 { un() } else { un() }
        },
        4 => boo(q.first >= 0),
        5 => { let c = node_of(arg(a, 0)); let b = node_of(arg(a, 1)); if c >= 0 && c != b && b >= 0 && nodes[b].parent == n && !is_ancestor(c, n) { put_node(n, c, b); } un() },
        6 => { detach(n); un() },
        7 => { let s = node_text(n); st(s) },
        8 => { let s = ns(a, 0); node_obj(new_node(1, s, -1)) },
        9 => { let s = ns(a, 0); node_obj(new_node(3, -1, s)) },
        10 => { let s = ns(a, 0); let w = raw_chain(o, "ignoreWhite"); let r = parse_xml(n, s, to_bool(w)); set(o, at("status"), int(r)); un() },
        11 => { if a.n == 0 { return boo(false); } let u = ns(a, 0); set(o, at("loaded"), boo(false)); setn(o, "_bytesLoaded", int(0)); request(LD_DATA, -1, o, u); boo(true) },
        13 => { let u = ns(a, 0); let t = deref(arg(a, 1)); if t >= 0 { set(t, at("loaded"), boo(false)); request(LD_DATA, -1, t, u); } un() },
        14, 15 => { let v = getn(o, "_bytesLoaded"); v },
        20 => if q.kind == 1 { ob(node_attrs(n)) } else { ob(node_attrs(n)) },
        22 => { let r = new_array(); var c = q.first; while c >= 0 { apush(r, node_obj(c)); c = nodes[c].next; } ob(r) },
        24 => node_obj(q.first), 26 => node_obj(q.last), 32 => node_obj(q.next), 44 => node_obj(q.prev), 40 => node_obj(q.parent),
        28, 42 => { if q.name < 0 { return nul(); } let t = txt(q.name); let c = position(t, ':'); if k == 28 { st(if c >= 0 { mk(t[c + 1..]) } else { q.name }) } else { st(if c >= 0 { mk(t[..c]) } else { 0 }) } },
        30 => { if q.name < 0 { return nul(); } let t = txt(q.name); let c = position(t, ':'); push(st(if c >= 0 { mk(t[..c]) } else { 0 })); let r = xml_fn2(this); if r.t == UND { st(0) } else { r } },
        34 => if q.name >= 0 { st(q.name) } else { nul() }, 35 => { let s = ns(a, 0); nodes[n].name = s; un() },
        36 => int(q.kind),
        38 => if q.value >= 0 { st(q.value) } else { nul() }, 39 => { let s = ns(a, 0); nodes[n].value = s; un() },
        60 => if q.doct >= 0 { st(q.doct) } else { un() }, 61 => { let s = ns(a, 0); nodes[n].doct = s; un() },
        62 => if q.decl >= 0 { st(q.decl) } else { un() }, 63 => { let s = ns(a, 0); nodes[n].decl = s; un() },
        _ => un(),
    }
}
recursive fn xml_fn2(this: V) -> V { let r = xml_fn(2, this, mark_args(1), false); pop(); r }
fn is_ancestor(x: i64, n: i64) -> bool { var p = n; while p >= 0 { if p == x { return true; } p = nodes[p].parent; } false }

// ---- LoadVars -------------------------------------------------------------------------------------------------

// "a=1&b=2" into fields of o.
fn decode_vars(o: i64, s: i64) {
    each_split(txt(s), '&') {
        if it.len > 0 {
            let k, v, ok = split_once(it, '=');
            set(o, at(txt(unplus(k))), st(unplus(v)));
        }
    };
}
fn unplus(b: const u8[:]) -> i32 { var o: u8[>..] = []; for c in b { o.push(if c == '+' { ' ' } else { c }); } return unescape_text(o); }
fn vars_text(o: i64) -> i32 {
    let b = stk.len;
    let n = push_keys(o, false);
    var r = a_empty;
    var i = b;
    while i < b + n {
        let v = get(o, stk[i].i); let s = to_s(v);
        if i > b { r = scat(r, mk("&")); }
        r = scat(r, escape_text(txt(stk[i].i))); r = scat(r, mk("=")); r = scat(r, escape_text(txt(s)));
        i++;
    }
    stk.resize(b);
    r
}
fn vars_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR { return this; }
    let o = me_of(this);
    if o < 0 { return un(); }
    match k {
        0 => { if a.n == 0 { return boo(false); } let u = ns(a, 0); set(o, at("loaded"), boo(false)); setn(o, "_bytesLoaded", int(0)); request(LD_DATA, -1, o, u); boo(true) },
        1 => boo(true),
        2 => { let u = ns(a, 0); let t = deref(arg(a, 1)); if t >= 0 { set(t, at("loaded"), boo(false)); setn(t, "_bytesLoaded", int(0)); request(LD_DATA, -1, t, u); } boo(t >= 0) },
        3 => { let s = ns(a, 0); decode_vars(o, s); un() },
        4 => { let v = getn(o, "_bytesLoaded"); v }, 5 => { let v = getn(o, "_bytesTotal"); v },
        6 => { let s = vars_text(o); st(s) },
        8 => {
            let v = arg(a, 0);
            let ok = v.t != UND;
            if ok { let s = to_s(v); decode_vars(o, s); }
            set(o, at("loaded"), boo(ok));
            push(boo(ok));
            call_method(o, at("onLoad"), mark_args(1), 0);
            un()
        },
        _ => un(),
    }
}
fn loader_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if this.t != OBJ { return un(); }
    if k == CTOR { let l = new_array(); apush(l, this); def(this.i, at("_listeners"), ob(l), F_HIDE); return this; }
    match k {
        0 => {
            if a.n < 2 { return un(); }
            let u = ns(a, 0); let t = arg(a, 1);
            var d = -1;
            if t.t == NUM { d = make_level(to_i32(t.n)); } else { d = find_target(t, target_or_root(), false); }
            if d < 0 { return boo(false); }
            request(LD_CLIP, d, this.i, u);
            boo(true)
        },
        1 => { let d = find_target(arg(a, 0), target_or_root(), false); if d >= 0 { unload_clip(d); } boo(d >= 0) },
        2 => {
            let d = find_target(arg(a, 0), target_or_root(), false);
            let r = new_proto();
            if d >= 0 { let n = movies[dos[d].movie].raw_len; def(r, at("bytesTotal"), int(n), 0); def(r, at("bytesLoaded"), int(n), 0); }
            ob(r)
        },
        _ => un(),
    }
}

// ---- flash.geom ---------------------------------------------------------------------------------------------------

fn new_of(slot: i64) -> i64 { new_obj(K_PLAIN, ob(protos[slot])) }
fn put_xy(o: i64, x: V, y: V) { set(o, a_x, x); set(o, a_y, y); }
fn new_point(x: f64, y: f64) -> V { let o = new_of(PR_POINT); put_xy(o, num(x), num(y)); ob(o) }
fn new_rect(x: f64, y: f64, w: f64, h: f64) -> V { let o = new_of(PR_RECT); put_xy(o, num(x), num(y)); set(o, a_width, num(w)); set(o, a_height, num(h)); ob(o) }
fn gx(v: V) -> f64 { let o = deref(v); if o < 0 { NAN } else { to_num(get(o, a_x)) } }
fn gy(v: V) -> f64 { let o = deref(v); if o < 0 { NAN } else { to_num(get(o, a_y)) } }
struct R4 { x: f64, y: f64, w: f64, h: f64 }
fn r4(v: V) -> R4 { let o = deref(v); if o < 0 { return R4 { NAN, NAN, NAN, NAN }; } let x = to_num(get(o, a_x)); let y = to_num(get(o, a_y)); let w = to_num(get(o, a_width)); let h = to_num(get(o, a_height)); R4 { x, y, w, h } }
fn join3(parts: V[:]) -> i32 { var r = a_empty; for p in parts { let s = to_s(p); r = scat(r, s); } r }
fn sum(x: V, y: V) -> V {                      // + as scripts have it, which joins strings
    if x.t == STR || y.t == STR { let p = to_s(x); let q = to_s(y); return st(scat(p, q)); }
    let p = to_num(x); let q = to_num(y); num(p + q)
}
fn point_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { if this.t != OBJ { return un(); } if a.n == 0 { put_xy(this.i, int(0), int(0)); } else { put_xy(this.i, arg(a, 0), arg(a, 1)); } return this; }
    let p = arg(a, 0); let q = arg(a, 1);
    if k == 7 { let dx = gx(q) - gx(p); let dy = gy(q) - gy(p); return num(sqrt(dx * dx + dy * dy)); }
    if k == 8 { let l = to_num(p); let t = to_num(q); return new_point(l * cos(t), l * sin(t)); }
    if k == 9 { if a.n < 3 { return new_point(NAN, NAN); } let f = nn(a, 2); let ax = gx(p); let ay = gy(p); let bx = gx(q); let by = gy(q); return new_point(bx - (bx - ax) * f, by - (by - ay) * f); }
    let o = me_of(this);
    if o < 0 { return un(); }
    let x = get(o, a_x); let y = get(o, a_y);
    match k {
        0 => { let r = new_of(PR_POINT); put_xy(r, x, y); ob(r) },
        1 => { let u = sum(x, p); let v = sum(y, q); put_xy(o, u, v); un() },
        2 => { let t = deref(p); if t < 0 || !instance_of(p, raw(raw(raw(global_obj, at("flash")).i, at("geom")).i, at("Point"))) { return boo(false); } let u = get(t, a_x); let v = get(t, a_y); boo(equal(x, u) && equal(y, v)) },
        3 => { let u = gx(p); let v = gy(p); new_point(to_num(x) - u, to_num(y) - v) },
        4 => { let t = deref(p); let u = if t < 0 { un() } else { get(t, a_x) }; let v = if t < 0 { un() } else { get(t, a_y) }; let r = new_of(PR_POINT); let s = sum(x, u); let w = sum(y, v); put_xy(r, s, w); ob(r) },
        5 => { let l = to_num(p); let u = to_num(x); let v = to_num(y); let c = sqrt(u * u + v * v); if c > 0.0 { put_xy(o, num(u / c * l), num(v / c * l)); } un() },
        6 => st(join3([txtv("(x="), x, txtv(", y="), y, txtv(")")])),
        20 => { let u = to_num(x); let v = to_num(y); num(sqrt(u * u + v * v)) },
        _ => un(),
    }
}
fn rect_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR {
        if this.t != OBJ { return un(); }
        if a.n == 0 { put_xy(this.i, int(0), int(0)); set(this.i, a_width, int(0)); set(this.i, a_height, int(0)); }
        else { put_xy(this.i, arg(a, 0), arg(a, 1)); set(this.i, a_width, arg(a, 2)); set(this.i, a_height, arg(a, 3)); }
        return this;
    }
    let o = me_of(this);
    if o < 0 { return un(); }
    let p = arg(a, 0);
    let r = r4(ob(o));
    fn setwh(o: i64, w: f64, h: f64) { set(o, a_width, num(w)); set(o, a_height, num(h)); }
    match k {
        0 => { let c = new_of(PR_RECT); put_xy(c, get(o, a_x), get(o, a_y)); set(c, a_width, get(o, a_width)); set(c, a_height, get(o, a_height)); ob(c) },
        1 => { put_xy(o, int(0), int(0)); setwh(o, 0.0, 0.0); un() },
        2 => boo(!(r.w > 0.0) || !(r.h > 0.0)),
        3, 4 => { let dx = if k == 3 { nn(a, 0) } else { gx(p) }; let dy = if k == 3 { nn(a, 1) } else { gy(p) }; put_xy(o, num(r.x - dx), num(r.y - dy)); setwh(o, r.w + 2.0 * dx, r.h + 2.0 * dy); un() },
        5, 6 => { let dx = if k == 5 { nn(a, 0) } else { gx(p) }; let dy = if k == 5 { nn(a, 1) } else { gy(p) }; put_xy(o, num(r.x + dx), num(r.y + dy)); un() },
        7, 8 => {
            let x = if k == 7 { nn(a, 0) } else { gx(p) }; let y = if k == 7 { nn(a, 1) } else { gy(p) };
            if is_nan(x) || is_nan(y) { return un(); }
            boo(x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h)
        },
        9 => { let q = r4(p); if is_nan(q.x + q.y + q.w + q.h) { return un(); } let x1 = q.x + q.w; let y1 = q.y + q.h; boo(q.x >= r.x && q.y >= r.y && x1 > r.x && y1 > r.y && q.x < r.x + r.w && q.y < r.y + r.h && x1 <= r.x + r.w && y1 <= r.y + r.h) },
        10, 11 => {
            let q = r4(p);
            let x0 = max(r.x, q.x); let y0 = max(r.y, q.y); let x1 = min(r.x + r.w, q.x + q.w); let y1 = min(r.y + r.h, q.y + q.h);
            let hit = !is_nan(q.x + q.y + q.w + q.h) && x1 > x0 && y1 > y0;
            if k == 11 { return boo(hit); }
            if hit { new_rect(x0, y0, x1 - x0, y1 - y0) } else { new_rect(0.0, 0.0, 0.0, 0.0) }
        },
        12 => { let q = r4(p); let x0 = min(r.x, q.x); let y0 = min(r.y, q.y); new_rect(x0, y0, max(r.x + r.w, q.x + q.w) - x0, max(r.y + r.h, q.y + q.h) - y0) },
        13 => { let q = r4(p); boo(p.t == OBJ && r.x == q.x && r.y == q.y && r.w == q.w && r.h == q.h) },
        14 => st(join3([txtv("(x="), get(o, a_x), txtv(", y="), get(o, a_y), txtv(", w="), get(o, a_width), txtv(", h="), get(o, a_height), txtv(")")])),
        20 => get(o, a_x), 21 => { let v = to_num(p); set(o, a_width, num(r.w + r.x - v)); set(o, a_x, p); un() },
        22 => sum(get(o, a_x), get(o, a_width)), 23 => { set(o, a_width, num(to_num(p) - r.x)); un() },
        24 => get(o, a_y), 25 => { let v = to_num(p); set(o, a_height, num(r.h + r.y - v)); set(o, a_y, p); un() },
        26 => sum(get(o, a_y), get(o, a_height)), 27 => { set(o, a_height, num(to_num(p) - r.y)); un() },
        28 => { let q = new_of(PR_POINT); put_xy(q, get(o, a_width), get(o, a_height)); ob(q) }, 29 => { let q = deref(p); set(o, a_width, get(q, a_x)); set(o, a_height, get(q, a_y)); un() },
        30 => { let q = new_of(PR_POINT); put_xy(q, get(o, a_x), get(o, a_y)); ob(q) },
        31 => { let x = gx(p); let y = gy(p); setwh(o, r.w + r.x - x, r.h + r.y - y); let q = deref(p); put_xy(o, get(q, a_x), get(q, a_y)); un() },
        32 => new_point(r.x + r.w, r.y + r.h),
        33 => { let x = gx(p); let y = gy(p); setwh(o, x - r.x, y - r.y); un() },
        _ => un(),
    }
}
fn get_mat(o: i64) -> Mat { let a = to_num(getn(o, "a")); let b = to_num(getn(o, "b")); let c = to_num(getn(o, "c")); let d = to_num(getn(o, "d")); let x = to_num(getn(o, "tx")); let y = to_num(getn(o, "ty")); Mat { a, b, c, d, x, y } }
fn put_mat(o: i64, m: Mat) { setn(o, "a", num(m.a)); setn(o, "b", num(m.b)); setn(o, "c", num(m.c)); setn(o, "d", num(m.d)); setn(o, "tx", num(m.tx)); setn(o, "ty", num(m.ty)); }
fn new_matrix(m: Mat) -> V { let o = new_of(PR_MATRIX); put_mat(o, m); ob(o) }
fn matrix_fn(k: i64, this: V, a: Ar) -> V {
    let o = me_of(this);
    if o < 0 { return un(); }
    if k == CTOR {
        if a.n == 0 { put_mat(o, Mat {}); }
        else { setn(o, "a", arg(a, 0)); setn(o, "b", arg(a, 1)); setn(o, "c", arg(a, 2)); setn(o, "d", arg(a, 3)); setn(o, "tx", arg(a, 4)); setn(o, "ty", arg(a, 5)); }
        return this;
    }
    if k == 11 {
        return st(join3([txtv("(a="), getn(o, "a"), txtv(", b="), getn(o, "b"), txtv(", c="), getn(o, "c"), txtv(", d="), getn(o, "d"), txtv(", tx="), getn(o, "tx"), txtv(", ty="), getn(o, "ty"), txtv(")")]));
    }
    if k == 10 { let r = new_of(PR_MATRIX); setn(r, "a", getn(o, "a")); setn(r, "b", getn(o, "b")); setn(r, "c", getn(o, "c")); setn(r, "d", getn(o, "d")); setn(r, "tx", getn(o, "tx")); setn(r, "ty", getn(o, "ty")); return ob(r); }
    if k == 2 { put_mat(o, Mat {}); return un(); }
    let m = if k == 3 || k == 4 { Mat {} } else { get_mat(o) };
    match k {
        0 => { let q = deref(arg(a, 0)); if q >= 0 { let n = get_mat(q); put_mat(o, mul(n, m)); } un() },
        1 => { let i, ok = invert(m); put_mat(o, if ok { i } else { Mat {} }); un() },
        3 => {
            let sx = nn(a, 0); let sy = nn(a, 1); let r = if a.n > 2 { nn(a, 2) } else { 0.0 }; let x = if a.n > 3 { nn(a, 3) } else { 0.0 }; let y = if a.n > 4 { nn(a, 4) } else { 0.0 };
            let c = cos(r); let s = sin(r);
            put_mat(o, Mat { c * sx, s * sy, -s * sx, c * sy, x, y });
            un()
        },
        4 => {
            let w = nn(a, 0); let h = nn(a, 1); let r = if a.n > 2 { nn(a, 2) } else { 0.0 }; let x = if a.n > 3 { nn(a, 3) } else { 0.0 }; let y = if a.n > 4 { nn(a, 4) } else { 0.0 };
            let c = cos(r); let s = sin(r);
            put_mat(o, Mat { c * w / 1638.4, s * h / 1638.4, -s * w / 1638.4, c * h / 1638.4, x + w * 0.5, y + h * 0.5 });
            un()
        },
        5 => { let r = nn(a, 0); let c = cos(r); let s = sin(r); put_mat(o, mul(Mat { c, s, -s, c, 0.0, 0.0 }, m)); un() },
        6 => { let x = nn(a, 0); let y = nn(a, 1); put_mat(o, mul(Mat { tx: x, ty: y }, m)); un() },
        7 => { let x = nn(a, 0); let y = nn(a, 1); put_mat(o, mul(Mat { a: x, d: y }, m)); un() },
        8, 9 => { let x = gx(arg(a, 0)); let y = gy(arg(a, 0)); if k == 8 { new_point(px(m, x, y), py(m, x, y)) } else { new_point(m.a * x + m.c * y, m.b * x + m.d * y) } },
        _ => un(),
    }
}
struct CxObj { c: Cx }
var cxs: Cx[>..];
fn new_cx(c: Cx) -> V { let o = new_obj(K_CXFORM, ob(protos[PR_CXFORM])); cxs.push(c); objs[o].a = (cxs.len - 1) as! i32; ob(o) }
fn cxform_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if this.t != OBJ { return un(); }
    let o = this.i;
    if k == CTOR {
        var c = Cx {};
        if a.n >= 8 { c = Cx { nn(a, 0), nn(a, 1), nn(a, 2), nn(a, 3), nn(a, 4), nn(a, 5), nn(a, 6), nn(a, 7) }; }
        cxs.push(c);
        objs[o].kind = K_CXFORM; objs[o].a = (cxs.len - 1) as! i32;
        return this;
    }
    if objs[o].kind != K_CXFORM { return un(); }
    let i = objs[o].a;
    if k == 0 { let q = deref(arg(a, 0)); if q >= 0 && objs[q].kind == K_CXFORM { cxs[i] = mulcx(cxs[i], cxs[objs[q].a]); } return un(); }
    let c = cxs[i];
    if k == 1 { return st(join3([txtv("(redMultiplier="), num(c.rm), txtv(", greenMultiplier="), num(c.gm), txtv(", blueMultiplier="), num(c.bm), txtv(", alphaMultiplier="), num(c.am), txtv(", redOffset="), num(c.ra), txtv(", greenOffset="), num(c.ga), txtv(", blueOffset="), num(c.ba), txtv(", alphaOffset="), num(c.aa), txtv(")")])); }
    if k & 1 == 0 {
        return match k { 20 => num(c.rm), 22 => num(c.gm), 24 => num(c.bm), 26 => num(c.am), 28 => num(c.ra), 30 => num(c.ga), 32 => num(c.ba), 34 => num(c.aa), _ => int(((to_i32(c.ra) << 16) | (to_i32(c.ga) << 8) | to_i32(c.ba)) as! i32) };
    }
    let v = nn(a, 0);
    match k {
        21 => { cxs[i].rm = v; }, 23 => { cxs[i].gm = v; }, 25 => { cxs[i].bm = v; }, 27 => { cxs[i].am = v; }, 29 => { cxs[i].ra = v; }, 31 => { cxs[i].ga = v; }, 33 => { cxs[i].ba = v; }, 35 => { cxs[i].aa = v; },
        _ => { let n = to_i32(v); cxs[i].rm = 0.0; cxs[i].gm = 0.0; cxs[i].bm = 0.0; cxs[i].ra = (n >> 16 & 255) as f64; cxs[i].ga = (n >> 8 & 255) as f64; cxs[i].ba = (n & 255) as f64; },
    }
    un()
}
fn new_transform(d: i64) -> V { let o = new_obj(K_TRANSFORM, ob(protos[PR_TRANSFORM])); objs[o].a = dos[d].obj; ob(o) }
fn stage_cx(d0: i64) -> Cx { var c = dos[d0].cx; var d = dos[d0].parent; while d > 0 { c = mulcx(dos[d].cx, c); d = dos[d].parent; } c }
fn px_mat(m: Mat) -> Mat { var n = m; n.tx /= 20.0; n.ty /= 20.0; n }
fn trans_fn(k: i64, this: V, a: Ar) -> V {
    if this.t != OBJ { return un(); }
    if k == CTOR { let d = obj_disp(deref(arg(a, 0))); if d < 0 { return un(); } objs[this.i].kind = K_TRANSFORM; objs[this.i].a = dos[d].obj; return this; }
    if objs[this.i].kind != K_TRANSFORM { return un(); }
    let d = obj_disp(live(objs[this.i].a));
    if d < 0 { return un(); }
    match k {
        0 => new_matrix(px_mat(dos[d].mat)),
        1 => { let q = deref(arg(a, 0)); if q >= 0 { var m = get_mat(q); m.tx = twips(m.tx); m.ty = twips(m.ty); if is_finite(m.a + m.b + m.c + m.d) { set_matrix(d, m); dos[d].moved = true; } } un() },
        2 => new_matrix(px_mat(to_stage(d))),
        4 => new_cx(dos[d].cx),
        5 => { let q = deref(arg(a, 0)); if q >= 0 && objs[q].kind == K_CXFORM { dos[d].cx = cxs[objs[q].a]; dos[d].moved = true; } un() },
        6 => new_cx(stage_cx(d)),
        8 => { let b = bounds_in(d, to_stage(d)); if valid(b) { new_rect(floor(b.x0 / 20.0), floor(b.y0 / 20.0), ceil((b.x1 - b.x0) / 20.0), ceil((b.y1 - b.y0) / 20.0)) } else { new_rect(0.0, 0.0, 0.0, 0.0) } },
        _ => un(),
    }
}
fn copy_transform(d: i64, v: V) {
    let o = deref(v);
    if o < 0 || objs[o].kind != K_TRANSFORM { return; }
    let s = obj_disp(live(objs[o].a));
    if s >= 0 { set_matrix(d, dos[s].mat); dos[d].cx = dos[s].cx; dos[d].moved = true; }
}

// ---- filters ----------------------------------------------------------------------------------------------------------

fn new_filter_obj(f: Filter) -> V {
    let slot = match f.kind { 0 => 1, 1 => 2, 2 => 3, 3 => 4, _ => 5 };
    let o = new_obj(K_FILTER, ob(protos[PR_FILTER + slot]));
    filters.push(f);
    objs[o].a = (filters.len - 1) as! i32;
    ob(o)
}
fn filter_array(h: i64) -> V { let r = new_array(); var f = h; while f >= 0 { var q = filters[f]; let n = q.next; q.next = -1; if q.kind != 5 { apush(r, new_filter_obj(q)); } f = n; } ob(r) }
fn filters_of(v: V) -> i32 {
    let o = deref(v);
    if o < 0 { return -1; }
    var head = -1; var tail = -1;
    for i in alen(o) {
        let e = deref(aget(o, i));
        if e < 0 || objs[e].kind != K_FILTER { continue; }
        filters.push(filters[objs[e].a]);
        let n = filters.len - 1;
        filters[n].next = -1;
        if head < 0 { head = n; } else { filters[tail].next = n as! i32; }
        tail = n;
    }
    head as! i32
}
fn cfl(v: f64, lo: f64, hi: f64) -> f32 { clamp(if is_nan(v) { 0.0 } else { v }, lo, hi) as f32 }
fn filter_fn(k: i64, this: V, a: Ar) -> V {
    if this.t != OBJ { return un(); }
    let o = this.i;
    if k >= 240 && k < 245 {
        let kind = match k - 240 { 0 => 0, 1 => 1, 2 => 2, 3 => 3, _ => 6 };
        var f = Filter { kind: kind as! u8, color: 0xFF000000, color2: 0xFF000000, bx: 4.0, by: 4.0, angle: 0.7853982, dist: 4.0, strength: 1.0, quality: 1, mat: [0.0; 20], next: -1, .. };
        if kind == 2 { f.color = 0xFFFF0000; f.bx = 6.0; f.by = 6.0; f.strength = 2.0; f.dist = 0.0; }
        if kind == 3 { f.color = 0xFFFFFFFF; f.inner = true; }
        if kind == 6 { for i in 4 { f.mat[i * 6] = 1.0; } }
        objs[o].kind = K_FILTER;
        filters.push(f);
        objs[o].a = (filters.len - 1) as! i32;
        for i in a.n {
            // Constructor orders, as indexes into the accessor lists.
            let p = match k - 240 { 0 => match i { 0 => 0, 1 => 1, 2 => 2, 3 => 3, 4 => 7, 5 => 8, 6 => 9, 7 => 4, 8 => 5, 9 => 6, _ => 10 }, 1 => i, 2 => match i { 0 => 0, 1 => 1, 2 => 5, 3 => 6, 4 => 7, 5 => 2, 6 => 3, _ => 4 }, 3 => match i { 0 => 0, 1 => 1, 2 => 2, 3 => 3, 4 => 4, 5 => 5, 6 => 9, 7 => 10, 8 => 7, 9 => 6, 10 => 11, _ => 8 }, _ => 0 };
            if arg(a, i).t != UND { filter_prop(o, k - 240, p, true, arg(a, i)); }
        }
        return this;
    }
    if objs[o].kind != K_FILTER { return un(); }
    if k == 0 { return new_filter_obj(filters[objs[o].a]); }
    let c = (k - 10) / 30;
    let r = (k - 10) % 30;
    filter_prop(o, c, r / 2, r & 1 == 1, arg(a, 0))
}
fn filter_prop(o: i64, c: i64, p0: i64, put: bool, v: V) -> V {
    // Map each class's list to one set of names: 0 distance 1 angle 2 color 3 alpha 4 quality 5 inner 6 knockout 7 blurX 8 blurY 9 strength 10 hide 11 color2 12 alpha2 13 type 14 matrix
    let p = match c { 0 => p0, 1 => match p0 { 0 => 7, 1 => 8, _ => 4 }, 2 => match p0 { 0 => 2, 1 => 3, 2 => 4, 3 => 5, 4 => 6, 5 => 7, 6 => 8, _ => 9 },
                      3 => match p0 { 0 => 0, 1 => 1, 2 => 2, 3 => 3, 4 => 11, 5 => 12, 6 => 4, 7 => 9, 8 => 6, 9 => 7, 10 => 8, _ => 13 }, _ => 14 };
    if put {
        if p == 14 { let m = deref(v); if m >= 0 { for i in 20 { let e = aget(m, i); let n = to_num(e); filters[objs[o].a].mat[i] = if is_nan(n) { 0.0 } else { n as f32 }; } } return un(); }
        if p == 13 { let s = to_s(v); let f .= filters[objs[o].a]; f.ontop = txt(s) == "full"; f.inner = txt(s) == "inner"; return un(); }
        if p == 5 || p == 6 || p == 10 { let b = to_bool(v); let f .= filters[objs[o].a]; if p == 5 { f.inner = b; } else if p == 6 { f.knockout = b; } else { f.hide = b; } return un(); }
        let n = to_num(v);
        let f .= filters[objs[o].a];
        match p {
            0 => { f.dist = cfl(n, -1.0e6, 1.0e6); }, 1 => { f.angle = cfl(radians(n % 360.0), -7.0, 7.0); }, 2 => { f.color = f.color & 0xFF000000 | (to_i32(n) & 0xFFFFFF) as! u32; },
            3 => { f.color = f.color & 0xFFFFFF | (cfl(n, 0.0, 1.0) * 255.0) as! u32 << 24; }, 4 => { f.quality = clamp(to_i32(n), 0, 15) as! u8; }, 7 => { f.bx = cfl(n, 0.0, 255.0); }, 8 => { f.by = cfl(n, 0.0, 255.0); },
            9 => { f.strength = cfl(n, 0.0, 255.0); }, 11 => { f.color2 = f.color2 & 0xFF000000 | (to_i32(n) & 0xFFFFFF) as! u32; }, 12 => { f.color2 = f.color2 & 0xFFFFFF | (cfl(n, 0.0, 1.0) * 255.0) as! u32 << 24; }, _ => {},
        }
        return un();
    }
    let f = filters[objs[o].a];
    match p {
        0 => num(f.dist), 1 => num(degrees(f.angle as f64)), 2 => int(f.color & 0xFFFFFF), 3 => num((f.color >> 24) / 255.0), 4 => int(f.quality), 5 => boo(f.inner), 6 => boo(f.knockout), 7 => num(f.bx), 8 => num(f.by), 9 => num(f.strength),
        10 => boo(f.hide), 11 => int(f.color2 & 0xFFFFFF), 12 => num((f.color2 >> 24) / 255.0), 13 => txtv(if f.ontop { "full" } else if f.inner { "inner" } else { "outer" }),
        14 => { let r = new_array(); for i in 20 { apush(r, num(f.mat[i])); } ob(r) },
        _ => un(),
    }
}

// ---- BitmapData -----------------------------------------------------------------------------------------------------------

fn bmp_of(v: V) -> i64 { let o = deref(v); if o >= 0 && objs[o].kind == K_BMPDATA && !bmps[objs[o].a].dead { objs[o].a } else { -1 } }
fn new_bmp_obj(b: i64) -> V { let o = new_obj(K_BMPDATA, ob(protos[PR_BMPDATA])); objs[o].a = b as! i32; ob(o) }
struct IR { x: i64, y: i64, x1: i64, y1: i64 }
fn int_rect(v: V, b: i64) -> IR { let r = r4(v); let x = to_i32(r.x); let y = to_i32(r.y); IR { x, y, x + to_i32(r.w), y + to_i32(r.h) } }
fn clip_ir(r: IR, b: i64) -> IR { IR { clamp(r.x, 0, bmps[b].w), clamp(r.y, 0, bmps[b].h), clamp(r.x1, 0, bmps[b].w), clamp(r.y1, 0, bmps[b].h) } }
fn argb(v: V, b: i64) -> u32 { let c = to_int(v) as! u32; premul(if bmps[b].alpha { c } else { c | 0xFF000000 }) }
fn is_rect(v: V) -> bool { let o = deref(v); o >= 0 && find_prop(o, a_x, true) >= 0 && find_prop(o, a_y, true) >= 0 && find_prop(o, a_width, true) >= 0 && find_prop(o, a_height, true) >= 0 }
const BMP_ARGS: i64[24] = [0, 0, 2, 5, 3, 0, 0, 2, 3, 2, 2, 2, 2, 3, 6, 1, 4, 6, 4, 2, 3, 3, 5, 1];
fn bitmap_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR {
        if this.t != OBJ { return un(); }
        let w = ni(a, 0); let h = ni(a, 1);
        if w <= 0 || h <= 0 || w > 8191 || h > 8191 || w * h > 16777215 { return un(); }
        let alpha = a.n < 3 || to_bool(arg(a, 2));
        let c = if a.n > 3 { ni(a, 3) as! u32 } else { 0xFFFFFFFF };
        objs[this.i].kind = K_BMPDATA;
        objs[this.i].a = new_bmp(w, h, alpha, premul(if alpha { c } else { c | 0xFF000000 })) as! i32;
        return this;
    }
    if k == 24 {
        let s = ns(a, 0);
        let c = find_export(dos[A.base].movie, txt(s), true);
        let b = char_bmp(c);
        return if b >= 0 { new_bmp_obj(copy_bmp(b)) } else { un() };
    }
    let b = bmp_of(this);
    if b < 0 || k < 24 && a.n < BMP_ARGS[k] { return int(-1); }
    if k == 0 || k == 3 || k == 4 || k == 14 || k == 16 || k == 18 || k == 22 {
        // These read another bitmap: -3 if it is gone, -2 if it never was one.
        let s = deref(arg(a, 0));
        if s < 0 || objs[s].kind != K_BMPDATA { return int(-2); }
        if bmps[objs[s].a].dead { return int(-3); }
        if k != 0 && !is_rect(arg(a, 1)) { return int(-4); }
    }
    if k == 7 && !is_rect(arg(a, 0)) { return int(-1); }
    if k == 2 && !is_rect(arg(a, 0)) { return int(-2); }
    let q = bmps[b];
    match k {
        1 => new_bmp_obj(copy_bmp(b)),
        5 => { free_bmp(b); un() },
        40 => int(q.w), 42 => int(q.h), 44 => new_rect(0.0, 0.0, q.w as f64, q.h as f64), 46 => boo(q.alpha),
        11, 12 => { let x = ni(a, 0); let y = ni(a, 1); if x < 0 || y < 0 || x >= q.w || y >= q.h { return int(0); } let c = unpremul(pix[q.off + y * q.w + x]); if k == 11 { int(c & 0xFFFFFF) } else { int(c as! i32) } },
        20, 21 => { let x = ni(a, 0); let y = ni(a, 1); let c = ni(a, 2) as! u32; if x >= 0 && y >= 0 && x < q.w && y < q.h { let p .= pix[q.off + y * q.w + x]; p = premul(if k == 20 { c & 0xFFFFFF | (p >> 24) << 24 } else if q.alpha { c } else { c | 0xFF000000 }); } int(0) },
        7 => { let r = clip_ir(int_rect(arg(a, 0), b), b); let c = argb(arg(a, 1), b); for y in r.y..r.y1 { for x in r.x..r.x1 { pix[q.off + y * q.w + x] = c; } } int(0) },
        8 => {
            let x = ni(a, 0); let y = ni(a, 1); let c = argb(arg(a, 2), b);
            if x < 0 || y < 0 || x >= q.w || y >= q.h { return int(0); }
            let from = pix[q.off + y * q.w + x];
            if from == c { return int(0); }
            let base = fill_stack.len;
            fill_stack.push((y * q.w + x) as! i32);
            while fill_stack.len > base {
                let i = fill_stack.pop();
                if pix[q.off + i] != from { continue; }
                pix[q.off + i] = c;
                let cx = i % q.w;
                if cx > 0 { fill_stack.push(i - 1); } if cx + 1 < q.w { fill_stack.push(i + 1); }
                if i >= q.w { fill_stack.push((i - q.w) as! i32); } if i + q.w < q.w * q.h { fill_stack.push((i + q.w) as! i32); }
            }
            int(1)
        },
        4 => {
            let s = bmp_of(arg(a, 0));
            if s < 0 { return int(0); }
            let r = int_rect(arg(a, 1), s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            let al = if a.n > 3 { bmp_of(arg(a, 3)) } else { -1 };
            var ax = r.x; var ay = r.y;
            if al >= 0 && a.n > 4 && arg(a, 4).t == OBJ { ax = to_i32(gx(arg(a, 4))); ay = to_i32(gy(arg(a, 4))); }
            let merge = a.n > 5 && to_bool(arg(a, 5)) || !q.alpha;
            copy_pixels(b, s, r, dx, dy, al, ax, ay, merge);
            int(0)
        },
        2 => {
            let r = clip_ir(int_rect(arg(a, 0), b), b); let t = deref(arg(a, 1));
            if t < 0 || objs[t].kind != K_CXFORM { return int(0); }
            let c = cxs[objs[t].a];
            for y in r.y..r.y1 { for x in r.x..r.x1 { let p .= pix[q.off + y * q.w + x]; let n = premul(cx_color(unpremul(p), c)); p = if q.alpha { n } else { n | 0xFF000000 }; } }
            int(-1)
        },
        3 => {
            let s = bmp_of(arg(a, 0));
            if s < 0 { return int(0); }
            let r = clip_ir(int_rect(arg(a, 1), s), s); let r0 = int_rect(arg(a, 1), s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            fn sh(c: i64) -> i64 { match c { 1 => 16, 2 => 8, 4 => 0, 8 => 24, _ => -1 } }
            let sc = sh(ni(a, 3)); let dc = sh(ni(a, 4));
            if sc < 0 || dc < 0 { return int(0); }
            let m = 0xFF as u32 << dc;
            for y in r.y..r.y1 { for x in r.x..r.x1 {
                let tx = x - r0.x + dx; let ty = y - r0.y + dy;
                if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
                let v = unpremul(pix[bmps[s].off + y * bmps[s].w + x]) >> sc & 255;
                let p .= pix[q.off + ty * q.w + tx];
                p = premul(unpremul(p) & ~m | v << dc);
            } }
            int(-1)
        },
        6 => {
            let s = arg(a, 0); let so = deref(s);
            if so >= 0 && objs[so].kind == K_BMPDATA { if bmps[objs[so].a].dead { return int(-3); } }
            else if s.t != STR && obj_disp(so) < 0 { return int(-2); }
            draw_into(b, a);
            int(0)
        },
        0 => {
            let s = bmp_of(arg(a, 0)); let f = deref(arg(a, 3));
            if s < 0 || f < 0 || objs[f].kind != K_FILTER { return int(-1); }
            var r = clip_ir(int_rect(arg(a, 1), s), s); if filters[objs[f].a].kind == FL_SHADER { r = IR { 0, 0, bmps[s].w, bmps[s].h }; }
            let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            let top = fb_top;
            let padd = filter_pad(filters[objs[f].a]) as i64;
            let w = r.x1 - r.x + 2 * padd; let h = r.y1 - r.y + 2 * padd;
            let sf = push_surf(w, h);
            for y in r.y..r.y1 { for x in r.x..r.x1 { fb[sf.off + (y - r.y + padd) * w + x - r.x + padd] = pix[bmps[s].off + y * bmps[s].w + x]; } }
            shade_ox = padd as f64; shade_oy = padd as f64;
            apply_filter(sf, filters[objs[f].a], 1.0);
            for y in h { for x in w { let tx = x - padd + dx; let ty = y - padd + dy; if tx >= 0 && ty >= 0 && tx < q.w && ty < q.h { let c = fb[sf.off + y * w + x]; pix[q.off + ty * q.w + tx] = if q.alpha { c } else { c | 0xFF000000 }; } } }
            fb_top = top;
            int(0)
        },
        10 => {
            let m = ni(a, 0) as! u32; let c = ni(a, 1) as! u32; let find_it = a.n < 3 || to_bool(arg(a, 2));
            var x0 = q.w; var y0 = q.h; var x1 = -1; var y1 = -1;
            for y in q.h { for x in q.w { if (unpremul(pix[q.off + y * q.w + x]) & m == c & m) == find_it { x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, x); y1 = max(y1, y); } } }
            if x1 < 0 { new_rect(0.0, 0.0, 0.0, 0.0) } else { new_rect(x0 as f64, y0 as f64, (x1 - x0 + 1) as f64, (y1 - y0 + 1) as f64) }
        },
        13 => {
            let x0 = to_i32(gx(arg(a, 0))); let y0 = to_i32(gy(arg(a, 0))); let th = (if a.n > 1 { ni(a, 1) } else { 1 }) & 255; let v = arg(a, 2);
            let s = bmp_of(v);
            let o = deref(v);
            if deref(arg(a, 0)) < 0 { return int(-2); }
            if o < 0 { return int(-3); }
            if objs[o].kind == K_BMPDATA && s < 0 { return int(-3); }
            if !has(o, a_x) && s < 0 { return int(-3); }
            fn solid_at(b: i64, x: i64, y: i64, t: i64) -> bool { let q = bmps[b]; x >= 0 && y >= 0 && x < q.w && y < q.h && (pix[q.off + y * q.w + x] >> 24) as i64 >= max(t, 1) }
            if s >= 0 {
                let x1 = to_i32(gx(arg(a, 3))); let y1 = to_i32(gy(arg(a, 3))); let t2 = (if a.n > 4 { ni(a, 4) } else { 1 }) & 255;
                for y in q.h { for x in q.w { if solid_at(b, x, y, th) && solid_at(s, x + x0 - x1, y + y0 - y1, t2) { return boo(true); } } }
                return boo(false);
            }
            if has(o, a_width) { let r = int_rect(v, b); for y in r.y - y0..r.y1 - y0 { for x in r.x - x0..r.x1 - x0 { if solid_at(b, x, y, th) { return boo(true); } } } return boo(false); }
            boo(solid_at(b, to_i32(gx(v)) - x0, to_i32(gy(v)) - y0, th))
        },
        14 => {
            let s = bmp_of(arg(a, 0));
            if s < 0 { return int(0); }
            let r0 = int_rect(arg(a, 1), s); let r = clip_ir(r0, s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            let mr = clamp(ni(a, 3), 0, 256) as! u32; let mg = clamp(ni(a, 4), 0, 256) as! u32; let mb = clamp(ni(a, 5), 0, 256) as! u32; let ma = (if a.n > 6 { clamp(ni(a, 6), 0, 256) } else { 0 }) as! u32;
            for y in r.y..r.y1 { for x in r.x..r.x1 {
                let tx = x - r0.x + dx; let ty = y - r0.y + dy;
                if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
                let u = unpremul(pix[bmps[s].off + y * bmps[s].w + x]);
                let p .= pix[q.off + ty * q.w + tx];
                let v = unpremul(p);
                fn mx(a: u32, b: u32, m: u32) -> u32 { ((a & 255) * m + (b & 255) * (256 - m)) / 256 }
                let n = premul(mx(u >> 24, v >> 24, ma) << 24 | mx(u >> 16, v >> 16, mr) << 16 | mx(u >> 8, v >> 8, mg) << 8 | mx(u, v, mb));
                p = if q.alpha { n } else { n | 0xFF000000 };
            } }
            int(-1)
        },
        15 => {
            let seed = ni(a, 0); let lo = if a.n > 1 { ni(a, 1) & 255 } else { 0 }; let hi = if a.n > 2 { ni(a, 2) & 255 } else { 255 }; let ch = if a.n > 3 { ni(a, 3) } else { 7 }; let gray = a.n > 4 && to_bool(arg(a, 4));
            var r = seed; if r <= 0 { r = max(1, -r + 1); }
            fn next(r: i64&) -> i64 { r = r * 16807 % 2147483647; r }
            for i in q.w * q.h {
                let span = max(1, hi - lo + 1);
                var c: u32 = 0;
                if gray { let g = (lo + next(r) % span) as! u32; c = g * 0x10101 | (if ch & 8 != 0 { (lo + next(r) % span) as! u32 << 24 } else { 0xFF000000 }); }
                else { if ch & 1 != 0 { c |= (lo + next(r) % span) as! u32 << 16; } if ch & 2 != 0 { c |= (lo + next(r) % span) as! u32 << 8; } if ch & 4 != 0 { c |= (lo + next(r) % span) as! u32; } c |= if ch & 8 != 0 { (lo + next(r) % span) as! u32 << 24 } else { 0xFF000000 }; }
                pix[q.off + i] = premul(if q.alpha { c } else { c | 0xFF000000 });
            }
            int(0)
        },
        17 => { perlin(b, a); int(0) },
        19 => {
            let dx = ni(a, 0); let dy = ni(a, 1);
            copy_pixels(b, b, IR { 0, 0, q.w, q.h }, dx, dy, -1, 0, 0, false);
            int(0)
        },
        22 => {
            let s = bmp_of(arg(a, 0));
            if s < 0 { return int(0); }
            let r0 = int_rect(arg(a, 1), s); let r = clip_ir(r0, s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            let op = ns(a, 3); let th = ni(a, 4) as! u32; let col = if a.n > 5 { ni(a, 5) as! u32 } else { 0 }; let mask = if a.n > 6 { ni(a, 6) as! u32 } else { 0xFFFFFFFF }; let cp = a.n > 7 && to_bool(arg(a, 7));
            let t = th & mask;
            var n = 0;
            let ops_ = txt(op);
            let w = if ops_ == "<" { 0 } else if ops_ == "<=" { 1 } else if ops_ == ">" { 2 } else if ops_ == ">=" { 3 } else if ops_ == "==" { 4 } else if ops_ == "!=" { 5 } else { return int(0); };
            for y in r.y..r.y1 { for x in r.x..r.x1 {
                let tx = x - r0.x + dx; let ty = y - r0.y + dy;
                if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
                let sp = pix[bmps[s].off + y * bmps[s].w + x];
                let v = unpremul(sp) & mask;
                let hit = match w { 0 => v < t, 1 => v <= t, 2 => v > t, 3 => v >= t, 4 => v == t, _ => v != t };
                let p .= pix[q.off + ty * q.w + tx];
                if hit { n++; p = premul(if q.alpha { col } else { col | 0xFF000000 }); } else if cp { p = if q.alpha { sp } else { sp | 0xFF000000 }; }
            } }
            int(n)
        },
        9 => { let r = r4(arg(a, 0)); let f = deref(arg(a, 1)); if f < 0 || objs[f].kind != K_FILTER { return int(0); } let g = filters[objs[f].a]; let p = if g.kind == 6 { 0.0 } else { ceil(max(g.bx, g.by) as f64) + abs(g.dist) }; new_rect(r.x - p, r.y - p, r.w + 2.0 * p, r.h + 2.0 * p) },
        16 => {
            let s = bmp_of(arg(a, 0));
            if s < 0 { return int(0); }
            let r0 = int_rect(arg(a, 1), s); let r = clip_ir(r0, s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            var m: u32[1024] = [0; 1024];
            for c in 4 { let o = deref(arg(a, 3 + c)); let sh = match c { 0 => 16, 1 => 8, 2 => 0, _ => 24 }; for i in 256 { m[c * 256 + i] = if o >= 0 { to_int(aget(o, i)) as! u32 } else { (i as! u32) << sh }; } }
            for y in r.y..r.y1 { for x in r.x..r.x1 {
                let tx = x - r0.x + dx; let ty = y - r0.y + dy;
                if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
                let c = unpremul(pix[bmps[s].off + y * bmps[s].w + x]);
                let n = m[c >> 16 & 255] + m[256 + (c >> 8 & 255)] + m[512 + (c & 255)] + m[768 + (c >> 24)];
                pix[q.off + ty * q.w + tx] = premul(if q.alpha { n } else { n | 0xFF000000 });
            } }
            int(-1)
        },
        23 => {
            let o = deref(arg(a, 0));
            if o < 0 || objs[o].kind != K_BMPDATA || bmps[objs[o].a].dead { return int(-2); }
            let t = bmps[objs[o].a];
            if t.w != q.w { return int(-3); }
            if t.h != q.h { return int(-4); }
            var same = true;
            for i in q.w * q.h { if pix[q.off + i] != pix[t.off + i] { same = false; break; } }
            if same { return int(0); }
            let r = new_bmp(q.w, q.h, true, 0);
            for i in q.w * q.h {
                let x = unpremul(pix[q.off + i]); let y = unpremul(pix[t.off + i]);
                fn df(x: u32, y: u32, s: i64) -> u32 { (((x >> s & 255) as i64 - (y >> s & 255) as i64) & 255) as! u32 << s }
                let c = if (x ^ y) & 0xFFFFFF != 0 { 0xFF000000 | df(x, y, 16) | df(x, y, 8) | df(x, y, 0) } else if x != y { df(x, y, 24) | 0xFFFFFF } else { 0 as u32 };
                pix[bmps[r].off + i] = premul(c);
            }
            new_bmp_obj(r)
        },
        18 => {                                // pixelDissolve: `n` pixels of the rectangle, scattered by the seed
            let s = bmp_of(arg(a, 0));
            let r0 = int_rect(arg(a, 1), s); let r = clip_ir(r0, s); let dx = to_i32(gx(arg(a, 2))); let dy = to_i32(gy(arg(a, 2)));
            let w = r.x1 - r.x; let h = r.y1 - r.y;
            if w <= 0 || h <= 0 { return int(0); }
            let total = w * h;
            let n = if a.n > 4 { clamp(ni(a, 4), 0, total) } else { total / 30 };
            let fill = if a.n > 5 { argb(arg(a, 5), b) } else { 0 };
            // A step coprime to the total visits every pixel once.
            var step = total / 2 + 7919;
            fn gcd(a: i64, b: i64) -> i64 { var x = a; var y = b; while y != 0 { let t = x % y; x = y; y = t; } x }
            while gcd(step, total) != 1 { step++; }
            var at_ = ni(a, 3) & 0x7FFFFFFF;
            for i in n {
                at_ = (at_ + step) % total;
                let x = r.x + at_ % w; let y = r.y + at_ / w;
                let tx = x - r0.x + dx; let ty = y - r0.y + dy;
                if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
                pix[q.off + ty * q.w + tx] = if s == b { fill } else { let c = pix[bmps[s].off + y * bmps[s].w + x]; if q.alpha { c } else { c | 0xFF000000 } };
            }
            int(at_)
        },
        _ => un(),
    }
}
var fill_stack: i32[>..<];
fn copy_bmp(b: i64) -> i64 {
    let q = bmps[b];
    let n = new_bmp(q.w, q.h, q.alpha, 0);
    let o = bmps[n].off;
    for i in q.w * q.h { pix[o + i] = pix[q.off + i]; }
    n
}
fn copy_pixels(b: i64, s: i64, r0: IR, dx: i64, dy: i64, al: i64, ax: i64, ay: i64, merge: bool) {
    let q = bmps[b]; let p = bmps[s];
    let r = clip_ir(r0, s);
    let up = b == s && (dy > r0.y || dy == r0.y && dx > r0.x);   // walk backwards when moving down over itself
    let w = r.x1 - r.x; let h = r.y1 - r.y;
    for jj in max(h, 0) { for ii in max(w, 0) {
        let j = if up { h - 1 - jj } else { jj }; let i = if up { w - 1 - ii } else { ii };
        let x = r.x + i; let y = r.y + j;
        let tx = x - r0.x + dx; let ty = y - r0.y + dy;
        if tx < 0 || ty < 0 || tx >= q.w || ty >= q.h { continue; }
        var c = pix[p.off + y * p.w + x];
        if al >= 0 {
            let mx = x - r0.x + ax; let my = y - r0.y + ay;
            let m = bmps[al];
            if mx < 0 || my < 0 || mx >= m.w || my >= m.h { continue; }
            let k = pix[m.off + my * m.w + mx] >> 24;
            c = scale_px(c, k + (k >> 7));
        }
        let d .= pix[q.off + ty * q.w + tx];
        d = if merge { over(d, c) } else { c };
        if !q.alpha { d |= 0xFF000000; }
    } }
}
fn draw_into(b: i64, a: Ar) {                  // draw(source, matrix, colorTransform, blendMode, clipRect, smooth)
    let v = arg(a, 0);
    let s = bmp_of(v);
    let d = if s >= 0 { -1 } else { find_target(v, target_or_root(), false) };
    if s < 0 && d < 0 { return; }
    let m = if a.n > 1 && arg(a, 1).t == OBJ { mat_of(arg(a, 1)) } else { Mat {} };
    var c = Cx {};
    if a.n > 2 { let t = deref(arg(a, 2)); if t >= 0 && objs[t].kind == K_CXFORM { c = cxs[objs[t].a]; } }
    var mode = 1;
    if a.n > 3 { let bm = arg(a, 3); if bm.t == NUM { mode = to_i32(bm.n); } else if bm.t == STR { for i in 15 { if i > 0 && txt(bm.i) == BLENDS[i] { mode = i; } } } }
    var clip = IR { 0, 0, -1, -1 };
    if a.n > 4 && arg(a, 4).t == OBJ { clip = clip_ir(int_rect(arg(a, 4), b), b); }
    draw_source(b, s, d, m, c, mode, clip, a.n > 5 && to_bool(arg(a, 5)));
}
// Draws bitmap s, or else display object d, into bitmap b; a clip with x1 < 0 is none.
fn draw_source(b: i64, s: i64, d: i64, m: Mat, c: Cx, mode: i64, clip: IR, smooth: bool) {
    let q = bmps[b];
    let old = T;
    let ox0 = clip_x0; let oy0 = clip_y0; let ox1 = clip_x1; let oy1 = clip_y1;
    let om = mask_at; let os = stage_mat; let ou = unit; let top = fb_top; let ok_ = masking;
    let sf = push_surf(q.w, q.h);
    for i in q.w * q.h { fb[sf.off + i] = pix[q.off + i]; }
    let layer = if mode > 1 { push_surf(q.w, q.h) } else { sf };
    set_target(layer);
    if clip.x1 >= 0 { clip_x0 = clip.x; clip_y0 = clip.y; clip_x1 = clip.x1; clip_y1 = clip.y1; }
    mask_at = -1; masking = 0; unit = 0.05;
    let pm = Mat { a: 0.05, d: 0.05 };
    if s >= 0 { draw_bitmap(s, Mat { m.a, m.b, m.c, m.d, m.tx / 20.0, m.ty / 20.0 }, c, smooth); }
    else {
        let i, inv_ok = invert(to_stage(d));
        stage_mat = mul(mul(pm, m), i);
        draw_scrolled(d, mul(pm, m), c);
    }
    if mode > 1 { let cx0 = clip_x0; let cy0 = clip_y0; let cx1 = clip_x1; let cy1 = clip_y1; set_target(sf); clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1; composite(layer, 0, 0, mode, Cx {}); }
    for i in q.w * q.h { pix[q.off + i] = if q.alpha { fb[sf.off + i] } else { fb[sf.off + i] | 0xFF000000 }; }
    T = old; clip_x0 = ox0; clip_y0 = oy0; clip_x1 = ox1; clip_y1 = oy1; mask_at = om; stage_mat = os; unit = ou; fb_top = top; masking = ok_;
}
fn perlin(b: i64, a: Ar) {                     // perlinNoise(baseX, baseY, octaves, seed, stitch, fractal, channels, gray, offsets)
    let bx = max(1.0, nn(a, 0)); let by = max(1.0, nn(a, 1)); let oc = clamp(ni(a, 2), 1, 8); let seed = ni(a, 3); let frac = a.n > 5 && to_bool(arg(a, 5)); let ch = if a.n > 6 { ni(a, 6) } else { 7 }; let gray = a.n > 7 && to_bool(arg(a, 7));
    let offs = if a.n > 8 { deref(arg(a, 8)) } else { -1 };
    var ox: f64[8] = [0.0; 8]; var oy: f64[8] = [0.0; 8];
    if offs >= 0 { for i in oc { let p = aget(offs, i); if p.t == OBJ { ox[i & 7] = gx(p); oy[i & 7] = gy(p); } } }
    fn grad(ix: i64, iy: i64, s: i64, dx: f64, dy: f64) -> f64 { let h = hash(ix * 73856093 ^ iy * 19349663 ^ s * 83492791); let t = (h & 0xFFFF) as f64 / 65536.0 * 6.283185307179586; cos(t) * dx + sin(t) * dy }
    fn noise2(x: f64, y: f64, s: i64) -> f64 {
        let ix = floor(x) as i64; let iy = floor(y) as i64; let fx = x - floor(x); let fy = y - floor(y);
        let u = fx * fx * (3.0 - 2.0 * fx); let v = fy * fy * (3.0 - 2.0 * fy);
        lerp(lerp(grad(ix, iy, s, fx, fy), grad(ix + 1, iy, s, fx - 1.0, fy), u), lerp(grad(ix, iy + 1, s, fx, fy - 1.0), grad(ix + 1, iy + 1, s, fx - 1.0, fy - 1.0), u), v)
    }
    let q = bmps[b];
    for y in q.h { for x in q.w {
        var c: u32 = 0;
        for k in 4 {
            if gray && (k == 1 || k == 2) || !gray && ch & 1 << k == 0 || gray && k == 3 && ch & 8 == 0 { continue; }
            var sum_ = 0.0; var amp = 1.0; var f = 1.0;
            for o in oc { let n = noise2((x + ox[o & 7]) * f / bx, (y + oy[o & 7]) * f / by, seed * 31 + o * 7 + k); sum_ += (if frac { n } else { abs(n) }) * amp; amp *= 0.5; f *= 2.0; }
            let v = clamp((if frac { sum_ * 0.5 + 0.5 } else { sum_ }) * 255.0, 0.0, 255.0) as! u32;
            c |= if gray && k == 0 { v * 0x10101 } else { v << (match k { 0 => 16, 1 => 8, 2 => 0, _ => 24 }) };
        }
        if ch & 8 == 0 || !q.alpha { c |= 0xFF000000; }
        pix[q.off + y * q.w + x] = premul(c);
    } }
}

// ---- SharedObject ---------------------------------------------------------------------------------------------------------------

struct SOb { obj: i32, key: i32 }
var sos: SOb[>..];
fn so_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { return this; }
    if k == 7 {
        if a.n == 0 { return nul(); }
        let n = ns(a, 0);
        let s = txt(n);
        if s.len == 0 || find(s, "..") >= 0 { return nul(); }
        let key = so_key(s, if a.n > 1 && !nullish(arg(a, 1)) { let p = ns(a, 1); p as i64 } else { -1 });
        for q in sos { if seq(q.key, key) { return ob(q.obj); } }
        let o = new_obj(K_SO, ob(protos[PR_SO]));
        objs[o].a = key;
        let d = so_load(key);
        add_prop(o, at("data"), ob(d), F_KEEP);
        sos.push(SOb { o, key });
        return ob(o);
    }
    if k > 7 { return if k == 9 { int(0) } else { un() }; }
    if this.t != OBJ || objs[this.i].kind != K_SO { return un(); }
    match k {
        0 => { let d = raw(this.i, at("data")); if d.t == OBJ { while objs[d.i].first >= 0 { drop_prop(objs[d.i].first); } } so_delete(objs[this.i].a); un() },
        3 => { so_save(this.i); boo(true) },
        4 => { let d = raw(this.i, at("data")); amf_out.clear(); if d.t == OBJ { amf_body(d.i, 0); } int(if amf_out.len == 0 { 0 } else { amf_out.len }) },
        _ => un(),
    }
}
