// Regular expressions: a small backtracking matcher for the syntax that
// ActionScript 3 shares with Perl, and the String methods that use it.
import std;
import math;
import strings;
import vm;
import abc;
import avm2;
import nat_core;

let R_CHAR = 0; let R_ANY = 1; let R_SET = 2; let R_SPLIT = 3; let R_JMP = 4; let R_SAVE = 5; let R_BOL = 6; let R_EOL = 7; let R_WORDB = 8; let R_NWORDB = 9;
let R_BACK = 10; let R_AHEAD = 11; let R_NAHEAD = 12; let R_BEHIND = 13; let R_NBEHIND = 14; let R_DONE = 15; let R_MARK = 16; let R_PROG = 17; let R_ATOM = 18; let R_FAIL = 19; let R_CLEAR = 20;
struct Rx { op: u8, a: i32, b: i32 }           // jumps are relative
var rxs: Rx[>..];
struct RSet { a: i32, n: i32, neg: bool }
var rsets: RSet[>..];
struct RRange { lo: i32, hi: i32 }
var rranges: RRange[>..];
struct Re { src: i32, flags: i32, p: i32, n: i32, ncap: i32, name0: i32, nname: i32, nmark: i32, ok: bool }
var res_: Re[>..];
struct RName { name: i32, cap: i32 }
var rnames: RName[>..];
let RF_G = 1; let RF_I = 2; let RF_M = 4; let RF_S = 8; let RF_X = 16;

