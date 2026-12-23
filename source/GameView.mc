import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Draws the game.
class GameView extends Sheet {

    // On a screen of 454 pixels: the rim, the depth of a ring, the space between two places, the round middle.
    private const RIM = 225;
    private const RING = 60;
    private const GAP = 4;
    private const HUB = 45;

    private var _game as Game;
    private var _shapes as Array<Array<Array<Graphics.Point2D> > > = [] as Array<Array<Array<Graphics.Point2D> > >; // by spoke and ring
    private var _digits as Array<Graphics.FontType> = [] as Array<Graphics.FontType>; // small to very large

    function initialize(game as Game) {
        Sheet.initialize();
        _game = game;
    }

    function layOut(width as Number) as Void {
        Sheet.layOut(width);
        _digits = [WatchUi.loadResource(Rez.Fonts.DigitsS) as Graphics.FontType, WatchUi.loadResource(Rez.Fonts.DigitsM) as Graphics.FontType,
            WatchUi.loadResource(Rez.Fonts.DigitsL) as Graphics.FontType, WatchUi.loadResource(Rez.Fonts.DigitsXL) as Graphics.FontType] as Array<Graphics.FontType>;
        _shapes = [] as Array<Array<Array<Graphics.Point2D> > >;
        for (var s = 0; s < Dial.SPOKES; s++) {
            var spoke = [] as Array<Array<Graphics.Point2D> >;
            for (var r = 0; r < Dial.RINGS; r++) {
                spoke.add(shape(s, r));
            }
            _shapes.add(spoke);
        }
    }

    function onHide() as Void {
        _game.keepGames();
        _game.stopTimer();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var started = System.getTimer();
        clean(dc);
        switch (_game.mode) {
            case MODE_MENU:
                drawMenu(dc);
                break;
            case MODE_PAUSE:
                drawPause(dc);
                break;
            case MODE_OVER:
                drawOver(dc);
                break;
            case MODE_HELP:
                drawHelp(dc);
                break;
            default:
                if (_game.note == NOTE_RULES) {
                    drawRules(dc);
                } else if (_game.note == NOTE_GOAL) {
                    drawGoal(dc);
                } else {
                    drawDial(dc);
                    _game.slow = System.getTimer() - started > 90;
                }
        }
    }

    // ---- shapes -----------------------------------------------------------------------------------------------------

    // Half the angle of a place, as seen from the middle, at this distance and this far from the border.
    private function reach(r as Float, off as Float) as Float {
        return (Math.PI / Dial.SPOKES - Math.asin(off / r)).toFloat();
    }

    private function point(spoke as Number, r as Float, angle as Float) as Graphics.Point2D {
        var a = spoke * 2 * Math.PI / Dial.SPOKES + angle;
        return [Math.round(middle + r * Math.sin(a)).toNumber(), Math.round(middle - r * Math.cos(a)).toNumber()] as Graphics.Point2D;
    }

    // One place on the dial: a piece of a ring with round corners.
    private function shape(spoke as Number, ring as Number) as Array<Graphics.Point2D> {
        var off = GAP * scale / 2;
        var c = 10 * scale;
        var outer = (RIM - RING * ring) * scale;
        var inner = outer - (RING - GAP) * scale;
        var points = [] as Array<Graphics.Point2D>;
        var a = reach(outer, off + c);
        var n = 5 - ring; // the rim needs the most points to look round
        for (var i = -n; i <= n; i++) {
            points.add(point(spoke, outer, a * i / n));
        }
        points.add(point(spoke, outer - 0.3 * c, reach(outer, off + 0.3 * c)));
        points.add(point(spoke, outer - c, reach(outer - c, off)));
        points.add(point(spoke, inner + c, reach(inner + c, off)));
        points.add(point(spoke, inner + 0.3 * c, reach(inner, off + 0.3 * c)));
        a = reach(inner, off + c);
        n = 3 - ring;
        for (var i = n; i >= -n; i--) {
            points.add(point(spoke, inner, a * i / n));
        }
        points.add(point(spoke, inner + 0.3 * c, -reach(inner, off + 0.3 * c)));
        points.add(point(spoke, inner + c, -reach(inner + c, off)));
        points.add(point(spoke, outer - c, -reach(outer - c, off)));
        points.add(point(spoke, outer - 0.3 * c, -reach(outer, off + 0.3 * c)));
        return points;
    }

