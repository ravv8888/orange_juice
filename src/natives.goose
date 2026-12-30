// The built-in classes that need no other machinery: Object, Function, Array,
// String, Number, Boolean, Math, Date and the global functions.
import std;
import math;
import os;
import time;
import swf;
import strings;
import vm;

// ---- registration ------------------------------------------------------------------------

let CL_GLOBAL = 0; let CL_OBJECT = 1; let CL_FUNC = 2; let CL_ARRAY = 3; let CL_STRING = 4; let CL_NUMBER = 5; let CL_BOOL = 6; let CL_MATH = 7; let CL_DATE = 8;
let CL_CLIP = 9; let CL_TEXT = 10; let CL_FORMAT = 11; let CL_COLOR = 12; let CL_SOUND = 13; let CL_KEY = 14; let CL_MOUSE = 15; let CL_STAGE = 16; let CL_SEL = 17;
let CL_SYSTEM = 18; let CL_CAST = 19; let CL_XML = 20; let CL_VARS = 21; let CL_SO = 22; let CL_POINT = 23; let CL_RECT = 24; let CL_MATRIX = 25; let CL_CXFORM = 26;
let CL_TRANS = 27; let CL_BITMAP = 28; let CL_FILTER = 29; let CL_BUTTON = 30; let CL_ERROR = 31; let CL_LOADER = 32; let CL_EXT = 33; let CL_MISC = 34; let CL_STUB = 35;
let CTOR = 255;                                // the constructor's slot in a class's ids

fn new_native(id: i64, ctor: i64) -> i32 {
    let f = new_obj(K_NATIVE, if protos[PR_FUNC] > 0 { ob(protos[PR_FUNC]) } else { un() });
    objs[f].a = id as! i32;
    objs[f].b = ctor as! i32;
    return f;
}
// Names separated by spaces get consecutive ids. A "-" skips one.
// Puts properties in this order, oldest first, and lets loops see them.
fn reveal(o: i64, names: const u8[:]) {
    each_split(names, ' ') {
        let p = find_prop(o, at(it), true);
        if p >= 0 { let q = props[p]; drop_prop(p); let n = add_prop(o, q.name, q.val, 0); props[n].virt = q.virt; props[n].get = q.get; props[n].set = q.set; }
    };
}
fn methods(o: i64, class: i64, first: i64, names: const u8[:]) {
    var k = class * 256 + first;
    each_split(names, ' ') { if it != "-" { def(o, at(it), ob(new_native(k, -1)), F_HIDE | F_KEEP | F_CONST); } k++; };
}
// Accessor pairs: getter ids from `first`, each setter one above its getter.
fn accessors(o: i64, class: i64, first: i64, names: const u8[:]) {
    var k = class * 256 + first;
    each_split(names, ' ') {
        let p = add_prop(o, at(it), un(), F_HIDE | F_KEEP);
        props[p].virt = true; props[p].get = new_native(k, -1); props[p].set = new_native(k + 1, -1);
        k += 2;
    };
}
fn class_at(home: i64, name: const u8[:], class: i64, slot: i64, proto: i64) -> i32 {
    let f = new_native(class * 256 + CTOR, class * 256 + CTOR);
    if slot >= 0 { protos[slot] = proto as! i32; }
    def(f, a_prototype, ob(proto), F_HIDE | F_KEEP);
    def(proto, a_ctor, ob(f), F_HIDE | F_KEEP);
    def(home, at(name), ob(f), F_HIDE);
    return f;
}
fn new_proto() -> i32 { new_obj(K_PLAIN, ob(protos[PR_OBJECT])) }
fn consts(o: i64, pairs: const u8[:]) {        // "NAME=1 OTHER=2"
    each_split(pairs, ' ') { let k, v, ok = split_once(it, '='); let n, e = parse_num(v); def(o, at(k), num(n), F_HIDE | F_KEEP | F_CONST); };
}

fn nn(a: Ar, i: i64) -> f64 { to_num(arg(a, i)) }
fn ni(a: Ar, i: i64) -> i64 { to_int(arg(a, i)) }
fn ns(a: Ar, i: i64) -> i32 { to_s(arg(a, i)) }

var rnd = rng { random_seed() };