// ---- compiling ------------------------------------------------------------------------------------------
var rp = 0; var rx_fl = 0; var rx_caps = 0; var rx_bad = false; var rx_marks = 0; var rx_total = 0;
fn compile_re(src: i64, flags: i64) -> i64 {
    for r, i in res_ { if r.src == src && r.flags == flags { return i; } }
    rp = 0; rx_fl = flags; rx_caps = 0; rx_bad = false; rx_marks = 0;
    var t: u8[>..] = [];
    t.append(txt(src));
    // Groups are counted first, to tell back references from octal codes.
    rx_total = 0;
    var i = 0; var cls = false;
    while i < t.len { if t[i] == '\\' { i += 2; continue; } if t[i] == '[' { cls = true; } else if t[i] == ']' { cls = false; } else if t[i] == '(' && !cls && (i + 1 >= t.len || t[i + 1] != '?' || i + 3 < t.len && t[i + 2] == 'P' || i + 3 < t.len && t[i + 2] == '<' && t[i + 3] != '=' && t[i + 3] != '!') { rx_total++; } i++; }
    let n0 = rnames.len;
    let start = rxs.len;
    var code: Rx[>..] = [];
    code.push(Rx { R_SAVE as! u8, 0, 0 });
    rx_alt(t, code, 0);
    if rp < t.len { rx_bad = true; }
    code.push(Rx { R_SAVE as! u8, 1, 0 }); code.push(Rx { R_DONE as! u8, 0, 0 });
    for c in code { rxs.push(c); }
    res_.push(Re { src as! i32, flags as! i32, start as! i32, code.len as! i32, rx_caps as! i32, n0 as! i32, (rnames.len - n0) as! i32, rx_marks as! i32, !rx_bad });
    res_.len - 1
}
recursive fn rx_alt(t: u8[>..]&, o: Rx[>..]&, d: i64) {
    if d > 200 { rx_bad = true; return; }
    var first = o.len;
    rx_seq(t, o, d);
    while rp < t.len && t[rp] == '|' && !rx_bad {
        rp++;
        // split L1, L2; L1: a; jmp end; L2: b
        let n = o.len - first;
        insert_at(o, first, Rx { R_SPLIT as! u8, 1, (n + 2) as! i32 });
        let j = o.len;
        o.push(Rx { R_JMP as! u8, 0, 0 });
        let b0 = o.len;
        rx_alt(t, o, d + 1);
        o[j].a = (o.len - j) as! i32;
        return;
    }
}
fn rx_blank(t: u8[>..]&) { if rx_fl & RF_X == 0 { return; } while rp < t.len { if blank(t[rp]) { rp++; } else if t[rp] == '#' { while rp < t.len && t[rp] != '\n' { rp++; } } else { return; } } }
recursive fn rx_seq(t: u8[>..]&, o: Rx[>..]&, d: i64) {
    loop {
        rx_blank(t);
        if rp >= t.len || t[rp] == '|' || t[rp] == ')' || rx_bad { return; }
        let start = o.len;
        let cap0 = rx_caps;
        rx_atom(t, o, d);
        if rx_bad { return; }
        rx_blank(t);
        if rp >= t.len { return; }
        var lo = -1; var hi = -1;
        let c = t[rp];
        if c == '*' { lo = 0; rp++; } else if c == '+' { lo = 1; rp++; } else if c == '?' { lo = 0; hi = 1; rp++; }
        else if c == '{' {
            var k = rp + 1; var a = 0; let k0 = k;
            while k < t.len && ascii::is_digit(t[k]) { a = min(100000, a * 10 + (t[k] - '0')); k++; }
            if k > k0 && k < t.len {
                if t[k] == '}' { lo = a; hi = a; rp = k + 1; }
                else if t[k] == ',' {
                    k++;
                    let k1 = k;
                    var b = 0;
                    while k < t.len && ascii::is_digit(t[k]) { b = min(100000, b * 10 + (t[k] - '0')); k++; }
                    if k < t.len && t[k] == '}' { lo = a; hi = if k > k1 { b } else { -1 }; rp = k + 1; }
                }
            }
        }
        if lo < 0 { continue; }
        if hi >= 0 && hi < lo { rx_bad = true; return; }
        var lazy = false; var greedy_only = false;
        if rp < t.len && t[rp] == '?' { lazy = true; rp++; } else if rp < t.len && t[rp] == '+' { greedy_only = true; rp++; }
        var frag: Rx[>..] = [];
        for i in start..o.len { frag.push(o[i]); }
        o.resize(start, Rx { 0, 0, 0 });
        if frag.len * (max(lo, hi) + 1) > 200000 { rx_bad = true; return; }
        if greedy_only { o.push(Rx { R_ATOM as! u8, 0, 0 }); }
        let a0 = o.len;
        for i in lo { o.append(frag); }
        let k = frag.len;
        if hi < 0 {
            // L: split body, out; mark; body; progress?; jmp L
            let m = rx_marks; rx_marks++;
            o.push(Rx { R_SPLIT as! u8, (if lazy { k + 4 } else { 1 }) as! i32, (if lazy { 1 } else { k + 4 }) as! i32 });
            o.push(Rx { R_MARK as! u8, m as! i32, 0 });
            o.append(frag);
            o.push(Rx { R_PROG as! u8, m as! i32, 0 });
            o.push(Rx { R_JMP as! u8, -(k + 3) as! i32, 0 });
        } else {
            for i in hi - lo { let rest = (hi - lo - i) * (k + 1); o.push(Rx { R_SPLIT as! u8, (if lazy { rest } else { 1 }) as! i32, (if lazy { 1 } else { rest }) as! i32 }); o.append(frag); }
        }
        if greedy_only { o.push(Rx { R_DONE as! u8, 0, 0 }); o[a0 - 1].a = (o.len - a0 + 1) as! i32; }
    }
}
fn rx_class(kind: i64, neg: bool) -> i64 {     // d, w or s as a set
    let a = rranges.len;
    add_class(kind);
    rsets.push(RSet { a as! i32, (rranges.len - a) as! i32, neg });
    rsets.len - 1
}
fn add_class(kind: i64) {
    match kind {
        'd' => { rranges.push(RRange { '0', '9' }); },
        'w' => { rranges.push(RRange { '0', '9' }); rranges.push(RRange { 'A', 'Z' }); rranges.push(RRange { 'a', 'z' }); rranges.push(RRange { '_', '_' }); },
        _ => { rranges.push(RRange { 9, 13 }); rranges.push(RRange { 32, 32 }); rranges.push(RRange { 160, 160 }); rranges.push(RRange { 0x2000, 0x200A }); rranges.push(RRange { 0x2028, 0x2029 }); rranges.push(RRange { 0x3000, 0x3000 }); rranges.push(RRange { 0xFEFF, 0xFEFF }); },
    }
}
fn add_not_class(kind: i64) {
    match kind {
        'd' => { rranges.push(RRange { 0, '0' - 1 }); rranges.push(RRange { '9' + 1, 0x10FFFF }); },
        'w' => { rranges.push(RRange { 0, '0' - 1 }); rranges.push(RRange { '9' + 1, 'A' - 1 }); rranges.push(RRange { 'Z' + 1, '_' - 1 }); rranges.push(RRange { 96, 96 }); rranges.push(RRange { 'z' + 1, 0x10FFFF }); },
        _ => { rranges.push(RRange { 0, 8 }); rranges.push(RRange { 14, 31 }); rranges.push(RRange { 33, 159 }); rranges.push(RRange { 161, 0x1FFF }); rranges.push(RRange { 0x200B, 0x2027 }); rranges.push(RRange { 0x202A, 0x2FFF }); rranges.push(RRange { 0x3001, 0xFEFE }); rranges.push(RRange { 0xFF00, 0x10FFFF }); },
    }
}
fn rx_escape(t: u8[>..]&) -> i64 {             // the character after a backslash that stands for one
    let c, k = decode_utf8(t[rp..]);
    rp += max(1, k);
    match c {
        'n' => 10, 'r' => 13, 't' => 9, 'f' => 12, 'v' => 11, 'a' => 7, 'e' => 27,
        'x' => { let h = hex2(t, rp); if h >= 0 { rp += 2; h } else { 'x' } },
        'u' => { let a = hex2(t, rp); let b = hex2(t, rp + 2); if a >= 0 && b >= 0 { rp += 4; a << 8 | b } else { 'u' } },
        'c' => { if rp < t.len && ascii::is_alpha(t[rp]) { rp++; (t[rp - 1] as i64) & 31 } else { 'c' } },
        '0' => { var v = 0; var n = 0; while n < 2 && rp < t.len && t[rp] >= '0' && t[rp] <= '7' { v = v * 8 + (t[rp] - '0'); rp++; n++; } v },
        _ => c,
    }
}
recursive fn rx_atom(t: u8[>..]&, o: Rx[>..]&, d: i64) {
    let c, k = decode_utf8(t[rp..]);
    match c {
        '^' => { rp++; o.push(Rx { R_BOL as! u8, 0, 0 }); return; },
        '$' => { rp++; o.push(Rx { R_EOL as! u8, 0, 0 }); return; },
        '.' => { rp++; o.push(Rx { R_ANY as! u8, 0, 0 }); return; },
        '*', '+', '?' => { rx_bad = true; return; },
        '(' => {
            rp++;
            var look = 0; var cap = -1; var atomic = false;
            if rp < t.len && t[rp] == '?' {
                let r = t[rp + 1..min(t.len, rp + 4)];
                if starts_with(r, ":") { rp += 2; } else if starts_with(r, "=") { rp += 2; look = R_AHEAD; } else if starts_with(r, "!") { rp += 2; look = R_NAHEAD; }
                else if starts_with(r, "<=") { rp += 3; look = R_BEHIND; } else if starts_with(r, "<!") { rp += 3; look = R_NBEHIND; } else if starts_with(r, ">") { rp += 2; atomic = true; }
                else if starts_with(r, "#") { while rp < t.len && t[rp] != ')' { rp++; } rp++; return; }
                else if starts_with(r, "P<") || starts_with(r, "<") {
                    rp += if r[0] == 'P' { 3 } else { 2 };
                    let a = rp;
                    while rp < t.len && t[rp] != '>' { rp++; }
                    rx_caps++;
                    cap = rx_caps;
                    rnames.push(RName { at(t[a..min(rp, t.len)]), cap as! i32 });
                    rp++;
                } else {
                    // Inline options, for the rest of the group: (?i) or (?i:...)
                    rp++;
                    var on = true; let old = rx_fl;
                    while rp < t.len && t[rp] != ')' && t[rp] != ':' { let f = match t[rp] { 'i' => RF_I, 'm' => RF_M, 's' => RF_S, 'x' => RF_X, '-' => 0, _ => -1 }; if f < 0 { rx_bad = true; return; } if f == 0 { on = false; } else if on { rx_fl |= f; } else { rx_fl &= ~f; } rp++; }
                    if rp < t.len && t[rp] == ')' { rp++; return; }
                    rp++;
                    rx_alt(t, o, d + 1);
                    rx_fl = old;
                    if rp >= t.len || t[rp] != ')' { rx_bad = true; return; }
                    rp++;
                    return;
                }
            } else { rx_caps++; cap = rx_caps; }
            let at_ = o.len;
            if look != 0 { o.push(Rx { look as! u8, 0, 0 }); } else if atomic { o.push(Rx { R_ATOM as! u8, 0, 0 }); }
            if cap >= 0 { o.push(Rx { R_SAVE as! u8, (cap * 2) as! i32, 0 }); }
            rx_alt(t, o, d + 1);
            if cap >= 0 { o.push(Rx { R_SAVE as! u8, (cap * 2 + 1) as! i32, 0 }); }
            if look != 0 || atomic { o.push(Rx { R_DONE as! u8, 0, 0 }); o[at_].a = (o.len - at_) as! i32; }
            if rp >= t.len || t[rp] != ')' { rx_bad = true; return; }
            rp++;
            return;
        },
        '[' => {
            rp++;
            var neg = false;
            if rp < t.len && t[rp] == '^' { neg = true; rp++; }
            let a = rranges.len;
            var first = true;
            loop {
                if rp >= t.len { rx_bad = true; return; }
                if t[rp] == ']' && !first { rp++; break; }
                if t[rp] == ']' && first { rp++; break; }
                first = false;
                if t[rp] == '[' && rp + 1 < t.len && t[rp + 1] == ':' {
                    let e = find(t[rp..], ":]");
                    if e > 0 { let nm = t[rp + 2..rp + e]; if nm == "digit" { add_class('d'); } else if nm == "space" { add_class('s'); } else if nm == "alpha" { rranges.push(RRange { 'a', 'z' }); rranges.push(RRange { 'A', 'Z' }); } else if nm == "alnum" { rranges.push(RRange { 'a', 'z' }); rranges.push(RRange { 'A', 'Z' }); add_class('d'); } else if nm == "upper" { rranges.push(RRange { 'A', 'Z' }); } else if nm == "lower" { rranges.push(RRange { 'a', 'z' }); } else if nm == "punct" { rranges.push(RRange { 33, 47 }); rranges.push(RRange { 58, 64 }); rranges.push(RRange { 91, 96 }); rranges.push(RRange { 123, 126 }); } rp += e + 2; continue; }
                }
                var lo = 0; var single = true;
                if t[rp] == '\\' && rp + 1 < t.len {
                    rp++;
                    let q = t[rp];
                    if q == 'd' || q == 'w' || q == 's' { add_class(q); rp++; single = false; } else if q == 'D' || q == 'W' || q == 'S' { add_not_class(q as i64 + 32); rp++; single = false; }
                    else if q == 'b' { lo = 8; rp++; } else if q >= '1' && q <= '7' { var v = 0; var n = 0; while n < 3 && rp < t.len && t[rp] >= '0' && t[rp] <= '7' { v = v * 8 + (t[rp] - '0'); rp++; n++; } lo = v; } else { lo = rx_escape(t); }
                } else { let ch, z = decode_utf8(t[rp..]); lo = ch; rp += max(1, z); }
                if !single { continue; }
                var hi = lo;
                if rp + 1 < t.len && t[rp] == '-' && t[rp + 1] != ']' {
                    let save = rp;
                    rp++;
                    if t[rp] == '\\' && rp + 1 < t.len { if contains("dwsDWS", t[rp + 1]) { rp = save; } else { rp++; hi = rx_escape(t); } } else { let ch, z = decode_utf8(t[rp..]); hi = ch; rp += max(1, z); }
                    if hi < lo { rx_bad = true; return; }
                }
                rranges.push(RRange { lo as! i32, hi as! i32 });
            }
            rsets.push(RSet { a as! i32, (rranges.len - a) as! i32, neg });
            o.push(Rx { R_SET as! u8, (rsets.len - 1) as! i32, rx_fl as! i32 });
            return;
        },
        '\\' => {
            rp++;
            if rp >= t.len { rx_bad = true; return; }
            let q = t[rp];
            match q {
                'd', 'w', 's' => { rp++; o.push(Rx { R_SET as! u8, rx_class(q, false) as! i32, 0 }); return; },
                'D', 'W', 'S' => { rp++; o.push(Rx { R_SET as! u8, rx_class(q as i64 + 32, true) as! i32, 0 }); return; },
                'b' => { rp++; o.push(Rx { R_WORDB as! u8, 0, 0 }); return; }, 'B' => { rp++; o.push(Rx { R_NWORDB as! u8, 0, 0 }); return; },
                'A' => { rp++; o.push(Rx { R_BOL as! u8, 1, 0 }); return; }, 'z', 'Z' => { rp++; o.push(Rx { R_EOL as! u8, 1, 0 }); return; },
                _ => {},
            }
            if q >= '1' && q <= '9' {
                var v = 0; var i = rp;
                while i < t.len && ascii::is_digit(t[i]) && v < 1000 { v = v * 10 + (t[i] - '0'); i++; }
                if v <= rx_total { rp = i; o.push(Rx { R_BACK as! u8, v as! i32, rx_fl as! i32 }); return; }
                if q <= '7' { v = 0; var n = 0; while n < 3 && rp < t.len && t[rp] >= '0' && t[rp] <= '7' { v = v * 8 + (t[rp] - '0'); rp++; n++; } o.push(Rx { R_CHAR as! u8, v as! i32, rx_fl as! i32 }); return; }
            }
            if q == 'k' && rp + 1 < t.len && t[rp + 1] == '<' { let e = position(t[rp..], '>'); if e > 0 { let nm = at(t[rp + 2..rp + e]); rp += e + 1; for i in rnames.len { if rnames[rnames.len - 1 - i].name == nm { o.push(Rx { R_BACK as! u8, rnames[rnames.len - 1 - i].cap, rx_fl as! i32 }); return; } } } rx_bad = true; return; }
            let ch = rx_escape(t);
            o.push(Rx { R_CHAR as! u8, ch as! i32, rx_fl as! i32 });
            return;
        },
        _ => {},
    }
    rp += max(1, k);
    o.push(Rx { R_CHAR as! u8, c as! i32, rx_fl as! i32 });
}

