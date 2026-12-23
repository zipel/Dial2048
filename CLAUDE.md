# Dial 2048

A round 2048 for Garmin watches: numbers fly from the middle to the rim, equal ones that touch join. Free. Shared rules for all
apps are in `../CLAUDE.md`.

**This repo is public.** Keep personal details, business plans and notes about other developers out of every file and commit
message.

## Status (2026-12-23)

First version. All 118 products build without warnings, and the 67 unit tests pass in the simulator on the fēnix 8 47 mm and the
Forerunner 55. Looked at in the simulator on those two, the fēnix 5, fēnix 7, vívoactive 3 and Venu 3. **Nothing has been tried
on a real watch.** To find out there:

- How long does it take to draw the dial? `Game.slow` drops the flying when that takes over 90 ms.
- Does holding Up arrive as `KEY_MENU`, and a sideways swipe as Back?
- Are four digits large enough, and can the colours be told apart on a MIP screen?

Not done yet: a store listing, vibration, more languages, Instinct and rectangular watches.

## Rules of the game

- Six spokes, three rings. A stack grows from the rim inwards. Each equal neighbour doubles a number, so three 8s make 32.
- A full spoke takes only a number equal to the one on top. The game ends when no spoke takes the number that is due. On the
  screen a spoke is called a row.
- New numbers: 2, 4 and 8, from the 40th number on also 16, from the 100th on also 32. They depend only on the seed, so the
  daily game (seed = date) is the same for everyone. It ends with its day: what was left of it counts when the app starts again.
- Every game counts for the records, also one that is given up with "Start again", which asks first.
- The size (6 x 3) and this mix come from computer players (`tools/rules.c balance`): with 6 x 4 even greedy play reaches 2048
  in 9 of 10 games.

## Code

- `source/Dial.mc` has the rules and has to match `tools/rules.c` and `web/src/rules.js`. After changing one, change the others and
  record the games again (first lines of `rules.c`); `Tests.mc` and `web/tools/test.js` replay them.
- `Game.mc`: flow, buttons, storage (`kept`, `free`, `daily`). `GameView.mc`: drawing and taps. `Sheet.mc`: what every screen
  needs (sizes, fitting text, lists); Mancala has the same file. `Look.mc`: three sets of colours. `Demo.mc`: only in
  `./build.sh demo`.
- Made by tools, don't edit by hand: `*.jungle` and `resources-icon/` (`tools/make-watch-files.js`), `resources-digits/`
  (`tools/make-digits.js`), `resources-test/games.json` (`tools/rules.c`).
- `web/` is the browser version, online at https://zipel.github.io/dial2048/ (see `web/README.md`). After a change to the rules or
  screens: `node web/tools/test.js && node web/tools/build.js preview`, then copy `web/index.html` and `web/preview.png` to `dial2048/`
  in the zipel.github.io repository, or the daily game differs. `web/src/watch.js` and `web/tools/build.js` are the same files in Mancala.
- Never change the app id in `manifest.xml`.