fn init_natives() {
    protos[PR_OBJECT] = new_obj(K_PLAIN, un());
    objs[protos[PR_OBJECT]].has_proto = false;
    protos[PR_FUNC] = new_proto();
    global_obj = new_proto();
    objs[global_obj].proto = un();
    objs[global_obj].has_proto = false;
    let g = global_obj;
    global_scope = new_scope(-1, g, 0);
    A.scope = global_scope as! i32;
    let po = protos[PR_OBJECT];
    let co = class_at(g, "Object", CL_OBJECT, PR_OBJECT, po);
    methods(po, CL_OBJECT, 0, "addProperty hasOwnProperty isPropertyEnumerable isPrototypeOf toString valueOf toLocaleString watch unwatch");
    methods(co, CL_OBJECT, 9, "registerClass");
    class_at(g, "Function", CL_FUNC, PR_FUNC, protos[PR_FUNC]);
    methods(protos[PR_FUNC], CL_FUNC, 0, "call apply toString");
    let pa = new_proto();
    let ca = class_at(g, "Array", CL_ARRAY, PR_ARRAY, pa);
    methods(pa, CL_ARRAY, 0, "push unshift shift pop reverse join slice splice concat toString sort sortOn");
    consts(ca, "CASEINSENSITIVE=1 DESCENDING=2 UNIQUESORT=4 RETURNINDEXEDARRAY=8 NUMERIC=16");
    let ps = new_proto();
    let ct = class_at(g, "String", CL_STRING, PR_STRING, ps);
    methods(ps, CL_STRING, 0, "valueOf toString toUpperCase toLowerCase charAt charCodeAt concat indexOf lastIndexOf slice substring split substr");
    methods(ct, CL_STRING, 13, "fromCharCode");
    let pn = new_proto();
    let cn = class_at(g, "Number", CL_NUMBER, PR_NUMBER, pn);
    methods(pn, CL_NUMBER, 0, "valueOf toString");
    def(cn, at("MAX_VALUE"), num(1.7976931348623157e308), 7); def(cn, at("MIN_VALUE"), num(5.0e-324), 7); def(cn, at("NaN"), num(NAN), 7);
    def(cn, at("NEGATIVE_INFINITY"), num(-INF), 7); def(cn, at("POSITIVE_INFINITY"), num(INF), 7);
    let pb = new_proto();
    class_at(g, "Boolean", CL_BOOL, PR_BOOL, pb);
    methods(pb, CL_BOOL, 0, "valueOf toString");
    let m = new_proto();
    def(g, at("Math"), ob(m), F_HIDE);
    methods(m, CL_MATH, 0, "abs min max sin cos atan2 tan exp log sqrt round random floor ceil atan asin acos pow");
    consts(m, "E=2.718281828459045 LN10=2.302585092994046 LN2=0.6931471805599453 LOG10E=0.4342944819032518 LOG2E=1.4426950408889634 PI=3.141592653589793 SQRT1_2=0.7071067811865476 SQRT2=1.4142135623730951");
    let pd = new_proto();
    let cd = class_at(g, "Date", CL_DATE, PR_DATE, pd);
    methods(pd, CL_DATE, 0, "getFullYear getYear getMonth getDate getDay getHours getMinutes getSeconds getMilliseconds setFullYear setMonth setDate setHours setMinutes setSeconds setMilliseconds getTime setTime getTimezoneOffset toString setYear getUTCFullYear getUTCYear getUTCMonth getUTCDate getUTCDay getUTCHours getUTCMinutes getUTCSeconds getUTCMilliseconds setUTCFullYear setUTCMonth setUTCDate setUTCHours setUTCMinutes setUTCSeconds setUTCMilliseconds valueOf");
    methods(cd, CL_DATE, 60, "UTC");
    let pe = new_proto();
    class_at(g, "Error", CL_ERROR, PR_ERROR, pe);
    methods(pe, CL_ERROR, 0, "toString");
    def(pe, at("name"), txtv("Error"), 0); def(pe, at("message"), txtv("Error"), 0);
    methods(g, CL_GLOBAL, 0, "isNaN isFinite parseInt parseFloat escape unescape setInterval clearInterval setTimeout clearTimeout ASSetPropFlags ASnative updateAfterEvent trace ASconstructor");
    def(g, at("NaN"), num(NAN), F_HIDE); def(g, at("Infinity"), num(INF), F_HIDE);
}

fn native_core(class: i64, k: i64, this: V, a: Ar, ctor: bool, f: i64) -> V {
    match class {
        CL_GLOBAL => global_fn(k, this, a),
        CL_OBJECT => object_fn(k, this, a, ctor),
        CL_FUNC => func_fn(k, this, a),
        CL_ARRAY => array_fn(k, this, a, ctor),
        CL_STRING => string_fn(k, this, a, ctor),
        CL_NUMBER => number_fn(k, this, a, ctor),
        CL_BOOL => bool_fn(k, this, a, ctor),
        CL_MATH => math_fn(k, a),
        CL_DATE => date_fn(k, this, a, ctor),
        CL_ERROR => {
            if k == CTOR { if this.t == OBJ && a.n > 0 && arg(a, 0).t != UND { set(this.i, at("message"), arg(a, 0)); } return this; }
            getv(deref(this), txtv("message"))
        },
        _ => un(),
    }
}
fn me_of(this: V) -> i64 { if this.t == OBJ { live(this.i) } else { to_o(this) } }

// ---- globals ---------------------------------------------------------------------------------

