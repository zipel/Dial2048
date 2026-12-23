/* The drawn watch: its screen, a canvas with the 454 x 454 pixels of a fēnix 8 47 mm, text in the watch's own letters, lists, and the
   five buttons, keys, mouse and taps. The same file is in Dial 2048 and Mancala, as source/Sheet.mc is on the watch. */
const Watch = (() => {
  const SIZE = 454, M = SIZE / 2, SMALL = 31, LARGE = 52;    // the text sizes that a fēnix 8 uses in these games
  const $ = id => document.getElementById(id), cv = $('screen'), c = cv.getContext('2d');
  const finger = matchMedia('(pointer: coarse)').matches, still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let ratio = 1, list = null;

  // ---- drawing ------------------------------------------------------------------------------------------------------------

  function clean() {
    const size = Math.round((cv.clientWidth || 340) * Math.min(3, devicePixelRatio || 1));
    if (cv.width !== size || cv.height !== size) cv.width = cv.height = size;      // a new canvas is 300 x 150
    ratio = size / SIZE;
    list = null;
    c.setTransform(ratio, 0, 0, ratio, 0, 0);
    c.fillStyle = '#000';
    c.fillRect(0, 0, SIZE, SIZE);
  }

  function disc(x, y, r, color) {
    c.fillStyle = color;
    c.beginPath();
    c.arc(x, y, r, 0, 7);
    c.fill();
  }

  function slab(left, top, w, h, r, color) {
    c.fillStyle = color;
    c.beginPath();
    if (c.roundRect) c.roundRect(left, top, w, h, r);
    else c.rect(left, top, w, h);                            // Safari before 16
    c.fill();
  }

  const shapes = new Map(), NOTHING = [0, ''];
  const width = (s, size, font = LETTERS.text) => [...String(s)].reduce((sum, sign) => sum + (font.signs[sign] || NOTHING)[0], 0) * size / font.em;

  // Text round this point.
  function write(s, x, y, size, color, font = LETTERS.text) {
    const k = size / font.em, base = font === LETTERS.digits ? font.cap / 2 : (font.up - font.down) / 2;
    let at = x - width(s, size, font) / 2;
    c.save();
    c.fillStyle = color;
    for (const sign of String(s)) {
      const [wide, path] = font.signs[sign] || NOTHING;
      if (!shapes.has(path)) shapes.set(path, new Path2D(path));
      c.setTransform(ratio * k, 0, 0, ratio * k, ratio * at, ratio * (y + base * k));
      c.fill(shapes.get(path));
      at += wide * k;
    }
    c.restore();
  }

  // A line in the middle, smaller if the round screen has no room for it, also beside the sign for the Start button.
  function line(s, y, size, color) {
    for (; size > 20; size--) {
      const edge = Math.abs(y - M) + size * 0.39, room = 2 * Math.sqrt(Math.max(0, M * M - edge * edge)) - 10;
      if (width(s, size) <= (y > 80 && y < 155 ? Math.min(room, 336) : room)) break;
    }
    write(s, M, y, size, color);
  }

  // Garmin's sign for the Start button: a short arc at the edge of the screen, next to it.
  function startHint() {
    c.lineCap = 'round';
    for (const [w, color] of [[17, '#000'], [7, '#fff']]) {
      c.strokeStyle = color;
      c.lineWidth = w;
      c.beginPath();
      c.arc(M, M, 217, -0.65, -0.4);
      c.stroke();
    }
  }

  function rows(items, chosen, top) {
    list = { top, size: items.length };
    items.forEach((s, i) => {
      const y = top + 48 * i;
      if (i === chosen) slab(62, y - 22, 330, 44, 16, '#26304a');
      write(s, M, y, SMALL, i === chosen ? '#fff' : '#a9b2c3');
    });
    startHint();
  }

  // The row of the list at this height, or -1.
  function rowAt(y, from = list) {
    const i = from ? Math.floor((y - from.top) / 48 + 0.5) : -1;
    return i >= 0 && from && i < from.size ? i : -1;
  }

  // ---- buttons, keys, mouse and taps ----------------------------------------------------------------------------------------

  // The game: paint() draws it, busy() is true while something moves, press(button), click(x, y, with a mouse or not), and leave()
  // when the page goes away, perhaps for good.
  let game = null, raf = 0;
  const watch = { SIZE, M, SMALL, LARGE, c, $, finger, still, disc, slab, width, write, line, startHint, rows, rowAt, show, start, say, focus, mouse: null }; // mouse: where it points, until a key is used

  function show() {
    cancelAnimationFrame(raf);
    raf = 0;
    clean();
    cv.style.cursor = game.paint() ? 'pointer' : 'default';  // true if there is something to click under the mouse
    if (game.busy()) raf = requestAnimationFrame(show);
  }

  function use(button) {
    watch.mouse = null;
    game.press(button);
    show();
  }

  function say(text) {
    if ($('say').textContent !== text) $('say').textContent = text;
  }

  function focus() {
    cv.focus({ preventScroll: true });
    $('watch').scrollIntoView({ block: 'nearest', behavior: still ? 'auto' : 'smooth' });
  }

  // Q, A, P and L lie like the watch's buttons.
  const KEYS = { KeyQ: 'up', KeyA: 'down', KeyP: 'start', KeyL: 'back', ArrowUp: 'up', ArrowLeft: 'up', ArrowDown: 'down', ArrowRight: 'down',
    Enter: 'start', NumpadEnter: 'start', Space: 'start', Backspace: 'back', Escape: 'menu' };

  function listen() {
    addEventListener('keydown', e => {
      const button = KEYS[e.code];
      if (!button || e.ctrlKey || e.metaKey || e.altKey) return;
      if (e.target.closest?.('button, a') && ['Enter', 'NumpadEnter', 'Space'].includes(e.code)) return;    // that presses the button on the page
      e.preventDefault();
      if (e.repeat && !e.code.startsWith('Arrow')) return;   // holding a key is one press, as on the watch
      const el = $('b-' + (button === 'menu' ? 'back' : button));
      el.classList.add('on');
      setTimeout(() => el.classList.remove('on'), 110);
      use(button);
    });
    for (const button of ['up', 'down', 'start', 'back']) {
      const el = $('b-' + button);
      let timer = 0, held = false;
      el.addEventListener('pointerdown', () => {
        held = false;
        if (button === 'up') timer = setTimeout(() => { held = true; use('menu'); }, 550);        // holding Up is the menu button
      });
      for (const name of ['pointerup', 'pointerleave', 'pointercancel']) el.addEventListener(name, () => clearTimeout(timer));
      el.addEventListener('click', e => {
        if (!held) use(button);
        held = false;
        if (e.detail) cv.focus({ preventScroll: true });     // or Enter would press this button again
      });
      el.addEventListener('contextmenu', e => e.preventDefault());
    }
    let down = null;
    const spot = e => {
      const r = cv.getBoundingClientRect();
      return { x: (e.clientX - r.left) / r.width * SIZE, y: (e.clientY - r.top) / r.height * SIZE };
    };
    cv.addEventListener('pointermove', e => {
      if (e.pointerType !== 'mouse') return;
      watch.mouse = spot(e);
      show();
    });
    cv.addEventListener('pointerleave', () => {
      if (!watch.mouse) return;
      watch.mouse = null;
      show();
    });
    cv.addEventListener('pointerdown', e => { down = e.button ? null : spot(e); });
    cv.addEventListener('pointercancel', () => { down = null; });
    cv.addEventListener('pointerup', e => {
      const from = down, to = spot(e), mouse = e.pointerType === 'mouse';
      down = null;
      if (!from) return;
      const dx = to.x - from.x, dy = to.y - from.y;
      if (Math.hypot(dx, dy) < 40) {
        watch.mouse = mouse ? to : null;
        game.click(to.x, to.y, mouse);
        show();
      } else if (!mouse && dx > 60 && Math.abs(dy) < dx / 2) {
        use('back');            // a swipe to the right, as everywhere on the watch
      }
    });
    addEventListener('pagehide', () => game.leave());
    addEventListener('pageshow', () => show());              // also back from another page, as it was left
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) game.leave();
      else show();
    });
    new ResizeObserver(() => show()).observe(cv);
  }

  function start(it) {
    game = it;
    listen();
    show();
  }

  return watch;
})();
