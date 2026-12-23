/* Checks the browser version without a browser. Run: node web/tools/test.js
   1. The rules: the games recorded by tools/rules.c, which the watch's own tests replay too, move by move.
   2. What happens on which press, in the situations that matter.
   3. Many random presses, clicks and closed pages: nothing may break, and a kept game has to come back as it was. */
const assert = require('assert/strict'), path = require('path');
const { Dial } = require('../src/rules.js'); globalThis.Dial = Dial;
const { Game } = require('../src/flow.js');
const { games } = require(path.join(__dirname, '../../resources-test/games.json'));

// ---- 1. the rules ---------------------------------------------------------------------------------------------------------
assert.deepEqual(new Dial(20261223, 0).pack(), [games[0][0], ...games[0].slice(1, 7)], 'the first numbers of a daily game');
let moves = 0;
for (const [stacks, now, next, score, drops, day, seed, way, sum, end, biggest, over] of games) {
  const d = Dial.unpack([stacks, now, next, score, drops, day, seed]); let check = 1; const add = n => { check = (check * 31 + n) % 1000003; };
  for (const s of way) {
    assert.ok(d.takes(+s)); d.put(+s); while (d.join()); moves++;
    for (const stack of d.stacks) { stack.forEach(add); add(50 + stack.length); }
    add(d.now); add(d.next); add(d.score % 1000);
  }
  assert.deepEqual([check, d.score, d.biggest(), d.isOver() ? 1 : 0], [sum, end, biggest, over]);
}
console.log(`rules: ${games.length} recorded pieces of games, ${moves} moves, all as on the watch`);

// ---- 2. the situations that matter ------------------------------------------------------------------------------------------
let time = 0, stored = null;
const make = (more = {}) => new Game({ read: () => stored && JSON.parse(stored), write: x => { stored = JSON.stringify(x); }, clock: () => time, today: () => 20261223, ...more });
const wait = (g, ms = 5000) => { for (const until = time + ms; time < until; time += 16) g.frame(); };
const press = (g, ...buttons) => { for (const b of buttons) { time += 1000; g.press(b); wait(g); } };
const NEARLY = [[[5, 4, 3], [2, 1, 5], [4, 3, 6], [1, 5, 2], [6, 4, 1], [3, 2]], 5, 4, 500, 60, 0, 12345];   // one free place, and after it no row takes the 16