fn escape_text(b: const u8[:]) -> i32 {
    var o: u8[>..] = [];
    for c in b { if ascii::is_alnum(c) { o.push(c); } else { o.push('%'); var h: u8[>..] = []; format_int(h, c, 16, 2, '0'); to_upper(h); o.append(h); } }
    return mk(o);
}
fn unescape_text(b: const u8[:]) -> i32 {
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len {
        if b[i] == '%' {
            // A broken escape vanishes, up to the character that broke it.
            i++;
            var v = 0; var k = 0;
            while k < 2 && i < b.len && b[i] != '%' { let h = ascii::hex_value(b[i]); i++; if h < 0 { break; } v = v * 16 + h; k++; }
            if k == 2 { o.push(v as! u8); }
        } else { o.push(if b[i] == '+' { ' ' } else { b[i] }); i++; }
    }
    return mk(o);
}
fn parse_int_text(b0: const u8[:], radix0: f64) -> f64 {
    // The player's own order of checks, quirks included.
    var b = b0;
    var radix = 10; let given = !is_nan(radix0);
    if given { radix = to_i32(radix0); if radix < 2 || radix > 36 { return NAN; } }
    let signed = b.len > 0 && (b[0] == '-' || b[0] == '+');
    let z = if signed { 1 } else { 0 };
    var drop_sign = false;
    if b.len > z && b[z] == '0' {
        if b.len > z + 1 && (b[z + 1] == 'x' || b[z + 1] == 'X') {
            if signed { if !given || radix <= 33 { return NAN; } drop_sign = true; }
            else { if !given { radix = 16; } b = b[2..]; }
        } else if !given { var oct = true; for c in b[1..] { if c < '0' || c > '7' { oct = false; } } if oct { radix = 8; } }
    }
    while b.len > 0 && (b[0] == ' ' || b[0] == '\t' || b[0] == '\n' || b[0] == '\r') { b = b[1..]; }
    var neg = false;
    if b.len > 0 && (b[0] == '-' || b[0] == '+') { neg = b[0] == '-' && !drop_sign; b = b[1..]; }
    var v = 0.0; var n = 0;
    for c in b {
        let d = if c >= '0' && c <= '9' { c as i64 - '0' } else if ascii::is_alpha(c) { low(c) as i64 - 'a' + 10 } else { 99 };
        if d >= radix { break; }
        v = v * radix + d; n++;
    }
    if n == 0 { NAN } else if neg { -v } else { v }
}
struct Timer { id: i64, f: i32, o: i32, name: i32, args: i32, every: f64, next: f64, once: bool, d: i32, dead: bool }
var timers: Timer[>..];
var timer_ids = 0;
fn global_fn(k: i64, this: V, a: Ar) -> V {
    match k {
        0 => { let n = nn(a, 0); boo(a.n == 0 || is_nan(n)) },
        1 => { let n = nn(a, 0); boo(a.n > 0 && is_finite(n)) },
        2 => { if a.n == 0 { return un(); } let s = ns(a, 0); let r = if a.n > 1 { let q = ni(a, 1); q as f64 } else { NAN }; if a.n > 1 && is_nan(r) { return num(NAN); } num(parse_int_text(txt(s), r)) },
        3 => { if a.n == 0 { return un(); } let s = ns(a, 0); let v, e = parse_num(txt(s)); num(v) },
        4 => { if a.n == 0 { return un(); } let s = ns(a, 0); st(escape_text(txt(s))) },
        5 => { if a.n == 0 { return un(); } let s = ns(a, 0); st(unescape_text(txt(s))) },
        6, 8 => {
            // (function, ms, args...) or (object, "name", ms, args...)
            let o = arg(a, 0);
            if a.n < 2 || o.t != OBJ { return un(); }
            var t = Timer { id: 0, f: -1, o: -1, name: 0, args: -1, every: 0.0, next: 0.0, once: k == 8, d: A.base, dead: false };
            var i = 1;
            if objs[o.i].kind == K_FUNC || objs[o.i].kind == K_NATIVE { t.f = o.i; } else { t.o = o.i; let s = ns(a, 1); t.name = atom(s); i = 2; }
            if a.n <= i { return un(); }
            if arg(a, i).t == UND { return un(); }
            let ms = nn(a, i);
            t.every = max(10.0, to_i32(ms) as f64);
            t.args = new_array();
            for j in i + 1..a.n { apush(t.args, arg(a, j)); }
            timer_ids++;
            t.id = timer_ids;
            t.next = now_ms + t.every;
            timers.push(t);
            int(t.id)
        },
        7, 9 => { let id = ni(a, 0); for &t in timers { if t.id == id { t.dead = true; } } un() },
        10 => {
            // ASSetPropFlags(object, names or null, set, clear)
            let o = deref(arg(a, 0));
            if a.n < 3 || o < 0 { return un(); }
            let s = to_int(arg(a, 2)) & 0x7FFF; let c = (if a.n > 3 { to_int(arg(a, 3)) } else { 0 }) & 0x7FFF;
            let w = arg(a, 1);
            if w.t == NUL { var p = objs[o].first; while p >= 0 { props[p].flags = (props[p].flags & ~c | s) as! i32; p = props[p].next; } }
            else if w.t == OBJ { for i in alen(w.i) { let v = aget(w.i, i); let n = to_s(v); prop_flags(o, atom(n), s, c); } }
            else { let n = to_s(w); each_split(txt(n), ',') { prop_flags(o, at(it), s, c); }; }
            un()
        },
        11, 14 => {
            let x = arg(a, 0);
            var i = 0; var j = 0;
            i = to_int(x); j = ni(a, 1);
            let id = asnative_id(i, j);
            if id >= 0 { ob(new_native(id, -1)) } else { un() }
        },
        13 => { let v = arg(a, 0); let s = to_s(v); trace(s, v.t == UND); un() },
        _ => un(),
    }
}
fn asnative_id(i: i64, j: i64) -> i64 {
    match i {
        200 => if j >= 0 && j < 18 { CL_MATH * 256 + (match j { 0 => 0, 1 => 1, 2 => 2, 3 => 3, 4 => 4, 5 => 5, 6 => 6, 7 => 7, 8 => 8, 9 => 9, 10 => 10, 11 => 11, 12 => 12, 13 => 13, 14 => 14, 15 => 15, 16 => 16, _ => 17 }) } else { -1 },
        100 => match j { 0 => 4, 1 => 5, 2 => 2, 3 => 3, 4 => 13, _ => -1 },
        2 => if j == 0 { 12 } else { -1 },
        1 => if j == 0 { 10 } else { -1 },
        252 => if j >= 1 && j <= 12 { CL_ARRAY * 256 + (match j { 1 => 0, 2 => 3, 3 => 8, 4 => 2, 5 => 1, 6 => 6, 7 => 5, 8 => 7, 9 => 9, 10 => 10, 11 => 4, _ => 11 }) } else { -1 },
        _ => -1,
    }
}
fn prop_flags(o: i64, n: i64, s: i64, c: i64) { let p = find_prop(o, n, A.ver > 6); if p >= 0 { props[p].flags = (props[p].flags & ~c | s) as! i32; } }

