import Toybox.Lang;
import Toybox.Timer;

// ./build.sh demo: the game plays by itself, to look at it in the simulator without anyone playing. Not in real builds.
(:demo)
class Demo {

    private var _game as Game;
    private var _tick as Number = 0;
    private var _part as Number = 0; // the end of a game, the first 2048, a good game
    private var _until as Number = 50; // when to go on with the next part
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize(game as Game) {
        _game = game;
        _game.play(ending());
        _timer.start(method(:onTick), 450, true);
    }

    // Somewhere in the middle of a good game.
    private function opening() as Dial {
        var stacks = [[11, 6, 3], [9, 5], [7, 4, 1], [10, 8], [6, 2], [8, 5, 2]] as Array<Array<Number> >;
        return Dial.unpack([stacks, 2, 4, 21480, 390, 0, 20261223 + _tick] as Array);
    }

    // Full, two rows still take the 2, and nothing fits after it: the game ends.
    private function ending() as Dial {
        var stacks = [[11, 6, 3], [9, 5, 1], [7, 3, 4], [10, 8, 1], [6, 2, 5], [8, 4, 2]] as Array<Array<Number> >;
        return Dial.unpack([stacks, 1, 7, 28344, 512, 0, 20261223] as Array);
    }

    private function goal() as Dial {
        var stacks = [[8, 5, 2], [6, 3], [7, 10], [4, 1], [9, 6], [7, 4, 1]] as Array<Array<Number> >;
        return Dial.unpack([stacks, 10, 3, 18760, 301, 0, 20261223] as Array);
    }

    // Joins if it can, else takes the lowest stack.
    private function choose(d as Dial) as Number {
        var best = -1;
        var spoke = 0;
        for (var s = 0; s < Dial.SPOKES; s++) {
            if (d.takes(s)) {
                var t = Dial.unpack(d.pack());
                t.put(s);
                var worth = 50 + t.gone.size() * 10;
                while (t.join()) {
                    worth += 10 * t.gone.size();
                }
                worth -= t.stacks[s].size();
                if (worth > best) {
                    best = worth;
                    spoke = s;
                }
            }
        }
        return spoke;
    }

    function onTick() as Void {
        _tick++;
        if (_tick >= _until) {
            _part = (_part + 1) % 3;
            _until = _tick + (_part == 2 ? 130 : 50);
            _game.play(_part == 0 ? ending() : (_part == 1 ? goal() : opening()));
            return;
        }
        if (_game.mode != MODE_PLAY || _game.movement != MOVE_NONE) {
            return;
        }
        if ((_part == 0 && _tick % 10 != 0) || (_game.note != NOTE_NONE && _tick % 25 != 0)) { // time to look at it
            return;
        }
        var spoke = choose(_game.dial as Dial);
        if (_game.aim != spoke) {
            var right = (spoke - _game.aim + Dial.SPOKES) % Dial.SPOKES;
            _game.press(right <= 3 ? :down : :up);
        } else {
            _game.press(:start);
        }
    }
}
