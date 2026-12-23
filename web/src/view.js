/* Draws the game, like source/GameView.mc on the watch, and starts it. */
{
  const { c, M, SMALL, LARGE, $, disc, slab, write, line, rows, rowAt, startHint } = Watch;
  const INK = '#fff', SOFT = '#a9b2c3', DIM = '#4a5163', GOLD = '#ffcf33', RED = '#ff4b4b', GREEN = '#7ed957', BUTTON = '#2c6fc4', EMPTY = '#191c26';
  const TILES = ['#44557c', '#2c6fc4', '#159a9c', '#2fa84f', '#a6ce39', '#ffcf33', '#f78b1f', '#ec5030', '#d9256b', '#9a3fe0', '#ffffff', '#7cebff', '#ff8fd0'];
  const SIZES = [27, 34, 45, 58];                            // of digits
  const RIM = 225, RING = 60, GAP = 4, HUB = 45, TURN = Math.PI / 3; // the rim, the depth of a ring, the space between two places, the round middle

  const KEY = 'dial-2048';
  const read = () => { try { return JSON.parse(localStorage.getItem(KEY)); } catch { return null; } };
  const keep = x => { try { localStorage.setItem(KEY, JSON.stringify(x)); } catch { /* no storage: play without it */ } };
  const game = new Game({ read, write: keep });
  game.slow = Watch.still;

  // ---- shapes -------------------------------------------------------------------------------------------------------------

  // The point at this distance from the middle; 0 is up, clockwise.
  const point = (r, a) => [M + r * Math.sin(a), M - r * Math.cos(a)];
  // Half the angle of a place at this distance, this far from the border.
  const reach = (r, off) => TURN / 2 - Math.asin(off / r);

  // One place on the dial: a piece of a ring with round corners.
  function shape(spoke, ring) {
    const outer = RIM - RING * ring, inner = outer - RING + GAP, round = 10, off = GAP / 2, mid = spoke * TURN, up = mid - Math.PI / 2, p = new Path2D();
    const corner = (r, way, along) => {
      const sharp = point(r, mid + way * reach(r, off)), side = r === outer ? r - round : r + round;
      const flat = point(r, mid + way * reach(r, off + round)), edge = point(side, mid + way * reach(side, off));
      if (along) p.quadraticCurveTo(...sharp, ...edge);      // from the round edge to the straight one, or back
      else { p.lineTo(...edge); p.quadraticCurveTo(...sharp, ...flat); }
    };
    const a = reach(outer, off + round), b = reach(inner, off + round);
    p.arc(M, M, outer, up - a, up + a);
    corner(outer, 1, true);
    corner(inner, 1, false);
    p.arc(M, M, inner, up + b, up - b, true);
    corner(inner, -1, true);
    corner(outer, -1, false);
    p.closePath();
    return p;
  }
  const SHAPES = Array.from({ length: Dial.SPOKES }, (_, s) => Array.from({ length: Dial.RINGS }, (_, r) => shape(s, r)));
  const center = (spoke, ring) => point(RIM - RING * ring - (RING - GAP) / 2, spoke * TURN);

  function outline(spoke, ring, color, width) {
    c.strokeStyle = color;
    c.lineWidth = width;
    c.lineJoin = 'round';
    c.stroke(SHAPES[spoke][ring]);
  }

  // ---- numbers ------------------------------------------------------------------------------------------------------------

  // 2, 4, 8 ... From 16384 on as 16K, 32K.
  const number = value => value < 14 ? String(2 ** value) : 2 ** (value - 10) + 'K';
  const grouped = n => String(n).replace(/\B(?=(\d{3})+$)/g, ',');
  // The colour of 2, 4, 8 ... Beyond the last one they start again at the third.
  function tile(value) {
    let i = value - 1;
    while (i >= TILES.length) i -= TILES.length - 2;
    return TILES[Math.max(0, i)];
  }
  // Black or white, whichever is easier to read on this colour.
  function on(color) {
    const [r, g, b] = [1, 3, 5].map(i => parseInt(color.slice(i, i + 2), 16));
    return r * 30 + g * 59 + b * 11 > 14500 ? '#000' : '#fff';
  }
  const digits = (s, x, y, size, color) => write(s, x, y, SIZES[size], color, LETTERS.digits);

  function drawPlace(spoke, ring, value) {
    c.fillStyle = value ? tile(value) : EMPTY;
    c.fill(SHAPES[spoke][ring]);
    if (!value) return;
    const s = number(value), size = s.length < 3 ? 2 : 4 - s.length;
    digits(s, ...center(spoke, ring), size < 2 && spoke % 3 === 0 ? size + 1 : size, on(tile(value)));   // at 12 and 6 o'clock there is room for larger ones
  }

  // A number on its way.
  function drawBall(x, y, r, value) {
    disc(x, y, r + 3, '#000');
    disc(x, y, r, tile(value));
    digits(number(value), x, y, number(value).length < 3 ? 1 : 0, on(tile(value)));
  }

  function chip(x, y, value) {
    const s = number(value), w = s.length < 3 ? 34 : 44;
    slab(x - w, y - 28, 2 * w, 56, 12, tile(value));
    digits(s, x, y, s.length > 3 ? 1 : 2, on(tile(value)));
  }

  // ---- the dial -----------------------------------------------------------------------------------------------------------

  function drawDial() {
    const d = game.dial, moving = game.movement, t = moving ? game.progress() : 1, to = center(d.spoke, d.ring);
    const between = (from, k) => [from[0] + (to[0] - from[0]) * k, from[1] + (to[1] - from[1]) * k];
    for (let s = 0; s < Dial.SPOKES; s++) {
      for (let r = 0; r < Dial.RINGS; r++) {
        let value = d.stacks[s][r] || 0;
        if (s === d.spoke && r === d.ring) {
          if (moving === 'fly') value = d.gone.length ? d.gone[0][2] : 0;     // it isn't there yet
          else if (moving === 'join' && t < 0.5) value = d.gone[0][2];
        }
        drawPlace(s, r, value);
      }
    }
    if (moving === 'fly') drawBall(...between([M, M], t), 27, game.thrown);
    else if (moving === 'join' && t < 0.5) for (const [s, r, value] of d.gone) drawBall(...between(center(s, r), 2 * t), 24, value);
    else if (moving === 'join') outline(d.spoke, d.ring, INK, 4);
    else if (moving === 'bump') outline(game.aim, Dial.RINGS - 1, RED, 5);
    else if (!moving) drawChoice(d);
    drawHub(d, moving === 'end');
  }

  // The place where the number would land. Once every place is taken, thinner also the other rows that still take it.
  function drawChoice(d) {
    const full = d.isFull();
    for (let s = 0; s < Dial.SPOKES; s++) {
      if (!d.takes(s) || (!full && s !== game.aim)) continue;
      outline(s, Math.min(d.stacks[s].length, Dial.RINGS - 1), s === game.aim ? INK : SOFT, s === game.aim ? (full ? 7 : 4) : 2);
    }
  }

  // The number that is due, in a ring of the next one's colour, and a hand that points at the chosen row.
  function drawHub(d, over) {
    disc(M, M, HUB, '#000');
    if (!over) {
      const tip = d.stacks[game.aim].length < Dial.RINGS ? 10 : 0;            // shorter where a number lies next to the middle
      drawHand(18, tip + 4, '#000');
      drawHand(14, tip, d.takes(game.aim) ? INK : DIM);
    }
    drawDue(M, d.now, over ? '#000' : tile(d.next), over ? RED : tile(d.now));
  }

  function drawDue(y, value, ring, color) {
    disc(M, y, HUB, '#000');
    disc(M, y, HUB - 2, ring);
    disc(M, y, HUB - 7, '#000');
    disc(M, y, HUB - 9, color);
    digits(number(value), M, y, 3, on(color));
  }

  function drawHand(half, tip, color) {
    const foot = HUB - 4, a = game.aim * TURN;
    c.fillStyle = color;
    c.beginPath();
    c.moveTo(...point(HUB + 8 + tip, a));
    c.lineTo(...point(foot, a + half / foot));
    c.lineTo(...point(foot, a - half / foot));
    c.fill();
  }

  // ---- the other screens --------------------------------------------------------------------------------------------------

  function arrow(x, y, way) {
    c.fillStyle = INK;
    c.beginPath();
    c.moveTo(x + way * 19, y);
    c.lineTo(x - way * 3, y - 14);
    c.lineTo(x - way * 3, y + 14);
    c.fill();
    c.fillRect(x - (way > 0 ? 19 : 0), y - 4, 19, 8);
  }

  function button(s) {
    slab(117, 318, 220, 62, 31, BUTTON);
    write(s, M, 349, SMALL, INK);
    startHint();
  }

  // What matters for a first game.
  function drawRules() {
    chip(112, 86, 3);
    chip(192, 86, 3);
    arrow(258, 86, 1);
    chip(332, 86, 4);
    line('Equal numbers', 146, SMALL, INK);
    line('that touch join', 188, SMALL, INK);
    line('Make 2048 before', 238, SMALL, GOLD);
    line('the dial is full', 280, SMALL, GOLD);
    line(Watch.finger ? 'Tap where the' : 'Click where the', 330, SMALL, SOFT);
    line('number should go', 372, SMALL, SOFT);
    startHint();
  }

  function drawHelp() {
    if (game.page === 0) {
      drawRules();
    } else {
      drawDue(80, 2, tile(4), tile(2));
      line('Ring in the middle:', 146, SMALL, INK);
      line("the next number's color", 188, SMALL, INK);
      for (let i = 0; i < 3; i++) chip(94 + 74 * i, 256, 5 - 2 * i);
      arrow(306, 256, -1);
      drawBall(364, 256, 27, 1);
      line('A full row takes only', 320, SMALL, INK);
      line('the number at its end', 362, SMALL, INK);
      startHint();
    }
    for (let i = 0; i < Game.PAGES; i++) disc(M + 24 * i - 12 * (Game.PAGES - 1), 416, i === game.page ? 7 : 4, i === game.page ? GOLD : SOFT);
  }

  // The first 2048 of a game.
  function drawGoal() {
    line('2048!', 90, LARGE, GOLD);
    chip(M, 166, Game.GOAL);
    line('There is still room.', 232, SMALL, INK);
    line('How far can you get?', 276, SMALL, INK);
    button('Go on');
  }

  function drawMenu() {
    for (let s = 0; s < Dial.SPOKES; s++) disc(M + 30 * Math.sin(s * TURN), 62 - 30 * Math.cos(s * TURN), 12, tile(s + 3));
    disc(M, 62, 13, INK);
    line('Dial 2048', 134, LARGE, INK);
    rows(Game.MENU, game.selected, 206);
    const score = game.selected < 2 ? game.waiting(game.selected === 1) : -1;
    let note = '';
    if (score > 0) note = `Score: ${grouped(score)}`;
    else if (game.selected === 0 && game.best) note = `Best: ${grouped(game.best)}`;
    else if (game.selected === 1) note = game.day === game.today() ? `Today: ${grouped(game.dayBest)}` : 'New every day';
    line(note, 384, SMALL, GOLD);
  }

  function drawPause() {
    line(`Score: ${grouped(game.dial.score)}`, 84, LARGE, GOLD);     // above the sign for Start
    rows(game.asked ? Game.ASK : Game.PAUSE, game.selected, 184);
  }

  function drawOver() {
    const d = game.dial;
    line('No room left', 58, SMALL, SOFT);
    line(`Score: ${grouped(d.score)}`, 112, LARGE, INK);
    const note = game.practice ? 'A try-out, not counted' : game.record ? 'Your best yet' : d.day ? `Today: ${grouped(game.dayBest)}` : `Best: ${grouped(game.best)}`;
    line(note, 166, SMALL, game.record ? GREEN : SOFT);
    chip(M, 228, d.biggest());
    line(game.newBiggest ? 'Your biggest yet' : 'Biggest number', 282, SMALL, game.newBiggest ? GREEN : SOFT);
    button('Again');
  }

  // ---- mouse and taps -----------------------------------------------------------------------------------------------------

  // The row at this point, or -1 in the middle.
  function spokeAt(x, y) {
    if (Math.hypot(x - M, y - M) < HUB) return -1;
    return (Math.round(Math.atan2(x - M, M - y) / TURN) + Dial.SPOKES) % Dial.SPOKES;
  }

  function click(x, y) {
    if (game.mode === 'menu' || game.mode === 'pause') {
      const item = rowAt(y);
      if (item >= 0) game.choose(item);
    } else if (game.mode === 'over') {
      if (y > 300) game.press('start');
    } else if (game.mode === 'help') {
      game.press('start');
    } else if (!game.skip()) {
      const spoke = spokeAt(x, y);
      if (spoke >= 0) game.shoot(spoke);
    }
  }

  // The mouse turns the hand and moves through lists, before it clicks. True if a click would do something here.
  function follow({ x, y }) {
    if (game.mode === 'menu' || game.mode === 'pause') {
      const item = rowAt(y, game.mode === 'menu' ? { top: 206, size: Game.MENU.length } : { top: 184, size: Game.PAUSE.length });
      if (item >= 0) game.point(item);
      return item >= 0;
    }
    if (game.mode === 'over') return y > 300;
    if (game.mode === 'help' || game.note) return true;
    const spoke = spokeAt(x, y);
    if (spoke >= 0 && !game.movement) game.aim = spoke;
    return spoke >= 0 && game.dial.takes(spoke);
  }

  // ---- for screen readers -------------------------------------------------------------------------------------------------

  const HOURS = [12, 2, 4, 6, 8, 10].map(h => `${h} o'clock`);
  function tell() {
    const d = game.dial;
    if (game.mode === 'menu') return `Dial 2048. ${Game.MENU[game.selected]}`;
    if (game.mode === 'pause') return `Score ${d.score}. ${(game.asked ? Game.ASK : Game.PAUSE)[game.selected]}`;
    if (game.mode === 'over') return `No room left. Score ${d.score}. Biggest number ${2 ** d.biggest()}. Press Start to play again.`;
    if (game.mode === 'help') return game.page ? "The ring in the middle shows the next number's color. A full row takes only the number at its end." : 'Equal numbers that touch join. Make 2048 before the dial is full.';
    if (game.note === 'rules') return 'Equal numbers that touch join. Make 2048 before the dial is full. Press Start to begin.';
    if (game.note === 'goal') return '2048! There is still room. Press Start to go on.';
    if (game.movement) return '';
    const row = d.stacks[game.aim].map(v => 2 ** v).join(', ') || 'empty';
    return `${2 ** d.now}, then ${2 ** d.next}. Hand at ${HOURS[game.aim]}: ${row}${d.takes(game.aim) ? '' : ', full'}. Score ${d.score}.`;
  }

  // ---- start --------------------------------------------------------------------------------------------------------------

  const SCREENS = { menu: drawMenu, pause: drawPause, over: drawOver, help: drawHelp };
  function paint() {
    game.frame();
    const hot = Watch.mouse ? follow(Watch.mouse) : false;
    if (game.mode !== 'play') SCREENS[game.mode]();
    else if (game.note) (game.note === 'rules' ? drawRules : drawGoal)();
    else drawDial();
    const text = tell();
    if (text) Watch.say(text);
    return hot;
  }

  // The buttons on the page.
  $('tools').addEventListener('click', e => {
    const position = Game.POSITIONS[e.target.closest('button')?.dataset.position];
    if (!position) return;
    game.jump(position);
    Watch.show();
    Watch.focus();
  });

  Watch.start({ paint, busy: () => game.movement !== '', press: b => game.press(b), click, leave: () => game.leave() });
  window.dial2048 = { game, Watch };              // for tests in the browser's console
}
