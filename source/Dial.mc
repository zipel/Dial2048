import Toybox.Lang;

// The rules, the same as in tools/rules.c. Six spokes with room for three numbers each; a stack grows from the rim inwards.
// A number is kept as its power of two: 1 is 2, 2 is 4, 11 is 2048.
class Dial {

    static const SPOKES = 6;
    static const RINGS = 3;

    var stacks as Array<Array<Number> > = [] as Array<Array<Number> >;
    var now as Number; // waiting in the middle
    var next as Number;
    var score as Number = 0;
    var drops as Number = 0;
    var day as Number; // the date of a daily game, else 0
    private var _seed as Number;

    // The last change, for drawing: the place where a number landed or grew, and the numbers that went into it.
    var spoke as Number = 0;
    var ring as Number = 0;
    var gone as Array<Array<Number> > = [] as Array<Array<Number> >; // spoke, ring, value

    function initialize(seed as Number, date as Number) {
        for (var i = 0; i < SPOKES; i++) {
            stacks.add([] as Array<Number>);
        }
        day = date;
        now = 0;
        next = 0;
        _seed = seed;
        for (var i = 0; i < 5; i++) {
            random(2);
        }
        now = pick();
        next = pick();
    }

    private function random(n as Number) as Number {
        _seed = ((_seed.toLong() * 48271) % 2147483647).toNumber();
        return _seed % n;
    }

    // 2, 4 and 8 at first, 16 after 40 numbers, 32 after 100. Small ones come more often. It depends only on the seed, so a
    // daily game brings the same numbers to everyone.
    private function pick() as Number {
        var high = drops < 40 ? 3 : (drops < 100 ? 4 : 5);
        var all = 0;
        for (var i = 1; i <= high; i++) {
            all += high - i + 2;
        }
        var x = random(all);
        for (var i = 1; i < high; i++) {
            x -= high - i + 2;
            if (x < 0) {
                return i;
            }
        }
        return high;
    }

    // A full spoke takes only a number like the one on top.
    function takes(s as Number) as Boolean {
        return stacks[s].size() < RINGS || stacks[s][RINGS - 1] == now;
    }

    // Every place taken. The game goes on as long as a spoke takes the number that is due.
    function isFull() as Boolean {
        for (var s = 0; s < SPOKES; s++) {
            if (stacks[s].size() < RINGS) {
                return false;
            }
        }
        return true;
    }

    function isOver() as Boolean {
        for (var s = 0; s < SPOKES; s++) {
            if (takes(s)) {
                return false;
            }
        }
        return true;
    }

    function biggest() as Number {
        var most = 0;
        for (var s = 0; s < SPOKES; s++) {
            for (var r = 0; r < stacks[s].size(); r++) {
                if (stacks[s][r] > most) {
                    most = stacks[s][r];
                }
            }
        }
        return most;
    }

    // Puts the number from the middle on a spoke. After that, join() until it returns false.
    function put(s as Number) as Void {
        var stack = stacks[s];
        spoke = s;
        gone = [] as Array<Array<Number> >;
        if (stack.size() < RINGS) {
            stack.add(now);
            ring = stack.size() - 1;
        } else {
            ring = RINGS - 1;
            gone.add([s, ring, now] as Array<Number>);
            stack[ring] = now + 1;
            score += 1 << (now + 1);
        }
        drops++;
        now = next;
        next = pick();
    }

    private function same(s as Number, r as Number, value as Number) as Boolean {
        return r >= 0 && r < stacks[s].size() && stacks[s][r] == value;
    }

    // One round of joining: each equal number that touches doubles it. False if nothing equal touches any more.
    function join() as Boolean {
        if (!touches(spoke, ring) && !findPair()) {
            return false;
        }
        var value = stacks[spoke][ring];
        var left = (spoke + SPOKES - 1) % SPOKES;
        var right = (spoke + 1) % SPOKES;
        gone = [] as Array<Array<Number> >;
        if (same(left, ring, value)) {
            take(left, ring, value);
        }
        if (same(right, ring, value)) {
            take(right, ring, value);
        }
        if (same(spoke, ring + 1, value)) {
            take(spoke, ring + 1, value);
        }
        if (same(spoke, ring - 1, value)) {
            take(spoke, ring - 1, value);
            ring--;
        }
        value += gone.size();
        stacks[spoke][ring] = value;
        score += 1 << value;
        return true;
    }

    // What was above it slides down to the rim.
    private function take(s as Number, r as Number, value as Number) as Void {
        gone.add([s, r, value] as Array<Number>);
        var stack = stacks[s];
        stacks[s] = stack.slice(0, r).addAll(stack.slice(r + 1, null)) as Array<Number>;
    }

    private function touches(s as Number, r as Number) as Boolean {
        var value = stacks[s][r];
        return same((s + SPOKES - 1) % SPOKES, r, value) || same((s + 1) % SPOKES, r, value) || same(s, r + 1, value) || same(s, r - 1, value);
    }

    // Numbers that slid together elsewhere.
    private function findPair() as Boolean {
        for (var s = 0; s < SPOKES; s++) {
            for (var r = 0; r < stacks[s].size(); r++) {
                var value = stacks[s][r];
                if (same(s, r + 1, value) || same((s + 1) % SPOKES, r, value)) {
                    spoke = s;
                    ring = r;
                    return true;
                }
            }
        }
        return false;
    }

    // A copy that Storage can hold.
    function pack() as Array {
        var copy = [] as Array<Array<Number> >;
        for (var s = 0; s < SPOKES; s++) {
            copy.add(stacks[s].slice(0, null));
        }
        return [copy, now, next, score, drops, day, _seed];
    }

    static function unpack(kept as Array) as Dial {
        var d = new Dial(1, kept[5] as Number);
        d.fill(kept);
        return d;
    }

    function fill(kept as Array) as Void {
        stacks = kept[0] as Array<Array<Number> >;
        now = kept[1] as Number;
        next = kept[2] as Number;
        score = kept[3] as Number;
        drops = kept[4] as Number;
        _seed = kept[6] as Number;
    }
}