// Fires the timers that are due.
fn run_timers() {
    var guard_ = 0;
    loop {
        var best = -1;
        for t, i in timers { if !t.dead && t.next <= now_ms && (best < 0 || t.next < timers[best].next) { best = i; } }
        if best < 0 || guard_ > 200 { break; }
        guard_++;
        let t = timers[best];
        timers[best].next += t.every;
        if t.next + 10.0 * t.every < now_ms { timers[best].next = now_ms + t.every; }
        if t.once { timers[best].dead = true; }
        script_start = clock() * 1000.0;
        halted = false;
        let d = if dos[t.d].removed { level_clip(0) } else { t.d as i64 };
        if d < 0 { timers[best].dead = true; continue; }
        let old = enter(d);
        let n = alen(t.args);
        var i = n - 1;
        while i >= 0 { push(aget(t.args, i)); i--; }
        let ar = Ar { stk.len - 1, n };
        if t.f >= 0 { call_fn(t.f, un(), ar, 0, 0); } else { call_method(live(t.o), t.name, ar, 0); }
        finish_script(old);
        drain();
    }
    if guard_ > 0 { timers.retain() { !it.dead }; }
}

// ---- Object and Function -------------------------------------------------------------------------

fn object_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        if a.n > 0 && !nullish(arg(a, 0)) { let o = to_o(arg(a, 0)); return ob(o); }
        return if ctor && this.t == OBJ { this } else { ob(new_proto()) };
    }
    let o = me_of(this);
    if o < 0 { return un(); }
    match k {
        0 => {
            let n = ns(a, 0); let g = arg(a, 1); let s = arg(a, 2);
            if a.n < 3 || S[n].len == 0 || g.t != OBJ || objs[g.i].kind != K_FUNC && objs[g.i].kind != K_NATIVE { return boo(false); }
            if s.t != NUL && (s.t != OBJ || objs[s.i].kind != K_FUNC && objs[s.i].kind != K_NATIVE) { return boo(false); }
            var p = find_prop(o, atom(n), A.ver > 6);
            if p < 0 { p = add_prop(o, atom(n), un(), 0); }
            props[p].virt = true; props[p].get = g.i; props[p].set = if s.t == OBJ { s.i } else { -1 };
            boo(true)
        },
        1 => { if a.n == 0 { return boo(false); } let n = ns(a, 0); boo(has_own(o, atom(n)) && !(objs[o].kind == K_DISP && prop_index(atom(n)) >= 0)) },
        2 => { let n = ns(a, 0); let p = find_prop(o, atom(n), A.ver > 6); boo(p >= 0 && props[p].flags & F_HIDE == 0) },
        3 => { let q = deref(arg(a, 0)); if q < 0 { return boo(false); } var p = objs[q].proto; var n = 0; while p.t == OBJ && n < 256 { if p.i == o { return boo(true); } p = objs[p.i].proto; n++; } boo(false) },
        4 => txtv(if objs[o].kind == K_FUNC || objs[o].kind == K_NATIVE { "[type Function]" } else { "[object Object]" }),
        5 => this,
        6 => { let s = to_s(this); st(s) },
        7 => {
            if a.n < 2 { return boo(false); }
            let n = ns(a, 0); let f = arg(a, 1);
            if f.t != OBJ || objs[f.i].kind != K_FUNC && objs[f.i].kind != K_NATIVE { return boo(false); }
            var w = objs[o].watch;
            while w >= 0 { if watches[w].name == atom(n) { watches[w].f = f.i; watches[w].data = arg(a, 2); return boo(true); } w = watches[w].next; }
            watches.push(Watch { atom(n), f.i, arg(a, 2), objs[o].watch, 0 });
            objs[o].watch = (watches.len - 1) as! i32;
            boo(true)
        },
        8 => {
            let n = ns(a, 0);
            var w = objs[o].watch;
            while w >= 0 { if watches[w].f >= 0 && (if A.ver > 6 { watches[w].name == atom(n) } else { folded(watches[w].name) == folded(atom(n)) }) { watches[w].f = -1; watches[w].name = 0; return boo(true); } w = watches[w].next; }
            boo(false)
        },
        9 => {
            // Object.registerClass(symbol, constructor)
            let n = ns(a, 0);
            if a.n < 2 { return boo(false); }
            let f = arg(a, 1);
            if f.t == OBJ { if objs[f.i].kind != K_FUNC && objs[f.i].kind != K_NATIVE { return boo(false); } register_class(n, f.i); }
            else if nullish(f) { register_class(n, -1); } else { return boo(false); }
            boo(true)
        },
        _ => un(),
    }
}
fn func_fn(k: i64, this: V, a: Ar) -> V {
    if k == CTOR { return if a.n > 0 { arg(a, 0) } else { let nf = new_obj(K_PLAIN, un()); objs[nf].has_proto = false; ob(nf) }; }
    let f = deref(this);
    if f < 0 { return un(); }
    match k {
        0 => { let t = arg(a, 0); call_fn(f, if nullish(t) { ob(global_obj) } else { t }, Ar { a.b - 1, max(0, a.n - 1) }, 0, 0) },
        1 => {
            let t = arg(a, 0); let v = arg(a, 1);
            let b = stk.len;
            var n = 0;
            if v.t == OBJ { n = to_int(get(v.i, a_length)); n = clamp(n, 0, 100000); var i = n - 1; while i >= 0 { push(aget(v.i, i)); i--; } }
            let r = call_fn(f, if nullish(t) { ob(global_obj) } else { t }, Ar { stk.len - 1, n }, 0, 0);
            stk.resize(b);
            r
        },
        2 => txtv("[type Function]"),
        _ => un(),
    }
}

// ---- Array ---------------------------------------------------------------------------------------------

