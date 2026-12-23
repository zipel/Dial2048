import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// The watch has to play exactly like tools/rules.c, which recorded the games in resources-test/. Split up, as a long test trips
// the watchdog. ./build.sh test runs them in the simulator.
(:test)
module Replay {

    function add(sum as Number, value as Number) as Number {
        return (sum.toLong() * 31 + value).toNumber() % 1000003;
    }

    function run(logger as Logger, index as Number) as Boolean {
        var g = ((WatchUi.loadResource(Rez.JsonData.Games) as Dictionary)["games"] as Array<Array>)[index];
        var d = Dial.unpack(g);
        var moves = (g[7] as String).toCharArray();
        var sum = 1;
        for (var i = 0; i < moves.size(); i++) {
            var s = moves[i].toNumber() - 48;
            if (!d.takes(s)) {
                logger.error(("move " + i + ": no room on " + s) as String);
                return false;
            }
            d.put(s);
            while (d.join()) {
            }
            for (var a = 0; a < Dial.SPOKES; a++) {
                for (var b = 0; b < d.stacks[a].size(); b++) {
                    sum = add(sum, d.stacks[a][b]);
                }
                sum = add(sum, 50 + d.stacks[a].size());
            }
            sum = add(add(add(sum, d.now), d.next), d.score % 1000);
        }
        if (sum != g[8] as Number || d.score != g[9] as Number || d.biggest() != g[10] as Number || d.isOver() != (g[11] == 1)) {
            logger.error(("piece " + index + ": " + sum + ", " + d.score + " instead of " + g[8] + ", " + g[9]) as String);
            return false;
        }
        return true;
    }
}

(:test)
module Checks {

    function screen() as Graphics.Dc {
        var size = {:width => 120, :height => 120};
        var bitmap = null as Graphics.BufferedBitmap?;
        if ((Graphics has :createBufferedBitmap) && (Graphics has :ResourceReference) && (Graphics.ResourceReference has :get)) {
            bitmap = Graphics.createBufferedBitmap(size).get() as Graphics.BufferedBitmap;
        } else {
            bitmap = new Graphics.BufferedBitmap(size);
        }
        return bitmap.getDc();
    }

    function make(stacks as Array<Array<Number> >, now as Number) as Dial {
        return Dial.unpack([stacks, now, 1, 0, 0, 0, 7] as Array);
    }

    function settle(d as Dial, spoke as Number) as Number {
        d.put(spoke);
        var rounds = 0;
        while (d.join()) {
            rounds++;
        }
        return rounds;
    }

    // No label sticks out of its place, on the screen of this watch.
    function labels(logger as Logger, spoke as Number) as Boolean {
        var dc = screen();
        var game = new Game();
        var view = new GameView(game);
        view.onLayout(dc);
        view.layOut(System.getDeviceSettings().screenWidth);
        var most = -99.0;
        for (var ring = 0; ring < Dial.RINGS; ring++) {
            for (var value = 1; value < 16; value++) {
                var out = view.overhang(dc, spoke, ring, value);
                if (out > most) {
                    most = out;
                }
            }
        }
        logger.debug("furthest corner: " + most.format("%.1f") + " px");
        return most <= 2.5; // a digit has about 1 empty pixel on each side, and places are 4 apart
    }

    // Presses anything at random and draws every screen it leads to.
    function mash(logger as Logger, seed as Number) as Boolean {
        Math.srand(seed);
        var dc = screen();
        var game = new Game();
        var view = new GameView(game);
        view.onLayout(dc);
        var buttons = [:start, :up, :down, :start, :back, :menu] as Array<Symbol>;
        var modes = 0;
        game.patience = 0;
        for (var i = 0; i < 60; i++) {
            if (i % 20 == 0) {
                var d = make([[5, 4, 3], [2, 1], [], [7, 6, 5], [1], [3, 2, 1]] as Array<Array<Number> >, 1 + (Math.rand() % 5));
                game.play(d);
                game.note = i == 20 ? NOTE_RULES : (i == 40 ? NOTE_GOAL : NOTE_NONE);
            }
            var button = buttons[Math.rand() % (Math.rand() % 3 == 0 ? 6 : 3)];
            if (game.mode == MODE_MENU && button == :back) {
                button = :down;
            } else if (game.mode == MODE_PAUSE && button == :start && game.selected == 3) {
                button = :up; // not "Leave": that ends the test
            }
            game.press(button);
            if (Math.rand() % 3 == 0) {
                view.onUpdate(dc);
            }
            modes |= 1 << (game.mode as Number);
        }
        game.stopTimer();
        logger.debug("screens seen: " + modes);
        return game.dial == null || (game.dial as Dial).stacks.size() == Dial.SPOKES;
    }
}

