#!/usr/bin/env python3
"""Runs Gander against Ruffle's conformance tests.

  python3 tests/run_ruffle.py path/to/ruffle/tests/tests/swfs avm1 [filter] [-v]

Each test is a movie with the trace output Flash Player produced for it.
Known failures of Ruffle itself, and tests made of several movies, are left out.
GC=1 collects garbage on every frame.
"""
import sys, os, re, subprocess, tomllib, concurrent.futures, tempfile
here = os.path.dirname(os.path.abspath(__file__))
EXE = os.environ.get('GANDER', os.path.join(here, '..', 'src', 'gander-cli'))

def num(x):
    try: return float(x)
    except ValueError: return None

def same(a, b, ap):
    if a == b: return True
    if len(a) != len(b): return False
    if not ap: return False
    eps = max(ap.get('epsilon', 0), 1e-9); rel = max(ap.get('max_relative', 0), 1e-9)
    close = lambda x, y: x is not None and y is not None and (x == y or abs(x - y) <= max(eps, rel * max(abs(x), abs(y))) or (x != x and y != y))
    pats = [re.compile(p) for p in ap.get('number_patterns', [])]
    for x, y in zip(a, b):
        if x == y: continue
        if ap.get('bare_numbers') and close(num(x), num(y)): continue
        ok = False
        for p in pats:
            m, n = p.search(x), p.search(y)
            if m and n and all(close(num(u), num(v)) for u, v in zip(m.groups(), n.groups())): ok = True
        if not ok: return False
    return True

def load(p):
    s = open(p, encoding='utf8').read()
    # Inline tables over several lines are newer than tomllib.
    s = re.sub(r'#[^\n"]*$', '', s, flags=re.M)
    while True:
        n = re.sub(r'(=\s*\{[^{}]*?),?\s*\n\s*', r'\1 , ', s)
        n = re.sub(r'\{\s*,', '{', n); n = re.sub(r',\s*\}', '}', n); n = re.sub(r',\s*,', ',', n)
        if n == s: break
        s = n
    return tomllib.loads(s)

def run(d):
    try: t = load(os.path.join(d, 'test.toml'))
    except tomllib.TOMLDecodeError: return d, 'skip', '', ''
    swf = os.path.join(d, 'test.swf'); out = os.path.join(d, t.get('output_path', 'output.txt'))
    if t.get('ignore') or t.get('known_failure') or 'subtests' in t or not os.path.exists(swf) or not os.path.exists(out): return d, 'skip', '', ''
    n = t.get('num_ticks', t.get('num_frames', 1))
    with tempfile.TemporaryDirectory() as tmp:
        cmd = [EXE, swf, '--frames', str(n), '--save', tmp]
        if 'tick_rate' in t: cmd += ['--tick', str(t['tick_rate'])]
        cmd += ['--now', '981152406000', '--zone', '345']
        if os.environ.get('GC'): cmd += ['--gc', os.environ['GC']]
        inp = os.path.join(d, 'input.json')
        if os.path.exists(inp): cmd += ['--input', inp]
        try: r = subprocess.run(cmd, capture_output=True, timeout=30)
        except subprocess.TimeoutExpired: return d, 'timeout', '', ''
    got = r.stdout.decode('utf8', 'replace').replace('\r\n', '\n'); want = open(out, encoding='utf8', errors='replace').read().replace('\r\n', '\n')
    if r.returncode != 0: return d, 'crash', got + r.stderr.decode('utf8', 'replace')[-600:], want
    a, b = got.rstrip('\n').split('\n'), want.rstrip('\n').split('\n')
    return d, 'pass' if same(a, b, t.get('approximations')) else 'fail', got, want

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('-')]; verbose = '-v' in sys.argv
    root = os.path.join(args[0], args[1]); flt = args[2] if len(args) > 2 else ''
    dirs = sorted(p for p, _, f in os.walk(root) if 'test.toml' in f and re.search(flt, os.path.relpath(p, root)))
    res = {}
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as ex:
        for d, s, got, want in ex.map(run, dirs):
            res.setdefault(s, []).append(os.path.relpath(d, root))
            if verbose and s in ('fail', 'crash'):
                a, b = got.split('\n'), want.split('\n')
                print(f'--- {os.path.relpath(d, root)} [{s}]')
                k = 0
                for i in range(max(len(a), len(b))):
                    x = a[i] if i < len(a) else '<end>'; y = b[i] if i < len(b) else '<end>'
                    if x != y:
                        print(f'  line {i+1}: got  {x[:150]!r}\n         want {y[:150]!r}'); k += 1
                        if k >= int(os.environ.get('N', 3)): break
    for s in ('crash', 'timeout', 'fail'):
        if s in res: print(f'{s}: ' + ' '.join(res[s]))
    ran = sum(len(v) for k, v in res.items() if k != 'skip')
    print(f"{len(res.get('pass', []))} of {ran} passed, {len(res.get('skip', []))} skipped")
if __name__ == "__main__": main()
