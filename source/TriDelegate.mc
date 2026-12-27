import Toybox.Complications;
import Toybox.Lang;
import Toybox.WatchUi;

// Touch and hold on an element opens its app. Watch faces get no single taps.
class TriDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as TriView;

    function initialize(view as TriView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        var type = typeAt(xy[0], xy[1]);
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
        } catch (e) {
            // This watch has no app for it.
            return false;
        }
        return true;
    }

    // Touch areas, following the rows drawn by TriView.
    private function typeAt(x as Number, y as Number) as Complications.Type? {
        if (y < 40) {
            return x < 140 ? Complications.COMPLICATION_TYPE_SUNRISE : Complications.COMPLICATION_TYPE_SUNSET;
        }
        if (y < 68) {
            return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
        }
        if (y < 146) {
            return null; // the time
        }
        if (y < 167) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS; // the date
        }
        if (y < 189) {
            if (x < _view.stepsX) {
                return Complications.COMPLICATION_TYPE_BATTERY;
            }
            if (x < _view.floorsX) {
                return Complications.COMPLICATION_TYPE_STEPS;
            }
            return x < _view.caloriesX ? Complications.COMPLICATION_TYPE_FLOORS_CLIMBED : Complications.COMPLICATION_TYPE_CALORIES;
        }
        if (y < 208) {
            return Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE;
        }
        if (y < 227) {
            return Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE;
        }
        if (y < 246) {
            return null; // swim: Garmin offers no weekly swim app
        }
        return Complications.COMPLICATION_TYPE_HEART_RATE;
    }
}
