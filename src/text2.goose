// Native methods of the ActionScript 3 library, part five: text fields, formats,
// fonts and style sheets.
import std;
import math;
import swf;
import strings;
import vm;
import display;
import draw;
import edit;
import classes;
import loader;
import abc;
import avm2;
import nat_core;
import stage2;
import disp2;
import media2;

enum NatText {
    TextField_get_alwaysShowSelection, TextField_set_alwaysShowSelection, TextField_get_autoSize, TextField_set_autoSize, TextField_get_background, TextField_set_background, TextField_get_backgroundColor, TextField_set_backgroundColor,
    TextField_get_border, TextField_set_border, TextField_get_borderColor, TextField_set_borderColor, TextField_get_bottomScrollV, TextField_get_condenseWhite, TextField_set_condenseWhite, TextField_get_defaultTextFormat,
    TextField_set_defaultTextFormat, TextField_get_displayAsPassword, TextField_set_displayAsPassword, TextField_get_embedFonts, TextField_set_embedFonts, TextField_get_htmlText, TextField_set_htmlText, TextField_get_length,
    TextField_get_maxScrollH, TextField_get_maxScrollV, TextField_get_maxChars, TextField_set_maxChars, TextField_get_mouseWheelEnabled, TextField_set_mouseWheelEnabled, TextField_get_multiline, TextField_set_multiline, TextField_get_restrict,
    TextField_set_restrict, TextField_get_scrollH, TextField_set_scrollH, TextField_get_scrollV, TextField_set_scrollV, TextField_get_selectable, TextField_set_selectable, TextField_get_styleSheet, TextField_set_styleSheet, TextField_get_text,
    TextField_set_text, TextField_get_textColor, TextField_set_textColor, TextField_get_textHeight, TextField_get_textWidth, TextField_get_type, TextField_set_type, TextField_get_wordWrap, TextField_set_wordWrap, TextField_get_antiAliasType,
    TextField_set_antiAliasType, TextField_get_gridFitType, TextField_set_gridFitType, TextField_get_thickness, TextField_set_thickness, TextField_get_sharpness, TextField_set_sharpness, TextField_get_numLines, TextField_get_caretIndex,
    TextField_get_selectionBeginIndex, TextField_get_selectionEndIndex, TextField_appendText, TextField_getLineMetrics, TextField_getTextFormat, TextField_setTextFormat, TextField_replaceSelectedText, TextField_replaceText,
    TextField_setSelection, TextField_getTextRuns, TextField_get_selectedText, TextField_getCharIndexAtPoint, TextField_getLineLength, TextField_getLineText, TextField_getLineOffset, TextField_getCharBoundaries,
    TextField_getFirstCharInParagraph, TextField_getLineIndexAtPoint, TextField_getLineIndexOfChar, TextField_getParagraphLength,
    TextFormat_get_align, TextFormat_set_align, TextFormat_get_blockIndent, TextFormat_set_blockIndent, TextFormat_get_bold, TextFormat_set_bold, TextFormat_get_bullet, TextFormat_set_bullet, TextFormat_get_color, TextFormat_set_color,
    TextFormat_get_display, TextFormat_set_display, TextFormat_get_font, TextFormat_set_font, TextFormat_get_indent, TextFormat_set_indent, TextFormat_get_italic, TextFormat_set_italic, TextFormat_get_kerning, TextFormat_set_kerning,
    TextFormat_get_leading, TextFormat_set_leading, TextFormat_get_leftMargin, TextFormat_set_leftMargin, TextFormat_get_letterSpacing, TextFormat_set_letterSpacing, TextFormat_get_rightMargin, TextFormat_set_rightMargin, TextFormat_get_size,
    TextFormat_set_size, TextFormat_get_tabStops, TextFormat_set_tabStops, TextFormat_get_target, TextFormat_set_target, TextFormat_get_underline, TextFormat_set_underline, TextFormat_get_url, TextFormat_set_url,
    Font_get_fontName, Font_get_fontStyle, Font_get_fontType, Font_hasGlyphs, Font_enumerateFonts, Font_registerFont,
    StyleSheet_innerParseCss, StyleSheet_innerParseColor, StyleSheet_innerParseFontFamily, StyleSheet_setStyleInternal, StyleSheet_clearInternal,
}
var nat_text: NatText[>..];
struct TxExtra { d: i32, always: bool, adv: bool, grid: u8, thick: f64, sharp: f64, sheet: i32 }
var tx_extra: TxExtra[>..];
fn extra(d: i64) -> i64 { let k = d2[d].tx; if k > 0 && k <= tx_extra.len && tx_extra[k - 1].d == d { return k - 1; } d2[d].tx = (tx_extra.len + 1) as! i32; tx_extra.push(TxExtra { d as! i32, false, false, 1, 0.0, 0.0, -1 }); tx_extra.len - 1 }