{ // the first game explains itself, and a press that comes too early doesn't close the page
  stored = null; const g = make(); assert.equal(g.mode, 'menu'); time += 1000; g.press('start'); assert.equal(g.note, 'rules');
  time += 100; g.press('start'); assert.equal(g.note, 'rules'); time += 600; g.press('start'); assert.equal(g.note, ''); assert.equal(g.dial.drops, 0);
  press(g, 'start'); assert.equal(g.dial.drops, 1); const h = make(); assert.equal(h.mode, 'play'); assert.equal(h.note, ''); assert.deepEqual(h.dial.pack(), g.dial.pack());
}
{ // "Start again" asks first, and moving on takes the question back
  const g = make(); press(g, 'back', 'down', 'start'); assert.ok(g.asked); press(g, 'up'); assert.ok(!g.asked); press(g, 'down', 'start'); const before = g.dial;
  press(g, 'start'); assert.notEqual(g.dial, before); assert.equal(g.mode, 'play'); assert.equal(g.dial.drops, 0);
}
{ // the daily game is the same for everyone, waits beside the free one, and ends with its day
  const g = make(); press(g, 'start', 'back', 'down', 'down', 'start'); assert.deepEqual([g.mode, g.selected], ['menu', 0]);
  press(g, 'down', 'start'); assert.equal(g.dial.day, 20261223); assert.deepEqual([g.dial.now, g.dial.next], [games[0][1], games[0][2]]);
  press(g, 'start', 'start', 'back', 'down', 'down', 'start'); assert.deepEqual([g.mode, g.selected], ['menu', 1]); const score = g.dial.score; assert.equal(g.waiting(true), score);
  const next = make({ today: () => 20261224 }); assert.equal(next.waiting(true), -1); assert.equal(next.day, 20261223); assert.equal(next.dayBest, score); assert.ok(next.waiting(false) >= 0);
}
{ // the end of a game counts once, and an early press doesn't run into the next game
  stored = null; const g = make(); g.seen = true; g.begin(false); g.dial = g.games[0] = Dial.unpack(NEARLY); g.aim = 5; time += 1000; g.press('start'); time += 200; g.frame(); assert.equal(g.movement, 'end');
  g.press('start'); assert.equal(g.mode, 'over'); g.press('start'); assert.equal(g.mode, 'over'); assert.ok(g.record && g.newBiggest); assert.equal(g.best, 500); assert.equal(g.games[0], null);
  time += 700; g.press('start'); assert.equal(g.mode, 'play'); assert.equal(g.dial.drops, 0); assert.equal(make().best, 500);
}
{ // closed while "no room left" is showing: the game is over the next time, too
  stored = null; const g = make(); g.seen = true; g.begin(false); g.dial = g.games[0] = Dial.unpack(NEARLY); g.aim = 5; time += 1000; g.press('start'); g.leave(); const h = make(); assert.equal(h.mode, 'menu'); assert.equal(h.best, 500); assert.equal(h.waiting(false), -1);
}
const later = g => { const d = g.dial.copy(); if (['fly', 'join'].includes(g.movement)) while (d.join()); return d; }; // the dial after the move that is under way
{ // closed in the middle of a move: the kept game is one move on, and the one on the screen isn't touched
  let mid = 0, ends = 0, pick = 5; const any = n => (pick = pick * 48271 % 2147483647) % n;
  for (let k = 0; k < 4000; k++) {
    stored = null; const g = make({ random: () => any(1e6) / 1e6 }); g.seen = true; g.begin(k % 3 === 0);
    if (k % 2) { const [stacks, now, next, score, drops, , seed] = k % 4 === 1 ? NEARLY : games[any(games.length)]; g.dial = g.games[k % 3 === 0 ? 1 : 0] = Dial.unpack([stacks, now, next, score, drops, g.dial.day, seed]); g.aim = k % 4 === 1 ? 5 : 0; }
    for (let i = any(12); i >= 0 && g.mode === 'play'; i--) { time += any(200); g.frame(); if (g.mode === 'play' && !g.skip()) g.shoot(k % 4 === 1 ? 5 : any(6)); }
    for (let i = any(9); i > 0; i--) { time += any(120); g.frame(); } if (g.mode !== 'play') continue;
    const d = later(g), state = JSON.stringify({ ...g }); if (JSON.stringify(d.pack()) !== JSON.stringify(g.dial.pack())) mid++;
    g.leave(); assert.equal(JSON.stringify({ ...g }), state); const h = make();
    if (d.isOver()) { ends++; assert.equal(h.mode, 'menu'); assert.equal(h.best, d.score); assert.equal(h.waiting(d.day > 0), -1); } else { assert.equal(h.mode, 'play'); assert.deepEqual(h.dial.pack(), d.pack()); }
    wait(g); assert.deepEqual(g.dial.pack(), d.pack()); assert.equal(g.mode, d.isOver() ? 'over' : 'play'); if (d.isOver()) assert.deepEqual([g.best, g.biggest, g.dayBest], [h.best, h.biggest, h.dayBest], 'counted once');
  }
  assert.ok(mid > 300 && ends > 50, `${mid} ${ends}`);
}
{ // from the middle of a move to a position to try: the game that waits has its move done
  stored = null; const g = make(); g.seen = true; g.begin(false); g.dial = g.games[0] = Dial.unpack([[[3, 2], [], [], [], [], []], 2, 1, 0, 5, 0, 99]); g.aim = 0; g.press('start'); g.jump(Game.POSITIONS.goal); assert.deepEqual(g.games[0].stacks[0], [4]); assert.deepEqual(JSON.parse(stored).games[0][0][0], [4]);
}
{ // the first 2048 gets a page, the second one doesn't
  stored = null; const g = make(); g.seen = true; g.begin(false); g.dial = g.games[0] = Dial.unpack([[[10, 3], [2], [], [], [], []], 3, 1, 900, 60, 0, 5]); g.dial.now = 10; g.aim = 1; g.dial.stacks[1] = []; g.dial.stacks[0] = [10];
  press(g, 'start'); assert.equal(g.dial.biggest(), 11); assert.equal(g.note, 'goal'); press(g, 'start'); assert.equal(g.note, ''); assert.equal(g.mode, 'play');
  g.dial.stacks = [[11, 10], [], [], [], [], []]; g.dial.now = 10; g.aim = 0; press(g, 'start'); assert.equal(g.note, '');
}
{ // a position to try leaves records and waiting games alone
  stored = null; const g = make(); g.seen = true; g.begin(false); press(g, 'start'); const mine = g.dial.pack(), kept = JSON.parse(stored); g.jump(NEARLY); g.aim = 5; press(g, 'start'); assert.equal(g.mode, 'over'); assert.ok(!g.record);
  assert.deepEqual([g.best, g.biggest], [0, 0]); press(g, 'start'); assert.deepEqual(g.dial.pack(), NEARLY); press(g, 'back', 'down', 'down', 'start', 'start'); assert.deepEqual(g.dial.pack(), mine); assert.deepEqual(JSON.parse(stored).games, kept.games);
}
{ // the page's positions are what its buttons say
  stored = null; const g = make(); g.seen = true; g.jump(Game.POSITIONS.goal); assert.ok(Dial.isGame(Game.POSITIONS.goal)); g.aim = 2; press(g, 'start'); assert.equal(g.dial.biggest(), 11); assert.equal(g.note, 'goal');
  assert.ok(Dial.isGame(Game.POSITIONS.full)); assert.equal(Game.POSITIONS.full[0].flat().length, 17); assert.ok(!Dial.unpack(Game.POSITIONS.full).findPair() && !Dial.unpack(Game.POSITIONS.goal).findPair());
}
{ // what can't be read is left aside
  for (const broken of ['5', '"x"', '[]', '{}', 'null', '{"games":7}', '{"games":[[1,2],{}],"last":0}', '{"last":"length","games":[null,null]}', '{"best":"a","biggest":-3,"seen":1,"games":[[[[1],[2],[3],[],[],[99]],1,1,0,0,0,1],null],"last":0}', JSON.stringify({ games: [[[[1, 2, 3, 4], [], [], [], [], []], 1, 1, 0, 0, 0, 1], null], last: 0 })]) {
    stored = broken; const g = make(); assert.equal(g.mode, 'menu', broken); assert.deepEqual([g.best, g.biggest, g.day, g.dayBest], [0, 0, 0, 0]); press(g, 'start'); assert.equal(g.mode, 'play');
  }
}
console.log('presses: all situations as on the watch');

