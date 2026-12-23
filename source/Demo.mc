import Toybox.Lang;
import Toybox.Timer;

// ./build.sh demo: the game plays by itself, to look at it in the simulator without anyone playing. Not in real builds.
(:demo)
class Demo {

    private var _game as Game;
    private var _tick as Number = 0;
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize(game as Game) {
        _game = game;
        _game.play(opening());
        _timer.start(method(:onTick), 450, true);
    }

    // Somewhere in the middle of a good game.
    private function opening() as Dial {
        var stacks = [[11, 6, 3], [9, 5], [7, 4, 1], [10, 8], [6, 2], [8, 5, 2]] as Array<Array<Number> >;
        return Dial.unpack([stacks, 2, 4, 21480, 390, 0, 20261223 + _tick] as Array);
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
        if (_game.mode != MODE_PLAY) {
            if (_tick % 12 == 0) {
                _game.play(opening());
            }
            return;
        }
        if (_game.movement != MOVE_NONE) {
            return;
        }
        var spoke = _tick % 200 < 120 ? choose(_game.dial as Dial) : _tick % Dial.SPOKES; // later anywhere, to see the end
        if (_game.aim != spoke) {
            var right = (spoke - _game.aim + Dial.SPOKES) % Dial.SPOKES;
            _game.press(right <= 3 ? :down : :up);
        } else {
            _game.press(:start);
        }
    }
}
