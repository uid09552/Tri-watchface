import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TriApp extends Application.AppBase {
    private var _view as TriView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new TriView();
        _view = view;
        return [view, new TriDelegate(view)];
    }

    // Changed in the Connect IQ phone app.
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }

    // Opened from the watch face's own menu on the watch.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        var menu = new SettingsMenu();
        return [menu, new SettingsDelegate(menu)];
    }
}

function numberSetting(key as String, fallback as Number) as Number {
    var value = Application.Properties.getValue(key);
    return value instanceof Number ? value : fallback;
}
