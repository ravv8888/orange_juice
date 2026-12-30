// E4X: XML trees, the XML and XMLList classes, and their operators.
import std;
import strings;
import vm;
import abc;
import avm2;
import run2;
import nat_core;

let X_ELEM = 0; let X_TEXT = 1; let X_CDATA = 2; let X_COMMENT = 3; let X_PI = 4; let X_ATTR = 5; let X_DEAD = 9;
var xn_free: i32[>..<];
// name, uri, prefix, val: atoms or strings, -1 for none. kids, attrs: indexes
// into `als`, -1 while empty; decls: a chain of namespace declarations.
struct Xn { kind: u8, par: i32, name: i32, uri: i32, pre: i32, val: i32, kids: i32, attrs: i32, decls: i32, noti: i32 }
var xns: Xn[>..];
struct Xd { uri: i32, pre: i32, next: i32 }
var xds: Xd[>..];
fn new_xn(kind: i64) -> i64 { let n = Xn { kind as! u8, -1, -1, -1, -1, -1, -1, -1, -1, -1 }; if xn_free.len > 0 { let i = xn_free.pop(); xns[i] = n; return i; } xns.push(n); xns.len - 1 }
fn new_xt(kind: i64, val: i64, par: i64) -> i64 { let n = new_xn(kind); xns[n].val = val as! i32; xns[n].par = par as! i32; n }
fn is_xt(n: i64) -> bool { xns[n].kind == X_TEXT || xns[n].kind == X_CDATA }
fn is_xe(n: i64) -> bool { xns[n].kind == X_ELEM }
// Lists of nodes.
fn xl_len(a: i64) -> i64 { if a < 0 { 0 } else { als[a].len } }
fn xl_at(a: i64, i: i64) -> i64 { sv[als[a].off + i].i }
fn xl_insert(a0: i64, i: i64, v: V) -> i64 {
    let a = if a0 < 0 { new_al(0, un()) } else { a0 };
    let n = als[a].len;
    if n < als[a].cap { als[a].len++; } else { al_resize(a, n + 1, un()); }
    let p = als[a].off;
    var k = n;
    while k > i { sv[p + k] = sv[p + k - 1]; k--; }
    sv[p + i] = v;
    a
}
fn xl_remove(a: i64, i: i64) { let p = als[a].off; for k in i..als[a].len - 1 { sv[p + k] = sv[p + k + 1]; } als[a].len--; }
fn xl_find(a: i64, n: i64) -> i64 { for i in xl_len(a) { if xl_at(a, i) == n { return i; } } -1 }
fn kid_n(n: i64) -> i64 { xl_len(xns[n].kids) }
fn kid(n: i64, i: i64) -> i64 { xl_at(xns[n].kids, i) }
fn nv(n: i64) -> V { V { t: INT, i: n as! i32, .. } }
fn put_kid(p: i64, i: i64, c: i64) { xns[c].par = p as! i32; let a = xl_insert(xns[p].kids, i, nv(c)); xns[p].kids = a as! i32; }
fn put_attr(p: i64, i: i64, c: i64) { xns[c].par = p as! i32; let a = xl_insert(xns[p].attrs, i, nv(c)); xns[p].attrs = a as! i32; }
fn drop_kid(p: i64, i: i64) { if i < kid_n(p) { xns[kid(p, i)].par = -1; xl_remove(xns[p].kids, i); } }

// ---- names -----------------------------------------------------------------------------------------------

struct Xq { name: i32, attr: bool, any: bool, qn: bool, uri: i32, pub: bool, one: i32, s0: i32, sn: i32, idx: i64 }
fn expl_uri(one: i64) -> i32 { if one > 0 && nst[one].kind == N_PUBLIC && S[nst[one].uri].len > 0 { nst[one].uri } else { -1 } }
fn raw_xq(q: Q&) -> Xq {
    let one = if q.one >= 0 { q.one as i64 } else if q.sn == 0 && q.pub { NS_PUB } else { -1 };
    var x = Xq { q.name, q.attr, one == 0, one > 0 && one != NS_PUB, expl_uri(one), false, one as! i32, q.s0, q.sn, -1 };
    if q.kv.t == INT && q.kv.i >= 0 { x.idx = q.kv.i; if x.name < 0 { x.name = at_num(q.kv.i); } } else if x.name >= 0 { x.idx = key_index(x.name); }
    x
}
fn text_xq(s: i64) -> Xq { x_text(Xq { -1, false, false, false, -1, true, -1, 0, 0, -1 }, txt(s)) }
fn x_text(x0: Xq, t: const u8[:]) -> Xq {
    var x = x0;
    if t.len > 0 && t[0] == '@' { x.attr = true; if t == "@*" { x.name = -1; x.any = true; } else { x.name = at(t[1..]); } }
    else if t == "*" { x.name = -1; x.any = true; }
    else { x.name = at(t); }
    x.idx = if x.name >= 0 { key_index(x.name) } else { -1 };
    x
}
fn norm(q: Xq) -> Xq {                         // what a name in a script means inside XML
    if q.uri >= 0 || q.attr || q.name < 0 || q.any { return q; }
    var x = x_text(q, txt(q.name));
    if !x.any && !x.attr { if S[dxns].len > 0 { x.uri = atom(dxns); x.one = intern_ns(N_PUBLIC, x.uri); x.pub = false; } else { x.pub = true; } }
    x
}
fn x_match(n: i64, x: Xq) -> bool {
    let q = xns[n];
    if (q.kind == X_ATTR) != x.attr { return false; }
    if x.name < 0 && !x.qn { return true; }
    if x.name >= 0 && q.name != x.name || q.name < 0 { return false; }
    if x.any { return true; }
    let plain = q.uri < 0 || S[q.uri].len == 0;
    if x.pub && plain { return true; }
    if x.one >= 0 { if x.one == 0 { return true; } if nst[x.one].kind != N_PUBLIC { return plain; } return if q.uri < 0 { S[nst[x.one].uri].len == 0 } else { seq(nst[x.one].uri, q.uri) }; }
    var pubs = x.pub;
    for i in x.sn { let k = asets[x.s0 + i]; if nst[k].kind == N_PUBLIC { pubs = true; } }
    if !pubs { return plain; }
    for i in x.sn { let k = asets[x.s0 + i]; if if q.uri < 0 { S[nst[k].uri].len == 0 } else { seq(nst[k].uri, q.uri) } { return true; } }
    false
}
recursive fn arg_xq(v: V, attr: bool) -> Xq {  // a name given to a method
    if v.t <= NUL { err0(ER_TYPE, 1010); return text_xq(a_empty); }
    if v.t == OBJ && obs[v.i].kind == O_QNAME {
        let o = obs[v.i];
        let one = max(0, o.a);
        return Xq { o.b, attr || o.c == 1, o.a < 0, o.a > 0 && o.a != NS_PUB, expl_uri(one), false, one as! i32, 0, 0, if o.b >= 0 { key_index(o.b) } else { -1 } };
    }
    let s = to_s2(v);
    if thrown { return text_xq(a_empty); }
    var x = text_xq(s);
    if attr { x.attr = true; }
    x
}
fn ns_of_xq(x: Xq) -> i32 { if x.uri >= 0 { x.uri } else if S[dxns].len > 0 { atom(dxns) } else { -1 } }

// ---- reading --------------------------------------------------------------------------------------------------

