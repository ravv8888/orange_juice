// File dialogs for FileReference and FileReferenceList. The library class (see
// tools/as3) asks with dialog(); the window shows a real one, the headless
// player answers by itself.
import std;
import os;
import strings;
import vm;
import avm2;
import nat_core;
import bytes2;
import stage2;
import disp2;
import media2;

enum NatDialog { FileReference_dialog }
var nat_dialog: NatDialog[>..];

extern fn file_time(path: const u8[:]) -> f64 = "gander_file_time";

var dlg_auto = false;                          // nobody is there to choose: dlg_files is the answer
var dlg_files: u8[>..] = [];                   // paths, one a line
var dlg_state = 0;                             // 0 none, 1 asked for, 2 on the screen
var dlg_o = -1;                                // the FileReference that asked
var dlg_save = false; var dlg_many = false;
var dlg_name: u8[>..<] = [];                   // what a file to save is called
var dlg_filters: u8[>..<] = [];                // a line each: description, tab, patterns with spaces between

// "*.png;*.JPG" as patterns for systems that tell capitals apart.
fn add_patterns(s: const u8[:]) {
    var n = 0; var a = 0;
    while a < s.len {
        var b = a;
        while b < s.len && s[b] != ';' { b++; }
        let p = trim(s[a..b]);
        a = b + 1;
        if p.len == 0 { continue; }
        if n > 0 { dlg_filters.push(' '); }
        n++;
        if p == "*.*" { dlg_filters.push('*'); continue; }
        var any = false;
        for c in p { any = any || c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z'; dlg_filters.push(if c >= 'A' && c <= 'Z' { c + 32 } else if c <= ' ' { '?' } else { c }); }
        if any { dlg_filters.push(' '); for c in p { dlg_filters.push(if c >= 'a' && c <= 'z' { c - 32 } else if c <= ' ' { '?' } else { c }); } }
    }
}
fn ask_dialog(o: i64, save: bool, many: bool, filters: i64, name: i64) -> bool {
    if dlg_state != 0 { return false; }        // one at a time
    dlg_state = 1; dlg_o = o; dlg_save = save; dlg_many = many;
    dlg_filters.clear();
    each_split(txt(filters), '\n') {
        let t = position(it, '\t');
        if t >= 0 {
            for c in it[..t] { dlg_filters.push(if c < 32 || c == '|' { ' ' } else { c }); }
            dlg_filters.push('\t'); add_patterns(it[t + 1..]); dlg_filters.push('\n');
        }
    };
    dlg_name.clear();
    for c in txt(name) { dlg_name.push(if c < 32 || c == '/' || c == '\\' || c == ':' { '_' } else { c }); }
    if dlg_auto { push_req(5, o, a_empty, -1); }
    true
}
fn date_of(ms: f64) -> V { if ms < 0.0 { return nul(); } let o = new_ob(t_date); obs[o].n = ms; otag(o) }
fn file_name(p: const u8[:]) -> i64 { var a = p.len; while a > 0 && p[a - 1] != '/' && p[a - 1] != '\\' { a--; } a }
// Tells a FileReference which file it stands for.
fn describe(o: i64, name: const u8[:], size: i64, created: f64, modified: f64) {
    var dot = name.len;
    for i in name.len { if name[i] == '.' { dot = i; } }
    set_slot_named(o, "_name", sval(name));
    set_slot_named(o, "_type", if dot < name.len { sval(name[dot..]) } else { nul() });
    set_slot_named(o, "_size", num(size as f64));
    set_slot_named(o, "_created", date_of(created)); set_slot_named(o, "_modified", date_of(modified));
    set_slot_named(o, "_loaded", boo(false)); set_slot_named(o, "_chosen", boo(true));
}
fn take_file(o: i64, path: const u8[:]) -> bool {
    var data: u8[>..] = [];
    if !read_file(path, data) { write_stderr("gander: cannot read "); write_stderr(path); write_stderr("\n"); return false; }
    set_slot_named(o, "_bytes", otag(new_bytes(data)));
    let t = file_time(path);
    describe(o, path[file_name(path)..], data.len, t, t);
    true
}
recursive fn saved(o: i64, path: const u8[:]) {
    let b = slot_named(o, "_bytes");
    var n = 0;
    if b.t == OBJ {
        n = bas[obs[b.i].a].len;
        if !dlg_auto && !write_file(path, ba_slice(obs[b.i].a)) {
            write_stderr("gander: cannot write "); write_stderr(path); write_stderr("\n");
            fire_io_error(o, "Error #2038: File I/O Error.", 2038);
            return;
        }
    }
    let t = file_time(path);
    describe(o, path[file_name(path)..], n, t, t);
    fire(o, "select", false, false);
    fire(o, "open", false, false);
    fire_progress(o, n, n);
    fire(o, "complete", false, false);
}
// The dialog is gone: the chosen paths, one a line, or nothing.
recursive fn dialog_done(paths: const u8[:]) {
    let o = dlg_o;
    if dlg_state == 0 || o < 0 { return; }
    dlg_state = 0; dlg_o = -1;
    let keep = R.len;
    R.push(otag(o));
    let first = trim(before_line(paths));
    if first.len == 0 { fire(o, "cancel", false, false); }
    else if dlg_save { saved(o, first); }
    else if !dlg_many { if take_file(o, first) { fire(o, "select", false, false); } else { fire(o, "cancel", false, false); } }
    else {
        let list = otag(new_arr());
        R.push(list);
        var a = 0; var n = 0;
        while a < paths.len {
            var b = a;
            while b < paths.len && paths[b] != '\n' { b++; }
            let p = paths[a..b];
            a = b + 1;
            if p.len == 0 { continue; }
            let f = make1(lib_type("flash.net", "FileReference"), 0);
            if thrown || f.t != OBJ { break; }
            arr_push(list.i, f);
            if take_file(f.i, p) { n++; }
        }
        set_slot_named(o, "_files", list);
        fire(o, if n > 0 { "select" } else { "cancel" }, false, false);
    }
    R.resize(keep);
}
fn before_line(s: const u8[:]) -> const u8[:] { let n = position(s, '\n'); if n < 0 { s } else { s[..n] } }
// The headless player answers with --file, or as Ruffle's own tests expect.
recursive fn dialog_auto() {
    if dlg_state != 1 { return; }
    if dlg_save { let s = str(dlg_name); dialog_done(if s == "debug-success.txt" || dlg_files.len > 0 { s[..] } else { "" }); return; }
    if dlg_files.len > 0 { dialog_done(dlg_files); return; }
    if !starts_with(dlg_filters, "debug-select-success\t") { dialog_done(""); return; }
    let o = dlg_o;
    dlg_state = 0; dlg_o = -1;
    let keep = R.len;
    R.push(otag(o));
    var f = otag(o);
    if dlg_many {
        let list = otag(new_arr());
        R.push(list);
        f = make1(lib_type("flash.net", "FileReference"), 0);
        if thrown || f.t != OBJ { return; }
        arr_push(list.i, f);
        set_slot_named(o, "_files", list);
    }
    set_slot_named(f.i, "_bytes", otag(new_bytes("Hello, World!")));
    describe(f.i, "test.txt", 13, 972003723000.0, 972446706000.0);
    fire(o, "select", false, false);
    R.resize(keep);
}
recursive fn native_dialog(k: i64, this: V, b: i64) -> V {
    match nat_dialog[k] {
        FileReference_dialog => {
            let ok = ask_dialog(this.i, to_b2(R[b]), to_b2(R[b + 1]), R[b + 2].i, R[b + 3].i);
            return boo(ok);
        },
    }
}
recursive fn dialog_answer(paths: const u8[:]) { script_start = clock() * 1000.0; dialog_done(paths); report_error(); run_requests2(); }   // from the window
