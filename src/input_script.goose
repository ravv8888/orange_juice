// Scripted input for the headless player, in the format of Ruffle's tests:
// a JSON array of events, with a "Wait" for each frame.
import std;
import os;
import swf;
import strings;
import vm;
import edit;
import display;
import loader;

struct Ev { kind: u8[..20], key: u8[..16], text: i32, x: f64, y: f64, char_: bool, idx: i32 }
var evs: Ev[>..];
var ev_at = 0;
fn load_events(path: const u8[:]) {
    var b: u8[>..] = [];
    if !read_file(path, b) { return; }
    var i = 0; var name: u8[..16] = []; var nums = 0;
    while i < b.len {
        let c = b[i];
        if c == '"' {
            var s: u8[>..] = [];
            i++;
            while i < b.len && b[i] != '"' {
                if b[i] == '\\' {
                    i++;
                    if b[i] == 'u' { let n, ok = parse_int(b[i + 1..i + 5], 16); push_utf8(s, n); i += 5; continue; }
                    s.push(match b[i] { 'n' => '\n', 't' => '\t', 'r' => '\r', 'b' => 8, _ => b[i] });
                } else { s.push(b[i]); }
                i++;
            }
            i++;
            while i < b.len && blank(b[i]) { i++; }
            if i < b.len && b[i] == ':' { name.clear(); name.append(s[..min(s.len, 16)]); nums = 0; if s == "Char" { evs[evs.len - 1].char_ = true; } if s == "type" { evs.push(Ev { kind: "", key: "", text: 0, x: 0.0, y: 0.0, char_: false, idx: -1 }); } i++; continue; }
            if evs.len == 0 { continue; }
            let e .= evs[evs.len - 1];
            if name == "type" { e.kind.append(s[..min(s.len, 20)]); } else if name == "codepoint" || name == "text" { e.text = mk(s); } else if name == "key" || name == "code" || name == "Char" || name == "btn" { e.key.clear(); e.key.append(s[..min(s.len, 16)]); }
            continue;
        }
        if c == '-' || ascii::is_digit(c) {
            let v, n = parse_num(b[i..]);
            i += max(1, n);
            if evs.len > 0 { let e .= evs[evs.len - 1]; if name == "index" { e.idx = (v as i64) as! i32; } else if nums == 0 { e.x = v; } else { e.y = v; } nums++; }
            continue;
        }
        i++;
    }
    s_perm = S.len;                            // their texts are never collected
}
fn key_code(n: const u8[:]) -> i64 {
    var k = 0;
    var r = 0;
    each_split("Backspace Tab Enter LeftShift LeftControl LeftAlt CapsLock Escape Space PageUp PageDown End Home ArrowLeft ArrowUp ArrowRight ArrowDown Insert Delete", ' ') { if it == n { r = CODES[k]; } k++; };
    r
}
const CODES: i64[19] = [8, 9, 13, 16, 17, 18, 20, 27, 32, 33, 34, 35, 36, 37, 38, 39, 40, 45, 46];
fn char_code(c: u8) -> i64 {
    if ascii::is_alpha(c) { return low(c) as i64 - 32; }
    match c { ';' => 186, '=' => 187, ',' => 188, '-' => 189, '.' => 190, '/' => 191, '`' => 192, '[' => 219, '\\' => 220, ']' => 221, '\'' => 222, '"' => 222, _ => c }
}
fn play_events() {                             // up to the next Wait
    while ev_at < evs.len {
        let e = evs[ev_at];
        ev_at++;
        let k = e.kind[..];
        if k == "Wait" { return; }
        let fr = movies[main_movie].size;
        let x = e.x * 20.0 + fr.x0; let y = e.y * 20.0 + fr.y0;
        if k == "MouseMove" { mouse_to(x, y); }
        else if k == "MouseDown" { mouse_to(x, y); click_index = if e.idx >= 0 { e.idx as i64 } else { 0 }; if e.key == "Left" { mouse_down(); } else if as3_on { mouse_other2(if e.key == "Middle" { 1 } else { 0 }, true); } }
        else if k == "MouseUp" { mouse_to(x, y); if e.key == "Left" { mouse_up(); } else if as3_on { mouse_other2(if e.key == "Middle" { 1 } else { 0 }, false); } }
        else if k == "MouseWheel" { mouse_scroll(e.x as i64); }
        else if k == "KeyDown" || k == "KeyUp" {
            let code = if e.char_ { char_code(e.key[0]) } else { key_code(e.key) };
            let ch = if e.char_ { e.key[0] as i64 } else { match code { 8, 9, 13, 27, 32 => code, 46 => 127, _ => 0 } };
            if k == "KeyDown" { key_down(code, ch); } else { key_up(code, ch); }
        } else if k == "TextInput" { let t = txt(e.text); if t.len > 0 && (t[0] >= 32) && t[0] != 127 { text_typed(t); } }
        else if k == "SetClipboardText" { clip_text.clear(); clip_text.append(txt(e.text)); }
        else if k == "TextControl" { text_control(e.key); }
    }
}
