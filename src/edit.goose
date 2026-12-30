// Text fields: formats, HTML, layout, input and drawing.
import std;
import math;
import swf;
import strings;
import vm;
import display;
import draw;

// ---- formats ---------------------------------------------------------------------------

struct TF { font: i32, size: f64, color: u32, bold: bool, italic: bool, under: bool, align: u8, left: f64, right: f64, indent: f64, leading: f64,
            letter: f64, bullet: bool, binden: f64, kern: bool, url: i32, target: i32, has: i64 }
// Bits of `has`, for formats that set only part of this.
let H_FONT = 1; let H_SIZE = 2; let H_COLOR = 4; let H_BOLD = 8; let H_ITALIC = 16; let H_UNDER = 32; let H_ALIGN = 64; let H_LEFT = 128; let H_RIGHT = 256;
let H_INDENT = 512; let H_LEADING = 1024; let H_LETTER = 2048; let H_BULLET = 4096; let H_BLOCK = 8192; let H_KERN = 16384; let H_URL = 32768; let H_TARGET = 65536;
let H_ALL = 0x1FFFF;
var fmts: TF[>..];                             // of TextFormat objects
fn default_tf() -> TF { TF { font: at("Times New Roman"), size: 12.0, color: 0xFF000000, url: 0, target: 0, has: H_ALL, .. } }
fn merge_tf(a: TF, b: TF) -> TF {
    var o = a;
    if b.has & H_FONT != 0 { o.font = b.font; } if b.has & H_SIZE != 0 { o.size = b.size; } if b.has & H_COLOR != 0 { o.color = b.color; }
    if b.has & H_BOLD != 0 { o.bold = b.bold; } if b.has & H_ITALIC != 0 { o.italic = b.italic; } if b.has & H_UNDER != 0 { o.under = b.under; }
    if b.has & H_ALIGN != 0 { o.align = b.align; } if b.has & H_LEFT != 0 { o.left = b.left; } if b.has & H_RIGHT != 0 { o.right = b.right; }
    if b.has & H_INDENT != 0 { o.indent = b.indent; } if b.has & H_LEADING != 0 { o.leading = b.leading; } if b.has & H_LETTER != 0 { o.letter = b.letter; }
    if b.has & H_BULLET != 0 { o.bullet = b.bullet; } if b.has & H_BLOCK != 0 { o.binden = b.binden; } if b.has & H_KERN != 0 { o.kern = b.kern; }
    if b.has & H_URL != 0 { o.url = b.url; } if b.has & H_TARGET != 0 { o.target = b.target; }
    o.has |= b.has;
    return o;
}
// What two runs have in common.
fn common_tf(a: TF, b: TF) -> TF {
    var o = a;
    fn cut(o: TF&, same: bool, bit: i64) { if !same { o.has &= ~bit; } }
    cut(o, a.font == b.font, H_FONT); cut(o, a.size == b.size, H_SIZE); cut(o, a.color == b.color, H_COLOR); cut(o, a.bold == b.bold, H_BOLD);
    cut(o, a.italic == b.italic, H_ITALIC); cut(o, a.under == b.under, H_UNDER); cut(o, a.align == b.align, H_ALIGN); cut(o, a.left == b.left, H_LEFT);
    cut(o, a.right == b.right, H_RIGHT); cut(o, a.indent == b.indent, H_INDENT); cut(o, a.leading == b.leading, H_LEADING); cut(o, a.letter == b.letter, H_LETTER);
    cut(o, a.bullet == b.bullet, H_BULLET); cut(o, a.binden == b.binden, H_BLOCK); cut(o, a.kern == b.kern, H_KERN); cut(o, a.url == b.url, H_URL); cut(o, a.target == b.target, H_TARGET);
    return o;
}
fn same_tf(a: TF, b: TF) -> bool { common_tf(a, b).has == H_ALL }

struct SpanT { n: i64, f: TF, next: i32 }        // n UTF-8 bytes in this format
var spans: SpanT[>..];
var span_free = -1;
fn new_span(n: i64, f: TF, next: i64) -> i64 {
    let q = SpanT { n, f, next as! i32 };
    if span_free >= 0 { let i = span_free; span_free = spans[i].next; spans[i] = q; return i; }
    spans.push(q);
    spans.len - 1
}
fn free_spans(h: i64) { var s = h; while s >= 0 { let n = spans[s].next; spans[s].next = span_free as! i32; span_free = s; s = n; } }

struct Edit { d: i32, bounds: Rect, text: i32, spans: i32, fmt: TF, font: i32, var_name: i32, max: i64, restrict: i32,
    multiline: bool, wrap: bool, password: bool, readonly: bool, select: bool, border: bool, html: bool, embed: bool, bg: bool, bg_color: u32, border_color: u32,
    autosize: u8, scroll: i64, hscroll: f64, sel0: i64, sel1: i64, condense: bool, live: bool, wheel: bool, bound: bool, sheet: i32 }
var edits: Edit[>..];
var edit_free: i32[>..<];
var focus = -1;
var blink = 0;

