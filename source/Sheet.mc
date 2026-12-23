import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// What every screen needs: sizes for a round watch, text that fits it, lists, and Garmin's sign for the Start button.
// Sizes are written for a screen of 454 pixels (u) and scaled to the watch.
class Sheet extends WatchUi.View {

    protected const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    protected var look as Look;
    protected var middle as Number = 0;
    protected var scale as Float = 1.0;
    protected var small as Graphics.FontDefinition = Graphics.FONT_XTINY;
    protected var normal as Graphics.FontDefinition = Graphics.FONT_TINY;
    protected var large as Graphics.FontDefinition = Graphics.FONT_MEDIUM;
    protected var buttons as Boolean; // Up and Down; without them the game is played by touch
    private var _single as Boolean; // no other button than Start
    private var _hints as Array<WatchUi.Drawable> = [];
    // The list on the screen, for taps.
    private var _top as Number = 0;
    private var _step as Number = 1;
    private var _size as Number = 0;

    function initialize() {
        View.initialize();
        var settings = System.getDeviceSettings();
        look = new Look(settings.screenWidth);
        buttons = (settings.inputButtons & System.BUTTON_INPUT_UP) != 0 && (settings.inputButtons & System.BUTTON_INPUT_DOWN) != 0;
        _single = (settings.inputButtons & System.BUTTON_INPUT_ESC) == 0;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _hints = Rez.Layouts.Hints(dc);
        layOut(dc.getWidth());
    }

    // Everything that depends on the size of the screen.
    function layOut(width as Number) as Void {
        middle = width / 2;
        scale = width / 454.0;
        small = fontUnder(u(38));
        normal = fontUnder(u(46));
        large = fontUnder(u(66));
    }

    protected function clean(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        _size = 0;
    }

    protected function u(value as Numeric) as Number {
        return Math.round(value * scale).toNumber();
    }

    // A line's width: never thinner than this.
    protected function pen(value as Number, least as Number) as Number {
        return u(value) < least ? least : u(value);
    }

    // The largest text font that isn't higher than this.
    private function fontUnder(height as Number) as Graphics.FontDefinition {
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontDefinition>;
        for (var i = 0; i < fonts.size(); i++) {
            if (Graphics.getFontHeight(fonts[i]) <= height) {
                return fonts[i];
            }
        }
        return Graphics.FONT_XTINY;
    }

    protected function disc(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);
    }

    protected function slab(dc as Graphics.Dc, left as Number, top as Number, w as Number, h as Number, r as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(left, top, w, h, r);
    }

    protected function words(what as String or ResourceId) as String {
        return what instanceof Lang.String ? what : WatchUi.loadResource(what) as String;
    }

    protected function fill(id as ResourceId, values as Array) as String {
        return Lang.format(WatchUi.loadResource(id) as String, values);
    }

    protected function write(dc as Graphics.Dc, what as String or ResourceId, cx as Number, cy as Number, font as Graphics.FontType, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, font, words(what), CENTER as Graphics.TextJustification);
    }

    // A line in the middle, in the largest text size that the round screen has room for.
    protected function line(dc as Graphics.Dc, what as String or ResourceId, cy as Number, font as Graphics.FontDefinition, color as Number) as Void {
        var s = words(what);
        var fonts = [font, normal, small, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;
        var f = font;
        for (var i = 0; i < fonts.size(); i++) {
            f = fonts[i];
            var edge = (cy - middle).abs() + dc.getFontHeight(f) / 3;
            var half = edge >= middle ? 0 : Math.sqrt(middle * middle - edge * edge);
            if (dc.getTextWidthInPixels(s, f) <= 2 * half - u(10)) {
                break;
            }
        }
        write(dc, s, middle, cy, f, color);
    }

    // Garmin's sign for the Start button, or an arc like it on watches without one.
    protected function startHint(dc as Graphics.Dc) as Void {
        for (var i = 0; i < _hints.size(); i++) {
            _hints[i].draw(dc);
        }
        if (_hints.size() == 0) {
            dc.setColor(look.text, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(u(8));
            var at = _single ? 353 : 23; // a watch with only one button has it at 3 o'clock
            dc.drawArc(middle, middle, middle - u(6), Graphics.ARC_COUNTER_CLOCKWISE, at, (at + 14) % 360);
            dc.setPenWidth(1);
        }
    }

    protected function rows(dc as Graphics.Dc, items as Array<ResourceId>, chosen as Number, top as Number) as Void {
        _top = top;
        _size = items.size();
        _step = dc.getFontHeight(normal) + u(4);
        if (_step < u(48)) {
            _step = u(48);
        }
        for (var i = 0; i < _size; i++) {
            var cy = top + i * _step;
            if (i == chosen) {
                slab(dc, u(62), cy - _step / 2 + u(2), u(330), _step - u(4), u(16), look.row);
            }
            write(dc, items[i], middle, cy, normal, i == chosen ? look.text : look.soft);
        }
        startHint(dc);
    }

    // The row at this height, or -1.
    protected function rowAt(y as Number) as Number {
        var from = y - _top + _step / 2;
        return from >= 0 && from < _size * _step ? from / _step : -1;
    }
}