// ---- formats ----------------------------------------------------------------------------------------

recursive fn tf_ob(f: TF) -> V { let t = lib_type("flash.text", "TextFormat"); class_of_type(t); let o = new_ob(t); fmts.push(f); obs[o].a = (fmts.len - 1) as! i32; if f.has & H_SIZE != 0 { obs[o].b = new_arr() as! i32; } otag(o) }
fn blank_tf() -> TF { var f = default_tf(); f.has = 0; f }
const ALIGN2 = ["left", "right", "center", "justify"];
recursive fn format2(z: NatText, o: i64, b: i64, n: i64) -> V {
    let i = obs[o].a;
    if i < 0 { return un(); }
    let f = fmts[i];
    fn when2(f: TF, bit: i64, v: V) -> V { if f.has & bit != 0 { v } else { nul() } }
    fn urlv(s: i64) -> V { st(s) }
    match z {
        TextFormat_get_align => { return when2(f, H_ALIGN, sval(ALIGN2[f.align & 3])); }, TextFormat_get_blockIndent => { return when2(f, H_BLOCK, num(f.binden)); }, TextFormat_get_bold => { return when2(f, H_BOLD, boo(f.bold)); },
        TextFormat_get_bullet => { return when2(f, H_BULLET, boo(f.bullet)); }, TextFormat_get_color => { return when2(f, H_COLOR, uval(f.color & 0xFFFFFF)); }, TextFormat_get_display => { return if obs[o].c >= 0 { st(obs[o].c) } else { sval("block") }; },
        TextFormat_get_font => { return when2(f, H_FONT, st(f.font)); }, TextFormat_get_indent => { return when2(f, H_INDENT, num(f.indent)); }, TextFormat_get_italic => { return when2(f, H_ITALIC, boo(f.italic)); }, TextFormat_get_kerning => { return when2(f, H_KERN, boo(f.kern)); },
        TextFormat_get_leading => { return when2(f, H_LEADING, num(f.leading)); }, TextFormat_get_leftMargin => { return when2(f, H_LEFT, num(f.left)); }, TextFormat_get_letterSpacing => { return when2(f, H_LETTER, num(f.letter)); }, TextFormat_get_rightMargin => { return when2(f, H_RIGHT, num(f.right)); },
        TextFormat_get_size => { return when2(f, H_SIZE, num(f.size)); }, TextFormat_get_target => { return when2(f, H_TARGET, st(f.target)); }, TextFormat_get_underline => { return when2(f, H_UNDER, boo(f.under)); }, TextFormat_get_url => { return when2(f, H_URL, st(f.url)); },
        TextFormat_get_tabStops => { return if obs[o].b >= 0 { otag(obs[o].b) } else { nul() }; },
        TextFormat_set_tabStops => {
            if R[b].t != OBJ { obs[o].b = -1; return un(); }
            let r = new_arr();
            for k in arr_len(R[b].i) { let x = to_n2(arr_val(R[b].i, k)); if thrown { return un(); } arr_push(r, num(round2(x))); }
            obs[o].b = r as! i32;
            return un();
        },
        TextFormat_set_display => { let v = R[b]; if v.t <= NUL { return err(ER_TYPE, 2007, "display", "", ""); } let s = to_s2(v); if thrown { return un(); } obs[o].c = at(if txt(s) == "none" { "none" } else if txt(s) == "inline" { "inline" } else { "block" }); return un(); },
        _ => {},
    }
    let v = R[b];
    let bit = match z {
        TextFormat_set_align => H_ALIGN, TextFormat_set_blockIndent => H_BLOCK, TextFormat_set_bold => H_BOLD, TextFormat_set_bullet => H_BULLET, TextFormat_set_color => H_COLOR, TextFormat_set_font => H_FONT, TextFormat_set_indent => H_INDENT,
        TextFormat_set_italic => H_ITALIC, TextFormat_set_kerning => H_KERN, TextFormat_set_leading => H_LEADING, TextFormat_set_leftMargin => H_LEFT, TextFormat_set_letterSpacing => H_LETTER, TextFormat_set_rightMargin => H_RIGHT,
        TextFormat_set_size => H_SIZE, TextFormat_set_target => H_TARGET, TextFormat_set_underline => H_UNDER, _ => H_URL,
    };
    if v.t <= NUL { fmts[i].has &= ~bit; return un(); }
    var x = 0.0; var s = 0;
    if bit == H_ALIGN || bit == H_FONT || bit == H_TARGET || bit == H_URL { s = to_s2(v); } else if bit != H_BOLD && bit != H_BULLET && bit != H_ITALIC && bit != H_KERN && bit != H_UNDER { x = to_n2(v); }
    if thrown { return un(); }
    let yes = to_b2(v);
    let e = round2(x);
    let g .= fmts[i];
    match bit {
        H_ALIGN => { var k = -1; for j in 4 { if ALIGN2[j] == txt(s) { k = j; } } if k < 0 { return err(ER_ARG, 2008, "align", "", ""); } g.align = k as! u8; },
        H_BLOCK => { g.binden = e; }, H_BOLD => { g.bold = yes; }, H_BULLET => { g.bullet = yes; }, H_COLOR => { g.color = (to_i2(v) & 0xFFFFFF | 0xFF000000) as! u32; }, H_FONT => { g.font = if slen(s) > 64 { mk(txt(s)[..uoff(txt(s), 64)]) } else { s as! i32 }; }, H_INDENT => { g.indent = e; },
        H_ITALIC => { g.italic = yes; }, H_KERN => { g.kern = yes; }, H_LEADING => { g.leading = e; }, H_LEFT => { g.left = e; }, H_LETTER => { g.letter = x; }, H_RIGHT => { g.right = e; }, H_SIZE => { g.size = e; }, H_TARGET => { g.target = s as! i32; }, H_UNDER => { g.under = yes; }, _ => { g.url = s as! i32; },
    }
    fmts[i].has |= bit;
    un()
}
fn round2(x: f64) -> f64 { if is_nan(x) || !is_finite(x) { -2147483648.0 } else { round_even(x) } }

