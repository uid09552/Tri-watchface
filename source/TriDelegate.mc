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
        var rows = _view.rows();
        if (y < rows[0]) {
            return x < 140 ? Complications.COMPLICATION_TYPE_SUNRISE : Complications.COMPLICATION_TYPE_SUNSET;
        }
        if (y < rows[1]) {
            return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
        }
        if (y < rows[2]) {
            return null; // the time
        }
        if (y < rows[3]) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS; // the date
        }
        if (y < rows[4]) {
            if (x < _view.stepsX) {
                return Complications.COMPLICATION_TYPE_BATTERY;
            }
            if (x < _view.floorsX) {
                return Complications.COMPLICATION_TYPE_STEPS;
            }
            return x < _view.caloriesX ? Complications.COMPLICATION_TYPE_FLOORS_CLIMBED : Complications.COMPLICATION_TYPE_CALORIES;
        }
        if (_view.design == 4) {
            if (y < 192) {
                if (x < 88) {
                    return Complications.COMPLICATION_TYPE_BODY_BATTERY;
                }
                if (x < 140) {
                    return Complications.COMPLICATION_TYPE_STRESS;
                }
                return x < 192 ? Complications.COMPLICATION_TYPE_RECOVERY_TIME : Complications.COMPLICATION_TYPE_VO2MAX_RUN;
            }
            if (y < 232) {
                return x < 106 ? null : (x < 175 ? Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE : Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE);
            }
            return y < 248 ? Complications.COMPLICATION_TYPE_INTENSITY_MINUTES : Complications.COMPLICATION_TYPE_HEART_RATE;
        }
        if (y >= (_view.design == 2 ? 242 : 246)) {
            return Complications.COMPLICATION_TYPE_HEART_RATE;
        }
        // The sports: rows in Classic and Tri Colour, columns in the other two.
        // Garmin offers no weekly swim app, so swim opens nothing.
        var run = Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE;
        var bike = Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE;
        if (_view.design == 0) {
            return y < 208 ? run : (y < 227 ? bike : null);
        }
        if (_view.design == 1) {
            return y < 206 ? null : (y < 225 ? bike : run);
        }
        return x < 106 ? null : (x < 175 ? bike : run);
    }
}
