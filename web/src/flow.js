/* What happens on which press, like source/Game.mc on the watch. view.js draws it, watch.js passes on buttons, keys, clicks and taps.
   It needs no page, so tools/test.js can play it too. */
class Game {
  static MENU = ['Play', 'Daily game', 'How to play'];
  static PAUSE = ['Go on', 'Start again', 'Main menu'];
  static ASK = ['Go on', 'End this game?', 'Main menu'];
  static PAGES = 2;             // of How to play
  static GOAL = 11;             // 2048
  // To try from the page: one shot before 2048 (at 4 o'clock), and one free place left. A computer player got there by itself.
  static POSITIONS = {
    goal: [[[8], [9, 7, 5], [8, 6], [10, 5, 4], [9, 4], [7, 6]], 5, 1, 9848, 296, 0, 261078705],
    full: [[[7, 4, 3], [9, 8], [3, 2, 1], [9, 6, 5], [8, 7, 3], [9, 5, 4]], 3, 4, 8792, 255, 0, 470988737],
  };

  // read() gives back what write(x) kept. The rest is for the tests.
  constructor({ read = () => null, write = () => {}, clock = () => performance.now(), random = Math.random, today = Game.today } = {}) {
    Object.assign(this, { read, write, clock, random, today });
    this.mode = 'menu';         // menu, play, pause, over, help
    this.selected = 0;
    this.dial = null;
    this.aim = 0;               // the row that the hand points at
    this.note = '';             // a page over the dial until a press closes it: 'rules' before the very first game, 'goal' for a first 2048
    this.page = 0;              // of How to play
    this.asked = false;         // "Start again" was pressed once: it ends the game, so it takes a second press
    this.practice = null;       // a position to try from the page, which doesn't count
    this.patience = 600;        // for so many ms a new page or the end of a game ignores presses that were meant for the dial
    // Kept between visits.
    this.best = 0;
    this.biggest = 0;
    this.day = 0;
    this.dayBest = 0;
    this.seen = false;          // the rules
    this.games = [null, null];  // the free game and the daily one wait here
    // The end of a game.
    this.record = false;
    this.newBiggest = false;
    // The movement on the screen.
    this.movement = '';         // fly, join, bump (no room in that row), end (no room anywhere)
    this.thrown = 0;
    this.slow = false;          // for people who want little movement: numbers don't fly
    this.most = 0;              // the biggest number before the last shot
    this.arrived = -1e9;        // when the page or the end came up
    this.started = 0;
    this.length = 1;
    this.load();
  }

  static today() {
    const d = new Date();
    return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
  }

  load() {
    const kept = this.read(), whole = n => Number.isInteger(n) && n >= 0 ? n : 0;
    if (!kept || typeof kept !== 'object') return;
    for (const k of ['best', 'biggest', 'day', 'dayBest']) this[k] = whole(kept[k]);
    this.seen = kept.seen === true;
    for (let i = 0; i < 2; i++) {
      const game = kept.games?.[i];
      if (!Dial.isGame(game) || (game[5] !== 0) !== (i === 1)) continue;
      const d = Dial.unpack(game);
      if (d.isOver() || (d.day && d.day !== this.today())) this.count(d); // a daily game ends with its day
      else this.games[i] = d;
    }
    if ([0, 1].includes(kept.last) && this.games[kept.last]) { // a game that was left goes on at once
      this.dial = this.games[kept.last];
      this.mode = 'play';
      this.note = this.seen ? '' : 'rules';
    }
  }

  save() {
    const last = this.dial && !this.practice && ['play', 'pause'].includes(this.mode) ? (this.dial.day ? 1 : 0) : -1;
    const { best, biggest, day, dayBest, seen, games } = this;
    this.write({ best, biggest, day, dayBest, seen, last, games: games.map(g => g && g.pack()) });
  }

  // The page goes away, perhaps for good: keeps the game as it will be after the move that is under way. The one on the screen stays as it
  // is, and goes on if the page comes back.
  leave() {
    if (this.mode !== 'play' || this.practice) return this.save();
    const dial = this.dial.copy(), later = Object.assign(Object.create(Game.prototype), this, { dial, games: this.games.slice() });
    later.games[dial.day ? 1 : 0] = dial;
    later.stop();
    later.save();
  }

  // The score of a game that waits, or -1.
  waiting(daily) {
    const game = this.games[daily ? 1 : 0];
    return !game || (daily && game.day !== this.today()) ? -1 : game.score;
  }

  // ---- a game -------------------------------------------------------------------------------------------------------------

  // Goes on with the game that waits, or starts one.
  enter(daily) {
    if (this.waiting(daily) < 0) return this.begin(daily);
    this.practice = null;
    this.dial = this.games[daily ? 1 : 0];
    this.show('play');
  }

  begin(daily) {
    const i = daily ? 1 : 0, date = daily ? this.today() : 0;
    if (this.games[i]) this.count(this.games[i]);   // given up, or a daily game of another day
    this.games[i] = new Dial(daily ? date : 1 + Math.floor(this.random() * 0x3fffffff), date);
    this.practice = null;
    this.start(this.games[i]);
    this.save();
  }

  // From the page: a position to try. The games that wait stay as they are, and nothing counts.
  jump(position) {
    if (this.mode === 'play') this.stop();
    this.practice = position;
    this.start(Dial.unpack(position));
  }

  start(d) {
    this.dial = d;
    this.aim = 0;
    this.movement = '';
    this.open(this.seen ? '' : 'rules');
    this.show('play');
  }

