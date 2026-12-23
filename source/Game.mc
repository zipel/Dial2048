import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

enum Mode {
    MODE_MENU,
    MODE_PLAY,
    MODE_PAUSE,
    MODE_OVER,
    MODE_HELP
}

enum Movement {
    MOVE_NONE,
    MOVE_FLY, // from the middle to its place
    MOVE_JOIN, // equal numbers become one
    MOVE_BUMP, // no room on that spoke
    MOVE_END // no room anywhere
}

// A page over the dial, until a press closes it.
enum Note {
    NOTE_NONE,
    NOTE_RULES, // before the very first game
    NOTE_GOAL // the first 2048 of a game
}

// What happens on which press. GameView draws it, GameDelegate passes on buttons and taps.
class Game {

    static const MENU = [Rez.Strings.Play, Rez.Strings.Daily, Rez.Strings.HowToPlay] as Array<ResourceId>;
    static const PAUSE = [Rez.Strings.GoOn, Rez.Strings.StartAgain, Rez.Strings.MainMenu, Rez.Strings.Leave] as Array<ResourceId>;
    static const ASK = [Rez.Strings.GoOn, Rez.Strings.EndThis, Rez.Strings.MainMenu, Rez.Strings.Leave] as Array<ResourceId>;
    static const PAGES = 2; // of How to play
    static const GOAL = 11; // 2048
    private const KEYS = ["free", "daily"] as Array<String>;

    var mode as Mode = MODE_MENU;
    var selected as Number = 0;
    var dial as Dial?;
    var aim as Number = 0; // the spoke that the hand points at
    var note as Note = NOTE_NONE;
    var page as Number = 0; // of How to play
    var asked as Boolean = false; // "Start again" was pressed once: it ends the game, so it takes a second press
    var keeps as Boolean = true; // the demo and the tests keep nothing
    var patience as Number = 600; // for so many ms a new page or the end of a game ignores presses that were meant for the dial

    // Kept between games.
    var best as Number = 0;
    var biggest as Number = 0;
    var day as Number = 0;
    var dayBest as Number = 0;
    private var _seen as Boolean = false; // the rules
    private var _games as Array<Dial?> = [null, null] as Array<Dial?>; // the free game and the daily one wait here

    // The end of a game.
    var record as Boolean = false;
    var newBiggest as Boolean = false;

    // The movement on the screen.
    var movement as Movement = MOVE_NONE;
    var thrown as Number = 0;
    var slow as Boolean = false; // set by the view when drawing takes long: then things don't fly
    private var _most as Number = 0; // the biggest number before the last shot
    private var _arrived as Number = 0; // when the page or the end came up
    private var _started as Number = 0;
    private var _length as Number = 1;
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize() {
        var kept = Application.Storage.getValue("kept");
        if (!(kept instanceof Lang.Array) || kept.size() != 6) {
            return;
        }
        best = kept[0] as Number;
        biggest = kept[1] as Number;
        day = kept[2] as Number;
        dayBest = kept[3] as Number;
        _seen = kept[4] as Boolean;
        for (var i = 0; i < 2; i++) {
            var game = Application.Storage.getValue(KEYS[i]);
            if (game instanceof Lang.Array && game.size() == 7) {
                _games[i] = Dial.unpack(game as Array);
            }
        }
        // A daily game ends with its day.
        var old = _games[1];
        if (old != null && old.day != today()) {
            count(old);
            _games[1] = null;
        }
        // A game that was left goes on at once.
        var last = kept[5] as Number;
        if (last >= 0 && _games[last] != null) {
            dial = _games[last];
            mode = MODE_PLAY;
            note = _seen ? NOTE_NONE : NOTE_RULES;
        }
    }

    // Called when a game starts or ends and when the app closes, not on every move.
    function keepGames() as Void {
        if (!keeps) {
            return;
        }
        var d = dial;
        var last = -1;
        if (d != null && (mode == MODE_PLAY || mode == MODE_PAUSE)) {
            finishMove();
            if (d.isOver()) { // closed while "no room left" was showing
                rest();
                finish();
                return;
            }
            last = d.day == 0 ? 0 : 1;
        }
        for (var i = 0; i < 2; i++) {
            var game = _games[i];
            if (game == null) {
                Application.Storage.deleteValue(KEYS[i]);
            } else {
                Application.Storage.setValue(KEYS[i], game.pack() as Array<Application.Storage.ValueType>);
            }
        }
        Application.Storage.setValue("kept", [best, biggest, day, dayBest, _seen, last] as Array<Application.Storage.ValueType>);
    }

