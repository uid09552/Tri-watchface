import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Fixed layout for a 280 x 280 round MIP display. All y values are baselines.
class TriView extends WatchUi.WatchFace {
    // Bright and dim shade per theme, from the 64-colour MIP palette.
    private const BRIGHT = [0xFFAA00, 0xAAFF00, 0x00FFFF, 0xFF55FF, 0xFFFFFF] as Array<Number>;
    private const DIM = [0xFF5500, 0x55AA00, 0x00AAAA, 0xAA55AA, 0xAAAAAA] as Array<Number>;
    private const GREY = 0xAAAAAA;
    private const RED = 0xFF0000;
    private const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"] as Array<String>;
    private const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"] as Array<String>;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER;
    private const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT;

    private var _time as WatchUi.FontResource;
    private var _seconds as WatchUi.FontResource;
    private var _text as WatchUi.FontResource;
    private var _small as WatchUi.FontResource;
    private var _heart as WatchUi.FontResource;

    private var _bright as Number = 0xFFAA00;
    private var _dim as Number = 0xFF5500;
    private var _miles as Boolean = false;
    private var _goals as Array<Number> = [0, 0, 0] as Array<Number>;

    private var _week as Array<Number> = [0, 0, 0] as Array<Number>;
    private var _sky as Array<String> = ["--:--", "--:--", ""] as Array<String>;
    private var _loadedAt as Number = 0;

    private var _asleep as Boolean = false;
    private var _partial as Boolean = true;

    function initialize() {
        WatchFace.initialize();
        _time = WatchUi.loadResource(Rez.Fonts.Time) as WatchUi.FontResource;
        _seconds = WatchUi.loadResource(Rez.Fonts.Seconds) as WatchUi.FontResource;
        _text = WatchUi.loadResource(Rez.Fonts.Text) as WatchUi.FontResource;
        _small = WatchUi.loadResource(Rez.Fonts.Small) as WatchUi.FontResource;
        _heart = WatchUi.loadResource(Rez.Fonts.Heart) as WatchUi.FontResource;
        loadSettings();
    }

    function loadSettings() as Void {
        var theme = numberSetting("Colour", 0);
        if (theme < 0 || theme >= BRIGHT.size()) {
            theme = 0;
        }
        _bright = BRIGHT[theme];
        _dim = DIM[theme];
        _miles = numberSetting("Units", 0) == 1;
        _goals = [numberSetting("GoalRun", 40), numberSetting("GoalBike", 150), numberSetting("GoalSwim", 6)] as Array<Number>;
    }

    // Coming back from an activity or a menu: reload the weekly totals.
    function onShow() as Void {
        _loadedAt = 0;
    }

    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    // The system stops calling onPartialUpdate; hide seconds while asleep.
    function stopPartialUpdates() as Void {
        _partial = false;
    }

    function onUpdate(dc as Dc) as Void {
        var now = Time.now().value();
        if (now - _loadedAt >= 300 || now < _loadedAt) {
            _loadedAt = now;
            _week = TriData.weekMetres();
            _sky = TriData.sky();
        }

        dc.clearClip();
        dc.setColor(_bright, Graphics.COLOR_BLACK);
        dc.clear();

        drawFrame(dc);
        drawTop(dc);
        drawTime(dc);
        drawStats(dc);
        for (var i = 0; i < 3; i++) {
            drawSport(dc, i);
        }
        drawHeart(dc);
        if (!_asleep || _partial) {
            drawSeconds(dc);
        }
    }

    // Once a second while the watch is in low-power mode.
    function onPartialUpdate(dc as Dc) as Void {
        dc.setClip(226, 121, 30, 22);
        dc.setColor(_dim, Graphics.COLOR_BLACK);
        dc.clear();
        drawSeconds(dc);
        dc.clearClip();
    }