    private function center(spoke as Number, ring as Number) as Array<Number> {
        var at = point(spoke, (RIM - RING * ring - (RING - GAP) / 2) * scale, 0.0);
        return [at[0].toNumber(), at[1].toNumber()] as Array<Number>;
    }

    private function outline(dc as Graphics.Dc, spoke as Number, ring as Number, color as Number, width as Number) as Void {
        var points = _shapes[spoke][ring];
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        for (var i = 0; i < points.size(); i++) {
            var to = points[(i + 1) % points.size()];
            dc.drawLine(points[i][0], points[i][1], to[0], to[1]);
        }
        dc.setPenWidth(1);
    }

    // 2, 4, 8 ... From 16384 on as 16K, 32K.
    static function number(value as Number) as String {
        return value < 14 ? (1 << value).toString() : (1 << (value - 10)) + "K";
    }

    // The Forerunner 55 has no smooth letters, so four small digits are hard to read there: 1K, 2K ... instead.
    private function label(value as Number) as String {
        return look.few && value > 9 ? (1 << (value - 10)) + "K" : number(value);
    }

    // The largest digits that fit a place. At 12 and 6 o'clock the places lie flat and have room for larger ones.
    private function digits(s as String, spoke as Number) as Graphics.FontType {
        var size = s.length() < 3 ? 2 : 4 - s.length();
        return _digits[size < 2 && spoke % 3 == 0 ? size + 1 : size];
    }

    // For Tests: by how many pixels the corners of a label stick out of its place.
    (:debug)
    function overhang(dc as Graphics.Dc, spoke as Number, ring as Number, value as Number) as Float {
        var font = digits(label(value), spoke);
        var w = dc.getTextWidthInPixels(label(value), font) / 2.0;
        var h = dc.getFontHeight(font) / 2.0;
        var at = center(spoke, ring);
        var outer = (RIM - RING * ring) * scale;
        var inner = outer - (RING - GAP) * scale;
        var most = -99.0;
        for (var i = 0; i < 4; i++) {
            var dx = at[0] - middle + (i % 2 == 0 ? w : -w);
            var dy = middle - at[1] + (i < 2 ? h : -h);
            var r = Math.sqrt(dx * dx + dy * dy).toFloat();
            var a = Math.atan2(dx, dy) - spoke * 2 * Math.PI / Dial.SPOKES;
            while (a < -Math.PI) {
                a += 2 * Math.PI;
            }
            var outs = [r - outer, inner - r, (a.abs() - reach(r, 0.0)) * r] as Array<Numeric>;
            for (var k = 0; k < 3; k++) {
                if (outs[k] > most) {
                    most = outs[k].toFloat();
                }
            }
        }
        return most;
    }