    static function today() as Number {
        var d = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return d.year * 10000 + (d.month as Number) * 100 + d.day;
    }

    // The score of a game that waits, or -1.
    function waiting(daily as Boolean) as Number {
        var game = _games[daily ? 1 : 0];
        return game == null || (daily && game.day != today()) ? -1 : game.score;
    }

    // ---- a game -----------------------------------------------------------------------------------------------------

    // Goes on with the game that waits, or starts one.
    private function enter(daily as Boolean) as Void {
        if (waiting(daily) < 0) {
            begin(daily);
            return;
        }
        dial = _games[daily ? 1 : 0];
        show(MODE_PLAY, 0);
    }

    private function begin(daily as Boolean) as Void {
        var old = _games[daily ? 1 : 0];
        if (old != null) { // given up, or a daily game of another day
            count(old);
        }
        var date = daily ? today() : 0;
        Math.srand(System.getTimer() + Time.now().value());
        var d = new Dial(daily ? date : 1 + (Math.rand() & 0x3FFFFFFF), date);
        _games[daily ? 1 : 0] = d;
        dial = d;
        aim = 0;
        movement = MOVE_NONE;
        open(_seen ? NOTE_NONE : NOTE_RULES);
        show(MODE_PLAY, 0);
        keepGames();
    }

    private function open(which as Note) as Void {
        note = which;
        _arrived = System.getTimer();
    }

    // Did the page or the end of the game come up just now? Then a press was meant for what was there before.
    private function early() as Boolean {
        return System.getTimer() - _arrived < patience;
    }

    // For the demo and the tests: this game, and nothing is kept.
    function play(d as Dial) as Void {
        keeps = false;
        _games = [null, null] as Array<Dial?>;
        _games[d.day == 0 ? 0 : 1] = d;
        dial = d;
        aim = 0;
        note = NOTE_NONE;
        movement = MOVE_NONE;
        _timer.stop();
        show(MODE_PLAY, 0);
    }

    // The number in the middle flies to a spoke.
    function shoot(spoke as Number) as Void {
        var d = dial as Dial;
        aim = spoke;
        if (!d.takes(spoke)) {
            move(MOVE_BUMP, 160);
            return;
        }
        thrown = d.now;
        _most = d.biggest();
        d.put(spoke);
        move(MOVE_FLY, 90 + 20 * (Dial.RINGS - d.ring));
    }

    // The records. Every game counts, also one that is given up.
    private function count(d as Dial) as Void {
        var most = d.biggest();
        record = d.score > best;
        newBiggest = most > biggest;
        if (record) {
            best = d.score;
        }
        if (newBiggest) {
            biggest = most;
        }
        if (d.day != 0) {
            if (d.day > day) {
                day = d.day;
                dayBest = 0;
            }
            if (d.day == day && d.score > dayBest) {
                dayBest = d.score;
            }
        }
    }

    private function finish() as Void {
        var d = dial as Dial;
        count(d);
        _games[d.day == 0 ? 0 : 1] = null;
        _arrived = System.getTimer();
        show(MODE_OVER, 0);
        keepGames();
    }

    // ---- buttons and taps -------------------------------------------------------------------------------------------

    // :up, :down, :start, :back or :menu. False hands the press to the watch: Back in the menu leaves the game.
    function press(button as Symbol) as Boolean {
        switch (mode) {
            case MODE_MENU:
                if (button == :back) {
                    return false;
                }
                list(button, MENU.size());
                break;
            case MODE_HELP:
                page += button == :up ? -1 : 1;
                if (page < 0 || page >= PAGES || button == :back || button == :menu) {
                    show(MODE_MENU, 2);
                }
                WatchUi.requestUpdate();
                break;
            case MODE_PAUSE:
                if (button == :back || button == :menu) {
                    show(MODE_PLAY, 0);
                } else {
                    list(button, PAUSE.size());
                }
                break;
            case MODE_OVER:
                if (early()) {
                    break;
                }
                if (button == :start) {
                    begin((dial as Dial).day != 0);
                } else if (button == :back || button == :menu) {
                    show(MODE_MENU, (dial as Dial).day != 0 ? 1 : 0);
                }
                break;
            default:
                pressInGame(button);
        }
        return true;
    }