fn new_edit(d: i64) {
    let q = blank_edit(d);
    var i = 0;
    if edit_free.len > 0 { i = edit_free.pop(); edits[i] = q; } else { edits.push(q); i = edits.len - 1; }
    dos[d].edit = i as! i32;
    let e .= edits[i];
    let c = dos[d].ch;
    if c < 0 { return; }
    let ch = chars[c];
    var r = rd(ch.off, ch.end);
    e.bounds = rectr(r);
    let a = u8r(r); let b = u8r(r);
    let ver = movies[ch.movie].ver;
    if a & 1 != 0 {
        let q = char_of(ch.movie, u16r(r));
        if q >= 0 && chars[q].kind == C_FONT { e.font = chars[q].a as! i32; let f = fonts[chars[q].a]; e.fmt.font = atom(from_file(f.name, ver)); e.fmt.bold = f.bold; e.fmt.italic = f.italic; }
    }
    if b & 128 != 0 { cstr(r); }
    if a & 1 != 0 || b & 128 != 0 { e.fmt.size = u16r(r) / 20.0; }
    if a & 4 != 0 { e.fmt.color = rgbar(r) | 0xFF000000; }
    if a & 2 != 0 { e.max = u16r(r); }
    if b & 32 != 0 {
        e.fmt.align = u8r(r) as! u8;
        e.fmt.left = u16r(r) / 20.0; e.fmt.right = u16r(r) / 20.0; e.fmt.indent = u16r(r) / 20.0; e.fmt.leading = i16r(r) / 20.0;
    }
    e.wrap = a & 64 != 0; e.multiline = a & 32 != 0; e.password = a & 16 != 0; e.readonly = a & 8 != 0;
    e.autosize = if b & 64 != 0 { 1 } else { 0 };
    e.select = b & 16 == 0; e.border = b & 8 != 0; e.bg = e.border; e.html = b & 2 != 0; e.embed = b & 1 != 0;
    let vn = from_file(cstr(r), ver);
    if S[vn].len > 0 { e.var_name = vn; }
    if a & 128 != 0 {
        let t = from_file(cstr(r), ver);
        if e.html { set_html(i, txt(t)); } else { set_plain(i, t); }
    }
    if e.autosize != 0 { fit(i); }
    if e.var_name >= 0 { bind_later = true; }
}
var bind_later = false;
fn blank_edit(d: i64) -> Edit {
    Edit { d: d as! i32, bounds: Rect { 0.0, 0.0, 0.0, 0.0 }, text: 0, spans: -1, fmt: default_tf(), font: -1, var_name: -1, max: 0, restrict: -1, readonly: true, select: true, bg_color: 0xFFFFFFFF, border_color: 0xFF000000, scroll: 1, live: true, wheel: true, sheet: -1, .. }
}
fn drop_edit(d: i64) { let i = dos[d].edit; free_spans(edits[i].spans); edits[i].spans = -1; edits[i].live = false; }
fn edit_bounds(d: i64) -> Rect { let e = dos[d].edit; if e >= 0 { edits[e].bounds } else if dos[d].ch >= 0 { chars[dos[d].ch].bounds } else { norect() } }

fn set_plain(i: i64, s: i64) {
    let b = txt(s);
    var o: u8[>..] = [];
    var k = 0;
    while k < b.len {
        // A CR LF pair is one line break, and line breaks are CR to a script.
        if b[k] == '\r' && k + 1 < b.len && b[k + 1] == '\n' { o.push('\r'); k += 2; continue; }
        o.push(if b[k] == '\n' { '\r' } else { b[k] });
        k++;
    }
    free_spans(edits[i].spans);
    edits[i].text = mk(o);
    edits[i].spans = new_span(o.len, edits[i].fmt, -1) as! i32;
    fix_sel(i);
}
fn fix_sel(i: i64) { let n = S[edits[i].text].len; let e .= edits[i]; e.sel0 = min(e.sel0, n); e.sel1 = min(e.sel1, n); if dos[e.d].edit == i && e.autosize != 0 { fit(i); } }
fn text_changed(i: i64) { if edits[i].autosize != 0 { fit(i); } push_binding(i); }
// Applies a partial format to bytes [a, b).
fn format_range(i: i64, a: i64, b: i64, f: TF) {
    var p = 0;
    var s = edits[i].spans as i64;
    while s >= 0 {
        let q = spans[s];
        let e = p + q.n;
        if e > a && p < b || q.n == 0 && a == b {
            if p < a { spans[s].n = a - p; let n = new_span(e - a, q.f, q.next); spans[s].next = n as! i32; p = a; s = n; continue; }
            if e > b { spans[s].n = b - p; let n = new_span(e - b, q.f, q.next); spans[s].next = n as! i32; }
            spans[s].f = merge_tf(q.f, f);
        }
        p += spans[s].n;
        s = spans[s].next;
    }
    tidy(i);
}
fn tidy(i: i64) {                              // joins equal neighbours, drops empty runs
    var s = edits[i].spans;
    while s >= 0 {
        let n = spans[s].next;
        if n >= 0 && (same_tf(spans[s].f, spans[n].f) || spans[n].n == 0) { spans[s].n += spans[n].n; spans[s].next = spans[n].next; spans[n].next = span_free as! i32; span_free = n; continue; }
        if n >= 0 && spans[s].n == 0 { spans[s].n = spans[n].n; spans[s].f = spans[n].f; spans[s].next = spans[n].next; spans[n].next = span_free as! i32; span_free = n; continue; }
        s = n;
    }
}
fn format_at(i: i64, a: i64) -> TF {
    var p = 0;
    var s = edits[i].spans;
    while s >= 0 { p += spans[s].n; if a < p || spans[s].next < 0 { return spans[s].f; } s = spans[s].next; }
    edits[i].fmt
}
fn range_format(i: i64, a: i64, b: i64) -> TF {
    var p = 0;
    var s = edits[i].spans;
    var o = edits[i].fmt;
    var any = false;
    while s >= 0 {
        let e = p + spans[s].n;
        if e > a && p < b { o = if any { common_tf(o, spans[s].f) } else { spans[s].f }; any = true; }
        p = e;
        s = spans[s].next;
    }
    if any { o } else { format_at(i, a) }
}
fn replace_range(i: i64, a: i64, b: i64, t: const u8[:], f: TF) {
    let old = txt(edits[i].text);
    var o: u8[>..] = [];
    o.append(old[..a]); o.append(t); o.append(old[b..]);
    edits[i].text = mk(o);
    if edits[i].spans < 0 { edits[i].spans = new_span(0, edits[i].fmt, -1) as! i32; }
    // Take out [a, b), then put in t.
    var p = 0;
    var s = edits[i].spans;
    while s >= 0 {
        let e = p + spans[s].n;
        let c = max(0, min(e, b) - max(p, a));
        spans[s].n -= c;
        p = e;
        s = spans[s].next;
    }
    if t.len > 0 {
        p = 0;
        s = edits[i].spans;
        while s >= 0 {
            let e = p + spans[s].n;
            if a <= e {
                let q = spans[s];
                let tail = new_span(e - a, q.f, q.next);
                spans[s].n = a - p;
                spans[s].next = new_span(t.len, f, tail) as! i32;
                break;
            }
            p = e;
            s = spans[s].next;
        }
    }
    tidy(i);
}