fn sort_cmp(x: V, y: V, f: i64, flags: i64) -> i64 {
    if f >= 0 { let b = stk.len; push(y); push(x); let r = call_fn(f, un(), mark_args(2), 0, 0); stk.resize(b); let n = to_num(r); let q = if n > 0.0 { 1 } else if n < 0.0 { -1 } else { 0 }; return if flags & 2 != 0 { -q } else { q }; }
    var r = 0;
    if flags & 16 != 0 && x.t == NUM && y.t == NUM { r = if x.n < y.n { -1 } else if x.n > y.n { 1 } else if x.n == y.n { 0 } else if is_nan(x.n) && !is_nan(y.n) { 1 } else if is_nan(y.n) && !is_nan(x.n) { -1 } else { 0 }; }
    else {
        var p = to_s(x); var q = to_s(y);
        if flags & 1 != 0 { p = upper(p); q = upper(q); }
        r = cmp16(txt(p), txt(q));
    }
    if flags & 2 != 0 { -r } else { r }
}
// Sorts index triples kept on the operand stack: values at b.., order at b + n...
fn sort_stack(b: i64, n: i64, nk: i64, f: i64, flags: i64, kf: i64) -> bool {
    // keys: n rows of nk values from b; the permutation follows, then room to merge.
    let p = b + n * nk;
    for i in n * 2 { stk.push(int(i % max(n, 1))); }
    var same = false;
    var w = 1;
    var src = p; var dst = p + n;
    while w < n {
        var i = 0;
        while i < n {
            var x = i; var y = min(i + w, n);
            let xe = y; let ye = min(i + 2 * w, n);
            var o = i;
            while x < xe || y < ye {
                var left = y >= ye;
                if x < xe && y < ye {
                    var r = 0;
                    let u = stk[src + x].n as i64; let v = stk[src + y].n as i64;
                    for q in nk { r = sort_cmp(stk[b + u * nk + q], stk[b + v * nk + q], f, if kf >= 0 { key_flags(kf, q, flags) } else { flags }); if r != 0 { break; } }
                    if r == 0 { same = true; }
                    left = r <= 0;
                }
                if left { stk[dst + o] = stk[src + x]; x++; } else { stk[dst + o] = stk[src + y]; y++; }
                o++;
            }
            i += 2 * w;
        }
        let t = src; src = dst; dst = t;
        w *= 2;
    }
    if src != p { for i in n { stk[p + i] = stk[src + i]; } }
    same
}
fn key_flags(arr: i64, q: i64, flags: i64) -> i64 { let v = aget(arr, q); if v.t == UND { flags } else { to_int(v) } }
fn finish_sort(o: i64, b: i64, n: i64, nk: i64, flags: i64, same: bool) -> V {
    if flags & 4 != 0 && same { stk.resize(b); return int(0); }
    let p = b + n * nk;
    if flags & 8 != 0 { let r = new_array(); for i in n { apush(r, stk[p + i]); } stk.resize(b); return ob(r); }
    // Pull the elements out in order, then store them back.
    let e = stk.len;
    for i in n { stk.push(aget(o, stk[p + i].n as i64)); }
    for i in n { set(o, int_name(i), stk[e + i]); }
    stk.resize(b);
    ob(o)
}
fn array_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        var o = if ctor && this.t == OBJ { this.i } else { new_array() };
        if objs[o].kind == K_PLAIN { objs[o].kind = K_ARRAY; set_len(o, 0); }
        if a.n == 1 && arg(a, 0).t == NUM { set_len(o, clamp_i32(arg(a, 0).n)); }
        else { for i in a.n { apush(o, arg(a, i)); } }
        return ob(o);
    }
    let o = me_of(this);
    if o < 0 { return un(); }
    let n = to_int(get(o, a_length));
    match k {
        0 => { for i in a.n { set(o, int_name(n + i), arg(a, i)); } put_len(o, n + a.n); int(n + a.n) },
        1 => {
            for i in max(n, 0) { let v = aget(o, n - i - 1); put_el(o, n + a.n - i - 1, v); }
            for j in a.n { put_el(o, j, arg(a, j)); }
            if objs[o].kind == K_ARRAY { put_len(o, n + a.n); }
            int(n + a.n)
        },
        2 => {
            if n == 0 { return un(); }
            let r = aget(o, 0);
            for i in 1..n { let v = aget(o, i); put_el(o, i - 1, v); }
            if objs[o].kind == K_ARRAY { put_len(o, n - 1); }
            r
        },
        3 => { if n == 0 { return un(); } let r = aget(o, n - 1); del(o, int_name(n - 1)); if objs[o].kind == K_ARRAY { put_len(o, n - 1); } r },
        4 => {
            for i in n / 2 { let x = aget(o, i); let y = aget(o, n - 1 - i); del(o, int_name(i)); del(o, int_name(n - 1 - i)); set(o, int_name(i), y); set(o, int_name(n - 1 - i), x); }
            this
        },
        5, 9 => {
            let sep = if k == 5 && a.n > 0 && (arg(a, 0).t != UND) { ns(a, 0) } else { mk(",") };
            if n <= 0 { return st(0); }
            let b = stk.len;
            for i in n { let v = aget(o, i); let e = to_s(v); push(st(e)); }
            var s = 0 as i32;
            {
                var out: u8[>..] = [];
                for i in n { if i > 0 { out.append(txt(sep)); } out.append(txt(stk[b + i].i)); }
                s = mk(out);
            }
            stk.resize(b);
            st(s)
        },
        6 => {
            let x = wrap_index(nn(a, 0), n);
            let y = if a.n > 1 && arg(a, 1).t != UND { wrap_index(nn(a, 1), n) } else { n };
            let r = new_array();
            for i in x..max(x, y) { let v = aget(o, i); apush(r, v); }
            ob(r)
        },
        7 => {
            if a.n == 0 || arg(a, 0).t == UND { return un(); }
            let x = wrap_index(nn(a, 0), n);
            if a.n > 1 && arg(a, 1).t == UND { return un(); }
            let cnt = if a.n > 1 { let c = ni(a, 1); min(c, n - x) } else { n - x };
            if cnt < 0 { return un(); }
            let r = new_array();
            for i in cnt { apush(r, aget(o, x + i)); }
            let ins = max(0, a.n - 2);
            if ins > cnt { var i = n - 1; while i >= x + cnt { move_el(o, i, i + ins - cnt); i--; } }
            else { for i in x + cnt..n { move_el(o, i, i + ins - cnt); } }
            for i in ins { set(o, int_name(x + i), arg(a, i + 2)); }
            put_len(o, n + ins - cnt);
            ob(r)
        },
        8 => {
            let r = new_array();
            for j in a.n + 1 {
                let v = if j == 0 { ob(o) } else { arg(a, j - 1) };
                if v.t == OBJ && (objs[v.i].kind == K_ARRAY || j == 0 && objs[v.i].kind == K_PLAIN) { let m = to_int(get(v.i, a_length)); for i in m { apush(r, aget(v.i, i)); } }
                else { apush(r, v); }
            }
            ob(r)
        },
        10 => {
            let b = stk.len;
            var f = -1; var fl = 0;
            let x = arg(a, 0);
            if x.t == NUM { fl = to_i32(x.n); } else if x.t == OBJ { f = x.i; if a.n > 1 { fl = ni(a, 1); } } else if a.n > 0 { return un(); }
            if f < 0 && a.n > 1 && arg(a, 1).t == NUM { fl = to_i32(arg(a, 1).n); }
            for i in n { push(aget(o, i)); }
            let same = sort_stack(b, n, 1, f, fl, -1);
            finish_sort(o, b, n, 1, fl, same)
        },
        11 => {
            if a.n == 0 { return un(); }
            let b = stk.len;
            let x = arg(a, 0); let y = arg(a, 1);
            let many = x.t == OBJ && objs[x.i].kind == K_ARRAY;
            let nk = if many { alen(x.i) } else { 1 };
            if nk == 0 { return un(); }
            var kf = -1; var fl = 0;
            if y.t == OBJ && objs[y.i].kind == K_ARRAY { if alen(y.i) == nk { kf = y.i; fl = key_flags(kf, 0, 0); } } else if y.t != UND { fl = to_int(y); }
            for i in n { for q in nk {
                let nm = to_s(if many { aget(x.i, q) } else { x });
                let e = aget(o, i);
                let eo = if e.t == OBJ { live(e.i) } else { -1 };
                push(if eo >= 0 { get(eo, atom(nm)) } else { un() });
            } }
            let same = sort_stack(b, n, nk, -1, fl, kf);
            finish_sort(o, b, n, nk, fl, same)
        },
        _ => un(),
    }
}
fn put_len(o: i64, n: i64) { set(o, a_length, int(n)); }
fn put_el(o: i64, i: i64, v: V) { del(o, int_name(i)); set(o, int_name(i), v); }
fn move_el(o: i64, from: i64, to: i64) { let f = int_name(from); if has(o, f) { let v = get(o, f); set(o, int_name(to), v); } else { del(o, int_name(to)); } }
fn clamp_i32(n: f64) -> i64 { if is_nan(n) { 0 } else { clamp(n, -2147483648.0, 2147483647.0) as i64 } }
fn wrap_index(v: f64, n: i64) -> i64 { let i = to_i32(v); if i < 0 { max(0, n + i) } else { min(i, n) } }

