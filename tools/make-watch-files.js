/* Writes monkey.jungle, test.jungle, demo.jungle and the launcher icons (resources-icon/<size>), from the products in
   manifest.xml and the SDK's device files. Run it after adding a watch: node tools/make-watch-files.js */
const fs = require('fs'), path = require('path'), os = require('os'), root = path.join(__dirname, '..');
const devices = path.join(os.homedir(), 'Library/Application Support/Garmin/ConnectIQ/Devices');
const ids = [...fs.readFileSync(path.join(root, 'manifest.xml'), 'utf8').matchAll(/product id="([^"]+)"/g)].map(m => m[1]);
const icon = fs.readFileSync(path.join(root, 'tools/launcher_icon.svg'), 'utf8'), sizes = new Set(), widths = new Set();
const has = (id, text) => fs.readdirSync(path.join(devices, id)).some(f => /\.(mss|xml|json)$/.test(f) && fs.readFileSync(path.join(devices, id, f), 'utf8').includes(text));
const lines = ids.map(id => {
  const about = JSON.parse(fs.readFileSync(path.join(devices, id, 'compiler.json'), 'utf8')), { width, height } = about.launcherIcon, size = `${width}x${height}`;
  sizes.add(size); widths.add(about.resolution.width);
  return [id, `resources;${has(id, 'hint_button_right_top') ? 'resources-hints' : 'resources-nohints'};resources-icon/${size};resources-digits/${about.resolution.width}`];
});
fs.rmSync(path.join(root, 'resources-icon'), { recursive: true, force: true });
for (const s of sizes) {
  const dir = path.join(root, 'resources-icon', s, 'drawables'), [w, h] = s.split('x'); fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'launcher_icon.svg'), icon.replace(/width="\d+" height="\d+"/, `width="${w}" height="${h}"`));
  fs.writeFileSync(path.join(dir, 'drawables.xml'), '<drawables>\n    <bitmap id="LauncherIcon" filename="launcher_icon.svg" />\n</drawables>\n');
}
const missing = [...widths].filter(w => !fs.existsSync(path.join(root, 'resources-digits', String(w))));
if (missing.length) console.log('no digits yet for screens of', missing.join(', '), 'pixels: run node tools/make-digits.js');
fs.writeFileSync(path.join(root, 'monkey.jungle'), `# Made by tools/make-watch-files.js, which knows each watch's icon size, its screen size (for the digits) and whether it has
# Garmin's button hints.
project.manifest = manifest.xml

# Only compile the app's own sources (the default would pick up every .mc file in the tree).
base.sourcePath = source

# The demo (:demo) stays out of real builds; demo.jungle swaps it in.
base.excludeAnnotations = demo

${lines.map(([id, p]) => `${id}.resourcePath = ${p}`).join('\n')}
`);
fs.writeFileSync(path.join(root, 'test.jungle'), '# Made by tools/make-watch-files.js. Added to monkey.jungle by ./build.sh test: games recorded by tools/rules.c.\n'
  + lines.map(([id]) => `${id}.resourcePath = $(${id}.resourcePath);resources-test`).join('\n') + '\n');
fs.writeFileSync(path.join(root, 'demo.jungle'), '# Added to monkey.jungle by ./build.sh demo: the game plays by itself.\nbase.excludeAnnotations = nodemo\n');
console.log(ids.length, 'watches,', sizes.size, 'icon sizes,', widths.size, 'screen sizes,', lines.filter(l => l[1].includes('nohints')).length, 'without button hints');
