import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class Dial2048App extends Application.AppBase {

    private var _game as Game?;
    (:demo)
    var demo as Demo?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var game = new Game();
        var view = new GameView(game);
        _game = game;
        startDemo(game);
        return [view, new GameDelegate(game, view)];
    }

    (:demo)
    private function startDemo(game as Game) as Void {
        demo = new Demo(game);
    }

    (:nodemo)
    private function startDemo(game as Game) as Void {
    }

    function onStop(state as Dictionary?) as Void {
        if (_game != null) {
            _game.keepGames();
        }
    }
}