var x_nocomment = true; var x_nopi = true; var x_nowhite = true; var x_pretty = true; var x_indent = 2;
fn is_ws(c: u8) -> bool { c == ' ' || c == '\t' || c == '\n' || c == '\r' }
fn all_ws(t: const u8[:]) -> bool { for c in t { if !is_ws(c) { return false; } } true }
fn unentity(b: const u8[:]) -> i32 {
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len {
        if b[i] != '&' { o.push(b[i]); i++; continue; }
        var e = i;
        while e < b.len && b[e] != ';' { e++; }
        if e >= b.len { o.append(b[i..]); break; }
        let n = b[i + 1..e];
        if n == "amp" { o.push('&'); } else if n == "lt" { o.push('<'); } else if n == "gt" { o.push('>'); } else if n == "quot" { o.push('"'); } else if n == "apos" { o.push('\''); }
        else {
            var c = -1;
            if n.len > 1 && n[0] == '#' { let hx = n[1] == 'x'; let v, ok = parse_int(n[(if hx { 2 } else { 1 })..], if hx { 16 } else { 10 }); if ok && v >= 0 && v < 0x110000 && !(v >= 0xD800 && v < 0xE000) { c = v; } }
            if c >= 0 { push_utf8(o, c); } else { o.append(b[i..e + 1]); }
        }
        i = e + 1;
    }
    mk(o)
}
struct Xb { pre: i32, uri: i32, depth: i32 }
var xbs: Xb[>..<];                             // prefixes bound by the open elements
fn bound(pre: i64) -> i32 { var i = xbs.len - 1; while i >= 0 { if xbs[i].pre == pre { return xbs[i].uri; } i--; } if txt(pre) == "xml" { return at("http://www.w3.org/XML/1998/namespace"); } -1 }
fn split_name(t: const u8[:]) -> i32, i32 { let i = position(t, ':'); if i < 0 { return -1, at(t); } let p = at(t[..i]); return p, at(t[i + 1..]); }
// Parses `s`; the top-level nodes go on `il`.
fn x_parse(s: i64, nocomment: bool, nopi: bool, nowhite: bool) {
    let l0 = il.len;                           // il[l0..]: first the open elements, then moved aside
    var open: i32[>..] = [];
    var tops: i32[>..] = [];
    var p = 0;
    fn bad(c: i64) { err0(ER_TYPE, c); }
    let b0 = xbs.len;
    fn add(open: i32[:], tops: i32[>..]&, n: i64) { if open.len > 0 { let o = open[open.len - 1]; put_kid(o, kid_n(o), n); } else { tops.push(n as! i32); } }
    loop {
        let t = txt(s);
        if p >= t.len { break; }
        if t[p] != '<' {
            var e = p;
            while e < t.len && t[e] != '<' { e++; }
            let raw_ = t[p..e];
            p = e;
            // White space that an entity makes counts as white space too.
            let u = unentity(raw_);
            let w = txt(u);
            if !(nowhite && all_ws(w)) { let v = if nowhite { mk(trim_ws(w)) } else { u }; add(open, tops, new_xt(X_TEXT, v, -1)); }
            continue;
        }
        if starts_with(t[p..], "<!--") {
            let e = find(t[p + 4..], "-->");
            if e < 0 { bad(1094); break; }
            if !nocomment { add(open, tops, new_xt(X_COMMENT, mk(t[p + 4..p + 4 + e]), -1)); }
            p += e + 7;
            continue;
        }
        if starts_with(t[p..], "<![CDATA[") {
            let e = find(t[p + 9..], "]]>");
            if e < 0 { bad(1091); break; }
            add(open, tops, new_xt(X_CDATA, mk(t[p + 9..p + 9 + e]), -1));
            p += e + 12;
            continue;
        }
        if starts_with(t[p..], "<!") {
            if p + 9 > t.len || !same_fold(t[p + 2..p + 9], "doctype") { bad(1090); break; }
            var deep = 0; var e = p;
            while e < t.len { if t[e] == '<' { deep++; } else if t[e] == '>' { deep--; if deep == 0 { break; } } e++; }
            if e >= t.len { bad(1093); break; }
            p = e + 1;
            continue;
        }
        if starts_with(t[p..], "<?") {
            let decl = starts_with(t[p..], "<?xml") && p + 5 < t.len && (is_ws(t[p + 5]) || t[p + 5] == '?');
            let e = find(t[p + 2..], "?>");
            if e < 0 { bad(if decl { 1092 } else { 1097 }); break; }
            let body = t[p + 2..p + 2 + e];
            p += e + 4;
            if decl || nopi { continue; }
            var k = 0;
            while k < body.len && !is_ws(body[k]) { k++; }
            let nm = at(body[..k]);
            while k < txt(s)[p - e - 2..p - 2].len && is_ws(txt(s)[p - e - 2 + k]) { k++; }
            let n = new_xt(X_PI, mk(txt(s)[p - e - 2 + k..p - 2]), -1);
            xns[n].name = nm;
            add(open, tops, n);
            continue;
        }
        // The end of the tag, past any quoted '>'.
        var e = p + 1; var qu: u8 = 0;
        while e < t.len { if qu != 0 { if t[e] == qu { qu = 0; } } else if t[e] == '"' || t[e] == '\'' { qu = t[e]; } else if t[e] == '>' { break; } e++; }
        if e >= t.len { bad(1090); break; }
        if t[p + 1] == '/' {
            var z = e;
            while z > p + 2 && is_ws(t[z - 1]) { z--; }
            let nm = t[p + 2..z];
            if open.len == 0 { bad(1088); break; }
            let o = open[open.len - 1];
            let full = xname(o);
            let w = txt(full);
            if nm != w && !(starts_with(nm, w) && nm.len > w.len && (nm[w.len] == ' ' || nm[w.len] == '\t' || nm[w.len] == '/')) { err(ER_TYPE, 1085, w, w, ""); break; }
            open.pop();
            while xbs.len > b0 && xbs[xbs.len - 1].depth > open.len { xbs.pop(); }
            if open.len == 0 { tops.push(o); }
            p = e + 1;
            continue;
        }
        let empty = t[e - 1] == '/' && e > p + 1;
        let n = x_tag(s, p + 1, if empty { e - 1 } else { e }, open.len + 1);
        if n < 0 { break; }
        p = e + 1;
        if empty { add(open, tops, n); while xbs.len > b0 && xbs[xbs.len - 1].depth > open.len { xbs.pop(); } }
        else { if open.len > 0 { let o = open[open.len - 1]; put_kid(o, kid_n(o), n); } open.push(n as! i32); }
    }
    if !thrown && open.len > 0 { let w = xns[open[open.len - 1]].name; err(ER_TYPE, 1085, txt(w), txt(w), ""); }
    xbs.resize(b0, Xb { 0, 0, 0 });
    il_drop(l0);
    il.append(tops);
}
fn trim_ws(t: const u8[:]) -> const u8[:] { var a = 0; var b = t.len; while a < b && (is_ws(t[a]) || t[a] == 12) { a++; } while b > a && (is_ws(t[b - 1]) || t[b - 1] == 12) { b--; } t[a..b] }
fn xname(n: i64) -> i32 { let q = xns[n]; if q.pre >= 0 && S[q.pre].len > 0 { mk(str(txt(q.pre), ":", txt(q.name))) } else { q.name } }
struct Xa { name: Span, val: i32 }
var xas: Xa[>..<];
fn x_tag(s: i64, a: i64, b: i64, depth: i64) -> i64 {        // the element at txt(s)[a..b], or -1 with an error
    let t = txt(s);
    var i = a;
    while i < b && !is_ws(t[i]) { i++; }
    let name = Span { a, i };
    if i == a { err0(ER_TYPE, 1090); return -1; }
    xas.clear();
    while i < b {
        while i < b && is_ws(t[i]) { i++; }
        if i >= b { break; }
        let k0 = i;
        while i < b && t[i] != '=' && !is_ws(t[i]) { i++; }
        let k = Span { k0, i };
        while i < b && is_ws(t[i]) { i++; }
        if i >= b || t[i] != '=' { err0(ER_TYPE, 1090); return -1; }
        i++;
        while i < b && is_ws(t[i]) { i++; }
        if i >= b || t[i] != '"' && t[i] != '\'' { err0(ER_TYPE, 1090); return -1; }
        let v0 = i + 1;
        i = v0;
        while i < b && t[i] != t[v0 - 1] { i++; }
        if i >= b { err0(ER_TYPE, 1090); return -1; }
        for q in xas { if t[q.name.a..q.name.b] == t[k.a..k.b] { err(ER_TYPE, 1104, t[k.a..k.b], t[name.a..name.b], ""); return -1; } }
        xas.push(Xa { k, 0 });
        let u = unentity(txt(s)[v0..i]);
        xas[xas.len - 1].val = u;
        i++;
    }
    let n = new_xn(X_ELEM);
    var tail = -1;
    for q in xas {
        let pre, loc = split_name(txt(s)[q.name.a..q.name.b]);
        let dflt = pre < 0 && txt(loc) == "xmlns";
        if !dflt && !(pre >= 0 && txt(pre) == "xmlns") { continue; }
        let d = Xd { atom(q.val), if dflt { a_empty } else { loc }, -1 };
        xds.push(d);
        let k = (xds.len - 1) as! i32;
        if tail < 0 { xns[n].decls = k; } else { xds[tail].next = k; }
        tail = k;
        xbs.push(Xb { d.pre, d.uri, depth as! i32 });
    }
    let pre, loc = split_name(txt(s)[name.a..name.b]);
    xns[n].name = loc;
    if pre >= 0 {
        let u = bound(pre);
        if u < 0 { err(ER_TYPE, 1083, txt(pre), txt(loc), ""); return -1; }
        xns[n].uri = u; xns[n].pre = pre;
    } else {
        var own = -1;
        var d = xns[n].decls;
        while d >= 0 { if S[xds[d].pre].len == 0 { own = xds[d].uri; } d = xds[d].next; }
        let u = if own >= 0 { own } else { bound(a_empty) };
        if u >= 0 { if S[u].len > 0 || own >= 0 { xns[n].uri = u as! i32; } } else if S[dxns].len > 0 { xns[n].uri = atom(dxns); }
    }
    for q in xas {
        let pr, lo = split_name(txt(s)[q.name.a..q.name.b]);
        if pr < 0 && txt(lo) == "xmlns" || pr >= 0 && txt(pr) == "xmlns" { continue; }
        let c = new_xt(X_ATTR, q.val, n);
        xns[c].name = lo;
        if pr >= 0 { let u = bound(pr); if u < 0 { err(ER_TYPE, 1083, txt(pr), txt(lo), ""); return -1; } xns[c].uri = u; xns[c].pre = pr; }
        put_attr(n, xl_len(xns[n].attrs), c);
    }
    n
}

// ---- writing ---------------------------------------------------------------------------------------------------------

fn put_attr_text(s: i64) { for c in txt(s) { match c { '"' => { tb.append("&quot;"); }, '<' => { tb.append("&lt;"); }, '&' => { tb.append("&amp;"); }, '\n' => { tb.append("&#xA;"); }, '\r' => { tb.append("&#xD;"); }, '\t' => { tb.append("&#x9;"); }, 0 => { tb.append("&#x0;"); }, _ => { tb.push(c); } } } }
fn put_elem_text(s: i64) { for c in txt(s) { match c { '<' => { tb.append("&lt;"); }, '>' => { tb.append("&gt;"); }, '&' => { tb.append("&amp;"); }, 0 => { tb.append("&#x0;"); }, _ => { tb.push(c); } } } }
struct Xs { uri: i32, pre: i32 }
var xss: Xs[>..<];                             // namespaces in scope while writing, and other passing lists of them
fn scope_ns(n0: i64, base: i64) {              // those in scope at a node, pushed on `xss`
    var n = n0;
    while n >= 0 {
        var d = xns[n].decls;
        while d >= 0 {
            let q = xds[d];
            var have = false;
            for i in base..xss.len { if if q.pre >= 0 { xss[i].pre == q.pre } else { xss[i].uri == q.uri } { have = true; break; } }
            if !have { xss.push(Xs { q.uri, q.pre }); }
            d = q.next;
        }
        n = xns[n].par;
    }
}
fn xss_drop(k: i64) { xss.resize(k, Xs { 0, 0 }); }
fn pre_for(uri: i64) -> i32 { for q in xss { if q.uri == uri { return q.pre; } } -2 }
fn put_name(n: i64) { let q = xns[n]; if q.uri >= 0 { let p = pre_for(q.uri); if p >= 0 && S[p].len > 0 { tb.append(txt(p)); tb.push(':'); } } if q.name >= 0 { tb.append(txt(q.name)); } }
fn spaces(n: i64) { for i in max(0, n) { tb.push(' '); } }
recursive fn x_write(n: i64, ind: i64) {       // onto `tb`; ind < 0: not pretty
    if ind > 0 { spaces(ind); }
    let q = xns[n];
    match q.kind {
        X_TEXT => { put_elem_text(q.val); return; }, X_ATTR => { put_attr_text(q.val); return; },
        X_PI => { tb.append("<?"); if q.name >= 0 { tb.append(txt(q.name)); } tb.push(' '); tb.append(txt(q.val)); tb.append("?>"); return; },
        X_COMMENT => { tb.append("<!--"); tb.append(txt(q.val)); tb.append("-->"); return; }, X_CDATA => { tb.append("<![CDATA["); tb.append(txt(q.val)); tb.append("]]>"); return; },
        _ => {},
    }
    let b0 = xss.len;
    scope_ns(n, b0);
    var w = b0;
    for i in b0..xss.len { var have = false; for j in b0 { if xss[j].uri == xss[i].uri && xss[j].pre == xss[i].pre { have = true; break; } } if !have { xss[w] = xss[i]; w++; } }
    xss_drop(w);
    if q.uri >= 0 && pre_for(q.uri) == -2 { xss.push(Xs { q.uri, q.pre }); }
    for i in xl_len(q.attrs) { let a = xns[xl_at(q.attrs, i)]; if a.uri >= 0 && pre_for(a.uri) == -2 { xss.push(Xs { a.uri, a.pre }); } }
    tb.push('<');
    put_name(n);
    for i in xl_len(q.attrs) { let a = xl_at(q.attrs, i); tb.push(' '); put_name(a); tb.append("=\""); put_attr_text(xns[a].val); tb.push('"'); }
    for i in b0..xss.len { let z = xss[i]; tb.append(" xmlns"); if z.pre >= 0 && S[z.pre].len > 0 { tb.push(':'); tb.append(txt(z.pre)); } tb.append("=\""); put_attr_text(z.uri); tb.push('"'); }
    let k = kid_n(n);
    if k == 0 { tb.append("/>"); xss_drop(b0); return; }
    tb.push('>');
    let lines = ind >= 0 && (k > 1 || !is_xt(kid(n, 0)));
    for i in k { if lines { tb.push('\n'); } x_write(kid(n, i), if lines { ind + x_indent } else { -1 }); }
    if lines { tb.push('\n'); spaces(ind); }
    tb.append("</"); put_name(n); tb.push('>');
    xss_drop(b0);
}
fn x_out(n: i64) { let b0 = xss.len; if b0 > 0 { xss_drop(0); } x_write(n, if x_pretty && x_indent >= 0 { 0 } else { -1 }); }
fn x_simple(n: i64) -> bool { let k = xns[n].kind; if k == X_COMMENT || k == X_PI { return false; } if k == X_ELEM { for i in kid_n(n) { if is_xe(kid(n, i)) { return false; } } } true }
fn x_complex(n: i64) -> bool { is_xe(n) && !x_simple(n) }
recursive fn x_text_out(n: i64) {
    let k = xns[n].kind;
    if k == X_TEXT || k == X_CDATA || k == X_ATTR { tb.append(txt(xns[n].val)); }
    else if k == X_ELEM && x_simple(n) { for i in kid_n(n) { let c = kid(n, i); if xns[c].kind != X_COMMENT && xns[c].kind != X_PI { x_text_out(c); } } }
    else { x_out(n); }
}
fn x_str(n: i64) -> i32 { let k = tb.len; x_text_out(n); let v = tb_take(k); v.i }

