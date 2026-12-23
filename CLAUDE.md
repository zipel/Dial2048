# Dial 2048

A round 2048 for Garmin watches: numbers fly from the middle to the rim, equal ones that touch join. Free. Shared rules for all
apps are in `../CLAUDE.md`.

**This repo is public.** Keep personal details, business plans and notes about other developers out of every file and commit
message.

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

- `source/Dial.mc` has the rules and has to match `tools/rules.c`. After changing one, change the other and record the games
  again (first lines of `rules.c`); `Tests.mc` replays them.
- `Game.mc`: flow, buttons, storage (`kept`, `free`, `daily`). `GameView.mc`: drawing and taps. `Sheet.mc`: what every screen
  needs (sizes, fitting text, lists); Mancala has the same file. `Look.mc`: three sets of colours. `Demo.mc`: only in
  `./build.sh demo`.
- Made by tools, don't edit by hand: `*.jungle` and `resources-icon/` (`tools/make-watch-files.js`), `resources-digits/`
  (`tools/make-digits.js`), `resources-test/games.json` (`tools/rules.c`).
- Never change the app id in `manifest.xml`.
