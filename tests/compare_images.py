#!/usr/bin/env python3
"""Compares Gander's pictures with those Ruffle's tests expect.

  python3 tests/compare_images.py path/to/ruffle/tests/tests/swfs visual [filter]

Prints, for each test that has a picture, the mean
difference per channel and the share of pixels that are clearly off.
AS=1 keeps to ActionScript 1 and 2, AS=3 to ActionScript 3.
Needs Pillow and numpy.
"""
import sys, os, re, subprocess, tempfile, zlib, lzma
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from run_ruffle import load, EXE

def as3(swf):
    d = open(swf, 'rb').read()
    try:
        if d[:3] == b'CWS': d = d[:8] + zlib.decompressobj().decompress(d[8:])
        elif d[:3] == b'ZWS': d = d[:8] + lzma.decompress(d[12:17] + b'\xff' * 8 + d[17:], lzma.FORMAT_ALONE)
    except Exception: return True
    p = 8 + (5 + 4 * (d[8] >> 3) + 7) // 8 + 4
    return len(d) > p + 2 and d[p + 1] == 0x11 and bool(d[p + 2] & 8)

def main():
    root = os.path.join(sys.argv[1], sys.argv[2]); flt = sys.argv[3] if len(sys.argv) > 3 else ''
    keep = os.environ.get('KEEP')
    rows = []
    for d, _, files in sorted(os.walk(root)):
        name = os.path.relpath(d, root)
        if 'test.toml' not in files or 'test.swf' not in files or not re.search(flt, name): continue
        try: t = load(os.path.join(d, 'test.toml'))
        except Exception: continue
        shots = t.get('image_comparisons')
        if not shots or t.get('ignore'): continue
        if os.environ.get('AS') == ('1' if as3(os.path.join(d, 'test.swf')) else '3'): continue
        for key, c in shots.items():
            want = os.path.join(d, key + '.expected.png')
            if not os.path.exists(want): continue
            n = t.get('num_ticks', t.get('num_frames', 1)); at = n
            tr = c.get('trigger')
            if isinstance(tr, int): at = tr
            elif tr not in (None, 'last_frame'): continue
            w = Image.open(want).convert('RGBA')
            with tempfile.TemporaryDirectory() as tmp:
                out = os.path.join(tmp, 'o.png')
                cmd = [EXE, os.path.join(d, 'test.swf'), '--frames', str(at), '--png', out]
                if 'input.json' in files: cmd += ['--input', os.path.join(d, 'input.json')]
                if 'tick_rate' in t: cmd += ['--tick', str(t['tick_rate'])]
                try: subprocess.run(cmd, capture_output=True, timeout=60)
                except subprocess.TimeoutExpired: pass
                if not os.path.exists(out): rows.append((999, 100, name, key)); continue
                g = Image.open(out).convert('RGBA')
                if keep: os.makedirs(keep, exist_ok=True); g.save(os.path.join(keep, name.replace('/', '_') + '.' + key + '.png'))
            if g.size != w.size: rows.append((998, 100, name, f'{key} size {g.size} want {w.size}')); continue
            x = np.asarray(g).astype(int); y = np.asarray(w).astype(int)
            df = np.abs(x - y)
            rows.append((df.mean(), (df.max(axis=2) > 48).mean() * 100, name, key))
    rows.sort()
    for r in rows: print(f'{r[0]:8.3f} {r[1]:6.2f}%  {r[2]} [{r[3]}]')
    good = sum(1 for r in rows if r[1] < 1); print(f'{good} of {len(rows)} pictures with under 1% of pixels clearly off')

if __name__ == '__main__': main()