    private function put(dc as Dc, x as Number, baseline as Number, font as WatchUi.FontResource, colour as Number, text as String, align as Graphics.TextJustification) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, baseline - Graphics.getFontAscent(font), font, text, align);
    }

    private function drawFrame(dc as Dc) as Void {
        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(133, 6, 14, 2);
        dc.fillRectangle(133, 272, 14, 2);
        dc.setPenWidth(3);
        dc.drawArc(140, 140, 133, Graphics.ARC_COUNTER_CLOCKWISE, 150, 210);
        dc.drawArc(140, 140, 133, Graphics.ARC_COUNTER_CLOCKWISE, 330, 30);
        dc.setPenWidth(1);
        // Brackets around the time
        dc.fillRectangle(35, 70, 2, 72);
        dc.fillRectangle(35, 70, 11, 2);
        dc.fillRectangle(35, 140, 11, 2);
        dc.fillRectangle(221, 70, 2, 72);
        dc.fillRectangle(212, 70, 11, 2);
        dc.fillRectangle(212, 140, 11, 2);
    }

    private function drawTop(dc as Dc) as Void {
        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[80, 32], [85, 23], [90, 32]]);
        dc.fillPolygon([[146, 23], [151, 32], [156, 23]]);
        put(dc, 93, 33, _text, _bright, _sky[0], LEFT);
        put(dc, 159, 33, _text, _bright, _sky[1], LEFT);
        put(dc, 140, 57, _text, _bright, _sky[2], CENTER);
    }

    private function drawTime(dc as Dc) as Void {
        var t = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var month = t.month as Number;
        var year = t.year as Number;
        var hours = (t.hour as Number).format("%02d");
        var minutes = (t.min as Number).format("%02d");
        // Fixed digit positions, so the time does not shift as it changes.
        put(dc, 60, 130, _time, _bright, hours.substring(0, 1) as String, CENTER);
        put(dc, 97, 130, _time, _bright, hours.substring(1, 2) as String, CENTER);
        put(dc, 129, 124, _time, _bright, ":", CENTER);
        put(dc, 161, 130, _time, _bright, minutes.substring(0, 1) as String, CENTER);
        put(dc, 198, 130, _time, _bright, minutes.substring(1, 2) as String, CENTER);

        var before = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334] as Array<Number>;
        var leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
        var day = before[month - 1] + (t.day as Number) + (leap && month > 2 ? 1 : 0);
        put(dc, 140, 162, _text, _bright, Lang.format("$1$ $2$ $3$ // D$4$",
            [DAYS[(t.day_of_week as Number) - 1], t.day, MONTHS[month - 1], day]), CENTER);
    }

    private function drawSeconds(dc as Dc) as Void {
        var s = System.getClockTime().sec.format("%02d");
        put(dc, 234, 141, _seconds, _dim, s.substring(0, 1) as String, CENTER);
        put(dc, 248, 141, _seconds, _dim, s.substring(1, 2) as String, CENTER);
    }

    // Battery, steps, floors climbed
    private function drawStats(dc as Dc) as Void {
        var info = ActivityMonitor.getInfo();
        var steps = info.steps;
        var floors = info.floorsClimbed;
        put(dc, 54, 183, _text, _bright, System.getSystemStats().battery.format("%.0f") + "%", LEFT);

        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(105, 174, 2, 4);
        dc.fillCircle(105, 181, 1);
        dc.fillEllipse(112, 171, 2, 4);
        dc.fillCircle(112, 178, 1);
        put(dc, 119, 183, _text, _bright, steps == null ? "--" : steps.toString(), LEFT);

        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            dc.fillRectangle(178 + i * 4, 181 - i * 4, 5, 2);
            if (i > 0) {
                dc.fillRectangle(178 + i * 4, 181 - i * 4, 2, 6);
            }
        }
        put(dc, 199, 183, _text, _bright, floors == null ? "--" : floors.toString(), LEFT);
    }

    private function drawSport(dc as Dc, i as Number) as Void {
        var y = 204 + i * 18;
        var distance = _week[i] / (_miles ? 1609.344 : 1000.0);
        var goal = _goals[i];
        var part = goal > 0 ? distance / goal : 0.0;
        if (part > 1) {
            part = 1.0;
        }
        put(dc, 54, y, _text, _dim, (["RUN", "BIKE", "SWIM"] as Array<String>)[i], LEFT);
        put(dc, 134, y, _text, _bright, distance.format("%.1f"), RIGHT);
        dc.setColor(GREY, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(142, y - 11, 51, 9);
        dc.setColor(_bright, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(144, y - 9, (47 * part).toNumber(), 5);
        put(dc, 198, y, _small, GREY, goal + (_miles ? "mi" : "km"), LEFT);
    }

    private function drawHeart(dc as Dc) as Void {
        var rate = TriData.heartRate();
        dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(121, 255, 4);
        dc.fillCircle(129, 255, 4);
        dc.fillPolygon([[117, 257], [133, 257], [125, 266]]);
        put(dc, 138, 266, _heart, RED, rate == null ? "--" : rate.toString(), LEFT);
    }
}

class TriDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as TriView;

    function initialize(view as TriView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(info as WatchFacePowerInfo) as Void {
        _view.stopPartialUpdates();
    }
}