// ---- String, Number, Boolean --------------------------------------------------------------------------------

fn string_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        let s = if a.n > 0 { ns(a, 0) } else { 0 };
        if ctor && this.t == OBJ { objs[this.i].kind = K_BSTR; objs[this.i].a = s; def(this.i, a_length, int(slen(s)), F_HIDE | F_KEEP); return this; }
        return st(s);
    }
    if k == 13 {
        var r = 0 as i32;
        for i in a.n { let n = nn(a, i); let c = to_i32(n) & 0xFFFF; if c == 0 { break; } r = scat(r, mk_char(c)); }
        return st(r);
    }
    if k < 2 { if this.t == OBJ && objs[this.i].kind == K_BSTR { return st(objs[this.i].a); } return if this.t == STR { this } else { txtv(if k == 0 { "" } else { "" }) }; }
    let s = to_s(this);
    let n = slen(s);
    match k {
        2 => st(upper(s)),
        3 => st(lower(s)),
        4 => { let i = ni(a, 0); if i >= 0 && i < n { st(ssub(s, i, i + 1)) } else { st(0) } },
        5 => { let i = ni(a, 0); let c = char_at(s, i); if c < 0 { if A.ver <= 5 && i >= 0 { int(0) } else { num(NAN) } } else { int(if c > 0xFFFF { 0xD800 + (c - 0x10000 >> 10) } else { c }) } },
        6 => { var r = s; for i in a.n { let t = ns(a, i); r = scat(r, t); } st(r) },
        7 => { if a.n == 0 { return un(); } let t = ns(a, 0); let f = if a.n > 1 { max(0, ni(a, 1)) } else { 0 }; int(if f > n { -1 } else { sfind(s, t, f) }) },
        8 => {
            if a.n == 0 { return un(); }
            let t = ns(a, 0);
            let from = if a.n > 1 && arg(a, 1).t != UND { let f = ni(a, 1); if f < 0 { return int(-1); } f } else { n };
            let m = slen(t);
            let h = ssub(s, 0, from + m);
            let q = rfind(txt(h), txt(t));
            int(if q < 0 { -1 } else { ulen(txt(h)[..q]) })
        },
        9 => { if a.n == 0 { return un(); } let x = wrap_index(nn(a, 0), n); let y = if a.n > 1 && arg(a, 1).t != UND { wrap_index(nn(a, 1), n) } else { n }; if x < y { st(ssub(s, x, y)) } else { st(0) } },
        10 => { if a.n == 0 { return un(); } var x = clamp(ni(a, 0), 0, n); var y = if a.n > 1 && arg(a, 1).t != UND { clamp(ni(a, 1), 0, n) } else { n }; st(ssub(s, min(x, y), max(x, y))) },
        11 => {
            let r = new_array();
            let lim = if a.n > 1 && arg(a, 1).t != UND { max(0, ni(a, 1)) } else { 0x7FFFFFFF };
            if (a.n == 0 || arg(a, 0).t == UND) && A.ver > 5 { apush(r, st(s)); return ob(r); }
            let d = if a.n == 0 || arg(a, 0).t == UND { mk(",") } else { ns(a, 0) };
            if S[d].len == 0 && A.ver <= 5 { if lim > 0 { apush(r, st(s)); } return ob(r); }
            if S[d].len == 0 { for i in min(n, lim) { apush(r, st(ssub(s, i, i + 1))); } return ob(r); }
            let t = txt(s); let dt = txt(d);
            var p = 0;
            loop {
                if alen(r) >= lim { break; }
                let q = find(t[p..], dt);
                if q < 0 { apush(r, st(mk(t[p..]))); break; }
                apush(r, st(mk(t[p..p + q])));
                p += q + dt.len;
            }
            ob(r)
        },
        12 => { if a.n == 0 { return un(); } let x = wrap_index(nn(a, 0), n); let l = if a.n > 1 && arg(a, 1).t != UND { ni(a, 1) } else { n }; let y = if x + l < 0 { max(0, n + x + l) } else { min(n, x + l) }; if x < y { st(ssub(s, x, y)) } else { st(0) } },
        _ => un(),
    }
}
fn str_or_num(v: V) -> i64 { let n = to_num(v); to_i32(n) }
fn radix_text(n0: i64, r: i64) -> i32 {
    var o: u8[>..] = [];
    var n = n0;
    if n < 0 && r != 10 && A.ver <= 6 && false { n = n & 0xFFFFFFFF; }
    format_int(o, n, r);
    return mk(o);
}
fn number_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        let n = if a.n > 0 { nn(a, 0) } else { 0.0 };
        if ctor && this.t == OBJ { objs[this.i].kind = K_BNUM; objs[this.i].n = n; return this; }
        return num(n);
    }
    let v = if this.t == OBJ && objs[this.i].kind == K_BNUM { objs[this.i].n } else if this.t == NUM { this.n } else { return if k == 0 { un() } else { un() }; };
    if k == 0 { return num(v); }
    let r = if a.n > 0 && arg(a, 0).t == NUM { to_i32(arg(a, 0).n) } else { 10 };
    if r != 10 && r >= 2 && r <= 36 { return st(radix_text(if is_finite(v) { to_i32(trunc(v)) } else { 0 }, r)); }
    let s = to_s(num(v));
    st(s)
}
fn bool_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    if k == CTOR {
        let b = a.n > 0 && to_bool(arg(a, 0));
        if ctor && this.t == OBJ { objs[this.i].kind = K_BBOOL; objs[this.i].a = if b { 1 } else { 0 }; return this; }
        return if a.n == 0 { un() } else { boo(b) };
    }
    let b = if this.t == OBJ && objs[this.i].kind == K_BBOOL { objs[this.i].a != 0 } else if this.t == BOO { this.i != 0 } else { return un(); };
    if k == 0 { boo(b) } else { st(if b { a_true } else { a_false }) }
}
fn math_fn(k: i64, a: Ar) -> V {
    // Every method converts its first two arguments, used or not.
    let x = nn(a, 0); let y = nn(a, 1);
    if (k == 1 || k == 2) && a.n == 0 { return num(if k == 1 { INF } else { -INF }); }
    if A.ver <= 6 && k != 11 && (a.n == 0 || a.n == 1 && (k == 1 || k == 2 || k == 5 || k == 17 && x != 1.0)) { return num(NAN); }
    num(match k {
        0 => abs(x),
        1 => if is_nan(x) || is_nan(y) { NAN } else { min(x, y) },
        2 => if is_nan(x) || is_nan(y) { NAN } else { max(x, y) },
        3 => sin(x), 4 => cos(x), 5 => atan2(x, y), 6 => tan(x), 7 => exp(x), 8 => log(x), 9 => sqrt(x),
        10 => floor(x + 0.5), 11 => rnd.rand_flt(), 12 => floor(x), 13 => ceil(x), 14 => atan(x), 15 => asin(x), 16 => acos(x), 17 => pow(x, y),
        _ => NAN,
    })
}