// ---- matching ---------------------------------------------------------------------------------------------------

var caps: i32[>..];                            // byte offsets, -1 unset
var marks: i32[>..];
struct Bt { pc: i32, pos: i32, slot: i32, old: i32 }   // slot >= 0: undo a capture; slot <= -2: undo a mark
var bts: Bt[>..<];
var rx_steps = 0;
fn in_rset(s: i64, c: i64) -> bool { let q = rsets[s]; for i in q.n { let r = rranges[q.a + i]; if c >= r.lo && c <= r.hi { return true; } } false }
fn is_word(t: const u8[:], i: i64) -> bool { i >= 0 && i < t.len && (ascii::is_alnum(t[i]) || t[i] == '_') }
fn is_nl(c: u8) -> bool { c == '\n' || c == '\r' }
recursive fn rx_run(sid: i64, pc0: i64, pos0: i64, fl: i64) -> i64 {      // the end of the match, or -1
    let bottom = bts.len;
    var pc = pc0; var pos = pos0;
    let t = txt(sid);
    loop {
        rx_steps++;
        if rx_steps > 20000000 { bts.resize(bottom, Bt { 0, 0, 0, 0 }); return -1; }
        let i = rxs[pc];
        var ok = true;
        match i.op {
            R_CHAR => {
                if pos >= t.len { ok = false; }
                else if i.a < 128 && i.b & RF_I == 0 { if t[pos] == i.a { pos++; pc++; } else { ok = false; } }
                else { let c, k = decode_any(t, pos); if c == i.a || i.b & RF_I != 0 && lower_cp(c) == lower_cp(i.a) { pos += k; pc++; } else { ok = false; } }
            },
            R_ANY => { if pos >= t.len || fl & RF_S == 0 && is_nl(t[pos]) { ok = false; } else { let c, k = decode_any(t, pos); pos += k; pc++; } },
            R_SET => {
                if pos >= t.len { ok = false; }
                else { let c, k = decode_any(t, pos); let y = in_rset(i.a, c) || i.b & RF_I != 0 && (in_rset(i.a, lower_cp(c)) || in_rset(i.a, upper_cp(c))); if y != rsets[i.a].neg { pos += k; pc++; } else { ok = false; } }
            },
            R_SPLIT => { bts.push(Bt { (pc + i.b) as! i32, pos as! i32, -1, 0 }); pc += i.a; },
            R_JMP => { pc += i.a; },
            R_SAVE => { bts.push(Bt { 0, 0, i.a, caps[i.a] }); caps[i.a] = pos as! i32; pc++; },
            R_BOL => { if pos == 0 || i.a == 0 && fl & RF_M != 0 && is_nl(t[pos - 1]) { pc++; } else { ok = false; } },
            R_EOL => { if pos == t.len || i.a == 0 && fl & RF_M != 0 && is_nl(t[pos]) { pc++; } else { ok = false; } },
            R_WORDB, R_NWORDB => { if (is_word(t, pos - 1) != is_word(t, pos)) == (i.op == R_WORDB) { pc++; } else { ok = false; } },
            R_BACK => {
                if i.a * 2 + 1 < caps.len && caps[i.a * 2] >= 0 && caps[i.a * 2 + 1] >= 0 {
                    let a = caps[i.a * 2]; let b = caps[i.a * 2 + 1];
                    let n = b - a;
                    if pos + n <= t.len && (t[pos..pos + n] == t[a..b] || i.b & RF_I != 0 && same_fold(t[pos..pos + n], t[a..b])) { pos += n; pc++; } else { ok = false; }
                } else { pc++; }
            },
            R_AHEAD => { let e = rx_run(sid, pc + 1, pos, fl); if e >= 0 { pc += i.a; } else { ok = false; } },
            R_NAHEAD => { let m = bts.len; let e = rx_run(sid, pc + 1, pos, fl); if e >= 0 { rx_undo(m); ok = false; } else { pc += i.a; } },
            R_BEHIND, R_NBEHIND => {
                // Tries every start before this place.
                var hit = false;
                var q = pos;
                let m = bts.len;
                while q >= 0 { if q == t.len || t[q] & 0xC0 != 0x80 { let e = rx_run(sid, pc + 1, q, fl); if e == pos { hit = true; break; } rx_undo(m); } q--; }
                if hit == (i.op == R_BEHIND) { pc += i.a; } else { ok = false; }
            },
            R_ATOM => { let e = rx_run(sid, pc + 1, pos, fl); if e >= 0 { pos = e; pc += i.a; } else { ok = false; } },
            R_MARK => { bts.push(Bt { 0, 0, -(i.a) - 2, marks[i.a] }); marks[i.a] = pos as! i32; pc++; },
            R_PROG => { if marks[i.a] == pos { pc += 2; } else { pc++; } },
            R_DONE => {
                // Choices left inside are dropped, but what they would undo is kept.
                var w = bottom;
                for k in bottom..bts.len { if bts[k].slot != -1 { bts[w] = bts[k]; w++; } }
                bts.resize(w, Bt { 0, 0, 0, 0 });
                return pos;
            },
            _ => { ok = false; },
        }
        if ok { continue; }
        var found = false;
        while bts.len > bottom {
            let b = bts.pop();
            if b.slot >= 0 { caps[b.slot] = b.old; } else if b.slot <= -2 { marks[-b.slot - 2] = b.old; }
            else { pc = b.pc; pos = b.pos; found = true; break; }
        }
        if !found { return -1; }
    }
}
fn rx_undo(to: i64) { while bts.len > to { let b = bts.pop(); if b.slot >= 0 { caps[b.slot] = b.old; } else if b.slot <= -2 { marks[-b.slot - 2] = b.old; } } }
// Finds a match from byte `from` on; the captures are left in `caps`.
fn rx_find(re: i64, sid: i64, from: i64) -> bool {
    let q = res_[re];
    if !q.ok { return false; }
    let len = txt(sid).len;
    rx_steps = 0;
    var i = from;
    while i <= len {
        if i == len || txt(sid)[i] & 0xC0 != 0x80 {
            caps.clear(); caps.resize((q.ncap + 1) * 2, -1);
            marks.clear(); marks.resize(q.nmark, -1);
            bts.clear();
            if rx_run(sid, q.p, i, q.flags) >= 0 { return true; }
            if rx_steps > 20000000 { return false; }
        }
        i++;
    }
    false
}
fn u16_of(s: i64, b: i64) -> i64 { if is_ascii(s) { b } else { ulen(txt(s)[..b]) } }
fn byte_of(s: i64, u: i64) -> i64 { if is_ascii(s) { min(u, S[s].len) } else { uoff(txt(s), u) } }
fn cap_v(s: i64, k: i64) -> V { let a = caps[k * 2]; let b = caps[k * 2 + 1]; if a < 0 || b < 0 { un() } else { st(mk(txt(s)[a..b])) } }