    private function pressInGame(button as Symbol) as Void {
        if (skip()) {
            return;
        }
        if (button == :back || button == :menu) {
            show(MODE_PAUSE, 0);
        } else if (button == :start) {
            shoot(aim);
        } else {
            aim = (aim + (button == :up ? Dial.SPOKES - 1 : 1)) % Dial.SPOKES;
            WatchUi.requestUpdate();
        }
    }

    private function show(next as Mode, item as Number) as Void {
        mode = next;
        selected = item;
        asked = false;
        WatchUi.requestUpdate();
    }

    private function list(button as Symbol, size as Number) as Void {
        if (button == :up) {
            selected = (selected + size - 1) % size;
        } else if (button == :down) {
            selected = (selected + 1) % size;
        } else if (button == :start) {
            choose(selected);
            return;
        }
        asked = false;
        WatchUi.requestUpdate();
    }

    // A row of the list on the screen.
    function choose(item as Number) as Void {
        selected = item;
        if (mode == MODE_MENU) {
            if (item == 2) {
                page = 0;
                show(MODE_HELP, 0);
            } else {
                enter(item == 1);
            }
        } else if (item == 1) {
            if (asked || (dial as Dial).drops == 0) {
                begin((dial as Dial).day != 0);
            } else {
                asked = true;
                WatchUi.requestUpdate();
            }
        } else if (item == 2) {
            show(MODE_MENU, (dial as Dial).day != 0 ? 1 : 0);
        } else if (item == 3) {
            keepGames();
            System.exit();
        } else {
            show(MODE_PLAY, 0);
        }
    }

    // A new press never waits for a movement to end. True if the press was only to go on: from a page or at the end.
    function skip() as Boolean {
        if (note != NOTE_NONE) {
            if (!early()) {
                _seen = _seen || note == NOTE_RULES;
                note = NOTE_NONE;
                WatchUi.requestUpdate();
            }
            return true;
        }
        if (movement == MOVE_END) {
            settle();
            return true;
        }
        finishMove();
        return movement == MOVE_END || note != NOTE_NONE;
    }

    // ---- movements --------------------------------------------------------------------------------------------------

    private function move(kind as Movement, ms as Number) as Void {
        movement = kind;
        _started = System.getTimer();
        _length = slow && kind != MOVE_END ? 1 : ms;
        _timer.start(method(:onFrame), 50, true);
        WatchUi.requestUpdate();
    }

    // How far the movement is, 0 to 1.
    function progress() as Float {
        var p = (System.getTimer() - _started).toFloat() / _length;
        return p > 1.0 ? 1.0 : p;
    }

    function onFrame() as Void {
        if (progress() < 1.0) {
            WatchUi.requestUpdate();
        } else {
            settle();
        }
    }

    // The next thing after a movement: equal numbers join one after the other, then the next number is due.
    private function settle() as Void {
        var was = movement;
        var d = dial as Dial;
        if (was == MOVE_END) {
            rest();
            finish();
        } else if (was == MOVE_FLY && d.gone.size() > 0) { // onto an equal number on a full spoke
            move(MOVE_JOIN, 170);
        } else if ((was == MOVE_FLY || was == MOVE_JOIN) && d.join()) {
            move(MOVE_JOIN, 170);
        } else {
            rest();
        }
    }

    private function rest() as Void {
        var was = movement;
        movement = MOVE_NONE;
        _timer.stop();
        if (was == MOVE_FLY || was == MOVE_JOIN) {
            var d = dial as Dial;
            if (d.isOver()) {
                move(MOVE_END, 1300);
            } else if (_most < GOAL && d.biggest() >= GOAL) {
                open(NOTE_GOAL);
            }
        }
        WatchUi.requestUpdate();
    }

    // Everything that is still under way, at once.
    private function finishMove() as Void {
        if (movement == MOVE_FLY || movement == MOVE_JOIN) {
            while ((dial as Dial).join()) {
            }
            rest();
        } else if (movement == MOVE_BUMP) {
            rest();
        }
    }

    function stopTimer() as Void {
        _timer.stop();
    }
}