// ---- objects ------------------------------------------------------------------------------------------------------------

fn x_ob(n: i64) -> V { class_of_type(t_xml); let o = new_ob(t_xml); obs[o].a = n as! i32; obs[o].kind = O_XML as! u8; otag(o) }
var xqs: Xq[>..];
fn new_xl(target: i64, x: Xq, has: bool) -> i64 {
    class_of_type(t_xmllist);
    let o = new_ob(t_xmllist);
    obs[o].a = new_al(0, un()) as! i32;
    obs[o].b = target as! i32;
    obs[o].c = -1; obs[o].d = 0;
    if has { xqs.push(x); obs[o].c = (xqs.len - 1) as! i32; }
    o
}
fn any_xq() -> Xq { Xq { -1, false, true, false, -1, true, -1, 0, 0, -1 } }
fn xl_push(o: i64, v: V) { xl_insert(obs[o].a, als[obs[o].a].len, v); }
fn xl_dirty(o: i64) { if als[obs[o].a].len > 0 { obs[o].d = 1; } }
fn is_x(v: V) -> bool { v.t == OBJ && obs[v.i].kind == O_XML }
fn is_xl(v: V) -> bool { v.t == OBJ && obs[v.i].kind == O_XMLLIST }
fn xnode(v: V) -> i64 { if v.t == INT { v.i } else { obs[v.i].a } }
fn xcount(o: i64) -> i64 { als[obs[o].a].len }
fn xl_node(o: i64, i: i64) -> i64 { xnode(sv[als[obs[o].a].off + i]) }
fn xl_ob(o: i64, i: i64) -> V {                // the item as an object, the same one each time
    let p = als[obs[o].a].off + i;
    if sv[p].t == INT { let v = x_ob(sv[p].i); sv[als[obs[o].a].off + i] = v; return v; }
    sv[p]
}
fn xml_count(o: i64) -> i64 { xcount(o) }
fn xml_item(o: i64, i: i64) -> V { if i >= 0 && i < xcount(o) { xl_ob(o, i) } else { un() } }
recursive fn x_copy(n: i64) -> i64 {
    let c = new_xn(xns[n].kind);
    let q = xns[n];
    xns[c].name = q.name; xns[c].uri = q.uri; xns[c].pre = q.pre; xns[c].val = q.val;
    var d = q.decls; var tail = -1;
    while d >= 0 { let z = xds[d]; xds.push(Xd { z.uri, z.pre, -1 }); let k = (xds.len - 1) as! i32; if tail < 0 { xns[c].decls = k; } else { xds[tail].next = k; } tail = k; d = z.next; }
    for i in xl_len(q.attrs) { let a = x_copy(xl_at(q.attrs, i)); put_attr(c, i, a); }
    for i in xl_len(q.kids) { let a = x_copy(xl_at(q.kids, i)); put_kid(c, i, a); }
    c
}
recursive fn x_same(a: i64, b: i64) -> bool {
    let p = xns[a]; let q = xns[b];
    if p.name != q.name || p.uri != q.uri { return false; }
    if is_xt(a) && is_xt(b) { return seq(p.val, q.val); }
    if p.kind != q.kind { return false; }
    if p.kind != X_ELEM { return seq(p.val, q.val); }
    if xl_len(p.kids) != xl_len(q.kids) || xl_len(p.attrs) != xl_len(q.attrs) { return false; }
    for i in xl_len(p.attrs) { var ok = false; for j in xl_len(q.attrs) { if x_same(xl_at(p.attrs, i), xl_at(q.attrs, j)) { ok = true; break; } } if !ok { return false; } }
    for i in xl_len(p.kids) { if !x_same(xl_at(p.kids, i), xl_at(q.kids, i)) { return false; } }
    true
}
fn over_or_same(p: i64, n: i64) -> bool { var q = p; while q >= 0 { if q == n { return true; } q = xns[q].par; } false }
recursive fn x_insert(p: i64, i: i64, v: V) {
    if !is_xe(p) { return; }
    if is_x(v) && over_or_same(p, xnode(v)) { err0(ER_TYPE, 1118); return; }
    if is_xl(v) { for k in xcount(v.i) { put_kid(p, i + k, xl_node(v.i, k)); } }
    else { let d = new_xn(X_ELEM); put_kid(p, i, d); xns[d].par = -1; x_replace(p, i, v); }
}
recursive fn x_replace(p: i64, i: i64, v: V) {
    if !is_xe(p) { return; }
    if is_x(v) && xns[xnode(v)].kind != X_ATTR {
        let n = xnode(v);
        if is_xe(n) && over_or_same(p, n) { err0(ER_TYPE, 1118); return; }
        if i < kid_n(p) { if kid(p, i) != n { xns[kid(p, i)].par = -1; } sv[als[xns[p].kids].off + i] = nv(n); xns[n].par = p as! i32; } else { put_kid(p, kid_n(p), n); }
    } else if is_xl(v) { drop_kid(p, i); x_insert(p, i, v); }
    else {
        let s = to_s2(v);
        if thrown { return; }
        let n = new_xt(X_TEXT, s, p);
        if i < kid_n(p) { xns[kid(p, i)].par = -1; sv[als[xns[p].kids].off + i] = nv(n); } else { put_kid(p, kid_n(p), n); }
    }
}
fn x_kids(o: i64, x: Xq, only: i64, has: bool) -> V {   // the matching children as a list; only: 0 all, 1 elements
    let n = obs[o].a;
    let l = new_xl(o, x, has);
    if is_xe(n) {
        let a = if x.attr { xns[n].attrs } else { xns[n].kids };
        for i in xl_len(a) { let c = xl_at(a, i); if (only == 0 || is_xe(c)) && x_match(c, x) { xl_push(l, nv(c)); } }
    }
    xl_dirty(l);
    otag(l)
}
recursive fn xg(o: i64, x: Xq) -> V {          // the property x of an XML or XMLList
    if obs[o].kind == O_XML {
        if x.uri < 0 && x.idx >= 0 && !x.attr { return if x.idx == 0 { otag(o) } else { un() }; }
        return x_kids(o, norm(x), 0, true);
    }
    if x.uri < 0 && x.idx >= 0 && !x.attr { return xml_item(o, x.idx); }
    let l = new_xl(o, x, true);
    for i in xcount(o) {
        if !is_xe(xl_node(o, i)) { continue; }
        let c = xl_ob(o, i);
        let g = xg(c.i, x);
        if g.t == OBJ && is_xl(g) && xcount(g.i) > 0 { x_append(l, g); }
        else if is_x(g) && kid_n(xnode(g)) > 0 { x_append(l, g); }
    }
    otag(l)
}
fn x_append(l: i64, v: V) {
    if is_xl(v) { obs[l].d = 0; obs[l].b = obs[v.i].b; obs[l].c = obs[v.i].c; for i in xcount(v.i) { xl_push(l, sv[als[obs[v.i].a].off + i]); } }
    else if is_x(v) { obs[l].d = 1; xl_push(l, v); }
}
recursive fn xml_get(o: i64, q: Q&) -> V { xg(o, raw_xq(q)) }
fn x_has(n: i64, x: Xq) -> bool {
    if x.uri >= 0 { return false; }
    if x.idx >= 0 && !x.attr { return x.idx == 0; }
    if !is_xe(n) { return false; }
    let a = if x.attr { xns[n].attrs } else { xns[n].kids };
    for i in xl_len(a) { if x_match(xl_at(a, i), x) { return true; } }
    false
}
fn xml_has(o: i64, q: Q&) -> bool {
    let x = norm(raw_xq(q));
    if obs[o].kind == O_XML { return x_has(obs[o].a, x) || q.pub && q.name >= 0 && dfind(o, q.name) >= 0; }
    if x.idx >= 0 && !x.attr { return x.idx < xcount(o); }
    for i in xcount(o) { if is_xe(xl_node(o, i)) && x_has(xl_node(o, i), x) { return true; } }
    false
}
// Takes the matching ones off a list; the place and node of the first.
fn x_take(p: i64, attrs: bool, x: Xq, free: bool) -> i64, i64 {
    let a = if attrs { xns[p].attrs } else { xns[p].kids };
    var at_ = -1; var first = -1; var w = 0;
    let off = if a >= 0 { als[a].off } else { 0 };
    for i in xl_len(a) {
        let c = sv[off + i].i;
        if x.name < 0 && !x.qn || x_match(c, x) { if at_ < 0 { at_ = i; first = c; } xns[c].par = -1; } else { sv[off + w] = nv(c); w++; }
    }
    if a >= 0 { als[a].len = w; }
    return at_, first;
}
recursive fn x_del(o: i64, x0: Xq) {
    if obs[o].kind == O_XMLLIST {
        if x0.idx >= 0 && !x0.attr && x0.name >= 0 {
            if x0.idx < xcount(o) {
                let n = xl_node(o, x0.idx);
                xl_remove(obs[o].a, x0.idx);
                let p = xns[n].par as i64;
                if p >= 0 { let a = if xns[n].kind == X_ATTR { xns[p].attrs } else { xns[p].kids }; let i = xl_find(a, n); if i >= 0 { xl_remove(a, i); } xns[n].par = -1; }
            }
            return;
        }
        for i in xcount(o) { if is_xe(xl_node(o, i)) { let c = xl_ob(o, i); x_del(c.i, x0); } }
        return;
    }
    let x = norm(x0);
    if x.idx >= 0 && !x.attr { return; }
    let n = obs[o].a;
    if !is_xe(n) { return; }
    if x.attr { let a, b = x_take(n, true, x, true); return; }
    var i = 0;
    while i < kid_n(n) { let c = kid(n, i); if x.name < 0 && !x.qn || is_xe(c) && x_match(c, x) { drop_kid(n, i); } else { i++; } }
}
recursive fn xml_del(o: i64, q: Q&) -> bool { x_del(o, raw_xq(q)); true }
recursive fn x_notify(n: i64, cmd: const u8[:], v: V, detail: V) {
    var c = n;
    while c >= 0 {
        let f = xns[c].noti;
        if f >= 0 { let b = R.len; R.push(x_ob(c)); R.push(sval(cmd)); R.push(x_ob(n)); R.push(v); R.push(detail); call_v(otag(f), nul(), b, 5); R.resize(b); thrown = false; }
        c = xns[c].par;
    }
}
fn is_leaf(n: i64) -> bool { xns[n].kind == X_ATTR || xns[n].kind == X_TEXT }
fn xl_copy(o: i64) -> i64 { x_target(o); let l = new_xl(obs[o].b, any_xq(), false); obs[l].c = obs[o].c; for i in xcount(o) { let c = x_copy(xl_node(o, i)); xl_push(l, nv(c)); } l }
recursive fn xs(o: i64, x0: Xq, v0: V) {       // sets a property
    if obs[o].kind == O_XMLLIST { xls(o, x0, v0); return; }
    let x = norm(x0);
    if x.idx >= 0 && !x.attr { err0(ER_TYPE, 1087); return; }
    let n = obs[o].a;
    if !is_xe(n) { return; }
    var v = v0;
    if is_x(v) { let k = xnode(v); v = if is_leaf(k) { st(x_str(k)) } else { x_ob(x_copy(k)) }; }
    else if is_xl(v) { v = if xcount(v.i) == 1 && is_leaf(xl_node(v.i, 0)) { st(x_str(xl_node(v.i, 0))) } else { otag(xl_copy(v.i)) }; }
    else { v = st(to_s2(v)); if thrown { return; } }
    if x.attr {
        var s = a_empty;
        if is_xl(v) { let k = tb.len; for i in xcount(v.i) { if i > 0 { tb.push(' '); } x_text_out(xl_node(v.i, i)); } let z = tb_take(k); s = z.i; }
        else if is_x(v) { s = x_str(xnode(v)); } else { s = v.i; }
        let i, old = x_take(n, true, x, false);
        if i >= 0 { let was = xns[old].val; xns[old].val = s; put_attr(n, i, old); x_notify(n, "attributeChanged", st(xns[old].name), st(was)); }
        else if x.name >= 0 {
            let a = new_xt(X_ATTR, s, n);
            xns[a].name = x.name; xns[a].uri = x.uri;
            put_attr(n, xl_len(xns[n].attrs), a);
            x_notify(n, "attributeAdded", st(x.name), st(s));
        }
        return;
    }
    if x.name >= 0 && !is_xml_name(txt(x.name)) { return; }
    let prim = !is_x(v) && !is_xl(v) && x.name >= 0;
    var i, was = x_take(n, false, x, false);
    if i >= 0 { put_kid(n, i, was); }
    else {
        i = kid_n(n);
        let d = new_xn(X_ELEM);
        put_kid(n, i, d);
        if prim { xns[d].name = x.name; xns[d].uri = ns_of_xq(x); }
    }
    if prim {
        let c = kid(n, i);
        while kid_n(c) > 0 { drop_kid(c, kid_n(c) - 1); }
        if S[v.i].len > 0 { x_replace(c, 0, v); }
    } else { x_replace(n, i, v); }
}
fn x_target(o: i64) {                          // finds the target anew after changes in the tree
    if obs[o].d == 0 || xcount(o) == 0 { return; }
    let n = xl_node(o, xcount(o) - 1);
    let p = xns[n].par as i64;
    if p >= 0 { if obs[o].b >= 0 && obs[obs[o].b].kind == O_XML && obs[obs[o].b].a != p { let v = x_ob(p); obs[o].b = v.i; } } else { obs[o].b = -1; }
    if xns[n].kind != X_PI && xns[n].name >= 0 {
        let u = xns[n].uri;
        xqs.push(Xq { xns[n].name, false, false, u >= 0, if u >= 0 && S[u].len > 0 { u } else { -1 }, u < 0, if u >= 0 { intern_ns(N_PUBLIC, u) } else { -1 }, 0, 0, -1 });
        obs[o].c = (xqs.len - 1) as! i32;
    }
    obs[o].d = 0;
}
recursive fn x_resolve(o: i64) -> i64 {        // the list, or the object that would hold its first item; -1
    if obs[o].kind == O_XML || xcount(o) > 0 { return o; }
    x_target(o);
    if obs[o].b < 0 || obs[o].c < 0 { return -1; }
    let x = xqs[obs[o].c];
    if x.attr || x.name < 0 { return -1; }
    let base = x_resolve(obs[o].b);
    if base < 0 || thrown { return -1; }
    let t = xg(base, x);
    if t.t != OBJ { return -1; }
    let cnt = if is_xl(t) { xcount(t.i) } else { kid_n(xnode(t)) };
    if cnt == 0 {
        if obs[base].kind == O_XMLLIST && xcount(base) > 1 { err0(ER_TYPE, 1089); return -1; }
        xs(base, x, st(a_empty));
        if thrown { return -1; }
        let r = xg(base, x);
        return if r.t == OBJ { r.i } else { -1 };
    }
    t.i
}
recursive fn xls(o: i64, x: Xq, v0: V) {
    var v = v0;
    if x.name >= 0 && !x.attr && x.idx >= 0 {
        x_target(o);
        var i = x.idx;
        var r = -1;
        if obs[o].b >= 0 { r = x_resolve(obs[o].b); if r < 0 { return; } }
        if i >= xcount(o) {
            var p = -1;
            if r >= 0 { if obs[r].kind == O_XML { p = obs[r].a; } else { if xcount(r) != 1 { return; } p = xl_node(r, 0); } }
            if p >= 0 && !is_xe(p) { return; }
            var y = -1;
            let tx = if obs[o].c >= 0 { xqs[obs[o].c] } else { any_xq() };
            if tx.attr {
                if p < 0 || x_has(p, tx) || tx.name < 0 { return; }
                y = new_xt(X_ATTR, a_empty, p); xns[y].name = tx.name; xns[y].uri = tx.uri;
            } else if tx.name < 0 || is_x(v) && is_leaf(xnode(v)) { y = new_xt(X_TEXT, a_empty, p); }
            else { y = new_xn(X_ELEM); xns[y].par = p as! i32; xns[y].name = tx.name; xns[y].uri = ns_of_xq(tx); }
            i = xcount(o);
            if xns[y].kind != X_ATTR {
                if p >= 0 {
                    var j = kid_n(p);
                    if i > 0 { j = 0; let last = xl_node(o, i - 1); while j < kid_n(p) - 1 && kid(p, j) != last { j++; } j++; }
                    x_insert(p, j, x_ob(y));
                    if thrown { return; }
                }
                if is_x(v) { let z = xns[xnode(v)]; if z.name >= 0 { xns[y].name = z.name; } xns[y].uri = z.uri; xns[y].pre = z.pre; }
                if is_xl(v) && obs[v.i].c >= 0 { let z = xqs[obs[v.i].c]; if z.name >= 0 { xns[y].name = z.name; } let u = ns_of_xq(z); if u >= 0 { xns[y].uri = u; xns[y].pre = -1; } }
            }
            x_append(o, x_ob(y));
        }
        if is_xl(v) { if xcount(v.i) == 1 && is_leaf(xl_node(v.i, 0)) { v = st(x_str(xl_node(v.i, 0))); } }
        else if is_x(v) { if is_leaf(xnode(v)) { v = st(x_str(xnode(v))); } }
        else { v = st(to_s2(v)); if thrown { return; } }
        let c = xl_node(o, i);
        let p = xns[c].par as i64;
        if xns[c].kind == X_ATTR {
            if p >= 0 {
                let z = Xq { xns[c].name, true, false, false, xns[c].uri, xns[c].uri < 0, if xns[c].uri >= 0 { intern_ns(N_PUBLIC, xns[c].uri) } else { -1 }, 0, 0, -1 };
                let po = x_ob(p);
                xs(po.i, z, v);
                if thrown { return; }
                let g = xg(po.i, z);
                if is_xl(g) && xcount(g.i) > 0 { sv[als[obs[o].a].off + i] = sv[als[obs[g.i].a].off]; }
            }
        } else if is_xl(v) {
            let l = new_xl(-1, any_xq(), false);
            for k in xcount(v.i) { xl_push(l, sv[als[obs[v.i].a].off + k]); }
            if p >= 0 { let q = xl_find(xns[p].kids, c); if q >= 0 { x_replace(p, q, otag(l)); if thrown { return; } } }
            xl_remove(obs[o].a, i);
            for k in xcount(l) { xl_insert(obs[o].a, i + k, sv[als[obs[l].a].off + k]); }
        } else if is_x(v) || !is_xe(c) {
            if p >= 0 { let q = xl_find(xns[p].kids, c); if q >= 0 { x_replace(p, q, v); if thrown { return; } v = x_ob(kid(p, q)); } }
            if !is_x(v) { let b = R.len; R.push(v); v = construct2(otag(tys[t_xml].obj), b, 1); R.resize(b); if thrown { return; } }
            sv[als[obs[o].a].off + i] = v;
        } else { let c2 = xl_ob(o, i); xs(c2.i, any_xq(), v); }
        return;
    }
    if xcount(o) > 1 { err0(ER_TYPE, 1089); return; }
    if xcount(o) == 0 {
        let r = x_resolve(o);
        if r < 0 { return; }
        if (if obs[r].kind == O_XML { kid_n(obs[r].a) } else { xcount(r) }) != 1 { return; }
        x_append(o, otag(r));
        if xcount(o) == 0 { return; }
    }
    let c = xl_ob(o, 0);
    xs(c.i, x, v);
}
recursive fn xml_set(o: i64, q: Q&, v: V) { xs(o, raw_xq(q), v); }
recursive fn xml_call(o: i64, q: Q&, b: i64, n: i64) -> V {
    let f = if q.name >= 0 { chain_get(obs[o].proto, q.name) } else { hole() };
    if f.t == HOLE || f.t == UND {
        let p = xg(o, raw_xq(q));
        if is_xl(p) && xcount(p.i) == 0 {
            if obs[o].kind == O_XML { if x_simple(obs[o].a) { return call_q(st(x_str(obs[o].a)), q, b, n); } }
            else if xcount(o) == 1 { return call_q(xl_ob(o, 0), q, b, n); }
        }
        return err(ER_TYPE, 1006, "value", "", "");
    }
    call_v(f, otag(o), b, n)
}
recursive fn x_eq(a: V, b: V) -> bool {        // a is XML
    let n = xnode(a);
    if is_x(b) {
        let m = xnode(b);
        let la = is_leaf(n) || xns[n].kind == X_CDATA; let lb = is_leaf(m) || xns[m].kind == X_CDATA;
        if la && x_simple(m) || lb && x_simple(n) { return seq(x_str(n), x_str(m)); }
        return a.i == b.i || x_same(n, m);
    }
    if x_simple(n) { let s = to_s2(b); if thrown { return false; } return seq(x_str(n), s); }
    false
}
recursive fn xml_eq(a: V, b: V) -> bool {
    if is_x(a) { if is_xl(b) { return xml_eq(b, a); } if b.t <= NUL { return false; } return x_eq(a, b); }
    if b.t == UND && xcount(a.i) == 0 { return true; }
    if is_xl(b) {
        if xcount(a.i) != xcount(b.i) { return false; }
        for i in xcount(a.i) { if !x_eq(xl_ob(a.i, i), xl_ob(b.i, i)) { return false; } }
        return true;
    }
    if b.t <= NUL { return false; }
    xcount(a.i) == 1 && x_eq(xl_ob(a.i, 0), b)
}
recursive fn xml_concat(a: V, b: V) -> V { let l = new_xl(-1, any_xq(), false); x_append(l, a); x_append(l, b); otag(l) }
fn x_desc(n: i64, x: Xq, l: i64) {
    if !is_xe(n) { return; }
    // Depth first with a stack of nodes on `il`.
    let k0 = il.len;
    fn attrs(n: i64, x: Xq, l: i64) { if x.attr { for i in xl_len(xns[n].attrs) { let a = xl_at(xns[n].attrs, i); if x_match(a, x) { xl_push(l, nv(a)); } } } }
    attrs(n, x, l);
    var i = kid_n(n) - 1;
    while i >= 0 { il.push(kid(n, i) as! i32); i--; }
    while il.len > k0 {
        let c = il.pop();
        if x_match(c, x) { xl_push(l, nv(c)); }
        if is_xe(c) { attrs(c, x, l); var j = kid_n(c) - 1; while j >= 0 { il.push(kid(c, j) as! i32); j--; } }
    }
}
recursive fn x_descend(o: i64, x0: Xq) -> V {
    let x = norm(x0);
    let l = new_xl(-1, any_xq(), false);
    if obs[o].kind == O_XML { x_desc(obs[o].a, x, l); xl_dirty(l); } else { for i in xcount(o) { x_desc(xl_node(o, i), x, l); } }
    otag(l)
}
recursive fn descend(v: V, q: Q&) -> V {
    if is_x(v) || is_xl(v) { return x_descend(v.i, raw_xq(q)); }
    if v.t <= NUL { return err_null(v, q); }
    if v.t == OBJ && obs[v.i].kind == O_PROXY { return proxy_call(v.i, "getDescendants", q, un(), 0); }
    let a = ty_text(vty(v), "::");
    err(ER_TYPE, 1016, a, "", "")
}
recursive fn xml_escape(v: V, attr: bool) -> i32 {
    if !attr && (is_x(v) || is_xl(v)) { return xml_string(v); }
    let s = to_s2(v);
    if thrown { return a_empty; }
    let k = tb.len;
    if attr { put_attr_text(s); } else { put_elem_text(s); }
    let r = tb_take(k);
    r.i
}
recursive fn xml_string(v: V) -> i32 {
    let k = tb.len;
    if is_x(v) { x_out(xnode(v)); } else { for i in xcount(v.i) { if i > 0 { tb.push('\n'); } x_out(xl_node(v.i, i)); } }
    let r = tb_take(k);
    r.i
}
recursive fn xml_class_call(t: i64, b: i64, n: i64) -> V {
    if n == 1 && t == t_xml { if is_x(R[b]) { return R[b]; } if is_xl(R[b]) { if xcount(R[b].i) == 1 { return xl_ob(R[b].i, 0); } return err0(ER_TYPE, 1088); } }
    if n == 1 && t == t_xmllist && is_xl(R[b]) { return R[b]; }
    construct2(otag(class_of_type(t)), b, n)
}
recursive fn xml_from(s: i64) -> V { let b = R.len; R.push(st(s)); let v = construct2(otag(class_of_type(t_xml)), b, 1); R.resize(b); v }