// ---- the class ----------------------------------------------------------------------------------------------------

// a: compiled expression, b: source, c: flags, n: lastIndex
recursive fn regexp_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    match k {
        0 => {
            let v = aa(b, n, 0); let f = aa(b, n, 1);
            var src = a_empty as i64; var fl = 0;
            if v.t == OBJ && obs[v.i].kind == O_REGEXP { if f.t != UND { return err0(ER_TYPE, 1100); } src = obs[v.i].b; fl = obs[v.i].c; }
            else {
                if v.t != UND { src = to_s2(v); if thrown { return un(); } }
                if f.t != UND { let s = to_s2(f); if thrown { return un(); } for c in txt(s) { fl |= match c { 'g' => RF_G, 'i' => RF_I, 'm' => RF_M, 's' => RF_S, 'x' => RF_X, _ => 0 }; } }
            }
            src = atom(src);
            obs[o].b = src as! i32; obs[o].c = fl as! i32; obs[o].n = 0.0;
            obs[o].a = compile_re(src, fl) as! i32;
        },
        1 => { return boo(obs[o].c > 0 && obs[o].c & RF_S != 0); }, 2 => { return boo(obs[o].c > 0 && obs[o].c & RF_X != 0); }, 3 => { return boo(obs[o].c > 0 && obs[o].c & RF_G != 0); }, 4 => { return boo(obs[o].c > 0 && obs[o].c & RF_I != 0); }, 5 => { return boo(obs[o].c > 0 && obs[o].c & RF_M != 0); },
        6 => { return ival(obs[o].n as i64); }, 7 => { obs[o].n = ai(b, 0) as f64; }, 8 => { return st(max(0, obs[o].b)); },
        9 => {
            let s = as_str(R[b]);
            if !re_exec(o, s) { return nul(); }
            let r = new_arr();
            for i in caps.len / 2 { arr_push(r, cap_v(s, i)); }
            let q = res_[obs[o].a];
            for i in q.nname { let v = cap_v(s, rnames[q.name0 + i].cap); dset(r, rnames[q.name0 + i].name, if v.t == UND { st(a_empty) } else { v }); }
            pub_set(r, "index", num(u16_of(s, caps[0]) as f64)); pub_set(r, "input", st(s));
            return otag(r);
        },
        _ => { return boo(re_exec(o, as_str(R[b]))); },
    }
    un()
}
fn re_exec(o: i64, s: i64) -> bool {
    if obs[o].a < 0 { return false; }
    let g = obs[o].c & RF_G != 0;
    let from = if g { obs[o].n as i64 } else { 0 };
    if from < 0 || from > slen(s) { return false; }
    if !rx_find(obs[o].a, s, byte_of(s, from)) { return false; }
    if g { obs[o].n = u16_of(s, caps[1]) as f64; }
    true
}
recursive fn to_re(p: V) -> i64 {
    if p.t == OBJ && obs[p.i].kind == O_REGEXP { return p.i; }
    let s = to_s2(p);
    if thrown { return -1; }
    let b = R.len;
    R.push(st(s));
    let r = construct2(otag(class_of_type(t_regexp)), b, 1);
    R.resize(b);
    if r.t == OBJ { r.i } else { -1 }
}
recursive fn str_match(s: i64, p: V) -> V {
    let o = to_re(p);
    if o < 0 { return un(); }
    if obs[o].c & RF_G != 0 {
        let r = new_arr();
        let old = obs[o].n;
        obs[o].n = 0.0;
        var last = 0.0;
        while re_exec(o, s) { if obs[o].n == last { break; } arr_push(r, cap_v(s, 0)); last = obs[o].n; }
        obs[o].n = if old == 0.0 { 1.0 } else { 0.0 };
        return otag(r);
    }
    let old = obs[o].n;
    obs[o].n = 0.0;
    let ok = re_exec(o, s);
    obs[o].n = old;
    if !ok { return nul(); }
    let r = new_arr();
    for i in caps.len / 2 { arr_push(r, cap_v(s, i)); }
    pub_set(r, "index", ival(u16_of(s, caps[0]))); pub_set(r, "input", st(s));
    otag(r)
}
recursive fn str_search(s: i64, p: V) -> V {
    let o = to_re(p);
    if o < 0 { return un(); }
    let old = obs[o].n;
    obs[o].n = 0.0;
    let ok = re_exec(o, s);
    obs[o].n = old;
    ival(if ok { u16_of(s, caps[0]) } else { -1 })
}
fn expand_dollars(o: u8[>..<]&, rep: const u8[:], t: const u8[:]) {
    var i = 0;
    let nc = caps.len / 2 - 1;
    while i < rep.len {
        if rep[i] != '$' { o.push(rep[i]); i++; continue; }
        i++;
        if i >= rep.len { o.push('$'); break; }
        let c = rep[i];
        if c == '$' { o.push('$'); i++; } else if c == '&' { o.append(t[caps[0]..caps[1]]); i++; } else if c == '`' { o.append(t[..caps[0]]); i++; } else if c == '\'' { o.append(t[caps[1]..]); i++; }
        else if ascii::is_digit(c) {
            let d = (c - '0') as i64;
            i++;
            if d > nc { o.push('$'); o.push(c); continue; }
            var g = d; var second: u8 = 0;
            if i < rep.len && ascii::is_digit(rep[i]) { let e = d * 10 + (rep[i] - '0'); if e <= nc && e != 0 { g = e; second = rep[i]; i++; } }
            if g == 0 { o.push('$'); o.push(c); continue; }
            if caps[g * 2] >= 0 && caps[g * 2 + 1] >= 0 { o.append(t[caps[g * 2]..caps[g * 2 + 1]]); }
            if second != 0 && d == 0 { o.push(second); }
        } else { o.push('$'); o.push(c); i++; }
    }
}
recursive fn str_replace(s: i64, p: V, w: V) -> V {
    let is_f = w.t == OBJ && obs[w.i].kind == O_FUNC;
    let k0 = tb.len;
    if p.t == OBJ && obs[p.i].kind == O_REGEXP {
        let rep = if is_f { a_empty } else { to_s2(w) };
        if thrown { tb.resize(k0, 0); return un(); }
        var start = 0;
        if obs[p.i].a < 0 || !rx_find(obs[p.i].a, s, 0) { return st(s); }
        loop {
            let a = caps[0] as i64; let e = caps[1] as i64;
            tb.append(txt(s)[start..a]);
            if is_f {
                let b = R.len;
                for i in caps.len / 2 { let v = cap_v(s, i); R.push(if v.t == UND { st(a_empty) } else { v }); }
                R.push(ival(u16_of(s, a))); R.push(st(s));
                let r = call_v(w, nul(), b, R.len - b);
                R.resize(b);
                if thrown { tb.resize(k0, 0); return un(); }
                let q = to_s2(r);
                if thrown { tb.resize(k0, 0); return un(); }
                tb.append(txt(q));
            } else { expand_dollars(tb, txt(rep), txt(s)); }
            start = e;
            let len = txt(s).len;
            if a == e {
                if start >= len { break; }
                let c, k = decode_any(txt(s), start);
                tb.append(txt(s)[start..start + k]);
                start += k;
            }
            if obs[p.i].c & RF_G == 0 { break; }
            if !rx_find(obs[p.i].a, s, start) { break; }
        }
        tb.append(txt(s)[min(start, txt(s).len)..]);
        return tb_take(k0);
    }
    let q = to_s2(p);
    if thrown { tb.resize(k0, 0); return un(); }
    let i = find(txt(s), txt(q));
    if i < 0 { return st(s); }
    tb.append(txt(s)[..i]);
    if is_f {
        let b = R.len;
        R.push(st(q)); R.push(ival(u16_of(s, i))); R.push(st(s));
        let r = call_v(w, nul(), b, 3);
        R.resize(b);
        if thrown { tb.resize(k0, 0); return un(); }
        let z = to_s2(r);
        tb.append(txt(z));
    } else { let z = to_s2(w); if thrown { tb.resize(k0, 0); return un(); } tb.append(txt(z)); }
    tb.append(txt(s)[i + S[q].len..]);
    tb_take(k0)
}
recursive fn str_split(s: i64, d: V, l: V) -> V {
    let lim = if l.t == UND { 0xFFFFFFFF } else { to_i2(l) & 0xFFFFFFFF };
    let r = new_arr();
    if thrown || lim == 0 { return otag(r); }
    if d.t == OBJ && obs[d.i].kind == O_REGEXP {
        if S[obs[d.i].b].len > 0 {
            var start = 0;
            var n = 0;
            while obs[d.i].a >= 0 && rx_find(obs[d.i].a, s, start) {
                if caps[0] == caps[1] { break; }
                arr_push(r, st(mk(txt(s)[start..caps[0]])));
                n++;
                if n >= lim { break; }
                for i in 1..caps.len / 2 { let v = cap_v(s, i); if v.t != UND { arr_push(r, v); n++; if n >= lim { break; } } }
                start = caps[1];
            }
            if n < lim { arr_push(r, st(mk(txt(s)[start..]))); }
            return otag(r);
        }
    }
    let q = if d.t == OBJ && obs[d.i].kind == O_REGEXP { a_empty } else { to_s2(d) };
    if thrown { return un(); }
    if S[q].len == 0 {
        let n = slen(s);
        if n == 0 { arr_push(r, st(a_empty)); return otag(r); }
        for i in min(n, lim) { arr_push(r, st(ssub(s, i, i + 1))); }
        return otag(r);
    }
    var start = 0; var n = 0;
    let ql = S[q].len;
    while n < lim {
        let i = find(txt(s)[start..], txt(q));
        if i < 0 { arr_push(r, st(add_entry(S[s].off + start, S[s].len - start))); break; }
        arr_push(r, if i == 0 { st(a_empty) } else { st(add_entry(S[s].off + start, i)) });
        start += i + ql;
        n++;
    }
    otag(r)
}
