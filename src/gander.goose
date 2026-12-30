// Gander: plays Flash movies in a window, started from a terminal.
import std;
import os;
import gfx from "aardappel/goose_gfx@v5";
import loader;
import strings;
import player;

const USAGE = """
Gander plays Flash movies (SWF).

  gander movie.swf [options]

  --fullscreen      start filling the screen
  --scale n         window size as a multiple of the movie's
  --vars a=1&b=2    variables for the main movie, as a page would pass them
  --save dir        where shared objects are kept (default ~/.gander)
  --no-save         keep no shared objects
  --mute            no sound
  --zone minutes    time zone, minutes east of UTC
  -v                say what could not be loaded

Keys: F11 or Ctrl+F full screen, Escape leaves it, Ctrl+Q quits.
""";

fn main() {
    read_options("gander", USAGE);
    if opt_file.len == 0 { print(trim(USAGE)); exit(2); }
    var data: u8[>..] = [];
    if !read_file(opt_file, data) { write_stderr(str("gander: cannot read ", opt_file, "\n")); exit(1); }
    set_places(opt_file);
    let name = opt_file[after_slash(opt_file)..];
    if !start_movie(data, str("file:///", name)) { write_stderr(str("gander: not a SWF file: ", opt_file, "\n")); exit(1); }
    data.clear();
    if opt_vars.len > 0 { flash_vars(opt_vars); }
    guard gfx::open(str(name, " - Gander"), movie_w(), movie_h(), opt_flags) else {
        write_stderr(str("gander: no window: ", gfx::error(), "\n"));
        exit(1);
    }
    open_sound();
    play();
    gfx::close();
}