// ---- fields --------------------------------------------------------------------------------------------------

fn need_str(v: V, name: const u8[:]) -> bool { if v.t != STR { err(ER_TYPE, 2007, name, "", ""); return false; } true }
// Marks a field as changed by a script; every reader lays it out anew.
fn text_changed2(d: i64) { let i = dos[d].edit; if edits[i].autosize != 0 { fit(i); } }
fn sel_lo(i: i64) -> i64 { min(edits[i].sel0, edits[i].sel1) }
fn sel_hi(i: i64) -> i64 { max(edits[i].sel0, edits[i].sel1) }
fn range2(b: i64, n: i64, a0: i64&, a1: i64&, len: i64) -> bool {     // the pair of indexes that format calls take
    if a0 == -1 && a1 == -1 { a0 = 0; a1 = len; return true; }
    if a0 == -1 { a0 = 0; }
    if a0 < 0 || a0 >= len { err0(ER_RANGE, 2006); return false; }
    if a1 == -1 { a1 = a0 + 1; }
    if a1 <= 0 || a1 > len { err0(ER_RANGE, 2006); return false; }
    true
}
fn put_text(i: i64, a: i64, b: i64, s: i64, f: TF) {
    // Line breaks become carriage returns, as when all the text is set.
    var o: u8[>..] = [];
    for c in txt(s) { o.push(if c == '\n' { '\r' } else { c }); }
    replace_range(i, a, b, o, f);
}
fn line_of(i: i64, p: i64) -> i64 { for l, k in lay_l { if p < l.b || k + 1 == lay_l.len || p < lay_l[k + 1].a { return k; } } lay_l.len - 1 }
fn line_end(i: i64, k: i64) -> i64 { if k + 1 < lay_l.len { lay_l[k + 1].a } else { S[edits[i].text].len } }
fn scroll_y(i: i64) -> f64 { let k = edits[i].scroll - 1; if k > 0 && k < lay_l.len { lay_l[k].y } else { 0.0 } }
fn max_h(i: i64) -> f64 { max(0.0, ceil((lay_w - (edits[i].bounds.x1 - edits[i].bounds.x0 - 80.0)) / 20.0)) }
recursive fn field2(z: NatText, o: i64, b: i64, n: i64) -> V {
    let d = obs[o].a as i64;
    if d < 0 || dos[d].edit < 0 { return un(); }
    let i = dos[d].edit;
    let e .= edits[i];
    let xi = extra(d);
    match z {
        TextField_get_alwaysShowSelection => { return boo(tx_extra[xi].always); }, TextField_set_alwaysShowSelection => { tx_extra[xi].always = ab(b, 0); },
        TextField_get_autoSize => { return sval(["none", "left", "right", "center"][e.autosize]); },
        TextField_set_autoSize => { if !need_str(R[b], "autoSize") { return un(); } var k = -1; for j in 4 { if ["none", "left", "right", "center"][j] == txt(R[b].i) { k = j; } } if k < 0 { return err(ER_ARG, 2008, "autoSize", "", ""); } e.autosize = k as! u8; fit(i); },
        TextField_get_background => { return boo(e.bg); }, TextField_set_background => { e.bg = ab(b, 0); }, TextField_get_backgroundColor => { return uval(e.bg_color & 0xFFFFFF); }, TextField_set_backgroundColor => { e.bg_color = (au(b, 0) & 0xFFFFFF) as! u32; },
        TextField_get_border => { return boo(e.border); }, TextField_set_border => { e.border = ab(b, 0); }, TextField_get_borderColor => { return uval(e.border_color & 0xFFFFFF); }, TextField_set_borderColor => { e.border_color = (au(b, 0) & 0xFFFFFF) as! u32; },
        TextField_get_condenseWhite => { return boo(e.condense); }, TextField_set_condenseWhite => { e.condense = ab(b, 0); }, TextField_get_displayAsPassword => { return boo(e.password); }, TextField_set_displayAsPassword => { e.password = ab(b, 0); fit(i); },
        TextField_get_embedFonts => { return boo(e.embed); }, TextField_set_embedFonts => { e.embed = ab(b, 0); fit(i); }, TextField_get_mouseWheelEnabled => { return boo(e.wheel); }, TextField_set_mouseWheelEnabled => { e.wheel = ab(b, 0); },
        TextField_get_multiline => { return boo(e.multiline); }, TextField_set_multiline => { e.multiline = ab(b, 0); fit(i); }, TextField_get_selectable => { return boo(e.select); }, TextField_set_selectable => { e.select = ab(b, 0); },
        TextField_get_wordWrap => { return boo(e.wrap); }, TextField_set_wordWrap => { e.wrap = ab(b, 0); fit(i); },
        TextField_get_type => { return sval(if e.readonly { "dynamic" } else { "input" }); }, TextField_set_type => { if !need_str(R[b], "type") { return un(); } let s = txt(R[b].i); if s == "input" { e.readonly = false; } else if s == "dynamic" { e.readonly = true; } else { return err(ER_ARG, 2008, "type", "", ""); } },
        TextField_get_maxChars => { return ival(e.max); }, TextField_set_maxChars => { e.max = ai(b, 0); },
        TextField_get_restrict => { return if e.restrict >= 0 { st(e.restrict) } else { nul() }; }, TextField_set_restrict => { e.restrict = if R[b].t == STR { R[b].i } else { -1 }; },
        TextField_get_defaultTextFormat => { return tf_ob(e.fmt); },
        TextField_set_defaultTextFormat => { if null_arg(R[b], "format") { return un(); } let f = fmts[obs[R[b].i].a]; e.fmt = merge_tf(e.fmt, f); e.fmt.has = H_ALL; if S[e.text].len == 0 { set_plain(i, e.text); } fit(i); },
        TextField_get_htmlText => { return st(html_of(i)); }, TextField_set_htmlText => { let s = as_(b, 0); e.html = true; set_html(i, txt(s)); text_changed2(d); },
        TextField_get_text => { return st(e.text); }, TextField_set_text => { if !need_str(R[b], "text") { return un(); } let s = R[b].i; if s == e.text && !e.html { return un(); } set_plain(i, s); text_changed2(d); }, TextField_get_length => { return ival(slen(e.text)); },
        TextField_get_textColor => { return uval(e.fmt.color & 0xFFFFFF); },
        TextField_set_textColor => { let f = TF { color: (au(b, 0) & 0xFFFFFF | 0xFF000000) as! u32, has: H_COLOR, .. }; e.fmt = merge_tf(e.fmt, f); e.fmt.has = H_ALL; format_range(i, 0, S[e.text].len, f); },
        TextField_get_antiAliasType => { return sval(if tx_extra[xi].adv { "advanced" } else { "normal" }); }, TextField_set_antiAliasType => { if !need_str(R[b], "antiAliasType") { return un(); } let s = txt(R[b].i); if s == "advanced" { tx_extra[xi].adv = true; } else if s == "normal" { tx_extra[xi].adv = false; } },
        TextField_get_gridFitType => { return sval(["none", "pixel", "subpixel"][tx_extra[xi].grid]); }, TextField_set_gridFitType => { if !need_str(R[b], "gridFitType") { return un(); } let s = txt(R[b].i); tx_extra[xi].grid = if s == "pixel" { 1 } else if s == "subpixel" { 2 } else { 0 }; },
        TextField_get_thickness => { return num(tx_extra[xi].thick); }, TextField_set_thickness => { tx_extra[xi].thick = clamp(an(b, 0), -200.0, 200.0); }, TextField_get_sharpness => { return num(tx_extra[xi].sharp); }, TextField_set_sharpness => { tx_extra[xi].sharp = clamp(an(b, 0), -400.0, 400.0); },
        TextField_get_styleSheet => { let s = tx_extra[xi].sheet; return if s >= 0 { otag(s) } else { nul() }; }, TextField_set_styleSheet => { tx_extra[xi].sheet = if R[b].t == OBJ { R[b].i } else { -1 }; },
        TextField_get_caretIndex => { return ival(uidx(i, e.sel1)); }, TextField_get_selectionBeginIndex => { return ival(uidx(i, sel_lo(i))); }, TextField_get_selectionEndIndex => { return ival(uidx(i, sel_hi(i))); },
        TextField_get_selectedText => { return st(mk(txt(e.text)[sel_lo(i)..sel_hi(i)])); },
        TextField_setSelection => { e.sel0 = boff(i, max(0, ai(b, 0))); e.sel1 = boff(i, max(0, ai(b, 1))); },
        TextField_appendText => { if !need_str(R[b], "text") { return un(); } let s = R[b].i; let k = S[e.text].len; put_text(i, k, k, s, if k > 0 && false { format_at(i, k) } else { e.fmt }); text_changed2(d); },
        TextField_replaceSelectedText => { if !need_str(R[b], "text") { return un(); } let x = sel_lo(i); let y = sel_hi(i); let s = R[b].i; put_text(i, x, y, s, if S[e.text].len > 0 { format_at(i, x) } else { e.fmt }); let q .= edits[i]; q.sel0 = x + S[s].len; q.sel1 = q.sel0; text_changed2(d); },
        TextField_replaceText => {
            if !need_str(R[b + 2], "text") { return un(); }
            let x = ai(b, 0); let y = ai(b, 1); let s = R[b + 2].i; let len = slen(e.text);
            if x < 0 || y < x || x > len { return un(); }
            let p = boff(i, x);
            put_text(i, p, boff(i, y), s, if S[e.text].len > 0 && p < S[e.text].len { format_at(i, p) } else { e.fmt });
            fix_sel(i);
            text_changed2(d);
        },
        TextField_getTextFormat => { var x = ai(b, 0); var y = ai(b, 1); if !range2(b, n, x, y, slen(e.text)) { return un(); } return tf_ob(if x < y { range_format(i, boff(i, x), boff(i, y)) } else { blank_tf() }); },
        TextField_setTextFormat => { if null_arg(R[b], "format") { return un(); } var x = ai(b, 1); var y = ai(b, 2); if !range2(b, n, x, y, slen(e.text)) { return un(); } if x < y { format_range(i, boff(i, x), boff(i, y), fmts[obs[R[b].i].a]); fit(i); } },
        TextField_getTextRuns => {
            let r = new_arr();
            var s = e.spans; var p = 0;
            while s >= 0 {
                let q = spans[s];
                if q.n > 0 { R.push(ival(uidx(i, p))); R.push(ival(uidx(i, p + q.n))); let f = tf_ob(q.f); R.push(f); let v = make1(lib_type("flash.text", "TextRun"), 3); arr_push(r, v); }
                p += q.n; s = q.next;
            }
            return otag(r);
        },
        _ => { layout(i); return field3(z, d, i, b); },
    }
    un()
}
recursive fn field3(z: NatText, d: i64, i: i64, b: i64) -> V {  // what depends on the layout, which is fresh
    let e .= edits[i];
    let len = S[e.text].len;
    let gx0 = e.bounds.x0 + 40.0; let gy0 = e.bounds.y0 + 40.0;
    fn no_line() -> V { err0(ER_RANGE, 2006) }
    match z {
        TextField_get_numLines => { return ival(lay_l.len); },
        TextField_get_maxScrollV => { return ival(max_scroll(i)); }, TextField_get_bottomScrollV => { return ival(min(lay_l.len, e.scroll - 1 + visible_lines(i, clamp(e.scroll - 1, 0, max(0, lay_l.len - 1))))); },
        TextField_get_scrollV => { return ival(e.scroll); }, TextField_get_scrollH => { return ival(e.hscroll as i64); }, TextField_get_maxScrollH => { return ival(max_h(i) as i64); },
        TextField_set_scrollV => { let was = e.scroll; e.scroll = clamp(ai(b, 0), 1, max_scroll(i)); if e.scroll != was { fire(d2[d].o, "scroll", false, false); } }, TextField_set_scrollH => { let was = e.hscroll; e.hscroll = min(abs(ai(b, 0)) as f64, max_h(i)); if e.hscroll != was { fire(d2[d].o, "scroll", false, false); } },
        TextField_get_textWidth => { return num(if len == 0 { 0.0 } else { lay_tw / 20.0 }); }, TextField_get_textHeight => { return num(if len == 0 { 0.0 } else { (lay_h + (if lay_l.len > 0 { lay_l[0].lead } else { 0.0 })) / 20.0 }); },
        TextField_getLineMetrics => {
            let k = ai(b, 0);
            if k < 0 || k >= lay_l.len { return no_line(); }
            let l = lay_l[k];
            for x in [(l.x + 40.0) / 20.0, l.w / 20.0, (l.asc + l.desc + l.lead) / 20.0, l.asc / 20.0, l.desc / 20.0, l.lead / 20.0] { R.push(num(x)); }
            return make1(lib_type("flash.text", "TextLineMetrics"), 6);
        },
        TextField_getLineLength => { let k = ai(b, 0); if k < 0 || k >= lay_l.len { return no_line(); } return ival(uidx(i, line_end(i, k)) - uidx(i, lay_l[k].a)); },
        TextField_getLineOffset => { let k = ai(b, 0); if k < 0 || k >= lay_l.len { return no_line(); } return ival(uidx(i, lay_l[k].a)); },
        TextField_getLineText => { let k = ai(b, 0); if k < 0 || k >= lay_l.len { return no_line(); } return st(mk(txt(e.text)[lay_l[k].a..line_end(i, k)])); },
        TextField_getLineIndexOfChar => { let c = ai(b, 0); if c < 0 || c >= slen(e.text) { return ival(-1); } return ival(line_of(i, boff(i, c))); },
        TextField_getCharBoundaries => {
            let c = ai(b, 0);
            if c < 0 || c >= slen(e.text) { return nul(); }
            let p = boff(i, c);
            for k in lay_g.len { if lay_g[k].at == p {
                let l = lay_l[line_of(i, p)];
                let x = lay_g[k].x + gx0 - e.hscroll * 20.0; let y = l.y - scroll_y(i) + gy0;
                if lay_g[k].w == 0.0 { return nul(); }
                return rect2(Rect { x, y, x + lay_g[k].w, y + l.asc + l.desc });
            } }
            return nul();
        },
        TextField_getLineIndexAtPoint, TextField_getCharIndexAtPoint => {
            let x = (an(b, 0) + 1.0) * 20.0 - gx0 + e.hscroll * 20.0; let y = an(b, 1) * 20.0 - gy0 + scroll_y(i);
            let whole = match z { TextField_getLineIndexAtPoint => true, _ => false };
            if an(b, 0) * 20.0 < e.bounds.x0 - 20.0 || an(b, 0) * 20.0 > e.bounds.x1 || an(b, 1) * 20.0 > e.bounds.y1 { return ival(-1); }
            for l, k in lay_l {
                if y < l.y || y >= l.y + l.asc + l.desc + l.lead { continue; }
                if whole { return ival(k); }
                for g in l.g0..l.g1 { if x >= lay_g[g].x && x < lay_g[g].x + lay_g[g].w { return ival(uidx(i, lay_g[g].at)); } }
            }
            return ival(-1);
        },
        TextField_getFirstCharInParagraph, TextField_getParagraphLength => {
            let c = ai(b, 0);
            if c < 0 || c > slen(e.text) { return ival(-1); }
            let t = txt(e.text);
            var p = boff(i, c);
            var q = p;
            while p > 0 && t[p - 1] != '\r' { p--; }
            let first = match z { TextField_getFirstCharInParagraph => true, _ => false };
            if first { return ival(uidx(i, p)); }
            while q < t.len && t[q] != '\r' { q++; }
            return ival(uidx(i, min(t.len, q + 1)) - uidx(i, p) + (if c == slen(e.text) { 1 } else { 0 }));
        },
        _ => {},
    }
    un()
}

