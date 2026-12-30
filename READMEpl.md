# Orange Juice i Gander

Odtwarzacz filmów Flash (SWF) napisany w języku [Goose](https://github.com/aardappel/goose),
wzorowany na [Ruffle](https://github.com/ruffle-rs/ruffle). Odtwarza filmy w ActionScript 1, 2 i 3.
Około 21 tys. wierszy Goose; w C są tylko cztery małe nagłówki (`bits.h`, `open_link.h`, `file_dialog.h`, `shell.h`), a klasy
`flash.*` dla AS3 to biblioteka Ruffle w ActionScript, wbudowana w program jako bajtkod.

## Orange Juice: okno

    bin/orange-juice

Upuść plik SWF na okno albo kliknij, aby go wybrać. Podczas wczytywania szklanka napełnia się
sokiem. Plik upuszczony w trakcie gry zastępuje ją nowym filmem. Tło jest białe albo czarne,
zależnie od motywu systemu; `--theme light` i `--theme dark` wymuszają jeden z nich. Napisy
w oknie są po polsku lub po angielsku, zależnie od języka systemu.

Można też od razu podać film: `bin/orange-juice film.swf`. Działają te same opcje co niżej.
Ikona do skrótu na pulpicie: `src/icon.png`.

## Gander: z terminala

    bin/gander examples/pond.swf          # gra w ActionScript 3 (źródło: examples/Pond.as)
    bin/gander examples/eggs.swf          # gra w ActionScript 1
    bin/gander film.swf --scale 2

Gotowe programy w `bin` są dla Linuksa x86-64 z glibc 2.38 lub nowszym.

| Opcja | Znaczenie |
|---|---|
| `--fullscreen` | start na pełnym ekranie |
| `--scale n` | rozmiar okna względem filmu |
| `--vars a=1&b=2` | zmienne dla filmu, jak FlashVars ze strony |
| `--save katalog`, `--no-save` | gdzie trzymać SharedObject (domyślnie `~/.gander`) lub wcale |
| `--mute` | bez dźwięku |
| `--zone minuty` | strefa czasowa, minuty na wschód od UTC |
| `-v` | wypisuj ostrzeżenia, a przy błędach AS3 także miejsce w skrypcie |

Gry w AS3 mogą otwierać i zapisywać pliki w zwykłym oknie wyboru (`FileReference`,
`FileReferenceList`). Na Linuksie potrzebny jest do tego `zenity`, `kdialog` albo portal pulpitu (xdg-desktop-portal). Film dostaje
tylko pliki, które sam wskażesz.

Klawisze: F11 lub Ctrl+F – pełny ekran, Esc – wyjście z niego, Ctrl+Q – koniec.

`gander-cli` działa bez okna: wypisuje `trace()` i zapisuje klatki do PNG:

    bin/gander-cli film.swf --frames 100 --png klatka.png

Na pytanie o plik odpowiada tym, co podano w `--file ścieżka` (można powtórzyć), bez tego anuluje.

## Budowanie

Potrzebny jest kompilator Goose (sprawdzone z wersją `939062a`), kompilator C, a dla
wersji okienkowej także CMake oraz, na Linuksie, pakiety deweloperskie X11, ALSA i D-Bus (`libdbus-1-dev`; bez niego
motyw systemu jest tylko odczytywany z ustawień przy starcie).
Pakiet `goose_gfx` Goose pobiera sam.

    cd src
    goose build gander_cli.goose
    goose build gander.goose
    goose build orange_juice.goose

`src/library.abc.z` (klasy AS3) jest gotowy. Odtwarza go `sh tools/build_library.sh ŚCIEŻKA/ruffle`;
potrzebna jest do tego Java.

## Co działa

- SWF bez kompresji, zlib i LZMA; kształty, morphing, gradienty, bitmapy (JPEG, PNG, GIF,
  bezstratne), maski, filtry, tryby mieszania, tekst i pola tekstowe, przyciski
- ActionScript 1 i 2 (AVM1): klasy, wyjątki, timery, mysz, klawiatura, BitmapData,
  SharedObject, XML, ładowanie plików z dysku
- ActionScript 3 (AVM2): język (klasy, interfejsy, przestrzenie nazw, wyjątki, Vector,
  Dictionary, Proxy, E4X, RegExp, JSON), lista wyświetlania i kolejność zdarzeń na wzór Flasha,
  Graphics, BitmapData, pola tekstowe, filtry, przyciski, mysz, klawiatura i fokus, timery,
  shadery PixelBender (`ShaderFilter`, `ShaderJob`, `blendShader`),
  Loader i URLLoader z dysku, `FileReference` (wybór, odczyt i zapis plików), domeny aplikacji, ByteArray z AMF, Sound, SharedObject,
  wersje API według wersji pliku SWF, odśmiecanie pamięci
- dźwięk: MP3, ADPCM, PCM; wideo osadzone: Sorenson H.263 i VP6 (też z przezroczystością)

## Czego nie ma

W ActionScript 3 biblioteka klas `flash.*` jest kompletna z nazwy, bo pochodzi z Ruffle, ale za
częścią klas nic nie stoi. Film, który ich używa, dostanie błąd, `null` albo ciszę:

- **Stage3D / Context3D** (gry na Starling, Away3D)
- `flash.text.engine` (TLF), arkusze stylów w tekście HTML
- gniazda, wysyłanie i pobieranie w `FileReference` (`upload`, `download`), `NetStream` (wideo FLV), Workery, `LocalConnection`
- dźwięk wytwarzany w locie (`sampleData`), zapis do JPEG, kompresja LZMA w `ByteArray`
- filtr splotu większy niż 20 pól, wypełnianie shaderem (`beginShaderFill`), obracanie obiektów w 3D
- film AS1/AS2 wczytany do filmu AS3 odtwarza samą oś czasu, bez skryptów

W obu światach:

- sieci: nic nie jest pobierane przez HTTP. Plików, których gra szuka na swojej stronie
  (`http://strona/dane/a.swf`), Gander szuka obok filmu: w `strona/dane/a.swf` i `dane/a.swf`.
  Wielkość liter w nazwach nie ma znaczenia. O brakującym pliku mówi `file not found`
- dźwięku Nellymoser i Speex, Screen Video, H.264
- w AS1/AS2: StyleSheet, strumienie FLV; LocalConnection, NetConnection, FileReference
  i ExternalInterface to atrapy

SharedObject z AS3 trafia do plików `.3.sol` we własnym układzie; Flash ich nie odczyta.

Skrypt, który działa dłużej niż 15 s albo zużywa za dużo pamięci, jest zatrzymywany
wraz z resztą skryptów filmu.

## Testy

Testy pochodzą z repozytorium Ruffle (trzeba je sklonować osobno). Skrypty szukają
`src/gander-cli`; inny program wskazuje zmienna `GANDER`.

    python3 tests/run_ruffle.py    ŚCIEŻKA/ruffle/tests/tests/swfs avm1
    python3 tests/compare_images.py ŚCIEŻKA/ruffle/tests/tests/swfs visual

| Zestaw | Zgodny tekst `trace` | Pominięte |
|---|---|---|
| avm1 (AS1/AS2) | 442 z 807 | 65 |
| avm2 (AS3) | 900 z 1286 | 120 |
| from_avmplus (język AS3) | 1462 z 1513 | 61 |
| from_shumway | 181 z 193 | 36 |
| mixed_avm (AS2 i AS3 razem) | 3 z 11 | 2 |
| visual | 145 z 153 | 5 |
| timeline | 17 z 17 | 4 |
| text | 7 z 12 | 0 |
| fonts | 4 z 7 | 4 |
| swf | 3 z 4 | 5 |

Obrazy, w których mniej niż 1% pikseli wyraźnie się różni:

| Zestaw | Filmy AS1/AS2 | Filmy AS3 |
|---|---|---|
| visual | 103 z 152 | 57 z 91 |
| avm1 | 54 z 68 | – |
| avm2 | – | 72 z 129 (wiele używa Stage3D) |

## Licencje

Patrz `LICENSE.md` i `THIRD_PARTY.md`.
