/* Puts src/ together into one file, index.html, that opens anywhere without a server. Run: node web/tools/build.js
   With the word preview it also makes preview.png, the picture that is shown when somebody shares the link (needs Google Chrome).
   The same file is in Dial 2048 and Mancala. */
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const web = path.join(__dirname, '..'), read = f => fs.readFileSync(path.join(web, f), 'utf8');
// <!-- name --> is a picture from tools/picture.js or title.svg, and for the preview also the page's style and its drawn watch
const piece = pattern => () => fill(read('src/page.html').match(pattern)[0]);
const parts = { ...require('./picture.js'), title: () => read('src/title.svg').trim(), style: piece(/<style>[^]*?<\/style>/), watch: piece(/<div class="watch"[^]*?<\/canvas>\s*<\/div>/) };
const fill = html => html.replace(/<!-- (\w+) -->/g, (_, name) => parts[name]()).replace(/<script src="([\w.]+)"><\/script>/g, (_, f) => `<script>\n${read('src/' + f).replace(/<\/script/g, '<\\/script')}</script>`);
const page = fill(read('src/page.html'));
fs.writeFileSync(path.join(web, 'index.html'), page);
console.log('index.html', Math.round(page.length / 1024) + ' KB');
if (process.argv.includes('preview')) {
  const file = path.join(web, 'preview-tmp.html');
  fs.writeFileSync(file, fill(read('tools/preview.html')));
  execFileSync('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files', '--window-size=1200,630', `--screenshot=${path.join(web, 'preview.png')}`, 'file://' + encodeURI(file)], { stdio: 'ignore' });
  fs.unlinkSync(file);
  console.log('preview.png', Math.round(fs.statSync(path.join(web, 'preview.png')).size / 1024) + ' KB');
}