// ---- fonts and style sheets --------------------------------------------------------------------------------------------

recursive fn font2(z: NatText, o: i64, b: i64, n: i64) -> V {
    match z {
        Font_enumerateFonts => {
            let r = new_arr();
            let t = lib_type("flash.text", "Font");
            class_of_type(t);
            let l0 = il.len;
            for k in fonts.len { let q = fonts[k]; if q.movie < 0 || !q.layout || q.n == 0 { continue; } il.push(k as! i32); }
            for i in l0 + 1..il.len { var j = i; while j > l0 && cmp_fold(fonts[il[j]].name, fonts[il[j - 1]].name) < 0 { let w = il[j]; il[j] = il[j - 1]; il[j - 1] = w; j--; } }
            for i in l0..il.len { let f = new_ob(t); obs[f].a = il[i]; arr_push(r, otag(f)); }
            il_drop(l0);
            return otag(r);
        },
        Font_registerFont => { if null_arg(R[b], "font") { return un(); } if obs[R[b].i].kind == O_CLASS { let c = symbol_of(obs[R[b].i].a); if c >= 0 && chars[c].kind == C_FONT { return un(); } } return err(ER_ARG, 1508, "font", "", ""); },
        _ => {},
    }
    if o < 0 { return un(); }
    let k = obs[o].a;
    match z {
        Font_get_fontName => { return if k < 0 { nul() } else { st(good_name(fonts[k].name)) }; },
        Font_get_fontStyle => { return if k < 0 { nul() } else { sval(if fonts[k].bold { if fonts[k].italic { "boldItalic" } else { "bold" } } else if fonts[k].italic { "italic" } else { "regular" }) }; },
        Font_get_fontType => { return if k < 0 { nul() } else { sval("embedded") }; },
        Font_hasGlyphs => { if k < 0 { return boo(false); } var ok = true; let t = txt(as_(b, 0)); var p = 0; while p < t.len { let c, w = decode_any(t, p); if find_glyph(k, c) < 0 { ok = false; break; } p += w; } return boo(ok); },
        _ => {},
    }
    un()
}
fn good_name(s: Span) -> i32 { var e = s.b; while e > s.a && D[e - 1] == 0 { e--; } from_file(Span { s.a, e }, 9) }
fn cmp_fold(a: Span, b: Span) -> i64 { var i = 0; while i < a.b - a.a && i < b.b - b.a { let x = low(D[a.a + i]) as i64; let y = low(D[b.a + i]) as i64; if x != y { return x - y; } i++; } (a.b - a.a) - (b.b - b.a) }
fn css_blank(c: u8) -> bool { c == ' ' || c == '\t' || c == '\r' || c == '\n' }
fn css_trim(t: const u8[:]) -> const u8[:] { var a = 0; var b = t.len; while a < b && css_blank(t[a]) { a++; } while b > a && css_blank(t[b - 1]) { b--; } t[a..b] }
fn css_skip(t: const u8[:], p0: i64) -> i64 { var p = p0; loop { while p < t.len && css_blank(t[p]) { p++; } if p + 1 < t.len && t[p] == '/' && t[p + 1] == '*' { let e = find(t[p + 2..], "*/"); if e < 0 { return t.len; } p += e + 4; } else { return p; } } }
fn parse_css2(s: i64) -> V {
    let r = new_plain();
    var p = 0;
    loop {
        p = css_skip(txt(s), p);
        if p >= txt(s).len { break; }
        let e = position(txt(s)[p..], '{');
        if e < 0 { return nul(); }
        let sel = Span { p, p + e };
        p += e + 1;
        let props = new_plain();
        loop {
            p = css_skip(txt(s), p);
            let t = txt(s);
            if p >= t.len { return nul(); }
            if t[p] == '}' { p++; break; }
            if t[p] == ';' { p++; continue; }
            var c = p;
            while c < t.len && t[c] != ':' && t[c] != ';' && t[c] != '}' { c++; }
            if c >= t.len || t[c] != ':' { return nul(); }
            // font-size is fontSize to a script.
            var nm: u8[>..] = [];
            var up = false;
            for q in css_trim(t[p..c]) { if q == '-' { up = true; } else { nm.push(if up && q >= 'a' && q <= 'z' { q - 32 } else { q }); up = false; } }
            c++;
            c = css_skip(t, c);
            var v = c;
            while v < t.len && t[v] != ';' && t[v] != '}' { v++; }
            if v >= t.len { return nul(); }
            let val = mk(css_trim(t[c..v]));
            dset(props, at(nm), st(val));
            p = v;
        }
        var a = sel.a;
        while a < sel.b {
            var z = a;
            while z < sel.b && txt(s)[z] != ',' { z++; }
            let nm = atom(lower(mk(css_trim(txt(s)[a..z]))));
            let k = dfind(r, nm);
            if k >= 0 { let old = dps[k].val; var q = obs[props].first; while q >= 0 { let d = dps[q]; dset(old.i, d.key, d.val); q = d.next; } } else { dset(r, nm, otag(props)); }
            a = z + 1;
        }
    }
    otag(r)
}
recursive fn native_text(k: i64, this: V, b: i64, n: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    let z = nat_text[k];
    if o >= 0 { match obs[o].kind { O_FORMAT => { return format2(z, o, b, n); }, O_DISP => { return field2(z, o, b, n); }, _ => {} } }
    match z {
        StyleSheet_innerParseCss => { return parse_css2(as_(b, 0)); },
        StyleSheet_innerParseColor => { let t = txt(as_(b, 0)); if t.len == 7 && t[0] == '#' { let v, ok = parse_int(t[1..], 16); if ok { return num(v as f64); } } return num(0.0); },
        StyleSheet_innerParseFontFamily => {
            let t = txt(as_(b, 0));
            let c = position(t, ',');
            let f = css_trim(if c >= 0 { t[..c] } else { t });
            return sval(if f == "mono" { "_typewriter" } else if f == "sans-serif" { "_sans" } else if f == "serif" { "_serif" } else { f });
        },
        StyleSheet_setStyleInternal, StyleSheet_clearInternal => { return un(); },
        _ => {},
    }
    font2(z, o, b, n)
}
recursive fn alloc_text(o: i64, t: i64, k: i64) {
    if k == O_FORMAT { fmts.push(blank_tf()); obs[o].a = (fmts.len - 1) as! i32; }
    if k == O_FONT { var c = t; while c >= 0 { let s = symbol_of(c); if s >= 0 && chars[s].kind == C_FONT { obs[o].a = chars[s].a as! i32; return; } c = tys[c].sup; } }
}