// ---- HTML ----------------------------------------------------------------------------------

fn entity(b: const u8[:]) -> i64, i64 {         // code point and length of the entity at b[0] == '&'
    var e = 1;
    while e < b.len && e < 12 && b[e] != ';' { e++; }
    if e >= b.len || b[e] != ';' { return '&', 1; }
    let n = b[1..e];
    if n == "amp" { return '&', e + 1; } if n == "lt" { return '<', e + 1; } if n == "gt" { return '>', e + 1; }
    if n == "quot" { return '"', e + 1; } if n == "apos" { return '\'', e + 1; } if n == "nbsp" { return 0xA0, e + 1; }
    if n.len > 1 && n[0] == '#' {
        let hex = n[1] == 'x' || n[1] == 'X';
        let v, ok = parse_int(n[(if hex { 2 } else { 1 })..], if hex { 16 } else { 10 });
        if ok { return v, e + 1; }
    }
    return '&', 1;
}
fn attr(tag: const u8[:], name: const u8[:]) -> const u8[:], bool {
    var i = 0;
    while i < tag.len {
        while i < tag.len && !ascii::is_alpha(tag[i]) { i++; }
        let a = i;
        while i < tag.len && tag[i] != '=' && !blank(tag[i]) { i++; }
        let nm = tag[a..i];
        while i < tag.len && blank(tag[i]) { i++; }
        if i >= tag.len || tag[i] != '=' { continue; }
        i++;
        while i < tag.len && blank(tag[i]) { i++; }
        if i >= tag.len { break; }
        let q = tag[i];
        var v0 = i;
        if q == '"' || q == '\'' { i++; v0 = i; while i < tag.len && tag[i] != q { i++; } }
        else { while i < tag.len && !blank(tag[i]) { i++; } }
        let v = tag[v0..i];
        i++;
        if same_fold(nm, name) { return v, true; }
    }
    return "", false;
}
fn set_html(i: i64, h: const u8[:]) {
    var o: u8[>..] = [];
    var sty: TF[>..<] = [];
    var kinds: u8[>..<] = [];
    var cur = edits[i].fmt;
    cur.url = 0; 
    free_spans(edits[i].spans);
    var head = -1; var tail = -1;
    var run0 = 0;
    fn cut() {
        if o.len == run0 { return; }
        let s = new_span(o.len - run0, cur, -1);
        if head < 0 { head = s; } else { spans[tail].next = s as! i32; }
        tail = s;
        run0 = o.len;
    }
    var p = 0;
    var ended = false;                          // a paragraph closed and nothing followed it
    var sp = true;
    let ml = edits[i].multiline;
    while p < h.len {
        let c = h[p];
        if c == '<' {
            var e = p + 1;
            while e < h.len && h[e] != '>' { e++; }
            if e >= h.len { break; }
            var t = h[p + 1..e];
            p = e + 1;
            let close = t.len > 0 && t[0] == '/';
            if close { t = t[1..]; }
            var n = 0;
            while n < t.len && !blank(t[n]) && t[n] != '/' { n++; }
            let name = t[..n];
            let rest = t[n..];
            var k: u8 = 0;
            if same_fold(name, "p") { k = 'p'; } else if same_fold(name, "li") { k = 'l'; } else if same_fold(name, "br") { k = 'r'; } else if same_fold(name, "sbr") { k = 'r'; }
            else if same_fold(name, "b") { k = 'b'; } else if same_fold(name, "i") { k = 'i'; } else if same_fold(name, "u") { k = 'u'; } else if same_fold(name, "a") { k = 'a'; }
            else if same_fold(name, "font") { k = 'f'; } else if same_fold(name, "textformat") { k = 't'; } else if same_fold(name, "span") { k = 's'; }
            if k == 0 { continue; }
            if k == 'r' { if !close && ml { cut(); if ended { ended = false; } o.push('\r'); cut(); } continue; }
            if close {
                // Unmatched closing tags are ignored.
                var j = kinds.len - 1;
                while j >= 0 && kinds[j] != k { j--; }
                if j < 0 { continue; }
                cut();
                if (k == 'p' || k == 'l') && ml { o.push('\r'); cut(); ended = true; }
                cur = sty[j];
                sty.resize(j); kinds.resize(j);
                continue;
            }
            cut();
            sty.push(cur); kinds.push(k);
            match k {
                'p' => { let a, ok = attr(rest, "align"); if ok { cur.align = align_of(a); } },
                'l' => { if ml && o.len > 0 && o[o.len - 1] != '\r' { o.push('\r'); cut(); } cur.bullet = true; },
                'b' => { cur.bold = true; }, 'i' => { cur.italic = true; }, 'u' => { cur.under = true; },
                'a' => { let a, ok = attr(rest, "href"); if ok { cur.url = mk(a); } let g, ok2 = attr(rest, "target"); cur.target = if ok2 { mk(g) } else { 0 }; },
                'f' => {
                    let a, ok = attr(rest, "face"); if ok { cur.font = at(a); }
                    let s, ok2 = attr(rest, "size");
                    if ok2 && s.len > 0 { let v, l = parse_num(s); if l > 0 && !is_nan(v) { cur.size = max(1.0, if s[0] == '+' || s[0] == '-' { cur.size + v } else { v }); } }
                    let q, ok3 = attr(rest, "color");
                    if ok3 && q.len > 0 && q[0] == '#' { let v, l = parse_int(q[1..], 16); if l { cur.color = (v & 0xFFFFFF) as! u32 | 0xFF000000; } }
                    let g, ok4 = attr(rest, "letterspacing"); if ok4 { let v, l = parse_num(g); if l > 0 { cur.letter = v; } }
                    let w, ok5 = attr(rest, "kerning"); if ok5 { cur.kern = w == "1"; }
                },
                't' => {
                    let a, ok = attr(rest, "leftmargin"); if ok { let v, l = parse_num(a); if l > 0 { cur.left = v; } }
                    let b, ok2 = attr(rest, "rightmargin"); if ok2 { let v, l = parse_num(b); if l > 0 { cur.right = v; } }
                    let d, ok3 = attr(rest, "indent"); if ok3 { let v, l = parse_num(d); if l > 0 { cur.indent = v; } }
                    let g, ok4 = attr(rest, "leading"); if ok4 { let v, l = parse_num(g); if l > 0 { cur.leading = v; } }
                    let q, ok5 = attr(rest, "blockindent"); if ok5 { let v, l = parse_num(q); if l > 0 { cur.binden = v; } }
                },
                _ => {},
            }
            continue;
        }
        ended = false;
        if edits[i].condense && blank(c) { if !sp { o.push(' '); } sp = true; p++; continue; }
        sp = false;
        if c == '&' { let v, n = entity(h[p..]); push_utf8(o, v); p += n; continue; }
        if c == '\r' || c == '\n' {
            if c == '\r' && p + 1 < h.len && h[p + 1] == '\n' { p++; }
            o.push('\r'); p++; continue;
        }
        o.push(c);
        p++;
    }
    cut();
    // The break of the last paragraph does not start another line.
    if ended && o.len > 0 && o[o.len - 1] == '\r' {
        o.pop();
        var s = head; var l = 0;
        while s >= 0 { if l + spans[s].n > o.len { spans[s].n = o.len - l; } l += spans[s].n; s = spans[s].next; }
    }
    edits[i].text = mk(o);
    edits[i].spans = (if head >= 0 { head } else { new_span(0, edits[i].fmt, -1) }) as! i32;
    tidy(i);
    fix_sel(i);
}
fn align_of(a: const u8[:]) -> u8 { if same_fold(a, "right") { 1 } else if same_fold(a, "center") { 2 } else if same_fold(a, "justify") { 3 } else { 0 } }
const ALIGNS = ["left", "right", "center", "justify"];
const ALIGNS_UP = ["LEFT", "RIGHT", "CENTER", "JUSTIFY"];
fn put_escaped(o: u8[>..]&, b: const u8[:]) {
    var i = 0;
    while i < b.len {
        let c = b[i];
        if c == '<' { o.append("&lt;"); } else if c == '>' { o.append("&gt;"); } else if c == '&' { o.append("&amp;"); } else if c == '"' { o.append("&quot;"); } else if c == '\'' { o.append("&apos;"); }
        else if c == 0xC2 && i + 1 < b.len && b[i + 1] == 0xA0 { o.append("&nbsp;"); i++; }
        else { o.push(c); }
        i++;
    }
}
fn html_of(i: i64) -> i32 {
    let t = txt(edits[i].text);
    var o: u8[>..] = [];
    if t.len == 0 { return 0; }
    var p = 0;
    while p < t.len || p == t.len && p > 0 && t[p - 1] == '\r' && false {
        var e = p;
        while e < t.len && t[e] != '\r' { e++; }
        let f0 = format_at(i, p);
        let tfm = f0.left != 0.0 || f0.right != 0.0 || f0.indent != 0.0 || f0.leading != 0.0 || f0.binden != 0.0;
        if tfm {
            o.append("<TEXTFORMAT");
            if f0.left != 0.0 { format(o, " LEFTMARGIN=\"", num_txt(f0.left), "\""); } if f0.right != 0.0 { format(o, " RIGHTMARGIN=\"", num_txt(f0.right), "\""); }
            if f0.indent != 0.0 { format(o, " INDENT=\"", num_txt(f0.indent), "\""); } if f0.binden != 0.0 { format(o, " BLOCKINDENT=\"", num_txt(f0.binden), "\""); }
            if f0.leading != 0.0 { format(o, " LEADING=\"", num_txt(f0.leading), "\""); }
            o.push('>');
        }
        if f0.bullet { o.append("<LI>"); } else { format(o, "<P ALIGN=\"", ALIGNS_UP[f0.align & 3], "\">"); }
        // Runs inside the paragraph.
        var s = edits[i].spans;
        var a = 0;
        var open = false; var last = f0;
        while s >= 0 {
            let b = a + spans[s].n;
            let x = max(a, p); let y = min(b, e);
            if y > x || e == p && a <= p && p < b && false {
                let f = spans[s].f;
                var c: u8[>..] = [];
                format_int(c, f.color & 0xFFFFFF, 16, 6, '0');
                to_upper(c);
                if !open { format(o, "<FONT FACE=\"", txt(f.font), "\" SIZE=\"", num_txt(f.size), "\" COLOR=\"#", c, "\" LETTERSPACING=\"", num_txt(f.letter), "\" KERNING=\"", if f.kern { 1 } else { 0 }, "\">"); }
                else {
                    o.append("<FONT");
                    if f.font != last.font { format(o, " FACE=\"", txt(f.font), "\""); }
                    if f.size != last.size { format(o, " SIZE=\"", num_txt(f.size), "\""); }
                    if f.color != last.color { format(o, " COLOR=\"#", c, "\""); }
                    if f.letter != last.letter { format(o, " LETTERSPACING=\"", num_txt(f.letter), "\""); }
                    if f.kern != last.kern { format(o, " KERNING=\"", if f.kern { 1 } else { 0 }, "\""); }
                    if o[o.len - 1] == 'T' { o.pop_n(5); } else { o.push('>'); }
                }
                let nested = open && (f.font != last.font || f.size != last.size || f.color != last.color || f.letter != last.letter || f.kern != last.kern);
                if S[f.url].len > 0 { format(o, "<A HREF=\"", txt(f.url), "\" TARGET=\"", txt(f.target), "\">"); }
                if f.bold { o.append("<B>"); } if f.italic { o.append("<I>"); } if f.under { o.append("<U>"); }
                put_escaped(o, t[x..y]);
                if f.under { o.append("</U>"); } if f.italic { o.append("</I>"); } if f.bold { o.append("</B>"); }
                if S[f.url].len > 0 { o.append("</A>"); }
                if nested { o.append("</FONT>"); }
                if !open { last = f; open = true; }
            }
            a = b;
            s = spans[s].next;
        }
        if !open && !f0.bullet {
            var c: u8[>..] = [];
            format_int(c, f0.color & 0xFFFFFF, 16, 6, '0');
            to_upper(c);
            format(o, "<FONT FACE=\"", txt(f0.font), "\" SIZE=\"", num_txt(f0.size), "\" COLOR=\"#", c, "\" LETTERSPACING=\"", num_txt(f0.letter), "\" KERNING=\"", if f0.kern { 1 } else { 0 }, "\">");
            open = true;
        }
        if open { o.append("</FONT>"); }
        o.append(if f0.bullet { "</LI>" } else { "</P>" });
        if tfm { o.append("</TEXTFORMAT>"); }
        p = e + 1;
    }
    return mk(o);
}
fn num_txt(n: f64) -> u8[>..] { var o: u8[>..] = []; num_text(o, n); return o; }

