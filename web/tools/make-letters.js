/* Writes src/letters.js, the watch's letters as outlines, and src/title.svg, the name of the game. So the page looks the same everywhere and
   loads no fonts. Roboto Regular is what a fēnix 8 writes with, Roboto Condensed Bold has the game's digits. Both come with the Connect IQ
   SDK's device files and are under the Apache License 2.0. But for the title, the same file is in Dial 2048 and Mancala.
   Run: node web/tools/make-letters.js */
const fs = require('fs'), os = require('os'), path = require('path');
const folder = path.join(os.homedir(), 'Library/Application Support/Garmin/ConnectIQ/Fonts');
const abc = 'abcdefghijklmnopqrstuvwxyz', SETS = { text: ['Roboto-Regular.ttf', " !'+,-.0123456789:?" + abc.toUpperCase() + abc], digits: ['RobotoCondensed-Bold.ttf', '0123456789K'] };
const TITLE = ['Dial 2048', 'RobotoCondensed-Bold.ttf'];

function readFont(file) {
  const d = fs.readFileSync(path.join(folder, file)), t = {}, u16 = p => d.readUInt16BE(p), i16 = p => d.readInt16BE(p);
  for (let i = 0; i < u16(4); i++) t[d.toString('latin1', 12 + 16 * i, 16 + 16 * i)] = d.readUInt32BE(20 + 16 * i);
  let map = 0;
  for (let i = 0; i < u16(t.cmap + 2); i++) { const at = t.cmap + d.readUInt32BE(t.cmap + 8 + 8 * i); if (u16(at) === 4) map = at; }
  const segments = u16(map + 6) / 2, wides = u16(t.hhea + 34), long = i16(t.head + 50);
  const glyph = sign => {
    const code = sign.charCodeAt(0);
    for (let i = 0; i < segments; i++) {
      const end = u16(map + 14 + 2 * i), start = u16(map + 16 + 2 * (segments + i)); if (code < start || code > end) continue;
      const delta = u16(map + 16 + 2 * (2 * segments + i)), at = map + 16 + 2 * (3 * segments + i), range = u16(at);
      return (range ? u16(at + range + 2 * (code - start)) + delta : code + delta) & 0xffff;
    }
    throw new Error(`${file} has no ${sign}`);
  };
  const place = g => t.glyf + (long ? d.readUInt32BE(t.loca + 4 * g) : 2 * u16(t.loca + 2 * g));
  function contours(g) {                // lists of points: x, y, on the curve or not
    const at = place(g), n = i16(at); if (at === place(g + 1)) return [];
    let p = at + 10; const out = [];
    if (n < 0) for (let flags = 32; flags & 32;) {         // put together from other glyphs, such as the dot and the stem of an i
      flags = u16(p); const part = u16(p + 2), words = flags & 1, dx = words ? i16(p + 4) : d.readInt8(p + 4), dy = words ? i16(p + 6) : d.readInt8(p + 5);
      if (!(flags & 2) || flags & 0xc8) throw new Error('a glyph with parts that are turned or scaled');
      p += words ? 8 : 6; out.push(...contours(part).map(c => c.map(([x, y, on]) => [x + dx, y + dy, on])));
    }
    if (n < 0) return out;
    const ends = Array.from({ length: n }, (_, i) => u16(p + 2 * i)), count = ends[n - 1] + 1, flags = []; p += 2 * n; p += 2 + u16(p);
    while (flags.length < count) { const f = d[p++]; flags.push(f); if (f & 8) for (let k = d[p++]; k > 0; k--) flags.push(f); }
    const axis = (short, same) => { let v = 0; return flags.map(f => { if (f & short) v += f & same ? d[p++] : -d[p++]; else if (!(f & same)) { v += i16(p); p += 2; } return v; }); };
    const xs = axis(2, 16), ys = axis(4, 32); let from = 0;
    for (const end of ends) { out.push(flags.slice(from, end + 1).map((f, i) => [xs[from + i], ys[from + i], f & 1])); from = end + 1; }
    return out;
  }
  function outline(g) {                 // as an SVG path, downwards, from the baseline
    let s = '';
    for (const c of contours(g)) {
      const mid = (a, b) => [Math.round((a[0] + b[0]) / 2), Math.round((a[1] + b[1]) / 2), 1], first = c.findIndex(q => q[2]);
      const points = first < 0 ? [mid(c[0], c[1]), ...c.slice(1), c[0]] : [...c.slice(first), ...c.slice(0, first)]; points.push(points[0]);
      let at = points[0], bend = null; const to = (a, b) => `${b[0] - a[0]} ${a[1] - b[1]}`; s += `M${at[0]} ${-at[1]}`;
      const go = q => { s += bend ? `q${to(at, bend)} ${to(at, q)}` : q[1] === at[1] ? `h${q[0] - at[0]}` : q[0] === at[0] ? `v${at[1] - q[1]}` : `l${to(at, q)}`; at = q; bend = null; };
      for (const q of points.slice(1)) { if (q[2]) go(q); else { if (bend) go(mid(bend, q)); bend = q; } }
      s += 'z';
    }
    return s.replace(/ -/g, '-');
  }
  return { up: i16(t.hhea + 4), down: -i16(t.hhea + 6), em: u16(t.head + 18), cap: i16(t['OS/2'] + 88), glyph, outline, wide: g => u16(t.hmtx + 4 * Math.min(g, wides - 1)) };
}

const out = {};
for (const [name, [file, signs]] of Object.entries(SETS)) {
  const f = readFont(file); out[name] = { em: f.em, up: f.up, down: f.down, cap: f.cap, signs: {} };
  for (const s of new Set(signs)) out[name].signs[s] = [f.wide(f.glyph(s)), f.outline(f.glyph(s))];
}
const text = `/* Made by tools/make-letters.js: outlines of Roboto Regular and of the digits of Roboto Condensed Bold. Copyright Google,
   Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0). For each sign: its width and its shape. */
const LETTERS = ${JSON.stringify(out)};
`;
fs.writeFileSync(path.join(__dirname, '../src/letters.js'), text);
{ // as high as a capital, its colour is that of the text around it
  const [name, file] = TITLE, f = readFont(file); let at = 0;
  const shapes = [...name].map(c => { const g = f.glyph(c), one = `<path transform="translate(${at})" d="${f.outline(g)}"/>`; at += f.wide(g); return one; }).join('');
  fs.writeFileSync(path.join(__dirname, '../src/title.svg'), `<svg xmlns="http://www.w3.org/2000/svg" class="title" viewBox="0 ${-f.cap} ${at} ${f.cap}" fill="currentColor" role="img" aria-label="${name}" overflow="visible">${shapes}</svg>\n`);
}
console.log('src/letters.js', Math.round(text.length / 1024) + ' KB,', Object.values(out).map(f => Object.keys(f.signs).length + ' signs').join(', '));
