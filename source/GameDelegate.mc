import Toybox.Lang;
import Toybox.WatchUi;

// Buttons and taps. A plain InputDelegate, so a tap comes with its place on every watch.
class GameDelegate extends WatchUi.InputDelegate {

    private var _game as Game;
    private var _view as GameView;

    function initialize(game as Game, view as GameView) {
        InputDelegate.initialize();
        _game = game;
        _view = view;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        switch (event.getKey()) {
            case WatchUi.KEY_ENTER:
                return _game.press(:start);
            case WatchUi.KEY_UP:
                return _game.press(:up);
            case WatchUi.KEY_DOWN:
                return _game.press(:down);
            case WatchUi.KEY_ESC:
                return _game.press(:back);
            case WatchUi.KEY_MENU:
                return _game.press(:menu);
        }
        return false;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var at = event.getCoordinates();
        _view.tap(at[0], at[1]);
        return true;
    }

    // A swipe to the right is Back, as everywhere on the watch. In a list, up and down move through it.
    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        var way = event.getDirection();
        if (way == WatchUi.SWIPE_RIGHT) {
            return _game.press(:back);
        }
        if (_game.mode != MODE_PLAY && (way == WatchUi.SWIPE_UP || way == WatchUi.SWIPE_DOWN)) {
            return _game.press(way == WatchUi.SWIPE_UP ? :down : :up);
        }
        return true;
    }
}
