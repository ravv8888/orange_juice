// Orange Juice: the player as a window that takes files dropped on it.
import std;
import os;
import math;
import gfx from "aardappel/goose_gfx@v5";
import loader;
import strings;
import swf;
import edit;
import player;
import juice;

const USAGE = """
Orange Juice plays Flash movies (SWF). Drop one on its window, or click to choose.

  orange-juice [movie.swf] [options]

  --fullscreen      start filling the screen
  --scale n         window size as a multiple of the movie's
  --vars a=1&b=2    variables for the main movie, as a page would pass them
  --save dir        where shared objects are kept (default ~/.gander)
  --no-save         keep no shared objects
  --mute            no sound
  --zone minutes    time zone, minutes east of UTC
  --theme name      light or dark, instead of the system's
  -v                say what could not be loaded

Keys: F11 or Ctrl+F full screen, Escape leaves it, Ctrl+Q quits.
Another movie dropped on the window replaces the one playing.
""";

const FILL_TIME = 1.7;                         // seconds the glass takes at the least

var pl = false;                                // speak Polish
fn say(p: const u8[:], e: const u8[:]) -> const u8[:] { if pl { p } else { e } }
var night_now = false;
fn look_theme() { night_now = if opt_theme == 1 { false } else if opt_theme == 2 { true } else { dark() }; bars = if night_now { 0xFF000000 } else { 0xFFFFFFFF }; }

// Waits for a file, with the last trouble in place of the hint. False: the user is done.
var trouble: u8[>..] = [];
var shown = 0;
fn wait_file() -> bool {
    var asking = false;
    var paths: u8[>..] = [];
    var drained = 1.0;
    while gfx::frame() {
        look_theme();
        if take_drop() { opt_file.clear(); opt_file.append(drop_path); return true; }
        for e in gfx::events() {
            if e.kind == 4 && e.down && e.button == gfx::MOUSE_LEFT || e.kind == 1 && e.down && !e.repeat && wants_open(e) {
                if !asking { asking = true; dialog_open(0, 0, "", str(say("Filmy Flash", "Flash movies"), "\t*.swf *.SWF\n")); }
            }
            if e.kind == 1 && e.down && wants_quit(e) { return false; }
        }
        if asking {
            if paths.len == 0 { paths.resize(65536, 0); }
            let n = dialog_poll(paths);
            if n >= 0 {
                asking = false;
                var k = 0;
                while k < n && paths[k] != '\n' { k++; }
                if k > 0 { opt_file.clear(); opt_file.append(paths[..k]); return true; }
            }
        }
        gfx::set_cursor(gfx::CURSOR_POINTER);
        draw_glass(0.0, 0.0,
            if hover() { say("Upuść, aby zagrać", "Drop it to play") } else { say("Przeciągnij i upuść plik SWF", "Drag and drop an SWF file") },
            if trouble.len > 0 { trouble[..] } else { say("albo kliknij, aby go wybrać", "or click to choose one") }, night_now);
        shown++;
        if shown == opt_frames { return false; }
    }
    false
}
// Loads opt_file while the glass fills. False: it was no movie, or the window is closed.
var closed = false;
fn pour_file() -> bool {
    trouble.clear();
    let name = opt_file[after_slash(opt_file)..];
    var data: u8[>..] = [];
    if !read_file(opt_file, data) { trouble.append(str(say("Nie mogę odczytać: ", "Cannot read: "), name)); return false; }
    if !boot(data) { trouble.append(str(say("To nie jest plik SWF: ", "Not an SWF file: "), name)); return false; }
    data.clear();
    let title = str(say("Nalewam sok: ", "Pouring: "), name);
    var ready = false;
    var full = 0.0; var pour = 0.0; var rest = 0.0;
    while gfx::frame() {
        look_theme();
        for e in gfx::events() { if e.kind == 1 && e.down && wants_quit(e) { closed = true; return false; } }
        gfx::set_cursor(gfx::CURSOR_DEFAULT);
        if !ready { ready = boot_step(clock() + 0.010); }
        let part = if ready { 1.0 } else { boot_part() * 0.95 };
        let dt = min(gfx::delta_time(), 0.05);
        // The glass shows no more than is loaded, and gets there smoothly.
        full = min(part, full + dt / FILL_TIME);
        pour = if full < 0.97 { min(1.0, pour + dt * 3.0) } else { max(0.0, pour - dt * 5.0) };
        if full >= 1.0 { rest += dt; }
        draw_glass(full * full * (3.0 - 2.0 * full), pour, title, str(floor(full * 100.0) as i64, "%"), night_now);
        shown++;
        if shown == opt_frames { closed = true; return false; }
        if ready && rest > 0.45 { return true; }
    }
    closed = true;
    false
}

fn main() {
    read_options("orange-juice", USAGE);
    let flags = opt_flags & ~(gfx::WINDOW_FULLSCREEN as i64);
    guard gfx::open("Orange Juice", 480, 600, flags) else {
        write_stderr(str("orange-juice: no window: ", gfx::error(), "\n"));
        exit(1);
    }
    pl = polish();
    set_icon();
    drops();
    init_keys();
    if device_font < 0 { device_font = load_ttf(DEVICE_FONT); }
    loop {
        if opt_file.len == 0 && !wait_file() { break; }
        if pour_file() {
            set_places(opt_file);
            let name = opt_file[after_slash(opt_file)..];
            boot_end(str("file:///", name));
            if opt_vars.len > 0 { flash_vars(opt_vars); }
            gfx::set_title(str(name, " - Orange Juice"));
            window_size(movie_w(), movie_h());
            if fullscreen_on { gfx::set_fullscreen(true); }
            open_sound();
            drops_on = true;
            play();
            break;
        }
        if closed { break; }
        opt_file.clear();
    }
    if opt_shot.len > 0 && !drops_on { gfx::screenshot(opt_shot); }
    gfx::close();
    if drop_path.len > 0 && drops_on {         // another movie: a fresh start is the clean way
        let a = args();
        var next: u8[>..] = [];
        next.append(a[0]); next.push('\n'); next.append(opt_args); next.append(drop_path); next.push('\n');
        again(next);
    }
}

const ICON = embed_file("icon.rgba");          // 64 by 64
fn set_icon() {
    var px: u32[>..] = [];
    for i in ICON.len / 4 { px.push(ICON[i * 4] as u32 | (ICON[i * 4 + 1] as u32) << 8 | (ICON[i * 4 + 2] as u32) << 16 | (ICON[i * 4 + 3] as u32) << 24); }
    window_icon(px, 64, 64);
}