(:test)
function joinsRoundTheTop(logger as Logger) as Boolean {
    // 4 on spoke 5 and 4 on spoke 0 touch across the top.
    var d = Checks.make([[2], [], [], [], [], []] as Array<Array<Number> >, 2);
    Test.assertEqual(Checks.settle(d, 5), 1);
    Test.assertEqual(d.stacks[5][0], 3);
    Test.assertEqual(d.stacks[0].size(), 0);
    Test.assertEqual(d.score, 8);
    return true;
}

(:test)
function twoNeighboursAtOnce(logger as Logger) as Boolean {
    var d = Checks.make([[3], [], [3], [], [], []] as Array<Array<Number> >, 3);
    Test.assertEqual(Checks.settle(d, 1), 1);
    Test.assertEqual(d.stacks[1][0], 5); // 8, 8 and 8 make 32
    Test.assertEqual(d.score, 32);
    return true;
}

(:test)
function chainToTheRim(logger as Logger) as Boolean {
    var d = Checks.make([[4, 3], [], [], [], [], []] as Array<Array<Number> >, 3);
    Test.assertEqual(Checks.settle(d, 0), 2);
    Test.assertEqual(d.stacks[0].size(), 1);
    Test.assertEqual(d.stacks[0][0], 5);
    return true;
}

(:test)
function slidingMeetsToo(logger as Logger) as Boolean {
    // The 2 on spoke 1 goes, the 16 above it slides next to the 16 on spoke 2.
    var d = Checks.make([[], [1, 4], [4], [], [], []] as Array<Array<Number> >, 1);
    Test.assertEqual(Checks.settle(d, 0), 2);
    Test.assertEqual(d.stacks[1].size() + d.stacks[2].size(), 1);
    Test.assertEqual(d.biggest(), 5);
    return true;
}

(:test)
function fullSpoke(logger as Logger) as Boolean {
    var full = [[1, 2, 3], [4, 5, 6], [1, 2, 3], [4, 5, 6], [1, 2, 3], [4, 5, 6]] as Array<Array<Number> >;
    var d = Checks.make(full, 3);
    Test.assert(d.takes(0) && !d.takes(1) && !d.isOver());
    Test.assert(Checks.make(full, 1).isOver());
    d.put(0);
    Test.assertEqual(d.stacks[0][2], 4);
    Test.assertEqual(d.gone.size(), 1);
    return true;
}

(:test)
function sameNumbersForEveryone(logger as Logger) as Boolean {
    var a = new Dial(20261223, 20261223);
    var b = new Dial(20261223, 20261223);
    var other = new Dial(20261224, 20261224);
    var differ = 0;
    for (var i = 0; i < 40; i++) {
        if (a.isOver() || b.isOver()) {
            break;
        }
        Test.assertEqual(a.now, b.now);
        differ += a.now == other.now ? 0 : 1;
        for (var s = 0; s < Dial.SPOKES; s++) { // played differently
            if (a.takes(s)) {
                Checks.settle(a, s);
                break;
            }
        }
        for (var s = Dial.SPOKES - 1; s >= 0; s--) {
            if (b.takes(s)) {
                Checks.settle(b, s);
                break;
            }
        }
        if (!other.isOver()) {
            for (var s = 0; s < Dial.SPOKES; s++) {
                if (other.takes(s)) {
                    Checks.settle(other, s);
                    break;
                }
            }
        }
    }
    return differ > 3;
}

(:test)
function keptGameGoesOn(logger as Logger) as Boolean {
    var a = new Dial(99, 0);
    for (var i = 0; i < 9; i++) {
        Checks.settle(a, i % 5);
    }
    var b = Dial.unpack(a.pack());
    Checks.settle(a, 5);
    Checks.settle(b, 5);
    Test.assertEqual(a.score, b.score);
    Test.assertEqual(a.next, b.next);
    Test.assertEqual(a.pack().toString(), b.pack().toString());
    return true;
}

