/* Draws the bold, narrow digits of the game for every screen size: resources-digits/<width>/fonts. Needs Google Chrome.
   Run it after adding a watch with a new screen size: node tools/make-digits.js
   The font is Roboto Condensed Bold (Apache License 2.0), which comes with the Connect IQ SDK's device files. A font here is as
   high as its digits, with no empty space above or below, so centred numbers really are in the middle. */
const fs = require('fs'), path = require('path'), os = require('os'), { execFileSync } = require('child_process'), root = path.join(__dirname, '..');
const garmin = path.join(os.homedir(), 'Library/Application Support/Garmin/ConnectIQ'), chrome = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const SIZES = { S: 27, M: 34, L: 45, XL: 58 }, SIGNS = '0123456789K'; // sizes on a screen of 454 pixels
const ids = [...fs.readFileSync(path.join(root, 'manifest.xml'), 'utf8').matchAll(/product id="([^"]+)"/g)].map(m => m[1]);
const widths = [...new Set(ids.map(id => JSON.parse(fs.readFileSync(path.join(garmin, 'Devices', id, 'compiler.json'), 'utf8')).resolution.width))].sort((a, b) => a - b);
const jobs = widths.flatMap(w => Object.entries(SIZES).map(([name, size]) => ({ w, name, px: size * w / 454 })));
const ttf = fs.readFileSync(path.join(garmin, 'Fonts/RobotoCondensed-Bold.ttf')).toString('base64');
const page = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'digits-')), 'digits.html');
fs.writeFileSync(page, `<style>@font-face{font-family:D;src:url(data:font/ttf;base64,${ttf})}</style><body><script>
document.fonts.load('20px D').then(() => { const out = ${JSON.stringify(jobs)}.map(j => {
  const c = document.createElement('canvas'), g = c.getContext('2d'); g.font = j.px + 'px D';
  const cap = g.measureText('H').actualBoundingBoxAscent, high = Math.round(cap) + 2; let x = 0; const signs = [...'${SIGNS}'].map(s => {
    const wide = g.measureText(s).width, step = Math.round(wide), at = { s, x, wide, step }; x += step + 3; return at; });
  c.width = x; c.height = high; g.fillRect(0, 0, x, high); g.font = j.px + 'px D'; g.fillStyle = '#fff'; // on black: the compiler takes the edges from the brightness, not from the transparency
  for (const s of signs) g.fillText(s.s, s.x + 1 + (s.step - s.wide) / 2, 1 + (high - 2 + cap) / 2);
  return { ...j, high, signs, total: x, png: c.toDataURL().split(',')[1] }; });
  document.body.innerHTML = '<pre>' + JSON.stringify(out) + '</pre>'; });
</script>`);
const dom = execFileSync(chrome, ['--headless=new', '--disable-gpu', '--virtual-time-budget=5000', '--dump-dom', 'file://' + page], { maxBuffer: 1 << 27, stdio: ['ignore', 'pipe', 'ignore'] }).toString();
const fonts = JSON.parse(dom.match(/<pre>(.*?)<\/pre>/s)[1]);
fs.rmSync(path.join(root, 'resources-digits'), { recursive: true, force: true });
for (const f of fonts) {
  const dir = path.join(root, 'resources-digits', String(f.w), 'fonts'), file = 'digits_' + f.name.toLowerCase(); fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, file + '.png'), Buffer.from(f.png, 'base64'));
  fs.writeFileSync(path.join(dir, file + '.fnt'), `info face="Digits${f.name}" size=${f.high} bold=1 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0
common lineHeight=${f.high} base=${f.high - 1} scaleW=${f.total} scaleH=${f.high} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4
page id=0 file="${file}.png"
chars count=${f.signs.length}
${f.signs.map(s => `char id=${s.s.charCodeAt(0)} x=${s.x} y=0 width=${s.step + 2} height=${f.high} xoffset=-1 yoffset=0 xadvance=${s.step} page=0 chnl=15`).join('\n')}
`);
}
for (const w of widths) fs.writeFileSync(path.join(root, 'resources-digits', String(w), 'fonts/fonts.xml'), `<!-- Made by tools/make-digits.js -->
<fonts>
${Object.keys(SIZES).map(n => `    <font id="Digits${n}" filename="digits_${n.toLowerCase()}.fnt" antialias="true" />`).join('\n')}
</fonts>
`);
console.log(fonts.length, 'fonts for screens of', widths.join(', '), 'pixels');