// ---- layout -----------------------------------------------------------------------------------

struct LG { g: i32, at: i32, x: f64, y: f64, s: f64, w: f64, f: i32, bold: bool, slant: bool }    // f indexes lay_f
struct LL { a: i64, b: i64, x: f64, y: f64, w: f64, asc: f64, desc: f64, lead: f64, g0: i64, g1: i64 }
var lay_g: LG[>..];
var lay_l: LL[>..];
var lay_f: TF[>..];
var lay_tw = 0.0;                              // the widest line, without margins
var lay_w = 0.0; var lay_h = 0.0;
var device_font = -1;

fn named_font(i: i64, f: TF) -> i64 {          // the font table entry a run uses
    let e = edits[i];
    if e.embed || e.font >= 0 && fonts[e.font].n > 0 && e.font >= 0 && fonts[e.font].layout {
        if e.font >= 0 && seq(f.font, e.fmt.font) && fonts[e.font].n > 0 { return e.font; }
        var any = -1;
        for k in fonts.len {
            let q = fonts[k];
            if q.n == 0 || q.movie < 0 || !same_fold(D[q.name.a..q.name.b], txt(f.font)) { continue; }
            if q.bold == f.bold && q.italic == f.italic { return k; }
            any = k;
        }
        if any >= 0 { return any; }
        for x in exports { if x.movie == movies[main_movie].root && false { return 0; } let c = char_of(x.movie, x.id); if c >= 0 && chars[c].kind == C_FONT && same_fold(D[x.name.a..x.name.b], txt(f.font)) { return chars[c].a; } }
        if e.embed && e.font >= 0 && fonts[e.font].n > 0 { return e.font; }
    }
    device_font
}
fn layout(i: i64) {
    lay_g.clear(); lay_l.clear(); lay_f.clear();
    lay_w = 0.0; lay_h = 0.0; lay_tw = 0.0;
    let e = edits[i];
    let t = txt(e.text);
    let width = e.bounds.x1 - e.bounds.x0 - 80.0;
    var y = 0.0;
    var p = 0;
    var s = e.spans; var sp = 0;
    if s < 0 { lay_f.push(e.fmt); } else { while s >= 0 { lay_f.push(spans[s].f); s = spans[s].next; } }
    s = e.spans;
    var fi = 0;
    var first_line = true;
    loop {
        // One paragraph: measure, break, place.
        var pe = p;
        while pe < t.len && t[pe] != '\r' { pe++; }
        var line_start = p;
        var para = true;
        loop {
            let pf = format_at(i, line_start);
            let left = (pf.left + pf.binden + (if para { pf.indent } else { 0.0 })) * 20.0 + (if pf.bullet { 720.0 } else { 0.0 });
            let avail = width - left - pf.right * 20.0;
            var x = 0.0;
            var k = line_start;
            var brk = -1; var brk_g = 0;
            let g0 = lay_g.len;
            var asc = 0.0; var desc = 0.0; var lead = pf.leading * 20.0;
            var end = pe;
            while k < pe {
                while s >= 0 && k >= sp + spans[s].n && spans[s].next >= 0 { sp += spans[s].n; s = spans[s].next; fi++; }
                while s >= 0 && k < sp { s = e.spans; sp = 0; fi = 0; while k >= sp + spans[s].n && spans[s].next >= 0 { sp += spans[s].n; s = spans[s].next; fi++; } }
                let f = lay_f[fi];
                let fo = named_font(i, f);
                let c, n = decode_utf8(t[k..]);
                let ch = if e.password { '*' as i64 } else { c };
                let sc = f.size * 20.0 / fonts[fo].em;
                let g = find_glyph(fo, ch);
                var adv = trunc((if g >= 0 { glyphs[g].adv as f64 } else { 0.0 }) * sc);
                if fo == device_font { adv = floor(adv / 20.0 + 0.5) * 20.0; let sp_ = adv + round_even(f.letter) * 20.0; if sp_ > 0.0 { adv = sp_; } } else if g >= 0 { adv += trunc(f.letter * 20.0); }
                asc = max(asc, trunc(fonts[fo].ascent * sc)); desc = max(desc, trunc(fonts[fo].descent * sc));
                if e.wrap && x + adv > avail && c != ' ' && k > line_start {
                    if brk >= 0 { end = brk; lay_g.resize(brk_g); } else { end = k; }
                    break;
                }
                lay_g.push(LG { g as! i32, k as! i32, x, 0.0, sc, adv, fi as! i32, f.bold && !fonts[fo].bold, f.italic && !fonts[fo].italic });
                x += adv;
                k += max(1, n);
                if c == ' ' || c == '-' { brk = k; brk_g = lay_g.len; }
            }
            if asc == 0.0 && desc == 0.0 { let f = format_at(i, max(0, line_start)); let fo = named_font(i, f); let sc = f.size * 20.0 / fonts[fo].em; asc = trunc(fonts[fo].ascent * sc); desc = trunc(fonts[fo].descent * sc); }
            // Trailing spaces do not count for alignment.
            var lw = 0.0;
            for q in g0..lay_g.len { if t[lay_g[q].at] != ' ' || true { lw = lay_g[q].x + lay_g[q].w; } }
            var trimmed = lw;
            if e.wrap { var q = lay_g.len - 1; while q >= g0 && t[lay_g[q].at] == ' ' && end < pe { trimmed = lay_g[q].x; q--; } }
            let room = if e.wrap || e.autosize == 0 { width - pf.right * 20.0 } else { width - pf.right * 20.0 };
            var off = left;
            if pf.align == 1 { off = max(left, room - trimmed); } else if pf.align == 2 { off = max(left, left + (room - left - trimmed) * 0.5); }
            else if pf.align == 3 && end < pe && e.wrap {
                var gaps = 0;
                for q in g0..lay_g.len { if t[lay_g[q].at] == ' ' && lay_g[q].x < trimmed { gaps++; } }
                if gaps > 0 { let add = (avail - trimmed) / gaps; var sh = 0.0; for q in g0..lay_g.len { lay_g[q].x += sh; if t[lay_g[q].at] == ' ' && lay_g[q].x < trimmed + sh { sh += add; } } }
            }
            for q in g0..lay_g.len { lay_g[q].x += off; lay_g[q].y = y + asc; }
            lay_l.push(LL { line_start, end, off, y, trimmed, asc, desc, lead, g0, lay_g.len });
            lay_w = max(lay_w, left + trimmed + pf.right * 20.0);
            lay_tw = max(lay_tw, if as3_on { lw } else { trimmed });
            y += asc + desc;
            lay_h = y;
            y += lead;
            para = false;
            if end >= pe { break; }
            line_start = end;
        }
        if pe >= t.len { break; }
        p = pe + 1;
    }
}
fn fit(i: i64) {                               // autoSize
    let e .= edits[i];
    if e.autosize == 0 { return; }
    let d = e.d;
    layout(i);
    let w = floor((lay_w + 80.0 + 19.0) / 20.0) * 20.0;
    if !e.wrap {
        let old = e.bounds.x1 - e.bounds.x0;
        let nw = lay_w + 80.0;
        if e.autosize == 2 { e.bounds.x0 += old - nw; } else if e.autosize == 3 { e.bounds.x0 += trunc((old - nw) * 0.5); }
        e.bounds.x1 = e.bounds.x0 + nw;
    }
    e.bounds.y1 = e.bounds.y0 + lay_h + 80.0;
}
fn edit_resize(d: i64, w: f64, h: f64) {
    let e .= edits[dos[d].edit];
    if w >= 0.0 { e.bounds.x1 = e.bounds.x0 + trunc(w * 20.0 / (if as3_on { 1.0 } else { max(0.0001, dos[d].mat.a) })); }
    if h >= 0.0 { e.bounds.y1 = e.bounds.y0 + trunc(h * 20.0 / (if as3_on { 1.0 } else { max(0.0001, dos[d].mat.d) })); }
    dos[d].moved = true;
}
fn visible_lines(i: i64, from: i64) -> i64 {   // how many whole lines fit from line `from` (0-based)
    let h = edits[i].bounds.y1 - edits[i].bounds.y0 - 80.0;
    var n = 0;
    for k in from..lay_l.len { if lay_l[k].y + lay_l[k].asc + lay_l[k].desc - lay_l[from].y > h + 1.0 { break; } n++; }
    max(1, n)
}
fn max_scroll(i: i64) -> i64 {
    let h = edits[i].bounds.y1 - edits[i].bounds.y0 - 80.0;
    let n = lay_l.len;
    if n == 0 { return 1; }
    let last = lay_l[n - 1];
    var k = n - 1;
    while k > 0 && last.y + last.asc + last.desc - lay_l[k - 1].y <= h + 1.0 { k--; }
    k + 1
}
fn draw_edit(d: i64, m: Mat, x: Cx) {
    let i = dos[d].edit;
    if i < 0 { return; }
    let e = edits[i];
    let b = e.bounds;
    if e.bg || e.border {
        if e.bg { fill_rect_px(b.x0, b.y0, b.x1, b.y1, m, cx_color(e.bg_color | 0xFF000000, x)); }
        if e.border {
            let c = cx_color(e.border_color | 0xFF000000, x);
            let q = map_rect(m, b);
            let x0 = floor(q.x0); let y0 = floor(q.y0); let x1 = floor(q.x1); let y1 = floor(q.y1);
            let id = Mat {};
            fill_rect_px(x0, y0, x1 + 1.0, y0 + 1.0, id, c); fill_rect_px(x0, y1, x1 + 1.0, y1 + 1.0, id, c);
            fill_rect_px(x0, y0, x0 + 1.0, y1 + 1.0, id, c); fill_rect_px(x1, y0, x1 + 1.0, y1 + 1.0, id, c);
        }
    }
    layout(i);
    let cx0 = clip_x0; let cy0 = clip_y0; let cx1 = clip_x1; let cy1 = clip_y1;
    let q = map_rect(m, b);
    clip_x0 = max(cx0, floor(q.x0) as i64); clip_y0 = max(cy0, floor(q.y0) as i64); clip_x1 = min(cx1, ceil(q.x1) as i64); clip_y1 = min(cy1, ceil(q.y1) as i64);
    if clip_x1 > clip_x0 && clip_y1 > clip_y0 && lay_l.len > 0 {
        let top = clamp(e.scroll - 1, 0, lay_l.len - 1);
        let vis = visible_lines(i, top);
        let ox = b.x0 + 40.0 - e.hscroll * 20.0; let oy = b.y0 + 40.0 - lay_l[top].y;
        let sel = focus == d && e.sel0 != e.sel1;
        let s0 = min(e.sel0, e.sel1); let s1 = max(e.sel0, e.sel1);
        for l in top..min(lay_l.len, top + vis) {
            let ln = lay_l[l];
            if format_at(i, ln.a).bullet && (l == 0 || ln.a > 0 && txt(e.text)[ln.a - 1] == '\r') { let g = find_glyph(device_font, 0x2022); if g >= 0 { let f = format_at(i, ln.a); draw_glyph(g, f.size * 20.0 / fonts[device_font].em, ox + ln.x - 360.0, oy + ln.y + ln.asc, m, f.color, x, 0.0); } }
            for k in ln.g0..ln.g1 {
                let g = lay_g[k];
                let f = lay_f[g.f];
                let on = sel && g.at >= s0 && g.at < s1;
                if on { fill_rect_px(ox + g.x, oy + ln.y, ox + g.x + g.w, oy + ln.y + ln.asc + ln.desc, m, 0xFF000000); }
                let c = if on { 0xFFFFFFFF as u32 } else { f.color };
                if g.g >= 0 {
                    draw_glyph(g.g, g.s, ox + g.x, oy + g.y, m, c, x, if g.slant { 0.2 } else { 0.0 });
                    if g.bold { draw_glyph(g.g, g.s, ox + g.x + f.size * 0.6, oy + g.y, m, c, x, if g.slant { 0.2 } else { 0.0 }); }
                }
                if f.under { fill_rect_px(ox + g.x, oy + g.y + 20.0, ox + g.x + g.w, oy + g.y + 40.0, m, cx_color(c, x)); }
            }
        }
        if focus == d && !e.readonly && e.sel0 == e.sel1 && blink % 30 < 15 {
            for l in top..min(lay_l.len, top + vis) {
                let ln = lay_l[l];
                if e.sel1 < ln.a || e.sel1 > ln.b || e.sel1 == ln.b && l + 1 < lay_l.len && lay_l[l + 1].a == ln.b { continue; }
                let cx = caret_x(ln, e.sel1);
                fill_rect_px(ox + cx, oy + ln.y, ox + cx + 20.0, oy + ln.y + ln.asc + ln.desc, m, format_at(i, max(0, e.sel1 - 1)).color);
                break;
            }
        }
    }
    clip_x0 = cx0; clip_y0 = cy0; clip_x1 = cx1; clip_y1 = cy1;
}
fn caret_x(ln: LL, at_: i64) -> f64 {
    for k in ln.g0..ln.g1 { if lay_g[k].at >= at_ { return lay_g[k].x; } }
    if ln.g1 > ln.g0 { lay_g[ln.g1 - 1].x + lay_g[ln.g1 - 1].w } else { ln.x }
}
// The byte position under a point in the field's own twips.
fn text_at(i: i64, x: f64, y: f64) -> i64 {
    layout(i);
    let e = edits[i];
    let top = clamp(e.scroll - 1, 0, lay_l.len - 1);
    let lx = x - e.bounds.x0 - 40.0 + e.hscroll * 20.0; let ly = y - e.bounds.y0 - 40.0 + lay_l[top].y;
    var l = top;
    while l + 1 < lay_l.len && lay_l[l + 1].y <= ly { l++; }
    let ln = lay_l[l];
    for k in ln.g0..ln.g1 { if lx < lay_g[k].x + lay_g[k].w * 0.5 { return lay_g[k].at; } }
    ln.b
}
fn link_at(i: i64, x: f64, y: f64) -> i64 {     // the url string of a link under the point, or -1
    layout(i);
    let e = edits[i];
    let top = clamp(e.scroll - 1, 0, max(0, lay_l.len - 1));
    let lx = x - e.bounds.x0 - 40.0 + e.hscroll * 20.0; let ly = y - e.bounds.y0 - 40.0 + (if lay_l.len > 0 { lay_l[top].y } else { 0.0 });
    for ln in lay_l {
        if ly < ln.y || ly >= ln.y + ln.asc + ln.desc { continue; }
        for k in ln.g0..ln.g1 { let g = lay_g[k]; if lx >= g.x && lx < g.x + g.w && S[lay_f[g.f].url].len > 0 { return g.f; } }
    }
    -1
}