// ---- methods ---------------------------------------------------------------------------------------------------------------------

enum NatXml {
    XML_init, XML_hasComplexContent, XML_hasSimpleContent, XML_attribute, XML_child, XML_children, XML_contains, XML_copy, XML_descendants, XML_length, XML_normalize, XML_parent, XML_text, XML_toString, XML_toXMLString, XML_attributes, XML_comments,
    XML_elements, XML_processingInstructions, XML_notification, XML_setNotification, XML_namespace_internal_impl, XML_addNamespace, XML_appendChild, XML_childIndex, XML_inScopeNamespaces, XML_insertChildAfter, XML_insertChildBefore, XML_localName, XML_name,
    XML_namespaceDeclarations, XML_nodeKind, XML_prependChild, XML_removeNamespace, XML_replace, XML_setChildren, XML_setLocalName, XML_setName, XML_setNamespace, XML_get_ignoreComments, XML_set_ignoreComments, XML_get_ignoreProcessingInstructions,
    XML_set_ignoreProcessingInstructions, XML_get_ignoreWhitespace, XML_set_ignoreWhitespace, XML_get_prettyPrinting, XML_set_prettyPrinting, XML_get_prettyIndent, XML_set_prettyIndent,
    XMLList_init, XMLList_length, XMLList_hasComplexContent, XMLList_hasSimpleContent, XMLList_child, XMLList_children, XMLList_contains, XMLList_copy, XMLList_attribute, XMLList_attributes, XMLList_descendants, XMLList_text, XMLList_toXMLString,
    XMLList_toString, XMLList_comments, XMLList_parent, XMLList_processingInstructions, XMLList_elements, XMLList_normalize, XMLList_addNamespace, XMLList_appendChild, XMLList_childIndex, XMLList_inScopeNamespaces, XMLList_insertChildAfter,
    XMLList_insertChildBefore, XMLList_localName, XMLList_name, XMLList_namespace_internal_impl, XMLList_namespaceDeclarations, XMLList_nodeKind, XMLList_prependChild, XMLList_removeNamespace, XMLList_replace, XMLList_setChildren, XMLList_setLocalName,
    XMLList_setName, XMLList_setNamespace, XMLNode__escapeXML,
}
var nat_xml: NatXml[>..];
var xml_names: i32[>..]; var xml_twin: i32[>..];             // and which XML_x stands behind each XMLList_x
fn bind_xml() {
    bind_enum<NatXml>(5, nat_xml);
    const for <N, V> in variants<NatXml> { xml_names.push(at(N)); }
    for i in xml_names.len {
        let t = txt(xml_names[i]);
        var w = -1;
        if starts_with(t, "XMLList_") { for j in xml_names.len { let u = txt(xml_names[j]); if starts_with(u, "XML_") && u[4..] == t[8..] { w = j; break; } } }
        xml_twin.push(w as! i32);
    }
}
fn ns_ob(uri: i64, pre: i64) -> V {
    var p = un();
    if pre >= 0 {
        if S[uri].len == 0 && S[pre].len > 0 { return err(ER_TYPE, 1098, txt(pre), "", ""); }
        if S[pre].len == 0 || is_xml_name(txt(pre)) { p = st(pre); }
    } else if S[uri].len == 0 { p = st(a_empty); }
    otag(new_ns(intern_ns(N_PUBLIC, uri), p))
}
fn x_ns(n: i64, scope: bool) -> Xs {           // its namespace, with the prefix that the scope gives
    let u = xns[n].uri;
    if u < 0 { return Xs { a_empty, a_empty }; }
    if scope { let b = xss.len; scope_ns(n, b); for i in b..xss.len { if xss[i].uri == u { let q = xss[i]; xss_drop(b); return q; } } xss_drop(b); }
    Xs { u, -1 }
}
fn add_decl(n: i64, uri: i64, pre: i64) {
    if !is_xe(n) || pre < 0 { return; }
    if S[pre].len == 0 && (xns[n].uri < 0 || S[xns[n].uri].len == 0) { return; }
    var d = xns[n].decls; var prev = -1;
    while d >= 0 { if xds[d].pre == pre { if xds[d].uri != uri { if prev >= 0 { xds[prev].next = xds[d].next; } else { xns[n].decls = xds[d].next; } } break; } prev = d; d = xds[d].next; }
    var last = -1;
    d = xns[n].decls;
    while d >= 0 { last = d; d = xds[d].next; }
    xds.push(Xd { uri as! i32, pre as! i32, -1 });
    let k = (xds.len - 1) as! i32;
    if last < 0 { xns[n].decls = k; } else { xds[last].next = k; }
    if xns[n].uri >= 0 && xns[n].pre == pre { xns[n].pre = -1; }
    for i in xl_len(xns[n].attrs) { let a = xl_at(xns[n].attrs, i); if xns[a].uri >= 0 && xns[a].pre == pre { xns[a].pre = -1; } }
}
recursive fn to_ns(v: V) -> Xs { let b = R.len; R.push(v); let o = ns_ctor(b, 1); R.resize(b); if thrown || o.t != OBJ { return Xs { a_empty, -1 }; } Xs { atom(nst[obs[o.i].a].uri), if obs[o.i].b >= 0 { atom(obs[o.i].b) } else { -1 } } }
fn norm_kids(n: i64) {
    var i = 0;
    while i < kid_n(n) {
        let c = kid(n, i);
        if is_xe(c) { il.push(c as! i32); i++; }
        else if is_xt(c) {
            while i + 1 < kid_n(n) && is_xt(kid(n, i + 1)) { xns[c].val = mk(str(txt(xns[c].val), txt(xns[kid(n, i + 1)].val))); drop_kid(n, i + 1); }
            if all_ws(txt(xns[c].val)) { drop_kid(n, i); } else { i++; }
        } else { i++; }
    }
}
fn normalize(n: i64) { if !is_xe(n) { return; } let k = il.len; il.push(n as! i32); while il.len > k { norm_kids(il.pop()); } }
recursive fn new_child(v: V) -> V {            // how appendChild and friends take their argument
    if swf_ver <= 9 { if is_x(v) || is_xl(v) { return v; } let s = to_s2(v); if thrown { return un(); } return xml_from(s); }
    if swf_ver >= 21 && is_x(v) { let n = xnode(v); let p = xns[n].par as i64; if p >= 0 && xns[n].kind != X_ATTR { let i = xl_find(xns[p].kids, n); if i >= 0 { drop_kid(p, i); } } }
    v
}
recursive fn node_arg(v: V, b: i64, set: bool) -> bool {   // parses R[b] for a constructor; the nodes go on `il`
    var s = a_empty;
    if v.t > NUL { if is_x(v) || is_xl(v) { s = xml_string(v); } else { s = to_s2(v); if thrown { return false; } } }
    x_parse(s, ab(b, 1), ab(b, 2), ab(b, 3));
    !thrown
}
recursive fn remove_ns(n: i64, z: Xs) {
    if !is_xe(n) { return; }
    fn eqs(a: Xs, b: Xs) -> bool { a.uri == b.uri && a.pre == b.pre }
    let b = xss.len;
    scope_ns(n, b);
    fn with(u: i64, b: i64) -> Xs { if u < 0 { return Xs { a_empty, a_empty }; } for i in b..xss.len { if xss[i].uri == u { return xss[i]; } } Xs { u as! i32, -1 } }
    var used = eqs(with(xns[n].uri, b), z);
    for i in xl_len(xns[n].attrs) { if eqs(with(xns[xl_at(xns[n].attrs, i)].uri, b), z) { used = true; } }
    xss_drop(b);
    if used { return; }
    var d = xns[n].decls; var prev = -1;
    while d >= 0 { let q = xds[d]; if q.uri == z.uri && (z.pre < 0 || q.pre == z.pre) { if prev >= 0 { xds[prev].next = q.next; } else { xns[n].decls = q.next; } } else { prev = d; } d = q.next; }
    for i in kid_n(n) { remove_ns(kid(n, i), z); }
}
fn pick_kids(l: i64, n: i64, what: i64, x: Xq) { // 0 text, 1 comments, 2 instructions
    if !is_xe(n) { return; }
    for i in kid_n(n) { let c = kid(n, i); let k = xns[c].kind; if what == 0 && (k == X_TEXT || k == X_CDATA) || what == 1 && k == X_COMMENT || what == 2 && k == X_PI && x_match(c, x) { xl_push(l, nv(c)); } }
}
recursive fn picked(o: i64, what: i64, v: V) -> V {
    var x = any_xq();
    if what == 2 { x = arg_xq(v, false); if thrown { return un(); } }
    let l = new_xl(o, x, false);
    if obs[o].kind == O_XML { pick_kids(l, obs[o].a, what, x); xl_dirty(l); } else { for i in xcount(o) { pick_kids(l, xl_node(o, i), what, x); } }
    otag(l)
}
fn x_child(o: i64, x: Xq) -> V {
    if x.idx >= 0 && !x.attr { let l = new_xl(-1, x, false); let n = obs[o].a; if is_xe(n) && x.idx < kid_n(n) { xl_push(l, nv(kid(n, x.idx))); } xl_dirty(l); return otag(l); }
    x_kids(o, x, 0, true)
}
recursive fn list_fn(z: NatXml, k: i64, o: i64, b: i64, n: i64) -> V {
    match z {
        XMLList_init => {
            if is_x(R[b]) { obs[o].a = new_al(0, un()) as! i32; xl_push(o, R[b]); obs[o].b = -1; obs[o].c = -1; obs[o].d = 0; return un(); }
            obs[o].a = new_al(0, un()) as! i32; obs[o].b = -1; obs[o].c = -1; obs[o].d = 0;
            let l0 = il.len;
            if node_arg(R[b], b, false) { for i in l0..il.len { xl_push(o, nv(il[i])); } }
            il_drop(l0);
            return un();
        },
        XMLList_length => { return ival(xcount(o)); },
        XMLList_hasComplexContent => { if xcount(o) == 0 { return boo(false); } if xcount(o) == 1 { return boo(x_complex(xl_node(o, 0))); } for i in xcount(o) { if is_xe(xl_node(o, i)) { return boo(true); } } return boo(false); },
        XMLList_hasSimpleContent => { return boo(xl_simple(o)); },
        XMLList_child => { let x = arg_xq(aa(b, n, 0), false); if thrown { return un(); } let l = new_xl(o, x, false); for i in xcount(o) { let c = xl_ob(o, i); let g = x_child(c.i, x); if xcount(g.i) > 0 { x_append(l, g); } } return otag(l); },
        XMLList_elements => { let x = arg_xq(aa(b, n, 0), false); if thrown { return un(); } let l = new_xl(o, x, true); for i in xcount(o) { if is_xe(xl_node(o, i)) { let c = xl_ob(o, i); let g = x_kids(c.i, x, 1, false); if xcount(g.i) > 0 { x_append(l, g); } } } return otag(l); },
        XMLList_children => { return xg(o, any_xq()); }, XMLList_attributes => { var x = any_xq(); x.attr = true; return xg(o, x); },
        XMLList_attribute => { let x = arg_xq(aa(b, n, 0), true); if thrown { return un(); } return xg(o, x); },
        XMLList_contains => { for i in xcount(o) { let c = xl_ob(o, i); if xml_eq(c, aa(b, n, 0)) { return boo(true); } if thrown { return un(); } } return boo(false); },
        XMLList_copy => { return otag(xl_copy(o)); }, XMLList_descendants => { let x = arg_xq(aa(b, n, 0), false); if thrown { return un(); } return x_descend(o, x); },
        XMLList_text => { return picked(o, 0, un()); }, XMLList_comments => { return picked(o, 1, un()); }, XMLList_processingInstructions => { return picked(o, 2, aa(b, n, 0)); },
        XMLList_toXMLString => { return st(xml_string(otag(o))); },
        XMLList_toString => { return st(xl_text(o)); },
        XMLList_parent => {
            if xcount(o) == 0 { return un(); }
            let p = xns[xl_node(o, 0)].par as i64;
            for i in xcount(o) { if xns[xl_node(o, i)].par != p { return un(); } }
            return if p >= 0 { x_ob(p) } else { un() };
        },
        XMLList_normalize => {
            var i = 0;
            while i < xcount(o) {
                let c = xl_node(o, i);
                if is_xe(c) { normalize(c); i++; }
                else if is_xt(c) {
                    while i + 1 < xcount(o) && is_xt(xl_node(o, i + 1)) { xns[c].val = mk(str(txt(xns[c].val), txt(xns[xl_node(o, i + 1)].val))); var x = any_xq(); x.idx = i + 1; x.name = at_num(i + 1); x_del(o, x); }
                    if S[xns[c].val].len == 0 { var x = any_xq(); x.idx = i; x.name = at_num(i); x_del(o, x); } else { i++; }
                } else { i++; }
            }
            return otag(o);
        },
        _ => {},
    }
    // The rest speak for a list's only item.
    if xcount(o) != 1 { let nm = txt(xml_names[k])[8..]; return err(ER_TYPE, 1086, if nm == "namespace_internal_impl" { "namespace" } else { nm }, "", ""); }
    let c = xl_ob(o, 0);
    xml_fn(nat_xml[xml_twin[k]], c.i, b, n)
}
fn xl_simple(o: i64) -> bool { if xcount(o) == 1 { return x_simple(xl_node(o, 0)); } for i in xcount(o) { if is_xe(xl_node(o, i)) { return false; } } true }
fn xl_text(o: i64) -> i32 {
    let k = tb.len;
    if xl_simple(o) { for i in xcount(o) { let c = xl_node(o, i); if xns[c].kind != X_COMMENT && xns[c].kind != X_PI { x_text_out(c); } } }
    else { for i in xcount(o) { if i > 0 { tb.push('\n'); } x_out(xl_node(o, i)); } }
    let r = tb_take(k);
    r.i
}
fn one_node(v: V) -> i64 { if is_x(v) { xnode(v) } else if is_xl(v) && xcount(v.i) == 1 { xl_node(v.i, 0) } else { -1 } }
recursive fn xml_fn(z: NatXml, o: i64, b: i64, n: i64) -> V {
    let me = obs[o].a;
    let a0 = aa(b, n, 0);
    match z {
        XML_init => {
            if is_xl(a0) && xcount(a0.i) != 1 { return err0(ER_TYPE, 1088); }
            let l0 = il.len;
            if !node_arg(a0, b, true) { il_drop(l0); return un(); }
            var pick_ = -1;
            if il.len == l0 { pick_ = new_xt(X_TEXT, a_empty, -1); }
            else if il.len == l0 + 1 { pick_ = il[l0]; }
            else {
                for i in l0..il.len {
                    let c = il[i];
                    if xns[c].kind == X_TEXT && !all_ws(txt(xns[c].val)) { pick_ = -1; break; }
                    if is_xe(c) { if pick_ >= 0 { pick_ = -1; break; } pick_ = c; }
                }
            }
            il_drop(l0);
            if pick_ < 0 { return err0(ER_TYPE, 1088); }
            obs[o].a = pick_ as! i32;
        },
        XML_hasComplexContent => { return boo(x_complex(me)); }, XML_hasSimpleContent => { return boo(x_simple(me)); }, XML_length => { return ival(1); },
        XML_attribute => { let x = arg_xq(a0, true); if thrown { return un(); } return xg(o, x); }, XML_attributes => { var x = any_xq(); x.attr = true; return xg(o, x); }, XML_children => { return xg(o, any_xq()); },
        XML_child => { let x = arg_xq(a0, false); if thrown { return un(); } return x_child(o, x); }, XML_elements => { let x = arg_xq(a0, false); if thrown { return un(); } return x_kids(o, x, 1, false); },
        XML_contains => { return boo(is_x(a0) && x_same(me, xnode(a0))); }, XML_copy => { return x_ob(x_copy(me)); }, XML_descendants => { let x = arg_xq(a0, false); if thrown { return un(); } return x_descend(o, x); },
        XML_normalize => { normalize(me); return otag(o); }, XML_parent => { return if xns[me].par >= 0 { x_ob(xns[me].par) } else { un() }; },
        XML_text => { return picked(o, 0, un()); }, XML_comments => { return picked(o, 1, un()); }, XML_processingInstructions => { return picked(o, 2, a0); },
        XML_toString => { return st(x_str(me)); }, XML_toXMLString => { return st(xml_string(otag(o))); },
        XML_notification => { return if xns[me].noti >= 0 { otag(xns[me].noti) } else { nul() }; }, XML_setNotification => { xns[me].noti = if a0.t == OBJ { a0.i } else { -1 }; },
        XML_namespace_internal_impl => {
            if !ab(b, 0) { if xns[me].kind >= X_TEXT && xns[me].kind != X_ATTR { return nul(); } let q = x_ns(me, true); return ns_ob(q.uri, q.pre); }
            let p = atom(as_str(R[b + 1]));
            let k = xss.len;
            scope_ns(me, k);
            for i in k..xss.len { if xss[i].pre == p { let q = xss[i]; xss_drop(k); return ns_ob(q.uri, q.pre); } }
            xss_drop(k);
        },
        XML_addNamespace => { let q = to_ns(a0); if thrown { return un(); } add_decl(me, q.uri, q.pre); return otag(o); },
        XML_removeNamespace => { if !is_xe(me) { return otag(o); } let q = to_ns(a0); if thrown { return un(); } remove_ns(me, q); return otag(o); },
        XML_setNamespace => {
            if xns[me].kind >= X_TEXT && xns[me].kind != X_ATTR { return un(); }
            let q = to_ns(a0);
            if thrown { return un(); }
            xns[me].uri = q.uri; xns[me].pre = q.pre;
            if xns[me].kind == X_ATTR { if xns[me].par >= 0 { add_decl(xns[me].par, q.uri, q.pre); } } else { add_decl(me, q.uri, q.pre); }
        },
        XML_appendChild => {
            let c = new_child(a0);
            if thrown { return un(); }
            let l = xg(o, any_xq());
            var x = any_xq(); x.any = false; x.idx = xcount(l.i); x.name = at_num(x.idx);
            xls(l.i, x, c);
            return otag(o);
        },
        XML_prependChild => { let c = new_child(a0); if thrown { return un(); } x_insert(me, 0, c); return otag(o); },
        XML_childIndex => { let p = xns[me].par as i64; return ival(if p < 0 || xns[me].kind == X_ATTR { -1 } else { xl_find(xns[p].kids, me) }); },
        XML_inScopeNamespaces, XML_namespaceDeclarations => {
            let r = new_arr();
            let decl = match z { XML_namespaceDeclarations => true, _ => false };
            if decl && !is_xe(me) { return otag(r); }
            let k = xss.len;
            scope_ns(me, k);
            let e = xss.len;
            if decl && xns[me].par >= 0 { scope_ns(xns[me].par, e); }
            for i in k..e { let q = xss[i]; var up = false; for j in e..xss.len { if xss[j].uri == q.uri && xss[j].pre == q.pre { up = true; } } if up { continue; } let v = ns_ob(q.uri, q.pre); if thrown { break; } arr_push(r, v); }
            xss_drop(k);
            if !decl && !thrown && arr_len(r) == 0 { let v = ns_ob(a_empty, a_empty); arr_push(r, v); }
            return otag(r);
        },
        XML_insertChildAfter, XML_insertChildBefore => {
            let after = match z { XML_insertChildAfter => true, _ => false };
            let c = new_child(aa(b, n, 1));
            if thrown || !is_xe(me) { return un(); }
            let q = one_node(a0);
            if q >= 0 { let i = xl_find(xns[me].kids, q); if i >= 0 { x_insert(me, if after { i + 1 } else { i }, c); return otag(o); } }
            else if a0.t == NUL { x_insert(me, if after { 0 } else { kid_n(me) }, c); return otag(o); }
        },
        XML_localName => { return if xns[me].name >= 0 { st(xns[me].name) } else { nul() }; },
        XML_name => { if xns[me].name < 0 { return nul(); } let u = xns[me].uri; return otag(new_qname(if u >= 0 { intern_ns(N_PUBLIC, u) as i64 } else { NS_PUB }, xns[me].name, xns[me].kind == X_ATTR)); },
        XML_nodeKind => { return sval(["element", "text", "text", "comment", "processing-instruction", "attribute"][xns[me].kind]); },
        XML_replace => {
            let x = arg_xq(a0, false);
            if thrown { return un(); }
            if !is_xe(me) { return otag(o); }
            var v = aa(b, n, 1);
            if is_x(v) { v = x_ob(x_copy(xnode(v))); } else if is_xl(v) { v = otag(xl_copy(v.i)); } else if swf_ver <= 9 { let s = to_s2(v); if thrown { return un(); } v = xml_from(s); if thrown { return un(); } }
            if x.idx >= 0 { x_replace(me, x.idx, v); return otag(o); }
            let i, f = x_take(me, false, x, true);
            if i < 0 { return otag(o); }
            let d = new_xn(X_ELEM);
            put_kid(me, i, d);
            x_replace(me, i, v);
            return otag(o);
        },
        XML_setChildren => { xs(o, any_xq(), a0); return otag(o); },
        XML_setLocalName => {
            if is_xt(me) || xns[me].kind == X_COMMENT { return un(); }
            var s = a_empty;
            if a0.t == OBJ && obs[a0.i].kind == O_QNAME { s = if obs[a0.i].b >= 0 { obs[a0.i].b } else { at("*") }; } else { s = to_s2(a0); if thrown { return un(); } }
            if !is_xml_name(txt(s)) { return err(ER_TYPE, 1117, txt(s), "", ""); }
            let was = xns[me].name;
            xns[me].name = atom(s);
            if was >= 0 { x_notify(me, "nameSet", st(s), st(was)); }
        },
        XML_setName => {
            if is_xt(me) || xns[me].kind == X_COMMENT { return un(); }
            let k = R.len;
            R.push(if a0.t == OBJ && obs[a0.i].kind == O_QNAME && obs[a0.i].a < 0 { st(if obs[a0.i].b >= 0 { obs[a0.i].b } else { at("*") }) } else { a0 });
            let q = qname_ctor(k, 1);
            R.resize(k);
            if thrown { return un(); }
            let s = if obs[q.i].b >= 0 { obs[q.i].b } else { at("*") };
            if !is_xml_name(txt(s)) { return err(ER_TYPE, 1117, txt(s), "", ""); }
            let u = if xns[me].kind == X_PI || obs[q.i].a <= 0 { -1 } else { let w = nst[obs[q.i].a].uri; if S[w].len > 0 { atom(w) } else { -1 } };
            xns[me].uri = u; xns[me].pre = -1; xns[me].name = s;
            x_notify(me, "nameSet", q, st(s));
        },
        XML_get_ignoreComments => { return boo(x_nocomment); }, XML_set_ignoreComments => { x_nocomment = ab(b, 0); }, XML_get_ignoreProcessingInstructions => { return boo(x_nopi); }, XML_set_ignoreProcessingInstructions => { x_nopi = ab(b, 0); },
        XML_get_ignoreWhitespace => { return boo(x_nowhite); }, XML_set_ignoreWhitespace => { x_nowhite = ab(b, 0); }, XML_get_prettyPrinting => { return boo(x_pretty); }, XML_set_prettyPrinting => { x_pretty = ab(b, 0); },
        XML_get_prettyIndent => { return ival(x_indent); }, XML_set_prettyIndent => { x_indent = to_i2(a0); },
        XMLNode__escapeXML => { return st(xml_escape(a0, false)); },
        _ => {},
    }
    un()
}
recursive fn native_xml(k: i64, this: V, b: i64, n: i64) -> V {
    if is_xl(this) { return list_fn(nat_xml[k], k, this.i, b, n); }
    if is_x(this) { return xml_fn(nat_xml[k], this.i, b, n); }
    let z = nat_xml[k];
    // Static members have the class for `this`.
    if this.t == OBJ && obs[this.i].kind == O_CLASS { return xml_static(z, b, n); }
    match z { XMLNode__escapeXML => { return st(xml_escape(aa(b, n, 0), false)); }, _ => {} }
    err(ER_TYPE, 1034, "", "XML", "")
}
recursive fn xml_static(z: NatXml, b: i64, n: i64) -> V {
    match z {
        XML_get_ignoreComments => { return boo(x_nocomment); }, XML_set_ignoreComments => { x_nocomment = ab(b, 0); }, XML_get_ignoreProcessingInstructions => { return boo(x_nopi); }, XML_set_ignoreProcessingInstructions => { x_nopi = ab(b, 0); },
        XML_get_ignoreWhitespace => { return boo(x_nowhite); }, XML_set_ignoreWhitespace => { x_nowhite = ab(b, 0); }, XML_get_prettyPrinting => { return boo(x_pretty); }, XML_set_prettyPrinting => { x_pretty = ab(b, 0); },
        XML_get_prettyIndent => { return ival(x_indent); }, XML_set_prettyIndent => { x_indent = to_i2(R[b]); }, XMLNode__escapeXML => { return st(xml_escape(aa(b, n, 0), false)); }, _ => {},
    }
    un()
}

