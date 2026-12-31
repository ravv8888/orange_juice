<img width="256" height="256" alt="icon" src="https://github.com/user-attachments/assets/47f791fb-8e3c-446f-a17c-a04cd26ea58d" />



# Orange Juice and Gander

A Flash movie (SWF) player written in the [Goose](https://github.com/aardappel/goose) language,
modelled on [Ruffle](https://github.com/ruffle-rs/ruffle). It plays movies in ActionScript 1, 2 and 3.
About 21 thousand lines of Goose; the only C is four small headers (`bits.h`, `open_link.h`, `file_dialog.h`, `shell.h`), and the
`flash.*` classes for AS3 are Ruffle's ActionScript library, built into the program as bytecode.

## Orange Juice: the window

    bin/orange-juice

Drop an SWF file on the window, or click to choose one. While it loads, a glass fills up with
juice. A file dropped during a game replaces it with the new movie. The background is white or
black, following the system theme; `--theme light` and `--theme dark` force one of them. The text
in the window is in Polish or English, depending on the system language.

You can also name a movie right away: `bin/orange-juice movie.swf`. It takes the same options as below.
An icon for a desktop shortcut: `src/icon.png`.

## Gander: from the terminal

    bin/gander examples/pond.swf          # an ActionScript 3 game (source: examples/Pond.as)
    bin/gander examples/eggs.swf          # an ActionScript 1 game
    bin/gander movie.swf --scale 2
The ready-made programs in `bin` are for Linux x86-64 with glibc 2.38 or newer.

| Option | Meaning |
|---|---|
| `--fullscreen` | start in full screen |
| `--scale n` | window size relative to the movie |
| `--vars a=1&b=2` | variables for the movie, like FlashVars from a web page |
| `--save directory`, `--no-save` | where to keep SharedObjects (`~/.gander` by default), or not to keep them at all |
| `--mute` | no sound |
| `--zone minutes` | time zone, in minutes east of UTC |
| `-v` | print warnings and, for AS3 errors, the place in the script too |

AS3 games can open and save files through an ordinary file dialog (`FileReference`,
`FileReferenceList`). On Linux this needs `zenity`, `kdialog` or a desktop portal (xdg-desktop-portal). The movie
only gets the files you pick yourself.

Keys: F11 or Ctrl+F – full screen, Esc – leave it, Ctrl+Q – quit.

`gander-cli` runs without a window: it prints `trace()` output and saves frames as PNG:

    bin/gander-cli movie.swf --frames 100 --png frame.png

When a movie asks for a file, it answers with whatever was given in `--file path` (which can be repeated); without that it cancels.

## Building

You need the Goose compiler (tested with revision `939062a`), a C compiler and, for the
windowed version, also CMake and, on Linux, the development packages for X11, ALSA and D-Bus (`libdbus-1-dev`; without it
the system theme is only read from the settings at startup).
Goose downloads the `goose_gfx` package by itself.

    cd src
    goose build gander_cli.goose
    goose build gander.goose
    goose build orange_juice.goose

`src/library.abc.z` (the AS3 classes) comes ready-made. To rebuild it, run `sh tools/build_library.sh PATH/ruffle`;
this requires Java.

## What works

- SWF uncompressed, zlib and LZMA; shapes, morphing, gradients, bitmaps (JPEG, PNG, GIF,
  lossless), masks, filters, blend modes, text and text fields, buttons
- ActionScript 1 and 2 (AVM1): classes, exceptions, timers, mouse, keyboard, BitmapData,
  SharedObject, XML, loading files from disk
- ActionScript 3 (AVM2): the language (classes, interfaces, namespaces, exceptions, Vector,
  Dictionary, Proxy, E4X, RegExp, JSON), the display list and event order modelled on Flash,
  Graphics, BitmapData, text fields, filters, buttons, mouse, keyboard and focus, timers,
  PixelBender shaders (`ShaderFilter`, `ShaderJob`, `blendShader`),
  Loader and URLLoader from disk, `FileReference` (choosing, reading and saving files), application domains, ByteArray with AMF, Sound, SharedObject,
  API versions according to the SWF file's version, garbage collection
- sound: MP3, ADPCM, PCM; embedded video: Sorenson H.263 and VP6 (with transparency too)

## What is missing

In ActionScript 3 the `flash.*` class library is complete in name, because it comes from Ruffle, but
some of the classes have nothing behind them. A movie that uses them gets an error, `null` or silence:

- **Stage3D / Context3D** (Starling and Away3D games)
- `flash.text.engine` (TLF), style sheets in HTML text
- sockets, uploading and downloading in `FileReference` (`upload`, `download`), `NetStream` (FLV video), Workers, `LocalConnection`
- sound generated on the fly (`sampleData`), saving to JPEG, LZMA compression in `ByteArray`
- convolution filters larger than 20 cells, shader fills (`beginShaderFill`), rotating objects in 3D
- an AS1/AS2 movie loaded into an AS3 movie plays only its timeline, without scripts

In both worlds:

- networking: nothing is downloaded over HTTP. Files that a game looks for on its own site
  (`http://site/data/a.swf`) are looked for next to the movie: in `site/data/a.swf` and `data/a.swf`.
  Letter case in file names does not matter. A missing file is reported as `file not found`
- Nellymoser and Speex audio, Screen Video, H.264
- in AS1/AS2: StyleSheet, FLV streams; LocalConnection, NetConnection, FileReference
  and ExternalInterface are stubs

SharedObjects from AS3 are kept in `.3.sol` files in a format of their own; Flash cannot read them.

A script that runs for longer than 15 s or uses too much memory is stopped,
along with the rest of the movie's scripts.

## Tests

The tests come from the Ruffle repository (which has to be cloned separately). The scripts look for
`src/gander-cli`; set the `GANDER` variable to point them at another program.

    python3 tests/run_ruffle.py    PATH/ruffle/tests/tests/swfs avm1
    python3 tests/compare_images.py PATH/ruffle/tests/tests/swfs visual

| Suite | Matching `trace` output | Skipped |
|---|---|---|
| avm1 (AS1/AS2) | 442 of 807 | 65 |
| avm2 (AS3) | 900 of 1286 | 120 |
| from_avmplus (the AS3 language) | 1462 of 1513 | 61 |
| from_shumway | 181 of 193 | 36 |
| mixed_avm (AS2 and AS3 together) | 3 of 11 | 2 |
| visual | 145 of 153 | 5 |
| timeline | 17 of 17 | 4 |
| text | 7 of 12 | 0 |
| fonts | 4 of 7 | 4 |
| swf | 3 of 4 | 5 |

Pictures in which fewer than 1% of the pixels differ noticeably:

| Suite | AS1/AS2 movies | AS3 movies |
|---|---|---|
| visual | 103 of 152 | 57 of 91 |
| avm1 | 54 of 68 | – |
| avm2 | – | 72 of 129 (many use Stage3D) |

## Licences

See `LICENSE.md` and `THIRD_PARTY.md`.
