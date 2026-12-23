# Dial 2048 in the browser

The game on a drawn watch, at https://zipel.github.io/dial2048/. `index.html` is the whole page in one file: it needs no server, loads
nothing from other sites and keeps records only in the browser.

    node web/tools/test.js            # rules, presses, random play
    node web/tools/build.js           # src/ and tools/picture.js -> index.html
    node web/tools/build.js preview   # also preview.png, for shared links (needs Google Chrome)

| File | What it does | On the watch |
| --- | --- | --- |
| `src/rules.js` | the rules and the numbers that come | `source/Dial.mc` |
| `src/flow.js` | screens, buttons, records, movements | `source/Game.mc` |
| `src/view.js` | draws them, clicks and taps | `source/GameView.mc` |
| `src/watch.js` | the drawn watch: text, lists, buttons, keys (Mancala has the same file) | `source/Sheet.mc` |

The test replays the 40 recorded games that the watch's own unit tests replay, so both play the same. A change to the rules goes into
`source/Dial.mc`, `tools/rules.c` and `src/rules.js`.

Different from the watch: with a mouse the hand turns to the pointer and a click shoots; "Skip ahead" starts positions that don't count.

`src/letters.js` holds the shapes of the letters, made by `tools/make-letters.js` from Roboto (Google, Apache License 2.0).