(:test)
function buttonsTurnAndShoot(logger as Logger) as Boolean {
    var game = new Game();
    game.play(Checks.make([[], [], [], [], [], []] as Array<Array<Number> >, 1));
    game.press(:up);
    Test.assertEqual(game.aim, 5);
    game.press(:down);
    game.press(:down);
    Test.assertEqual(game.aim, 1);
    game.press(:start);
    Test.assertEqual(game.movement, MOVE_FLY);
    game.press(:down); // doesn't wait for the number to land
    Test.assertEqual(game.movement, MOVE_NONE);
    Test.assertEqual((game.dial as Dial).stacks[1].size(), 1);
    Test.assertEqual(game.aim, 2);
    game.press(:back);
    Test.assertEqual(game.mode, MODE_PAUSE);
    game.press(:back);
    Test.assertEqual(game.mode, MODE_PLAY);
    game.stopTimer();
    return true;
}

(:test)
function noRoomEndsIt(logger as Logger) as Boolean {
    var game = new Game();
    game.play(Checks.make([[1, 2, 3], [4, 5, 6], [1, 2, 3], [4, 5, 6], [1, 2, 3], [4, 5]] as Array<Array<Number> >, 7));
    var was = game.best;
    game.shoot(5); // the last place; the next number is a 2 and fits nowhere
    game.press(:start); // straight to the end
    Test.assertEqual(game.movement, MOVE_END);
    Test.assert(!(game.dial as Dial).takes(5));
    game.press(:start);
    Test.assertEqual(game.mode, MODE_OVER);
    Test.assert(game.best >= was);
    game.press(:start); // meant for the dial: no new game yet
    game.press(:back);
    Test.assertEqual(game.mode, MODE_OVER);
    game.patience = 0;
    game.press(:back);
    Test.assertEqual(game.mode, MODE_MENU);
    Test.assert(!game.press(:back)); // leaves the app
    game.stopTimer();
    return true;
}

(:test)
function startAgainAsksAndCounts(logger as Logger) as Boolean {
    var game = new Game();
    var d = Checks.make([[13], [], [], [], [], []] as Array<Array<Number> >, 1);
    d.drops = 9;
    d.score = 987654;
    game.play(d);
    game.best = 100;
    game.biggest = 5;
    game.press(:back);
    game.press(:down);
    game.press(:start);
    Test.assert(game.asked && game.mode == MODE_PAUSE);
    game.press(:down); // no
    Test.assert(!game.asked);
    game.press(:up);
    game.press(:start);
    game.press(:start); // yes
    Test.assertEqual(game.mode, MODE_PLAY);
    Test.assertEqual((game.dial as Dial).score, 0);
    Test.assertEqual(game.best, 987654);
    Test.assertEqual(game.biggest, 13);
    // Nothing is lost before the first number: no question.
    game.patience = 0;
    game.note = NOTE_NONE;
    game.press(:back);
    game.choose(1);
    Test.assertEqual(game.mode, MODE_PLAY);
    game.stopTimer();
    return true;
}

(:test)
function dailyGamesCountForTheirDay(logger as Logger) as Boolean {
    var game = new Game();
    game.day = 20261222;
    game.dayBest = 70;
    var d = Checks.make([[3], [], [], [], [], []] as Array<Array<Number> >, 1);
    d.day = 20261223;
    d.score = 50;
    d.drops = 1;
    game.play(d);
    game.press(:back);
    game.choose(1);
    game.choose(1);
    Test.assertEqual(game.day, 20261223);
    Test.assertEqual(game.dayBest, 50);
    Test.assertEqual((game.dial as Dial).day, Game.today());
    game.stopTimer();
    return true;
}

(:test)
function goalShowsOnce(logger as Logger) as Boolean {
    var game = new Game();
    game.play(Checks.make([[10], [], [], [], [], []] as Array<Array<Number> >, 10));
    game.shoot(0);
    game.press(:down); // the join ends at once, and the page comes up
    Test.assertEqual(game.note, NOTE_GOAL);
    Test.assertEqual(game.aim, 0);
    game.press(:start); // too early
    Test.assertEqual(game.note, NOTE_GOAL);
    game.patience = 0;
    game.press(:start);
    Test.assertEqual(game.note, NOTE_NONE);
    var d = game.dial as Dial;
    Test.assertEqual(d.biggest(), Game.GOAL);
    d.now = 10;
    d.stacks[3] = [10] as Array<Number>;
    game.shoot(3); // a second 2048
    game.press(:down);
    Test.assertEqual(game.note, NOTE_NONE);
    game.stopTimer();
    return true;
}

