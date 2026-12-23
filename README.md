# Dial 2048

A 2048 made for round Garmin watches. A number waits in the middle of the dial. Point the hand at a spoke and shoot: the number
flies to the rim, and equal numbers that touch become one. How far do you get before the dial is full? Free, no account, no
internet, no permissions.

![Three screens: a dial with numbers up to 2048, a 32 moving to join another 32, and the end of a game](docs/images/screens.png)

- **Buttons:** Up and Down turn the hand, Start shoots, Back opens the pause list.
- **Touch:** tap where the number should go.
- **The ring in the middle** shows the color of the next number.
- **Daily numbers:** the same numbers in the same order for everyone, all day.
- Leave at any time: the game goes on where you left it.

It runs on 118 round watches with Connect IQ, from the fēnix 5 and Forerunner 55 to the fēnix 8.

## Building it

You need the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and a developer key.

```
./build.sh run            build it and start it in the simulator (fēnix 8 47 mm)
./build.sh test           run the unit tests in the simulator
./build.sh demo           watch it play by itself
./build.sh release        the file to copy to a watch's GARMIN/APPS folder
```

`tools/rules.c` holds the same rules in C. It records games that the tests replay on the watch, move by move, and has four
computer players that show how far each way of playing gets: placing numbers anywhere ends at 128, joining whenever it's
possible at 1024, and only careful play makes 2048 in more than half of the games.

The digits are drawn from Roboto Condensed Bold (Apache License 2.0) by `tools/make-digits.js`.
