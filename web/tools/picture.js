/* The big dial round the drawn watch, as an SVG: one piece for each number from 2 to 4096, clockwise from 1 o'clock, in the colours that they
   have on the watch, and empty places further out. 1000 units are the width of the drawn watch, 0 is its middle. */
const fs = require('fs'), path = require('path');
const LETTERS = eval(fs.readFileSync(path.join(__dirname, '../src/letters.js'), 'utf8') + ';LETTERS'), { em, cap, signs } = LETTERS.digits;
const TILES = ['#44557c', '#2c6fc4', '#159a9c', '#2fa84f', '#a6ce39', '#ffcf33', '#f78b1f', '#ec5030', '#d9256b', '#9a3fe0', '#ffffff', '#7cebff']; // as in src/view.js
const DARK = new Set([5, 6, 7, 11, 12]);                     // numbers in black, as on the watch
const xy = (r, a) => `${(r * Math.sin(a)).toFixed(1)} ${(-r * Math.cos(a)).toFixed(1)}`;

// A piece of a ring from r to R with round corners; the gap to the next piece stays as wide all along.
function piece(r, R, mid, half, gap, round) {
  const reach = (at, off) => half - Math.asin(off / at), g = gap / 2, p = (at, a) => xy(at, mid + a);
  const A = reach(R, g + round), a = reach(r, g + round);
  return `M${p(R, -A)}A${R} ${R} 0 0 1 ${p(R, A)}Q${p(R, reach(R, g))} ${p(R - round, reach(R - round, g))}L${p(r + round, reach(r + round, g))}Q${p(r, reach(r, g))} ${p(r, a)}`
    + `A${r} ${r} 0 0 0 ${p(r, -a)}Q${p(r, -reach(r, g))} ${p(r + round, -reach(r + round, g))}L${p(R - round, -reach(R - round, g))}Q${p(R, -reach(R, g))} ${p(R, -A)}z`;
}
const wide = s => [...s].reduce((sum, c) => sum + signs[c][0], 0);
// Text whose middle is at x and y.
function text(s, x, y, size) {
  let at = -wide(s) / 2; const shapes = [...s].map(c => { const one = `<path transform="translate(${at} ${cap / 2})" d="${signs[c][1]}"/>`; at += signs[c][0]; return one; }).join('');
  return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${(size / em).toFixed(4)})">${shapes}</g>`;
}

function picture() {
  const turn = Math.PI / 6, SIZES = [118, 118, 118, 118, 118, 118, 104, 92, 90, 76, 96, 96], far = // the pieces at 8 to 10 o'clock are the narrowest
    [[742, 1010, '#1c1d28'], [1024, 1380, '#1a1b25'], [1394, 1840, '#181922'], [1854, 2400, '#15161e']]; let out = '';
  for (const [r, R, color] of far) out += `<path fill="${color}" d="${Array.from({ length: 6 }, (_, i) => piece(r, R, i * 2 * turn, turn, 14, 34)).join('')}"/>`;
  for (let v = 1; v <= 12; v++) {
    const a = v * turn, x = 634 * Math.sin(a), y = -634 * Math.cos(a);
    out += `<path fill="${TILES[v - 1]}" d="${piece(546, 722, a, turn / 2, 13, 26)}"/><g${[2, 3, 4, 8, 9, 10].includes(v) ? ' class="edge"' : ''} fill="${DARK.has(v) ? '#000' : '#fff'}">${text(String(2 ** v), x, y, SIZES[v - 1])}</g>`;
  }
  return `<svg class="ring" viewBox="-722 -722 1444 1444" aria-hidden="true">${out}</svg>`;
}
// The same colours as a row, for screens that are too narrow for the big dial.
const key = () => TILES.slice(0, 11).map((color, i) => `<li style="background:${color};color:${DARK.has(i + 1) ? '#000' : '#fff'}">${2 ** (i + 1)}</li>`).join('');

module.exports = { picture, key };