// Ranges of letters, and of what else a name may hold after its first character.
const XLET: i32[410] = [
    0x41, 0x5a, 0x61, 0x7a, 0xc0, 0xd6, 0xd8, 0xf6, 0xf8, 0xff, 0x100, 0x131, 0x134, 0x13e, 0x141, 0x148, 0x14a, 0x17e, 0x180, 0x1c3, 0x1cd, 0x1f0, 0x1f4, 0x1f5,
    0x1fa, 0x217, 0x250, 0x2a8, 0x2bb, 0x2c1, 0x386, 0x386, 0x388, 0x38a, 0x38c, 0x38c, 0x38e, 0x3a1, 0x3a3, 0x3ce, 0x3d0, 0x3d6, 0x3da, 0x3da, 0x3dc, 0x3dc, 0x3de, 0x3de,
    0x3e0, 0x3e0, 0x3e2, 0x3f3, 0x401, 0x40c, 0x40e, 0x44f, 0x451, 0x45c, 0x45e, 0x481, 0x490, 0x4c4, 0x4c7, 0x4c8, 0x4cb, 0x4cc, 0x4d0, 0x4eb, 0x4ee, 0x4f5, 0x4f8, 0x4f9,
    0x531, 0x556, 0x559, 0x559, 0x561, 0x586, 0x5d0, 0x5ea, 0x5f0, 0x5f2, 0x621, 0x63a, 0x641, 0x64a, 0x671, 0x6b7, 0x6ba, 0x6be, 0x6c0, 0x6ce, 0x6d0, 0x6d3, 0x6d5, 0x6d5,
    0x6e5, 0x6e6, 0x905, 0x939, 0x93d, 0x93d, 0x958, 0x961, 0x985, 0x98c, 0x98f, 0x990, 0x993, 0x9a8, 0x9aa, 0x9b0, 0x9b2, 0x9b2, 0x9b6, 0x9b9, 0x9dc, 0x9dd, 0x9df, 0x9e1,
    0x9f0, 0x9f1, 0xa05, 0xa0a, 0xa0f, 0xa10, 0xa13, 0xa28, 0xa2a, 0xa30, 0xa32, 0xa33, 0xa35, 0xa36, 0xa38, 0xa39, 0xa59, 0xa5c, 0xa5e, 0xa5e, 0xa72, 0xa74, 0xa85, 0xa8b,
    0xa8d, 0xa8d, 0xa8f, 0xa91, 0xa93, 0xaa8, 0xaaa, 0xab0, 0xab2, 0xab3, 0xab5, 0xab9, 0xabd, 0xabd, 0xae0, 0xae0, 0xb05, 0xb0c, 0xb0f, 0xb10, 0xb13, 0xb28, 0xb2a, 0xb30,
    0xb32, 0xb33, 0xb36, 0xb39, 0xb3d, 0xb3d, 0xb5c, 0xb5d, 0xb5f, 0xb61, 0xb85, 0xb8a, 0xb8e, 0xb90, 0xb92, 0xb95, 0xb99, 0xb9a, 0xb9c, 0xb9c, 0xb9e, 0xb9f, 0xba3, 0xba4,
    0xba8, 0xbaa, 0xbae, 0xbb5, 0xbb7, 0xbb9, 0xc05, 0xc0c, 0xc0e, 0xc10, 0xc12, 0xc28, 0xc2a, 0xc33, 0xc35, 0xc39, 0xc60, 0xc61, 0xc85, 0xc8c, 0xc8e, 0xc90, 0xc92, 0xca8,
    0xcaa, 0xcb3, 0xcb5, 0xcb9, 0xcde, 0xcde, 0xce0, 0xce1, 0xd05, 0xd0c, 0xd0e, 0xd10, 0xd12, 0xd28, 0xd2a, 0xd39, 0xd60, 0xd61, 0xe01, 0xe2e, 0xe30, 0xe30, 0xe32, 0xe33,
    0xe40, 0xe45, 0xe81, 0xe82, 0xe84, 0xe84, 0xe87, 0xe88, 0xe8a, 0xe8a, 0xe8d, 0xe8d, 0xe94, 0xe97, 0xe99, 0xe9f, 0xea1, 0xea3, 0xea5, 0xea5, 0xea7, 0xea7, 0xeaa, 0xeab,
    0xead, 0xeae, 0xeb0, 0xeb0, 0xeb2, 0xeb3, 0xebd, 0xebd, 0xec0, 0xec4, 0xf40, 0xf47, 0xf49, 0xf69, 0x10a0, 0x10c5, 0x10d0, 0x10f6, 0x1100, 0x1100, 0x1102, 0x1103, 0x1105, 0x1107,
    0x1109, 0x1109, 0x110b, 0x110c, 0x110e, 0x1112, 0x113c, 0x113c, 0x113e, 0x113e, 0x1140, 0x1140, 0x114c, 0x114c, 0x114e, 0x114e, 0x1150, 0x1150, 0x1154, 0x1155, 0x1159, 0x1159, 0x115f, 0x1161,
    0x1163, 0x1163, 0x1165, 0x1165, 0x1167, 0x1167, 0x1169, 0x1169, 0x116d, 0x116e, 0x1172, 0x1173, 0x1175, 0x1175, 0x119e, 0x119e, 0x11a8, 0x11a8, 0x11ab, 0x11ab, 0x11ae, 0x11af, 0x11b7, 0x11b8,
    0x11ba, 0x11ba, 0x11bc, 0x11c2, 0x11eb, 0x11eb, 0x11f0, 0x11f0, 0x11f9, 0x11f9, 0x1e00, 0x1e9b, 0x1ea0, 0x1ef9, 0x1f00, 0x1f15, 0x1f18, 0x1f1d, 0x1f20, 0x1f45, 0x1f48, 0x1f4d, 0x1f50, 0x1f57,
    0x1f59, 0x1f59, 0x1f5b, 0x1f5b, 0x1f5d, 0x1f5d, 0x1f5f, 0x1f7d, 0x1f80, 0x1fb4, 0x1fb6, 0x1fbc, 0x1fbe, 0x1fbe, 0x1fc2, 0x1fc4, 0x1fc6, 0x1fcc, 0x1fd0, 0x1fd3, 0x1fd6, 0x1fdb, 0x1fe0, 0x1fec,
    0x1ff2, 0x1ff4, 0x1ff6, 0x1ffc, 0x2126, 0x2126, 0x212a, 0x212b, 0x212e, 0x212e, 0x2180, 0x2182, 0x3007, 0x3007, 0x3021, 0x3029, 0x3041, 0x3094, 0x30a1, 0x30fa, 0x3105, 0x312c, 0x4e00, 0x9fa5,
    0xac00, 0xd7a3
];
const XOTH: i32[242] = [
    0x30, 0x39, 0xb7, 0xb7, 0x2d0, 0x2d0, 0x2d1, 0x2d1, 0x300, 0x345, 0x360, 0x361, 0x387, 0x387, 0x483, 0x486, 0x591, 0x5a1, 0x5a3, 0x5b9, 0x5bb, 0x5bd, 0x5bf, 0x5bf,
    0x5c1, 0x5c2, 0x5c4, 0x5c4, 0x640, 0x640, 0x64b, 0x652, 0x660, 0x669, 0x670, 0x670, 0x6d6, 0x6dc, 0x6dd, 0x6df, 0x6e0, 0x6e4, 0x6e7, 0x6e8, 0x6ea, 0x6ed, 0x6f0, 0x6f9,
    0x901, 0x903, 0x93c, 0x93c, 0x93e, 0x94c, 0x94d, 0x94d, 0x951, 0x954, 0x962, 0x963, 0x966, 0x96f, 0x981, 0x983, 0x9bc, 0x9bc, 0x9be, 0x9be, 0x9bf, 0x9bf, 0x9c0, 0x9c4,
    0x9c7, 0x9c8, 0x9cb, 0x9cd, 0x9d7, 0x9d7, 0x9e2, 0x9e3, 0x9e6, 0x9ef, 0xa02, 0xa02, 0xa3c, 0xa3c, 0xa3e, 0xa3e, 0xa3f, 0xa3f, 0xa40, 0xa42, 0xa47, 0xa48, 0xa4b, 0xa4d,
    0xa66, 0xa6f, 0xa70, 0xa71, 0xa81, 0xa83, 0xabc, 0xabc, 0xabe, 0xac5, 0xac7, 0xac9, 0xacb, 0xacd, 0xae6, 0xaef, 0xb01, 0xb03, 0xb3c, 0xb3c, 0xb3e, 0xb43, 0xb47, 0xb48,
    0xb4b, 0xb4d, 0xb56, 0xb57, 0xb66, 0xb6f, 0xb82, 0xb83, 0xbbe, 0xbc2, 0xbc6, 0xbc8, 0xbca, 0xbcd, 0xbd7, 0xbd7, 0xbe7, 0xbef, 0xc01, 0xc03, 0xc3e, 0xc44, 0xc46, 0xc48,
    0xc4a, 0xc4d, 0xc55, 0xc56, 0xc66, 0xc6f, 0xc82, 0xc83, 0xcbe, 0xcc4, 0xcc6, 0xcc8, 0xcca, 0xccd, 0xcd5, 0xcd6, 0xce6, 0xcef, 0xd02, 0xd03, 0xd3e, 0xd43, 0xd46, 0xd48,
    0xd4a, 0xd4d, 0xd57, 0xd57, 0xd66, 0xd6f, 0xe31, 0xe31, 0xe34, 0xe3a, 0xe46, 0xe46, 0xe47, 0xe4e, 0xe50, 0xe59, 0xeb1, 0xeb1, 0xeb4, 0xeb9, 0xebb, 0xebc, 0xec6, 0xec6,
    0xec8, 0xecd, 0xed0, 0xed9, 0xf18, 0xf19, 0xf20, 0xf29, 0xf35, 0xf35, 0xf37, 0xf37, 0xf39, 0xf39, 0xf3e, 0xf3e, 0xf3f, 0xf3f, 0xf71, 0xf84, 0xf86, 0xf8b, 0xf90, 0xf95,
    0xf97, 0xf97, 0xf99, 0xfad, 0xfb1, 0xfb7, 0xfb9, 0xfb9, 0x20d0, 0x20dc, 0x20e1, 0x20e1, 0x3005, 0x3005, 0x302a, 0x302f, 0x3031, 0x3035, 0x3099, 0x3099, 0x309a, 0x309a, 0x309d, 0x309e,
    0x30fc, 0x30fe
];
fn in_ranges(t: const i32[:], c: i64) -> bool {
    var a = 0; var b = t.len / 2;
    while a < b { let m = (a + b) / 2; if c < t[m * 2] { b = m; } else if c > t[m * 2 + 1] { a = m + 1; } else { return true; } }
    false
}
fn is_xml_name(s: const u8[:]) -> bool {
    var i = 0;
    while i < s.len {
        let c, k = decode_any(s, i);
        if !(c == '_' || in_ranges(XLET, c)) && !(i > 0 && (c == '.' || c == '-' || in_ranges(XOTH, c))) { return false; }
        i += k;
    }
    s.len > 0
}