    private function drawPlace(dc as Graphics.Dc, spoke as Number, ring as Number, value as Number) as Void {
        if (value == 0) {
            if (look.amoled) {
                dc.setColor(look.empty, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(_shapes[spoke][ring]);
            }
            return;
        }
        var color = look.tile(value);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(_shapes[spoke][ring]);
        var at = center(spoke, ring);
        var s = label(value);
        write(dc, s, at[0], at[1], digits(s, spoke), look.on(color));
    }

    // A number on its way.
    private function drawBall(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, value as Number) as Void {
        var color = look.tile(value);
        disc(dc, cx, cy, r + pen(3, 1), 0x000000);
        disc(dc, cx, cy, r, color);
        var s = label(value);
        write(dc, s, cx, cy, _digits[s.length() < 3 ? 1 : 0], look.on(color));
    }

    // ---- the dial ---------------------------------------------------------------------------------------------------

    private function drawDial(dc as Graphics.Dc) as Void {
        var d = _game.dial as Dial;
        var moving = _game.movement;
        var t = moving == MOVE_NONE ? 1.0 : _game.progress();
        if (!look.amoled) {
            drawWeb(dc);
        }
        for (var s = 0; s < Dial.SPOKES; s++) {
            for (var r = 0; r < Dial.RINGS; r++) {
                var value = r < d.stacks[s].size() ? d.stacks[s][r] : 0;
                if (s == d.spoke && r == d.ring) {
                    if (moving == MOVE_FLY) {
                        value = d.gone.size() > 0 ? d.gone[0][2] : 0; // it isn't there yet
                    } else if (moving == MOVE_JOIN && t < 0.5) {
                        value = d.gone[0][2];
                    }
                }
                drawPlace(dc, s, r, value);
            }
        }
        if (moving == MOVE_FLY) {
            var to = center(d.spoke, d.ring);
            drawBall(dc, middle + ((to[0] - middle) * t).toNumber(), middle + ((to[1] - middle) * t).toNumber(), u(27), _game.thrown);
        } else if (moving == MOVE_JOIN) {
            var to = center(d.spoke, d.ring);
            if (t < 0.5) {
                for (var i = 0; i < d.gone.size(); i++) {
                    var from = center(d.gone[i][0], d.gone[i][1]);
                    drawBall(dc, from[0] + ((to[0] - from[0]) * 2 * t).toNumber(), from[1] + ((to[1] - from[1]) * 2 * t).toNumber(), u(24), d.gone[i][2]);
                }
            } else {
                outline(dc, d.spoke, d.ring, look.text, pen(4, 2));
            }
        } else if (moving == MOVE_BUMP) {
            outline(dc, _game.aim, Dial.RINGS - 1, look.red, pen(5, 2));
        } else if (moving == MOVE_NONE) {
            drawChoice(dc, d);
        }
        drawHub(dc, d, moving == MOVE_END);
    }

    // The place where the number would land. Once every place is taken, thinner also the other spokes that still take it.
    private function drawChoice(dc as Graphics.Dc, d as Dial) as Void {
        var full = d.isFull();
        for (var s = 0; s < Dial.SPOKES; s++) {
            if (d.takes(s) && (full || s == _game.aim)) {
                var high = d.stacks[s].size();
                var here = s == _game.aim;
                outline(dc, s, high < Dial.RINGS ? high : Dial.RINGS - 1, here ? look.text : look.soft, here ? pen(full ? 7 : 4, full ? 4 : 2) : pen(2, 1));
            }
        }
    }

    // MIP screens can't show the empty places as dark shapes, so there the borders are drawn.
    private function drawWeb(dc as Graphics.Dc) as Void {
        dc.setColor(look.empty, Graphics.COLOR_TRANSPARENT);
        for (var r = 1; r < Dial.RINGS; r++) {
            dc.drawCircle(middle, middle, u(RIM - RING * r + GAP / 2));
        }
        for (var s = 0; s < Dial.SPOKES; s++) {
            var from = point(s, HUB * scale, (Math.PI / Dial.SPOKES).toFloat());
            var to = point(s, RIM * scale, (Math.PI / Dial.SPOKES).toFloat());
            dc.drawLine(from[0], from[1], to[0], to[1]);
        }
    }

    // The number that is due, in a ring of the next one's colour, and a hand that points at the chosen spoke.
    private function drawHub(dc as Graphics.Dc, d as Dial, over as Boolean) as Void {
        disc(dc, middle, middle, u(HUB), 0x000000);
        if (!over) {
            var tip = d.stacks[_game.aim].size() < Dial.RINGS ? 10 : 0; // shorter where a number lies next to the middle
            drawHand(dc, _game.aim, u(18), tip + 4, 0x000000);
            drawHand(dc, _game.aim, u(14), tip, d.takes(_game.aim) ? look.text : look.dim);
        }
        drawDue(dc, middle, d.now, over ? 0x000000 : look.tile(d.next), over ? look.red : look.tile(d.now));
    }

    private function drawDue(dc as Graphics.Dc, cy as Number, value as Number, ring as Number, color as Number) as Void {
        disc(dc, middle, cy, u(HUB), 0x000000);
        disc(dc, middle, cy, u(HUB - 2), ring);
        disc(dc, middle, cy, u(HUB - 2) - pen(5, 2), 0x000000);
        disc(dc, middle, cy, u(HUB - 2) - pen(5, 2) - pen(2, 1), color);
        write(dc, number(value), middle, cy, _digits[3], look.on(color));
    }

    private function drawHand(dc as Graphics.Dc, spoke as Number, half as Number, tip as Number, color as Number) as Void {
        var foot = HUB * scale - 4;
        var a = half / foot;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([point(spoke, (HUB + 8 + tip) * scale, 0.0), point(spoke, foot, a), point(spoke, foot, -a)] as Array<Graphics.Point2D>);
    }

    // ---- the other screens ------------------------------------------------------------------------------------------

    private function chip(dc as Graphics.Dc, cx as Number, cy as Number, value as Number) as Void {
        var s = label(value);
        var w = u(s.length() < 3 ? 34 : 44);
        slab(dc, cx - w, cy - u(28), 2 * w, u(56), u(12), look.tile(value));
        write(dc, s, cx, cy, _digits[s.length() > 3 ? 1 : 2], look.on(look.tile(value)));
    }

    private function arrow(dc as Graphics.Dc, x as Number, y as Number, way as Number) as Void {
        dc.setColor(look.text, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + way * u(19), y], [x - way * u(3), y - u(14)], [x - way * u(3), y + u(14)]] as Array<Graphics.Point2D>);
        dc.fillRectangle(x - (way > 0 ? u(19) : 0), y - u(4), u(19), u(8));
    }

    private function button(dc as Graphics.Dc, what as ResourceId) as Void {
        slab(dc, u(117), u(318), u(220), u(62), u(31), look.button);
        write(dc, what, middle, u(349), normal, look.on(look.button));
        startHint(dc);
    }

    // What matters for a first game.
    private function drawRules(dc as Graphics.Dc) as Void {
        chip(dc, u(112), u(86), 3);
        chip(dc, u(192), u(86), 3);
        arrow(dc, u(258), u(86), 1);
        chip(dc, u(332), u(86), 4);
        line(dc, Rez.Strings.Tip1, u(146), small, look.text);
        line(dc, Rez.Strings.Tip2, u(188), small, look.text);
        line(dc, Rez.Strings.Goal1, u(238), small, look.gold);
        line(dc, Rez.Strings.Goal2, u(280), small, look.gold);
        line(dc, buttons ? Rez.Strings.TipButtons1 : Rez.Strings.TipTap1, u(330), small, look.soft);
        line(dc, buttons ? Rez.Strings.TipButtons2 : Rez.Strings.TipTap2, u(372), small, look.soft);
        startHint(dc);
    }

    private function drawHelp(dc as Graphics.Dc) as Void {
        if (_game.page == 0) {
            drawRules(dc);
        } else {
            drawDue(dc, u(80), 2, look.tile(4), look.tile(2));
            line(dc, Rez.Strings.HelpNext1, u(146), small, look.text);
            line(dc, Rez.Strings.HelpNext2, u(188), small, look.text);
            for (var i = 0; i < 3; i++) {
                chip(dc, u(94 + 74 * i), u(256), 5 - 2 * i);
            }
            arrow(dc, u(306), u(256), -1);
            drawBall(dc, u(364), u(256), u(27), 1);
            line(dc, Rez.Strings.Full1, u(320), small, look.text);
            line(dc, Rez.Strings.Full2, u(362), small, look.text);
            startHint(dc);
        }
        for (var i = 0; i < Game.PAGES; i++) {
            var here = i == _game.page;
            disc(dc, middle + u(24 * i - 12 * (Game.PAGES - 1)), u(416), pen(here ? 7 : 4, here ? 4 : 2), here ? look.gold : look.soft);
        }
    }

    // The first 2048 of a game.
    private function drawGoal(dc as Graphics.Dc) as Void {
        line(dc, "2048!", u(90), large, look.gold);
        chip(dc, middle, u(166), Game.GOAL);
        line(dc, Rez.Strings.More1, u(232), small, look.text);
        line(dc, Rez.Strings.More2, u(276), small, look.text);
        button(dc, Rez.Strings.GoOn);
    }

    private function drawMenu(dc as Graphics.Dc) as Void {
        for (var s = 0; s < Dial.SPOKES; s++) {
            var a = s * Math.PI / 3;
            disc(dc, middle + u(30 * Math.sin(a)), u(62) - u(30 * Math.cos(a)), u(12), look.tile(s + 3));
        }
        disc(dc, middle, u(62), u(13), look.text);
        line(dc, Rez.Strings.AppName, u(134), large, look.text);
        rows(dc, Game.MENU, _game.selected, u(206));
        var note = null as String?;
        if (_game.selected == 0) {
            var score = _game.waiting(false);
            if (score > 0) {
                note = fill(Rez.Strings.Score, [grouped(score)]);
            } else if (_game.best > 0) {
                note = fill(Rez.Strings.Best, [grouped(_game.best)]);
            }
        } else if (_game.selected == 1) {
            var score = _game.waiting(true);
            if (score > 0) {
                note = fill(Rez.Strings.Score, [grouped(score)]);
            } else if (_game.day == Game.today()) {
                note = fill(Rez.Strings.Today, [grouped(_game.dayBest)]);
            } else {
                note = words(Rez.Strings.NewDaily);
            }
        }
        if (note != null) {
            line(dc, note, u(384), small, look.gold);
        }
    }

    // 12345 as 12,345.
    static function grouped(value as Number) as String {
        return value < 1000 ? value.toString() : grouped(value / 1000) + "," + (value % 1000).format("%03d");
    }

    private function drawPause(dc as Graphics.Dc) as Void {
        line(dc, fill(Rez.Strings.Score, [grouped((_game.dial as Dial).score)]), u(84), large, look.gold);
        rows(dc, _game.asked ? Game.ASK : Game.PAUSE, _game.selected, u(160));
    }

    private function drawOver(dc as Graphics.Dc) as Void {
        var d = _game.dial as Dial;
        var most = d.biggest();
        line(dc, Rez.Strings.NoRoom, u(58), small, look.soft);
        line(dc, fill(Rez.Strings.Score, [grouped(d.score)]), u(112), large, look.text);
        var note = d.day == 0 ? fill(Rez.Strings.Best, [grouped(_game.best)]) : fill(Rez.Strings.Today, [grouped(_game.dayBest)]);
        line(dc, _game.record ? words(Rez.Strings.BestYet) : note, u(166), small, _game.record ? look.green : look.soft);
        chip(dc, middle, u(228), most);
        line(dc, _game.newBiggest ? Rez.Strings.BiggestYet : Rez.Strings.Biggest, u(282), small, _game.newBiggest ? look.green : look.soft);
        button(dc, Rez.Strings.Again);
    }

    // ---- taps -------------------------------------------------------------------------------------------------------

    function tap(x as Number, y as Number) as Void {
        var mode = _game.mode;
        if (mode == MODE_MENU || mode == MODE_PAUSE) {
            var item = rowAt(y);
            if (item >= 0) {
                _game.choose(item);
            }
        } else if (mode == MODE_OVER) {
            if (y > u(300)) {
                _game.press(:start);
            }
        } else if (mode == MODE_HELP) {
            _game.press(:start);
        } else if (!_game.skip()) {
            var spoke = spokeAt(x, y);
            if (spoke >= 0) {
                _game.shoot(spoke);
            }
        }
    }

    // The spoke at this point, or -1 in the middle.
    function spokeAt(x as Number, y as Number) as Number {
        var dx = x - middle;
        var dy = middle - y;
        if (dx * dx + dy * dy < u(HUB) * u(HUB)) {
            return -1;
        }
        var turns = Math.atan2(dx, dy) / (2 * Math.PI) * Dial.SPOKES; // 0 is up, clockwise
        return (Math.round(turns).toNumber() + Dial.SPOKES) % Dial.SPOKES;
    }
}
