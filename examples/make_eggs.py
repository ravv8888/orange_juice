#!/usr/bin/env python3
"""Writes eggs.swf, a small game to try the player with.

The script is ActionScript 2 in spirit, written as Python and turned into
AVM1 bytecode by the little compiler below; everything on screen is drawn by
the script, and the sounds are computed here.
"""
import ast, math, os, random, struct

# ---- a compiler from a corner of Python to AVM1 ----------------------------

class Compiler:
    BIN = {ast.Add: 0x47, ast.Sub: 0x0B, ast.Mult: 0x0C, ast.Div: 0x0D, ast.Mod: 0x3F}
    def __init__(self): self.loops = []
    def push(self, v):
        if v is None: b = b'\x02'
        elif isinstance(v, bool): b = b'\x05' + bytes([v])
        elif isinstance(v, int) and abs(v) < 2**31: b = b'\x07' + struct.pack('<i', v)
        elif isinstance(v, (int, float)): d = struct.pack('<d', v); b = b'\x06' + d[4:] + d[:4]
        else: b = b'\x00' + v.encode() + b'\0'
        return b'\x96' + struct.pack('<H', len(b)) + b
    def jump(self, op, n): return bytes([op, 2, 0]) + struct.pack('<h', n)
    def args(self, a): return b''.join(self.ex(x) for x in reversed(a)) + self.push(len(a))
    def ex(self, e):
        t = type(e)
        if t is ast.Constant: return self.push(e.value)
        if t is ast.Name: return b'\x96\x01\0\x03' if e.id == 'undefined' else self.push(e.id) + b'\x1c'
        if t is ast.Attribute: return self.ex(e.value) + self.push(e.attr) + b'\x4e'
        if t is ast.Subscript: return self.ex(e.value) + self.ex(e.slice) + b'\x4e'
        if t is ast.BinOp: return self.ex(e.left) + self.ex(e.right) + bytes([self.BIN[type(e.op)]])
        if t is ast.UnaryOp:
            if isinstance(e.op, ast.Not): return self.ex(e.operand) + b'\x12'
            return self.push(0) + self.ex(e.operand) + b'\x0b'
        if t is ast.Compare:
            a, b, o = self.ex(e.left), self.ex(e.comparators[0]), type(e.ops[0])
            return {ast.Lt: a + b + b'\x48', ast.Gt: a + b + b'\x67', ast.LtE: a + b + b'\x67\x12', ast.GtE: a + b + b'\x48\x12',
                    ast.Eq: a + b + b'\x49', ast.NotEq: a + b + b'\x49\x12'}[o]
        if t is ast.BoolOp:
            out = self.ex(e.values[0])
            for v in e.values[1:]:
                r = b'\x17' + self.ex(v)
                out += b'\x4c' + (b'\x12' if isinstance(e.op, ast.And) else b'') + self.jump(0x9d, len(r)) + r
            return out
        if t is ast.IfExp:
            a, b = self.ex(e.body), self.ex(e.orelse)
            return self.ex(e.test) + self.jump(0x9d, len(b) + 5) + b + self.jump(0x99, len(a)) + a
        if t is ast.List: return self.args(e.elts) + b'\x42'
        if t is ast.Dict: return b''.join(self.ex(k) + self.ex(v) for k, v in zip(e.keys, e.values)) + self.push(len(e.keys)) + b'\x43'
        if t is ast.Lambda: return self.func('', [a.arg for a in e.args.args], self.ex(e.body) + b'\x3e')
        if t is ast.Call:
            f = e.func
            if isinstance(f, ast.Name) and f.id == 'new':        # new(Class, args...)
                c = e.args[0]
                if isinstance(c, ast.Name): return self.args(e.args[1:]) + self.push(c.id) + b'\x40'
                return self.args(e.args[1:]) + self.ex(c.value) + self.push(c.attr) + b'\x53'
            if isinstance(f, ast.Name): return self.args(e.args) + self.push(f.id) + b'\x3d'
            return self.args(e.args) + self.ex(f.value) + self.push(f.attr) + b'\x52'
        raise SyntaxError(ast.dump(e))
    def func(self, name, params, body):
        h = name.encode() + b'\0' + struct.pack('<H', len(params)) + b''.join(p.encode() + b'\0' for p in params) + struct.pack('<H', len(body))
        return b'\x9b' + struct.pack('<H', len(h)) + h + body
    def store(self, t, v, var=False):
        if isinstance(t, ast.Name): return self.push(t.id) + v + (b'\x3c' if var else b'\x1d')
        return self.ex(t.value) + (self.push(t.attr) if isinstance(t, ast.Attribute) else self.ex(t.slice)) + v + b'\x4f'
    def st(self, s):
        t = type(s)
        if t is ast.Expr: return self.ex(s.value) + b'\x17'
        if t is ast.AnnAssign: return self.store(s.target, self.ex(s.value), True)      # x: var = ...
        if t is ast.Assign: return self.store(s.targets[0], self.ex(s.value))
        if t is ast.AugAssign: return self.store(s.target, self.ex(ast.BinOp(s.target, s.op, s.value)))
        if t is ast.Return: return (self.ex(s.value) if s.value else b'\x96\x01\0\x03') + b'\x3e'
        if t is ast.Pass: return b''
        if t is ast.FunctionDef: return self.func(s.name, [a.arg for a in s.args.args], self.body(s.body))
        if t is ast.If:
            a, b = self.body(s.body), self.body(s.orelse)
            if b: a += self.jump(0x99, len(b))
            return self.ex(s.test) + b'\x12' + self.jump(0x9d, len(a)) + a + b
        if t is ast.While:
            c, b = self.ex(s.test) + b'\x12', self.body(s.body)
            return c + self.jump(0x9d, len(b) + 5) + b + self.jump(0x99, -(len(c) + 5 + len(b) + 5))
        raise SyntaxError(ast.dump(s))
    def body(self, b): return b''.join(self.st(s) for s in b)