(:test)
function brokenStorageIsLeftAside(logger as Logger) as Boolean {
    var keys = ["kept", "free", "daily"] as Array<String>;
    var was = [] as Array;
    for (var i = 0; i < 3; i++) {
        was.add(Application.Storage.getValue(keys[i]));
    }
    var bad = [5, "x", [1, 2], [900, 7, 20200101, 30, true, 0]] as Array<Application.Storage.ValueType>;
    for (var i = 0; i < bad.size(); i++) {
        for (var k = 0; k < 3; k++) {
            Application.Storage.setValue(keys[k], k == 0 ? bad[i] : bad[i % 3]);
        }
        var game = new Game();
        Test.assertEqual(game.mode, MODE_MENU);
        Test.assertEqual(game.best, i == 3 ? 900 : 0);
    }
    // Yesterday's daily game doesn't go on, but counts.
    var d = Checks.make([[8], [], [], [], [], []] as Array<Array<Number> >, 1);
    d.day = 20200102;
    d.score = 1000;
    Application.Storage.setValue("daily", d.pack() as Array<Application.Storage.ValueType>);
    Application.Storage.setValue("kept", [900, 7, 20200101, 30, true, 1] as Array<Application.Storage.ValueType>);
    var game = new Game();
    Test.assertEqual(game.mode, MODE_MENU);
    Test.assertEqual(game.best, 1000);
    Test.assertEqual(game.dayBest, 1000);
    for (var i = 0; i < 3; i++) {
        if (was[i] == null) {
            Application.Storage.deleteValue(keys[i]);
        } else {
            Application.Storage.setValue(keys[i], was[i] as Application.Storage.ValueType);
        }
    }
    return true;
}

(:test)
function tapsFindTheirSpoke(logger as Logger) as Boolean {
    var view = new GameView(new Game());
    view.onLayout(Checks.screen());
    view.layOut(400);
    for (var s = 0; s < Dial.SPOKES; s++) {
        for (var off = -25; off <= 25; off += 25) {
            var a = Math.toRadians(s * 60 + off);
            Test.assertEqual(view.spokeAt((200 + 150 * Math.sin(a)).toNumber(), (200 - 150 * Math.cos(a)).toNumber()), s);
        }
    }
    Test.assertEqual(view.spokeAt(203, 198), -1);
    return true;
}

(:test)
function bigNumbers(logger as Logger) as Boolean {
    Test.assertEqual(GameView.number(11), "2048");
    Test.assertEqual(GameView.number(13), "8192");
    Test.assertEqual(GameView.number(14), "16K");
    Test.assertEqual(GameView.number(17), "128K");
    Test.assertEqual(GameView.grouped(7), "7");
    Test.assertEqual(GameView.grouped(12045), "12,045");
    Test.assertEqual(GameView.grouped(1002003), "1,002,003");
    return true;
}

(:test)
function labelsFit0(logger as Logger) as Boolean {
    return Checks.labels(logger, 0);
}

(:test)
function labelsFit1(logger as Logger) as Boolean {
    return Checks.labels(logger, 1);
}

(:test)
function labelsFit2(logger as Logger) as Boolean {
    return Checks.labels(logger, 2);
}

(:test)
function labelsFit3(logger as Logger) as Boolean {
    return Checks.labels(logger, 3);
}

(:test)
function labelsFit4(logger as Logger) as Boolean {
    return Checks.labels(logger, 4);
}

(:test)
function labelsFit5(logger as Logger) as Boolean {
    return Checks.labels(logger, 5);
}

(:test)
function anyPress0(logger as Logger) as Boolean {
    return Checks.mash(logger, 1);
}

(:test)
function anyPress1(logger as Logger) as Boolean {
    return Checks.mash(logger, 2);
}

(:test)
function anyPress2(logger as Logger) as Boolean {
    return Checks.mash(logger, 3);
}

(:test)
function anyPress3(logger as Logger) as Boolean {
    return Checks.mash(logger, 4);
}