  again() {
    if (this.practice) this.jump(this.practice);
    else this.begin(this.dial.day !== 0);
  }

  open(note) {
    this.note = note;
    this.arrived = this.clock();
  }

  // Did the page or the end of the game come up just now? Then a press was meant for what was there before.
  early() {
    return this.clock() - this.arrived < this.patience;
  }

  // The number in the middle flies to a row.
  shoot(spoke) {
    const d = this.dial;
    this.aim = spoke;
    if (!d.takes(spoke)) return this.move('bump', 160);
    this.thrown = d.now;
    this.most = d.biggest();
    d.put(spoke);
    this.move('fly', 90 + 20 * (Dial.RINGS - d.ring));
  }

  // The records. Every game counts, also one that is given up.
  count(d) {
    const most = d.biggest();
    this.record = d.score > this.best;
    this.newBiggest = most > this.biggest;
    this.best = Math.max(this.best, d.score);
    this.biggest = Math.max(this.biggest, most);
    if (d.day > this.day) {
      this.day = d.day;
      this.dayBest = 0;
    }
    if (d.day && d.day === this.day) this.dayBest = Math.max(this.dayBest, d.score);
  }

  finish() {
    const d = this.dial;
    this.movement = '';
    if (this.practice) {
      this.record = this.newBiggest = false;
    } else {
      this.count(d);
      this.games[d.day ? 1 : 0] = null;
    }
    this.arrived = this.clock();
    this.show('over');
    this.save();
  }

  // ---- buttons ------------------------------------------------------------------------------------------------------------

  // up, down, start, back or menu
  press(button) {
    const out = button === 'back' || button === 'menu', row = this.dial && this.dial.day && !this.practice ? 1 : 0;
    if (this.mode === 'menu') {
      if (!out) this.list(button, Game.MENU.length);
    } else if (this.mode === 'help') {
      this.page += button === 'up' ? -1 : 1;
      if (this.page < 0 || this.page >= Game.PAGES || out) this.show('menu', 2);
    } else if (this.mode === 'pause') {
      if (out) this.show('play');
      else this.list(button, Game.PAUSE.length);
    } else if (this.mode === 'over') {
      if (this.early()) return;
      if (button === 'start') this.again();
      else if (out) this.show('menu', row);
    } else if (!this.skip()) {
      if (out) this.show('pause');
      else if (button === 'start') this.shoot(this.aim);
      else this.aim = (this.aim + (button === 'up' ? Dial.SPOKES - 1 : 1)) % Dial.SPOKES;
    }
  }

  show(mode, item = 0) {
    this.mode = mode;
    this.selected = item;
    this.asked = false;
  }

  list(button, size) {
    if (button === 'start') return this.choose(this.selected);
    this.point((this.selected + (button === 'up' ? size - 1 : 1)) % size);
  }

  // This row of the list, not chosen yet.
  point(item) {
    if (item !== this.selected) this.asked = false;
    this.selected = item;
  }

  // A row of the list on the screen.
  choose(item) {
    this.point(item);
    const daily = !!this.dial && this.dial.day !== 0 && !this.practice;
    if (this.mode === 'menu') {
      if (item < 2) return this.enter(item === 1);
      this.page = 0;
      this.show('help');
    } else if (item === 0) {
      this.show('play');
    } else if (item === 2) {
      this.show('menu', daily ? 1 : 0);
      this.save();
    } else if (this.asked || this.practice || !this.dial.drops) {
      this.again();
    } else {
      this.asked = true;
    }
  }

  // A new press never waits for a movement to end. True if the press was only to go on: from a page or at the end.
  skip() {
    if (this.note) {
      if (this.early()) return true;
      this.seen = this.seen || this.note === 'rules';
      this.note = '';
      this.save();
      return true;
    }
    if (this.movement === 'end') {
      this.finish();
      return true;
    }
    this.finishMove();
    return this.movement === 'end' || this.note !== '';
  }

  // ---- movements ----------------------------------------------------------------------------------------------------------

  move(kind, ms) {
    this.movement = kind;
    this.started = this.clock();
    this.length = this.slow && kind !== 'end' ? 1 : ms;
  }

  // How far the movement is, 0 to 1.
  progress() {
    return Math.min(1, Math.max(0, (this.clock() - this.started) / this.length));
  }

  // Called for every picture while something moves.
  frame() {
    if (this.movement && this.progress() >= 1) this.settle();
  }

  // The next thing after a movement: equal numbers join one after the other, then the next number is due.
  settle() {
    const was = this.movement, d = this.dial;
    if (was === 'end') this.finish();
    else if (was === 'fly' && d.gone.length) this.move('join', 170);      // onto an equal number at the end of a full row
    else if ((was === 'fly' || was === 'join') && d.join()) this.move('join', 170);
    else this.rest();
  }

  rest() {
    const was = this.movement;
    this.movement = '';
    if (was !== 'fly' && was !== 'join') return;
    if (this.dial.isOver()) return this.move('end', 1300);
    if (this.most < Game.GOAL && this.dial.biggest() >= Game.GOAL) this.open('goal');
    this.save();
  }

  // Everything that is still under way, at once.
  finishMove() {
    if (this.movement === 'fly' || this.movement === 'join') while (this.dial.join());
    if (this.movement !== 'end') this.rest();
  }

  // The same, and "no room left" isn't shown either.
  stop() {
    this.finishMove();
    if (this.movement === 'end') this.finish();
  }
}
if (typeof module !== 'undefined') module.exports = { Game };
