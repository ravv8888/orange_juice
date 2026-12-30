// Pond: a small game in ActionScript 3, to try Gander with.
// Move the raft with the mouse or the arrow keys and keep the duckling out of
// the water; every lily pad it touches is a point. A click starts a new round.
//
// Compiled with asc.jar from Ruffle's tools; tools/build_library.sh makes
// playerglobal.abc:
//   java -jar asc.jar -import playerglobal.abc -swf Pond,480,360,40 Pond.as
package {
    import flash.display.*;
    import flash.events.*;
    import flash.filters.DropShadowFilter;
    import flash.geom.Matrix;
    import flash.net.SharedObject;
    import flash.text.*;
    import flash.ui.Keyboard;
    import flash.utils.Dictionary;
    import flash.utils.getTimer;

    public class Pond extends Sprite {
        private const W:Number = 480;
        private const H:Number = 360;
        private var water:Shape = new Shape();
        private var pads:Vector.<Pad> = new Vector.<Pad>();
        private var layer:Sprite = new Sprite();
        private var raft:Sprite = new Sprite();
        private var duck:Sprite = new Sprite();
        private var info:TextField = new TextField();
        private var title:TextField = new TextField();
        private var keys:Dictionary = new Dictionary();
        private var rings:Array = [];
        private var vx:Number = 0, vy:Number = 0;
        private var points:int = 0, best:int = 0, level:int = 0, lives:int = 0;
        private var playing:Boolean = false;
        private var store:SharedObject;

        public function Pond() {
            stage.scaleMode = StageScaleMode.SHOW_ALL;
            store = SharedObject.getLocal("pond");
            if (store.data.best is int) best = store.data.best;
            var m:Matrix = new Matrix();
            m.createGradientBox(W, H, Math.PI / 2);
            graphics.beginGradientFill(GradientType.LINEAR, [0x9FD8EC, 0x2B7C9E, 0x0F4460], [1, 1, 1], [0, 110, 255], m);
            graphics.drawRect(0, 0, W, H);
            graphics.endFill();
            addChild(water);
            addChild(layer);
            raft.graphics.lineStyle(2, 0x5A3A1C);
            raft.graphics.beginFill(0xB98246);
            raft.graphics.drawRoundRect(-42, 0, 84, 12, 8, 8);
            raft.graphics.endFill();
            for (var i:int = -28; i <= 28; i += 14) { raft.graphics.moveTo(i, 1); raft.graphics.lineTo(i, 11); }
            raft.filters = [new DropShadowFilter(4, 90, 0, 0.35, 6, 6)];
            raft.x = W / 2; raft.y = H - 40;
            addChild(raft);
            drawDuck(duck.graphics);
            addChild(duck);
            label(info, 13, 0xFFFFFF, 8, 6, W - 16);
            label(title, 24, 0xFFFFFF, 0, 170, W);
            title.defaultTextFormat = new TextFormat("_sans", 24, 0xFFFFFF, true, null, null, null, null, TextFormatAlign.CENTER);
            stage.addEventListener(MouseEvent.MOUSE_MOVE, function (e:MouseEvent):void { raft.x = clamp(e.stageX); });
            stage.addEventListener(MouseEvent.CLICK, function (e:MouseEvent):void { if (!playing) start(); });
            stage.addEventListener(KeyboardEvent.KEY_DOWN, function (e:KeyboardEvent):void { keys[e.keyCode] = true; if (!playing && e.keyCode == Keyboard.SPACE) start(); });
            stage.addEventListener(KeyboardEvent.KEY_UP, function (e:KeyboardEvent):void { delete keys[e.keyCode]; });
            addEventListener(Event.ENTER_FRAME, step);
            fill();
            launch();
            title.text = "Pond\nclick to start";
        }

        private function drawDuck(g:Graphics):void {
            g.beginFill(0xF7D23E); g.drawEllipse(-11, -6, 20, 14); g.endFill();
            g.beginFill(0xF7D23E); g.drawCircle(7, -8, 6); g.endFill();
            g.beginFill(0xE8872B); g.moveTo(12, -10); g.lineTo(18, -7); g.lineTo(12, -5); g.endFill();
            g.beginFill(0x222222); g.drawCircle(9, -9, 1.3); g.endFill();
        }

        private function label(t:TextField, size:int, color:uint, x:Number, y:Number, w:Number):void {
            t.defaultTextFormat = new TextFormat("_sans", size, color, true);
            t.selectable = false; t.mouseEnabled = false; t.multiline = true;
            t.x = x; t.y = y; t.width = w; t.height = size * 4;
            addChild(t);
        }

        private function clamp(x:Number):Number { return Math.max(44, Math.min(W - 44, x)); }

        private function start():void {
            points = 0; level = 0; lives = 3; playing = true;
            title.text = "";
            fill();
            launch();
        }

        private function launch():void {
            duck.x = raft.x; duck.y = raft.y - 12;
            vx = (Math.random() < 0.5 ? -1 : 1) * (2 + Math.random());
            vy = -4.5 - level * 0.4;
        }

        private function fill():void {
            for each (var old:Pad in pads) layer.removeChild(old);
            pads.length = 0;
            for (var r:int = 0; r < 4; r++)
                for (var c:int = 0; c < 9; c++) {
                    var p:Pad = new Pad([0x3E9B4F, 0x5CB85C, 0x84C65A, 0xD9709E][r]);
                    p.x = 40 + c * 50; p.y = 48 + r * 28;
                    layer.addChild(p);
                    pads.push(p);
                }
        }

        private function step(e:Event):void {
            if (keys[Keyboard.LEFT]) raft.x = clamp(raft.x - 9);
            if (keys[Keyboard.RIGHT]) raft.x = clamp(raft.x + 9);
            if (!playing) raft.x += (clamp(duck.x) - raft.x) * 0.3;     // the raft plays by itself
            duck.x += vx; duck.y += vy;
            duck.rotation += (Math.atan2(vy, Math.abs(vx)) * 20 - duck.rotation) * 0.2;
            duck.scaleX = vx < 0 ? -1 : 1;
            if (duck.x < 12 || duck.x > W - 12) { vx = -vx; duck.x += vx * 2; }
            if (duck.y < 12) { vy = Math.abs(vy); }
            if (vy > 0 && duck.y > raft.y - 10 && duck.y < raft.y + 8 && Math.abs(duck.x - raft.x) < 50) {
                vy = -Math.abs(vy); vx = (duck.x - raft.x) / 9;
                rings.push({x: duck.x, y: raft.y, r: 2});
            }
            for (var i:int = pads.length - 1; i >= 0; i--)
                if (pads[i].hitTestPoint(duck.x, duck.y, true)) {
                    rings.push({x: pads[i].x, y: pads[i].y, r: 4});
                    layer.removeChild(pads[i]);
                    pads.splice(i, 1);
                    vy = -vy;
                    if (playing) points++;
                    break;
                }
            if (pads.length == 0) { level++; fill(); launch(); }
            if (duck.y > H + 20) {
                if (playing && --lives <= 0) finish();
                launch();
            }
            ripple();
            info.text = "Pads: " + points + "    Ducklings: " + lives + "    Best: " + best;
        }

        private function finish():void {
            playing = false;
            if (points > best) { best = points; store.data.best = best; store.flush(); }
            title.text = points + " lily pads\nclick to play again";
        }

        private function ripple():void {
            var g:Graphics = water.graphics, t:Number = getTimer() / 600;
            g.clear();
            g.lineStyle(1.5, 0xFFFFFF, 0.18);
            for (var y:int = 170; y < H; y += 22) {
                g.moveTo(0, y);
                for (var x:int = 0; x < W; x += 60) g.curveTo(x + 30, y + 7 * Math.sin(t + y + x / 60), x + 60, y);
            }
            rings = rings.filter(function (o:Object, i:int, a:Array):Boolean { return o.r < 30; });
            for each (var o:Object in rings) {
                o.r += 1.5;
                g.lineStyle(2, 0xFFFFFF, 1 - o.r / 31);
                g.drawEllipse(o.x - o.r, o.y - o.r / 2, o.r * 2, o.r);
            }
        }
    }
}

import flash.display.Shape;

class Pad extends Shape {
    public function Pad(color:uint) {
        graphics.lineStyle(1.5, 0x1D4D2A);
        graphics.beginFill(color);
        graphics.moveTo(0, 0);
        for (var a:Number = 0.35; a <= 6; a += 0.18) graphics.lineTo(Math.cos(a) * 21, Math.sin(a) * 11);
        graphics.lineTo(0, 0);
        graphics.endFill();
    }
}