(:test)
function anyPress4(logger as Logger) as Boolean {
    return Checks.mash(logger, 5);
}

(:test)
function anyPress5(logger as Logger) as Boolean {
    return Checks.mash(logger, 6);
}

(:test)
function replay00(logger as Logger) as Boolean {
    return Replay.run(logger, 0);
}

(:test)
function replay01(logger as Logger) as Boolean {
    return Replay.run(logger, 1);
}

(:test)
function replay02(logger as Logger) as Boolean {
    return Replay.run(logger, 2);
}

(:test)
function replay03(logger as Logger) as Boolean {
    return Replay.run(logger, 3);
}

(:test)
function replay04(logger as Logger) as Boolean {
    return Replay.run(logger, 4);
}

(:test)
function replay05(logger as Logger) as Boolean {
    return Replay.run(logger, 5);
}

(:test)
function replay06(logger as Logger) as Boolean {
    return Replay.run(logger, 6);
}

(:test)
function replay07(logger as Logger) as Boolean {
    return Replay.run(logger, 7);
}

(:test)
function replay08(logger as Logger) as Boolean {
    return Replay.run(logger, 8);
}

(:test)
function replay09(logger as Logger) as Boolean {
    return Replay.run(logger, 9);
}

(:test)
function replay10(logger as Logger) as Boolean {
    return Replay.run(logger, 10);
}

(:test)
function replay11(logger as Logger) as Boolean {
    return Replay.run(logger, 11);
}

(:test)
function replay12(logger as Logger) as Boolean {
    return Replay.run(logger, 12);
}

(:test)
function replay13(logger as Logger) as Boolean {
    return Replay.run(logger, 13);
}

(:test)
function replay14(logger as Logger) as Boolean {
    return Replay.run(logger, 14);
}

(:test)
function replay15(logger as Logger) as Boolean {
    return Replay.run(logger, 15);
}

(:test)
function replay16(logger as Logger) as Boolean {
    return Replay.run(logger, 16);
}

(:test)
function replay17(logger as Logger) as Boolean {
    return Replay.run(logger, 17);
}

(:test)
function replay18(logger as Logger) as Boolean {
    return Replay.run(logger, 18);
}

(:test)
function replay19(logger as Logger) as Boolean {
    return Replay.run(logger, 19);
}

(:test)
function replay20(logger as Logger) as Boolean {
    return Replay.run(logger, 20);
}

(:test)
function replay21(logger as Logger) as Boolean {
    return Replay.run(logger, 21);
}

(:test)
function replay22(logger as Logger) as Boolean {
    return Replay.run(logger, 22);
}

(:test)
function replay23(logger as Logger) as Boolean {
    return Replay.run(logger, 23);
}

(:test)
function replay24(logger as Logger) as Boolean {
    return Replay.run(logger, 24);
}

(:test)
function replay25(logger as Logger) as Boolean {
    return Replay.run(logger, 25);
}

(:test)
function replay26(logger as Logger) as Boolean {
    return Replay.run(logger, 26);
}

(:test)
function replay27(logger as Logger) as Boolean {
    return Replay.run(logger, 27);
}

(:test)
function replay28(logger as Logger) as Boolean {
    return Replay.run(logger, 28);
}

(:test)
function replay29(logger as Logger) as Boolean {
    return Replay.run(logger, 29);
}

(:test)
function replay30(logger as Logger) as Boolean {
    return Replay.run(logger, 30);
}

(:test)
function replay31(logger as Logger) as Boolean {
    return Replay.run(logger, 31);
}

(:test)
function replay32(logger as Logger) as Boolean {
    return Replay.run(logger, 32);
}

(:test)
function replay33(logger as Logger) as Boolean {
    return Replay.run(logger, 33);
}

(:test)
function replay34(logger as Logger) as Boolean {
    return Replay.run(logger, 34);
}

(:test)
function replay35(logger as Logger) as Boolean {
    return Replay.run(logger, 35);
}

(:test)
function replay36(logger as Logger) as Boolean {
    return Replay.run(logger, 36);
}

(:test)
function replay37(logger as Logger) as Boolean {
    return Replay.run(logger, 37);
}

(:test)
function replay38(logger as Logger) as Boolean {
    return Replay.run(logger, 38);
}

(:test)
function replay39(logger as Logger) as Boolean {
    return Replay.run(logger, 39);
}