// ---- typing --------------------------------------------------------------------------------------

fn restricted(i: i64, c: i64) -> bool {         // whether `restrict` rejects c
    let e = edits[i];
    if e.restrict < 0 { return false; }
    let r = txt(e.restrict);
    var ok = r.len > 0 && r[0] == '^';
    var mode = true;
    var p = 0;
    var prev = -1;
    while p < r.len {
        var ch, n = decode_utf8(r[p..]);
        p += max(1, n);
        if ch == '^' { mode = !mode; if p > 1 { prev = -1; } continue; }
        if ch == '\\' && p < r.len { let q, m = decode_utf8(r[p..]); ch = q; p += m; }
        else if ch == '-' && prev >= 0 && p < r.len {
            var hi, m = decode_utf8(r[p..]);
            p += m;
            if c >= prev && c <= hi { ok = mode; }
            prev = -1;
            continue;
        }
        if c == ch { ok = mode; }
        prev = ch;
    }
    !ok
}
fn type_text(d: i64, t: const u8[:]) -> bool {
    let i = dos[d].edit;
    let e = edits[i];
    if e.readonly { return false; }
    var o: u8[>..] = [];
    let a = min(e.sel0, e.sel1); let b = max(e.sel0, e.sel1);
    var room = if e.max > 0 { e.max - (slen(e.text) - ulen(txt(e.text)[a..b])) } else { 1000000 };
    each_utf8(t) {
        var c = it;
        if c == '\n' { c = '\r'; }
        if room > 0 && !(c == '\r' && !e.multiline) {
            if restricted(i, c) { let u = upper_cp(c); let l = lower_cp(c); c = if !restricted(i, u) { u } else if !restricted(i, l) { l } else { -1 }; }
            if c >= 0 { push_utf8(o, c); room--; }
        }
    };
    if o.len == 0 && a == b { return false; }
    replace_range(i, a, b, o, format_at(i, max(0, a - 1)));
    edits[i].sel0 = a + o.len;
    edits[i].sel1 = a + o.len;
    text_changed(i);
    show_caret(i);
    return true;
}
fn show_caret(i: i64) {
    layout(i);
    let e .= edits[i];
    for l in lay_l.len {
        if e.sel1 >= lay_l[l].a && e.sel1 <= lay_l[l].b {
            let top = clamp(e.scroll - 1, 0, lay_l.len - 1);
            if l < top { e.scroll = l + 1; } else { while l >= e.scroll - 1 + visible_lines(i, clamp(e.scroll - 1, 0, lay_l.len - 1)) { e.scroll++; } }
            if !e.wrap {
                let w = (e.bounds.x1 - e.bounds.x0 - 80.0) / 20.0;
                let x = caret_x(lay_l[l], e.sel1) / 20.0;
                if x < e.hscroll { e.hscroll = max(0.0, x - w * 0.25); } else if x > e.hscroll + w { e.hscroll = x - w * 0.75; }
            }
            break;
        }
    }
}
fn step(t: const u8[:], p: i64, dir: i64) -> i64 {
    var q = p + dir;
    while q > 0 && q < t.len && t[q] & 0xC0 == 0x80 { q += dir; }
    clamp(q, 0, t.len)
}
// Editing keys, by Flash key code. True if the text changed.
fn edit_key(d: i64, k: i64, shift: bool, ctrl: bool) -> bool {
    let i = dos[d].edit;
    let t = txt(edits[i].text);
    let e .= edits[i];
    var to = -1;
    match k {
        8 => { if e.readonly { return false; } if e.sel0 == e.sel1 { e.sel0 = step(t, e.sel1, -1); } if e.sel0 != e.sel1 { return delete_sel(d); } return false; },
        46 => { if e.readonly { return false; } if e.sel0 == e.sel1 { e.sel0 = step(t, e.sel1, 1); } if e.sel0 != e.sel1 { return delete_sel(d); } return false; },
        13 => { return type_text(d, "\r"); },
        37 => { to = if e.sel0 != e.sel1 && !shift { min(e.sel0, e.sel1) } else { step(t, e.sel1, -1) }; },
        39 => { to = if e.sel0 != e.sel1 && !shift { max(e.sel0, e.sel1) } else { step(t, e.sel1, 1) }; },
        36, 35, 38, 40 => {
            layout(i);
            var l = 0;
            while l + 1 < lay_l.len && lay_l[l + 1].a <= e.sel1 { l++; }
            if k == 36 { to = if ctrl { 0 } else { lay_l[l].a }; }
            else if k == 35 { to = if ctrl { t.len } else { lay_l[l].b }; }
            else {
                let x = caret_x(lay_l[l], e.sel1);
                let n = l + (if k == 38 { -1 } else { 1 });
                if n < 0 { to = 0; } else if n >= lay_l.len { to = t.len; }
                else { to = lay_l[n].b; for q in lay_l[n].g0..lay_l[n].g1 { if x < lay_g[q].x + lay_g[q].w * 0.5 { to = lay_g[q].at; break; } } }
            }
        },
        65 => { if ctrl { e.sel0 = 0; e.sel1 = t.len; } },
        _ => {},
    }
    if to >= 0 { e.sel1 = to; if !shift { e.sel0 = to; } show_caret(i); }
    false
}
fn delete_sel(d: i64) -> bool {
    let i = dos[d].edit;
    let e = edits[i];
    let a = min(e.sel0, e.sel1); let b = max(e.sel0, e.sel1);
    if a == b { return false; }
    replace_range(i, a, b, "", e.fmt);
    edits[i].sel0 = a; edits[i].sel1 = a;
    text_changed(i);
    true
}

