/* The rules of Dial 2048, the same as source/Dial.mc on the watch: six rows from the rim to the middle, with room for three numbers
   each. A stack grows from the rim inwards. A number is kept as its power of two: 1 is 2, 2 is 4, 11 is 2048.
   tools/test.js replays the games that the watch's own tests replay. */
class Dial {
  static SPOKES = 6;
  static RINGS = 3;

  constructor(seed, day = 0) {
    this.stacks = Array.from({ length: Dial.SPOKES }, () => []);
    this.score = 0;
    this.drops = 0;
    this.day = day;             // the date of a daily game, else 0
    this.seed = seed;
    for (let i = 0; i < 5; i++) this.random(2);
    this.now = this.pick();     // waiting in the middle
    this.next = this.pick();
    // The last change, for drawing: the place where a number landed or grew, and the numbers that went into it.
    this.spoke = 0;
    this.ring = 0;
    this.gone = [];             // [spoke, ring, value]
  }

  random(n) {
    this.seed = this.seed * 48271 % 2147483647;
    return this.seed % n;
  }

  // 2, 4 and 8 at first, 16 after 40 numbers, 32 after 100. Small ones come more often. It depends only on the seed, so a daily game
  // brings the same numbers to everyone, here and on the watch.
  pick() {
    const high = this.drops < 40 ? 3 : this.drops < 100 ? 4 : 5;
    let all = 0;
    for (let i = 1; i <= high; i++) all += high - i + 2;
    let x = this.random(all);
    for (let i = 1; i < high; i++) {
      x -= high - i + 2;
      if (x < 0) return i;
    }
    return high;
  }

  // A full row takes only a number like the one at its end.
  takes(s) {
    return this.stacks[s].length < Dial.RINGS || this.stacks[s][Dial.RINGS - 1] === this.now;
  }

  // Every place taken. The game goes on as long as a row takes the number that is due.
  isFull() {
    return this.stacks.every(s => s.length === Dial.RINGS);
  }

  isOver() {
    return this.stacks.every((_, s) => !this.takes(s));
  }

  biggest() {
    return Math.max(0, ...this.stacks.flat());
  }

  // Puts the number from the middle on a row. After that, join() until it returns false.
  put(s) {
    const stack = this.stacks[s];
    this.spoke = s;
    this.gone = [];
    if (stack.length < Dial.RINGS) {
      this.ring = stack.push(this.now) - 1;
    } else {
      this.ring = Dial.RINGS - 1;
      this.gone.push([s, this.ring, this.now]);
      stack[this.ring] = this.now + 1;
      this.score += 2 ** (this.now + 1);
    }
    this.drops++;
    this.now = this.next;
    this.next = this.pick();
  }

  // One round of joining: each equal number that touches doubles it. False if nothing equal touches any more.
  join() {
    if (!this.touches(this.spoke, this.ring) && !this.findPair()) return false;
    const { spoke, ring } = this, value = this.stacks[spoke][ring], n = Dial.SPOKES;
    this.gone = [];
    for (const [s, r] of [[(spoke + n - 1) % n, ring], [(spoke + 1) % n, ring], [spoke, ring + 1], [spoke, ring - 1]]) {
      if (this.stacks[s][r] !== value) continue;
      this.gone.push([s, r, value]);
      this.stacks[s].splice(r, 1);        // what was above it slides down to the rim
      if (s === spoke && r < ring) this.ring--;
    }
    this.stacks[spoke][this.ring] = value + this.gone.length;
    this.score += 2 ** (value + this.gone.length);
    return true;
  }

  touches(s, r) {
    const value = this.stacks[s][r], n = Dial.SPOKES;
    return value !== undefined && [this.stacks[(s + n - 1) % n][r], this.stacks[(s + 1) % n][r], this.stacks[s][r + 1], this.stacks[s][r - 1]].includes(value);
  }

  // Numbers that slid together elsewhere.
  findPair() {
    for (let s = 0; s < Dial.SPOKES; s++) {
      for (let r = 0; r < this.stacks[s].length; r++) {
        const value = this.stacks[s][r];
        if (this.stacks[s][r + 1] === value || this.stacks[(s + 1) % Dial.SPOKES][r] === value) {
          this.spoke = s;
          this.ring = r;
          return true;
        }
      }
    }
    return false;
  }

  // ---- keeping ----------------------------------------------------------------------------------------------------------

  pack() {
    return [this.stacks.map(s => s.slice()), this.now, this.next, this.score, this.drops, this.day, this.seed];
  }

  // The same dial again, also in the middle of a move.
  copy() {
    return Object.assign(Object.create(Dial.prototype), this, { stacks: this.stacks.map(s => s.slice()) });
  }

  // Can this be unpacked? What a browser kept may be from another version, or broken.
  static isGame(kept) {
    const whole = (n, from, to) => Number.isInteger(n) && n >= from && n <= to;
    return Array.isArray(kept) && kept.length === 7 && Array.isArray(kept[0]) && kept[0].length === Dial.SPOKES
      && kept[0].every(s => Array.isArray(s) && s.length <= Dial.RINGS && s.every(v => whole(v, 1, 40)))
      && whole(kept[1], 1, 5) && whole(kept[2], 1, 5) && whole(kept[3], 0, 1e12) && whole(kept[4], 0, 1e9)
      && whole(kept[5], 0, 99991231) && whole(kept[6], 1, 2147483646);
  }

  static unpack(kept) {
    const d = new Dial(1, kept[5]);
    [d.stacks, d.now, d.next, d.score, d.drops] = kept;
    d.stacks = kept[0].map(s => s.slice());
    d.seed = kept[6];
    return d;
  }
}
if (typeof module !== 'undefined') module.exports = { Dial };