// ---- 3. random presses --------------------------------------------------------------------------------------------------------
let seed = 7; const any = n => (seed = seed * 48271 % 2147483647) % n; stored = null;
let g = make({ random: () => any(1e6) / 1e6 }), overs = 0, closed = 0;
for (let i = 0; i < 300000; i++) {
  time += [0, 10, 40, 150, 400, 1500][any(6)]; const was = g.mode, x = any(100);
  if (x < 40) g.press(['up', 'down', 'start', 'start', 'start', 'back', 'menu'][any(any(4) ? 5 : 7)]);
  else if (x < 75 && g.mode === 'play') { if (!g.skip()) g.shoot(any(6)); }            // a click or a tap
  else if (x < 78 && ['menu', 'pause'].includes(g.mode)) g.choose(any(3));
  else if (x < 80 && any(40) === 0) g.jump(NEARLY);
  else if (x < 81) { g.leave(); if (any(2)) { const old = g, d = g.mode === 'play' && !g.practice && later(g); g = make({ random: old.random }); closed++; if (!d || !d.isOver()) for (const k of ['best', 'biggest', 'day', 'dayBest', 'seen']) assert.equal(g[k], old[k]); if (d) assert.deepEqual([g.mode, g.dial?.pack()], d.isOver() ? ['menu', undefined] : ['play', d.pack()]); } }
  else g.frame();
  if (g.mode === 'over' && was !== 'over') overs++;
  assert.ok(['menu', 'play', 'pause', 'over', 'help'].includes(g.mode) && g.selected >= 0 && g.selected < 3 && g.aim >= 0 && g.aim < 6 && (g.mode !== 'help' || g.page >= 0));
  if (g.dial) { assert.ok(Dial.isGame(g.dial.pack())); if (g.mode === 'play' && !g.movement) assert.ok(!g.dial.isOver() && !g.dial.findPair()); }
}
console.log(`random: 300,000 presses, ${overs} games to their end, the page closed ${closed} times, no errors`);