// ---- variables bound to fields -----------------------------------------------------------------------

struct VarAt { o: i64, name: i32 }
fn binding(i: i64) -> VarAt {
    let e = edits[i];
    let d = e.d;
    var p = clip_parent(d);
    if p < 0 || e.var_name < 0 { return VarAt { -1, 0 }; }
    let k = last_sep(txt(e.var_name), true);
    let old = enter(p);
    var o = disp_obj(p) as i64;
    if k >= 0 { o = resolve_path(root_of(p), o, upto(e.var_name, k), true, true); }
    A = old;
    return VarAt { o, at(txt(e.var_name)[k + 1..]) };
}
// On creation a field takes the variable's value, or gives it its own text.
fn bind_edit(i: i64) {
    let v = binding(i);
    if v.o < 0 { return; }
    edits[i].bound = true;
    let old = enter(clip_parent(edits[i].d));
    if has(v.o, v.name) { let x = get(v.o, v.name); let s = to_s(x); if edits[i].html { set_html(i, txt(s)); } else { set_plain(i, s); } fit(i); }
    else if S[edits[i].text].len > 0 { set(v.o, v.name, st(if edits[i].html { html_of(i) } else { edits[i].text })); }
    finish_script(old);
}
fn bind_all() {
    if !bind_later { return; }
    bind_later = false;
    for i in edits.len {
        if edits[i].live && edits[i].var_name >= 0 && !edits[i].bound { bind_edit(i); if !edits[i].bound { bind_later = true; } }
    }
}
var in_notify = false; var notify_skip = -1;
fn push_binding(i: i64) {
    if edits[i].var_name < 0 || in_notify { return; }
    let v = binding(i);
    if v.o < 0 { return; }
    let was = notify_skip;
    notify_skip = i;
    let old = enter(clip_parent(edits[i].d));
    set(v.o, v.name, st(if edits[i].html { html_of(i) } else { edits[i].text }));
    A = old;
    notify_skip = was;
}
// A variable of clip d changed: fields showing it follow.
fn disp_notify(d: i64, name: i64, v: V) {
    if in_notify { return; }
    for i in edits.len {
        if i == notify_skip || !edits[i].live || edits[i].var_name < 0 || dos[edits[i].d].removed { continue; }
        let b = txt(edits[i].var_name);
        let k = last_sep(b, true);
        if !same_fold(b[k + 1..], txt(name)) { continue; }
        if k < 0 { if clip_parent(edits[i].d) != d { continue; } }
        else { let w = binding(i); if w.o != dos[d].obj { continue; } }
        in_notify = true;
        let s = to_s(v);
        if edits[i].html { set_html(i, txt(s)); } else { set_plain(i, s); }
        fit(i);
        edits[i].bound = true;
        in_notify = false;
    }
}