def compile_script(src): return Compiler().body(ast.parse(src).body) + b'\0'

# ---- the game ------------------------------------------------------------------------

GAME = r'''
Stage.scaleMode = "showAll"
W = 480
H = 360
save = SharedObject.getLocal("eggs")
if save.data.best == undefined:
    save.data.best = 0

def oval(mc, x, y, rx, ry):
    k: var = 8
    i: var = 0
    mc.moveTo(x + rx, y)
    while i < k:
        a: var = (i + 1) * 2 * Math.PI / k
        m: var = a - Math.PI / k
        c: var = 1 / Math.cos(Math.PI / k)
        mc.curveTo(x + Math.cos(m) * rx * c, y + Math.sin(m) * ry * c, x + Math.cos(a) * rx, y + Math.sin(a) * ry)
        i += 1

def box(mc, x, y, w, h):
    mc.moveTo(x, y)
    mc.lineTo(x + w, y)
    mc.lineTo(x + w, y + h)
    mc.lineTo(x, y + h)
    mc.lineTo(x, y)

def grad(mc, kind, colors, alphas, x, y, w, h, r):
    mc.beginGradientFill(kind, colors, alphas, [0, 255], {"matrixType": "box", "x": x, "y": y, "w": w, "h": h, "r": r})

def label(name, depth, x, y, w, size, color, align):
    _root.createTextField(name, depth, x, y, w, size * 1.6)
    t: var = _root[name]
    f: var = new(TextFormat, "_sans", size, color, True)
    f.align = align
    t.setNewTextFormat(f)
    t.selectable = False
    return t

sky = _root.createEmptyMovieClip("sky", 1)
grad(sky, "linear", [0x3A7BD5, 0xBFE9FF], [100, 100], 0, 0, W, H, Math.PI / 2)
box(sky, 0, 0, W, H)
sky.endFill()
grad(sky, "radial", [0xFFFBE0, 0xFFE27A], [100, 0], 350, 10, 130, 130, 0)
oval(sky, 415, 75, 65, 65)
sky.endFill()
sky.beginFill(0x5FB357)
sky.moveTo(0, 300)
sky.curveTo(120, 265, 240, 298)
sky.curveTo(370, 325, 480, 285)
sky.lineTo(480, 360)
sky.lineTo(0, 360)
sky.endFill()

def goose(mc):
    mc.lineStyle(1.5, 0x555555, 100)
    grad(mc, "radial", [0xFFFFFF, 0xD5DBE3], [100, 100], -45, -30, 80, 60, 0)
    oval(mc, 0, 0, 34, 20)
    mc.endFill()
    mc.beginFill(0xFFFFFF)
    mc.moveTo(20, -8)
    mc.curveTo(38, -20, 30, -44)
    mc.lineTo(42, -44)
    mc.curveTo(52, -16, 30, 6)
    mc.endFill()
    oval_fill(mc, 38, -48, 11, 9, 0xFFFFFF)
    mc.beginFill(0xF39A1E)
    mc.moveTo(47, -52)
    mc.lineTo(64, -46)
    mc.lineTo(47, -43)
    mc.endFill()
    mc.lineStyle()
    oval_fill(mc, 41, -51, 2, 2, 0x222222)

def oval_fill(mc, x, y, rx, ry, c):
    mc.beginFill(c)
    oval(mc, x, y, rx, ry)
    mc.endFill()

bird = _root.createEmptyMovieClip("bird", 20)
goose(bird)
bird._y = 80
bird.dir = 1

def basket_shape(mc):
    mc.lineStyle(2, 0x6B4218, 100)
    grad(mc, "linear", [0xD9A35B, 0x9A6428], [100, 100], -38, 0, 76, 30, Math.PI / 2)
    mc.moveTo(-38, 0)
    mc.lineTo(38, 0)
    mc.curveTo(34, 32, 0, 32)
    mc.curveTo(-34, 32, -38, 0)
    mc.endFill()
    i: var = -28
    while i < 30:
        mc.moveTo(i, 2)
        mc.lineTo(i * 0.75, 28)
        i += 14

basket = _root.createEmptyMovieClip("basket", 30)
basket_shape(basket)
basket._x = 240
basket._y = 305
basket.filters = [new(flash.filters.DropShadowFilter, 4, 60, 0, 0.35, 5, 5, 1, 2)]

points = label("points", 100, 10, 6, 220, 20, 0xFFFFFF, "left")
record = label("record", 101, 250, 6, 220, 20, 0xFFFFFF, "right")
notice = label("notice", 102, 40, 140, 400, 30, 0xFFFFFF, "center")
points.filters = [new(flash.filters.GlowFilter, 0x1A3F66, 0.9, 4, 4, 3)]
record.filters = points.filters
notice.filters = points.filters

again = _root.createEmptyMovieClip("again", 103)
again.beginFill(0x2E6DB4)
again.lineStyle(2, 0xFFFFFF, 100)
box(again, -70, -16, 140, 32)
again.endFill()
again._x = 240
again._y = 215
again.createTextField("t", 1, -70, -13, 140, 28)
af = new(TextFormat, "_sans", 16, 0xFFFFFF, True)
af.align = "center"
again.t.setNewTextFormat(af)
again.t.selectable = False
again.t.text = "Play again"
again.onRollOver = lambda: tint(0xFFD54A)
again.onRollOut = lambda: untint()

def tint(c):
    k: var = new(Color, again)
    k.setTransform({"ra": 70, "ga": 70, "ba": 70, "rb": 60, "gb": 60, "bb": 20})

def untint():
    k: var = new(Color, again)
    k.setTransform({"ra": 100, "ga": 100, "ba": 100, "rb": 0, "gb": 0, "bb": 0})

catch_sound = new(Sound, basket)
catch_sound.attachSound("catch")
splat_sound = new(Sound, bird)
splat_sound.attachSound("splat")

def show():
    points.text = "Eggs " + score + "   Lives " + lives
    record.text = "Best " + save.data.best

def start():
    score = 0
    lives = 3
    wait = 20
    playing = True
    notice.text = ""
    again._visible = False
    show()

def egg_step():
    self: var = this
    if not playing:
        return
    self.vy += 0.25
    self._y += self.vy
    self._rotation += self.spin
    if self._y > 300 and self._y < 330 and Math.abs(self._x - basket._x) < 38:
        score += 1
        catch_sound.start()
        show()
        self.removeMovieClip()
        return
    if self._y > 335:
        lives -= 1
        splat_sound.start()
        splat(self._x)
        if lives <= 0:
            over()
        show()
        self.removeMovieClip()

def splat(x):
    s: var = _root.createEmptyMovieClip("s" + serial, 1000 + serial % 100)
    serial += 1
    s._x = x
    s._y = 338
    oval_fill(s, 0, 0, 20, 5, 0xFFFFFF)
    oval_fill(s, 2, -1, 8, 3, 0xFFC62B)
    s.onEnterFrame = fade

def fade():
    this._alpha -= 3
    if this._alpha <= 0:
        this.removeMovieClip()

def over():
    playing = False
    if score > save.data.best:
        save.data.best = score
        save.flush()
        notice.text = "New record: " + score + "!"
    else:
        notice.text = "Game over"
    untint()
    again._visible = True

def lay():
    e: var = _root.createEmptyMovieClip("e" + serial, 500 + serial % 100)
    serial += 1
    grad(e, "radial", [0xFFFFFF, 0xE8CFA0], [100, 100], -14, -16, 26, 30, 0)
    e.lineStyle(1, 0xA08A60, 100)
    oval(e, 0, 0, 8, 11)
    e.endFill()
    e._x = bird._x - 24 * bird.dir
    e._y = bird._y + 18
    e.vy = 0.5 + score * 0.04
    e.spin = Math.random() * 8 - 4
    e.onEnterFrame = egg_step

def step():
    bird._x += bird.dir * (3 + score * 0.08)
    bird._y = 80 + Math.sin(getTimer() / 300) * 8
    if bird._x > 440 or Math.random() < 0.01 and bird._x > 200:
        bird.dir = -1
    if bird._x < 40:
        bird.dir = 1
    bird._xscale = bird.dir * 100
    if Key.isDown(Key.LEFT):
        basket._x -= 11
        by_mouse = False
    if Key.isDown(Key.RIGHT):
        basket._x += 11
        by_mouse = False
    if by_mouse:
        basket._x += (_root._xmouse - basket._x) * 0.4
    basket._x = Math.max(40, Math.min(440, basket._x))
    if playing:
        wait -= 1
        if wait <= 0:
            lay()
            wait = Math.max(14, 45 - score)

serial = 0
by_mouse = True
watcher = {}
watcher.onMouseMove = lambda: mouse_moved()
Mouse.addListener(watcher)

def mouse_moved():
    by_mouse = True

again.onRelease = start
bird._x = 100
start()
_root.onEnterFrame = step
trace("Eggs: mouse or arrow keys")
'''