// ---- Date --------------------------------------------------------------------------------------------------------

var tz_minutes = 0.0;                          // minutes east of UTC
fn days_civil(y0: f64, m: f64) -> f64 {        // days from 1970-01-01 to the first of month m (0-based)
    let y = y0 + floor(m / 12.0);
    let mo = (m % 12.0 + 12.0) % 12.0;
    let a = if mo < 2.0 { y - 1.0 } else { y };
    let era = floor(a / 400.0);
    let yoe = a - era * 400.0;
    let mp = (mo + 10.0) % 12.0;
    let doy = floor((153.0 * mp + 2.0) / 5.0);
    era * 146097.0 + yoe * 365.0 + floor(yoe / 4.0) - floor(yoe / 100.0) + doy - 719468.0
}
struct DT { y: f64, m: f64, d: f64, h: f64, mi: f64, s: f64, ms: f64, wd: f64 }
fn split_time(t: f64) -> DT {
    let day = floor(t / 86400000.0);
    let r = t - day * 86400000.0;
    let z = day + 719468.0;
    let era = floor(z / 146097.0);
    let doe = z - era * 146097.0;
    let yoe = floor((doe - floor(doe / 1460.0) + floor(doe / 36524.0) - floor(doe / 146096.0)) / 365.0);
    let doy = doe - (365.0 * yoe + floor(yoe / 4.0) - floor(yoe / 100.0));
    let mp = floor((5.0 * doy + 2.0) / 153.0);
    let d = doy - floor((153.0 * mp + 2.0) / 5.0) + 1.0;
    let m = if mp < 10.0 { mp + 2.0 } else { mp - 10.0 };
    DT { yoe + era * 400.0 + (if m < 2.0 { 1.0 } else { 0.0 }), m, d, floor(r / 3600000.0), floor(r / 60000.0) % 60.0, floor(r / 1000.0) % 60.0, r % 1000.0, ((day + 4.0) % 7.0 + 7.0) % 7.0 }
}
fn join_time(t: DT) -> f64 { (days_civil(t.y, t.m) + t.d - 1.0) * 86400000.0 + t.h * 3600000.0 + t.mi * 60000.0 + t.s * 1000.0 + t.ms }
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const WDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
fn date_text(v: f64) -> i32 {
    if is_nan(v) { return mk("Invalid Date"); }
    let t = split_time(v + tz_minutes * 60000.0);
    var o: u8[>..] = [];
    format(o, WDAYS[t.wd as i64], " ", MONTHS[t.m as i64], " ", t.d as i64, " ");
    format_int(o, t.h as i64, 10, 2, '0'); o.push(':'); format_int(o, t.mi as i64, 10, 2, '0'); o.push(':'); format_int(o, t.s as i64, 10, 2, '0');
    let z = abs(tz_minutes) as i64;
    o.append(" GMT"); o.push(if tz_minutes < 0.0 { '-' } else { '+' });
    format_int(o, z / 60, 10, 2, '0'); format_int(o, z % 60, 10, 2, '0');
    format(o, " ", t.y as i64);
    return mk(o);
}
fn year_fix(y: f64) -> f64 { if y >= 0.0 && y < 100.0 { y + 1900.0 } else { y } }
fn date_args(a: Ar) -> f64 {
    var t = DT { 1970.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    t.y = year_fix(nn(a, 0));
    t.m = nn(a, 1);
    if a.n > 2 { t.d = nn(a, 2); } if a.n > 3 { t.h = nn(a, 3); } if a.n > 4 { t.mi = nn(a, 4); } if a.n > 5 { t.s = nn(a, 5); } if a.n > 6 { t.ms = nn(a, 6); }
    join_time(t)
}
fn date_fn(k: i64, this: V, a: Ar, ctor: bool) -> V {
    let tz = tz_minutes * 60000.0;
    if k == CTOR {
        if !ctor || this.t != OBJ { return st(date_text(wall_ms())); }
        let o = this.i;
        objs[o].kind = K_DATE;
        objs[o].n = if a.n == 0 || arg(a, 0).t == UND && a.n == 1 { wall_ms() } else if a.n == 1 { nn(a, 0) } else { date_args(a) - tz };
        return this;
    }
    if k == 60 { return num(date_args(a)); }
    if this.t != OBJ || objs[this.i].kind != K_DATE { return un(); }
    let o = this.i;
    let v = objs[o].n;
    if k == 16 || k == 37 { return num(v); }
    if k == 19 { return st(date_text(v)); }
    if k == 17 { objs[o].n = nn(a, 0); return num(objs[o].n); }
    if k == 18 { return num(-tz_minutes); }
    let utc = k >= 21;
    let q = if k == 20 { 20 } else if k >= 30 { k - 21 } else if k >= 21 { k - 21 } else { k };
    let sh = if utc { 0.0 } else { tz };
    if (k < 9 || k >= 21 && k < 30) && is_nan(v) { return num(NAN); }
    var t = split_time((if is_nan(v) { 0.0 } else { v }) + sh);
    if q < 9 && q != 20 {
        return num(match q { 0 => t.y, 1 => t.y - 1900.0, 2 => t.m, 3 => t.d, 4 => t.wd, 5 => t.h, 6 => t.mi, 7 => t.s, _ => t.ms });
    }
    let x = nn(a, 0);
    let y = if a.n > 1 { nn(a, 1) } else { 0.0 };
    match q {
        9 => { t.y = x; if a.n > 1 { t.m = y; } if a.n > 2 { t.d = nn(a, 2); } },
        10 => { t.m = x; if a.n > 1 { t.d = y; } },
        11 => { t.d = x; },
        12 => { t.h = x; if a.n > 1 { t.mi = y; } if a.n > 2 { t.s = nn(a, 2); } if a.n > 3 { t.ms = nn(a, 3); } },
        13 => { t.mi = x; if a.n > 1 { t.s = y; } if a.n > 2 { t.ms = nn(a, 2); } },
        14 => { t.s = x; if a.n > 1 { t.ms = y; } },
        15 => { t.ms = x; },
        20 => { t.y = year_fix(x); },
        _ => {},
    }
    objs[o].n = trunc(join_time(t) - sh);
    num(objs[o].n)
}