# ---- the file -----------------------------------------------------------------------------

RATE = 22050
def tone(seconds, f):
    return b''.join(struct.pack('<h', int(max(-1, min(1, f(i / RATE))) * 32000)) for i in range(int(seconds * RATE)))
rnd = random.Random(1)
SOUNDS = {
    'catch': tone(0.16, lambda t: 0.5 * math.sin(2 * math.pi * (660 + 2600 * t) * t) * math.exp(-t * 14)),
    'splat': tone(0.25, lambda t: (0.6 * rnd.uniform(-1, 1) + 0.4 * math.sin(2 * math.pi * 90 * t)) * math.exp(-t * 18)),
}

def tag(code, body): return struct.pack('<HI', code << 6 | 63, len(body)) + body
def rect(w, h):
    s = '01111' + ''.join(f'{v:015b}' for v in (0, w * 20, 0, h * 20))
    s += '0' * (-len(s) % 8)
    return bytes(int(s[i:i + 8], 2) for i in range(0, len(s), 8))

out = tag(69, b'\0\0\0\0') + tag(9, b'\x3a\x7b\xd5')
for n, (name, pcm) in enumerate(SOUNDS.items(), 1):
    out += tag(14, struct.pack('<HBI', n, 3 << 4 | 2 << 2 | 2, len(pcm) // 2) + pcm)
out += tag(56, struct.pack('<H', len(SOUNDS)) + b''.join(struct.pack('<H', n) + s.encode() + b'\0' for n, s in enumerate(SOUNDS, 1)))
out += tag(12, compile_script(GAME)) + tag(1, b'') + tag(0, b'')
body = rect(480, 360) + struct.pack('<HH', 30 << 8, 1) + out
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'eggs.swf')
open(path, 'wb').write(b'FWS\x08' + struct.pack('<I', len(body) + 8) + body)
print(path, len(body) + 8, 'bytes')
