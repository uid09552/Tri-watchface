import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Fixed layout for a 280 x 280 round MIP display. All y values are baselines.
class TriView extends WatchUi.WatchFace {
    // Bright and dim shade per theme, from the 64-colour MIP palette.
    private const BRIGHT = [0xFFAA00, 0x00FF00, 0x000000, 0xFFFFFF] as Array<Number>;
    private const DIM = [0xFF5500, 0x00AA00, 0x555555, 0xAAAAAA] as Array<Number>;
    private const BACK = [0x000000, 0x000000, 0xAAAAAA, 0x000000] as Array<Number>;
    private const MUTED = [0xAAAAAA, 0xAAAAAA, 0x555555, 0xAAAAAA] as Array<Number>;
    private const RED = [0xFF0000, 0xFF0000, 0xAA0000, 0xFF0000] as Array<Number>;
    private const LCD = 2; // this theme and later ones use segment digits
    // Designs. All but Classic have fixed colours, one per sport.
    private const TRI_COLOUR = 1;
    private const DIALS = 2;
    private const RING = 3;
    private const DATA = 4;
    private const SWIM_BIKE_RUN = [0x00AAFF, 0xFFAA00, 0x55FF00] as Array<Number>;
    private const TRACK = 0x555555; // the unfilled part of a bar or arc
    // Bottom edge of sunrise, weather, time, date and stats, per design.
    private const ROWS = [[40, 68, 146, 167, 189], [40, 60, 132, 153, 181], [34, 52, 122, 141, 164], [46, 65, 139, 161, 186], [36, 64, 124, 141, 161]] as Array<Array<Number> >;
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

    var design as Number = 0;
    private var _bright as Number = 0xFFAA00;
    private var _dim as Number = 0xFF5500;
    private var _back as Number = 0x000000;
    private var _muted as Number = 0xAAAAAA;
    private var _red as Number = 0xFF0000;
    private var _miles as Boolean = false;
    private var _activeOnly as Boolean = false; // else total calories
    private var _goals as Array<Number> = [0, 0, 0] as Array<Number>;

    private var _week as Array<Numeric?> = [null, null, null, null] as Array<Numeric?>;
    private var _sky as Array<String> = ["--:--", "--:--", ""] as Array<String>;
    private var _detail as String = ""; // weather details, Data design
    private var _health as Array<Numeric?> = [null, null, null, null] as Array<Numeric?>;
    private var _distance as String = "--"; // walked, run and ridden today
    private var _loadedAt as Number = 0;
    private var _loadedDay as Number = 0;
    private var _historyAt as Number = 0;
    private var _rate as String = "--"; // heart rate as last read
    private var _rateAt as Number = 0;
    private var _rateEvery as Number = 5; // seconds between readings
    private var _drawFirst as Boolean = true;
    private var _cached as Boolean = false; // there are totals to show meanwhile

    private var _frame as Graphics.BufferedBitmap? = null;
    private var _frameMinute as Number = -1; // -1 means redraw it
    private var _useFrame as Boolean = true;

    private var _asleep as Boolean = false;
    private var _updatedAt as Number = 0; // last onUpdate, 0 after a wake or show

    // Body numbers, cached: see refreshStats.
    private var _charge as Number = 0;
    private var _battery as String = "--";
    private var _steps as String = "--";
    private var _floors as String = "--";
    private var _calories as String = "--";
    private var _statsAt as Number = 0;
    private var _statsDay as Number = 0;

    // Left edges of the touch areas in the stats row
    var stepsX as Number = 75;
    var floorsX as Number = 140;
    var caloriesX as Number = 200;

    function initialize() {
        WatchFace.initialize();
        _time = WatchUi.loadResource(Rez.Fonts.Time) as WatchUi.FontResource;
        _seconds = WatchUi.loadResource(Rez.Fonts.Seconds) as WatchUi.FontResource;
        _text = WatchUi.loadResource(Rez.Fonts.Text) as WatchUi.FontResource;
        _small = WatchUi.loadResource(Rez.Fonts.Small) as WatchUi.FontResource;
        _heart = WatchUi.loadResource(Rez.Fonts.Heart) as WatchUi.FontResource;
        loadSettings();
        loadSaved();
    }

    // Last week totals and weather, so the first picture needs no slow reads.
    private function loadSaved() as Void {
        var week = Application.Storage.getValue("week");
        if (week instanceof Array && week.size() == 4) {
            _week = week as Array<Numeric?>;
            _cached = true;
        }
        var sky = Application.Storage.getValue("sky");
        if (sky instanceof Array && sky.size() == 3) {
            _sky = sky as Array<String>;
        }
        var detail = Application.Storage.getValue("detail");
        if (detail instanceof String) {
            _detail = detail;
        }
    }

    function loadSettings() as Void {
        var theme = numberSetting("Colour", 0);
        if (theme < 0 || theme >= BRIGHT.size()) {
            theme = 0;
        }
        _bright = BRIGHT[theme];
        _dim = DIM[theme];
        _back = BACK[theme];
        _muted = MUTED[theme];
        _red = RED[theme];
        design = numberSetting("Design", 0);
        if (design < 0 || design >= ROWS.size()) {
            design = 0;
        }
        if (design != 0) {
            _bright = 0xFFFFFF;
            _dim = 0xAAAAAA;
            _back = 0x000000;
            _muted = 0xAAAAAA;
            _red = 0xFF0000;
        }
        var lcd = design == 0 && theme >= LCD;
        var digits = design == 0 || design == DATA ? Rez.Fonts.Time : Rez.Fonts.BigTime;
        _time = WatchUi.loadResource(lcd ? Rez.Fonts.LcdTime : digits) as WatchUi.FontResource;
        _seconds = WatchUi.loadResource(lcd ? Rez.Fonts.LcdSeconds : Rez.Fonts.Seconds) as WatchUi.FontResource;
        _frameMinute = -1;
        _miles = numberSetting("Units", 0) == 1;
        var every = numberSetting("HeartRate", 1);
        _rateEvery = ([1, 5, 10, 30] as Array<Number>)[every >= 0 && every < 4 ? every : 1];
        _rateAt = 0;
        _activeOnly = numberSetting("Calories", 0) == 1;
        _statsAt = 0;
        _goals = [numberSetting("GoalRun", 40), numberSetting("GoalBike", 150), numberSetting("GoalSwim", 6)] as Array<Number>;
    }

    // Coming back from an activity or a menu: reload the weekly totals.
    // A face that has just appeared is awake, even if it went idle before it
    // was hidden: the watch does not always call onExitSleep for that.
    function onShow() as Void {
        _asleep = false;
        _updatedAt = 0;
        _rateAt = 0;
        if (Time.now().value() - _loadedAt >= 60) {
            _loadedAt = 0;
            _historyAt = 0;
            _drawFirst = true;
        }
        _frameMinute = -1;
    }

    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        _rateAt = 0; // show a fresh heart rate on waking
        _updatedAt = 0;
        WatchUi.requestUpdate();
    }

    // Once a minute while idle, once a second while awake.
    function onUpdate(dc as Dc) as Void {
        var now = Time.now().value();
        // Awake means one update a second. A long gap means the watch is idle
        // after all, so do not leave frozen seconds on screen.
        if (_updatedAt > 0 && now - _updatedAt >= 30) {
            _asleep = true;
        }
        _updatedAt = now;
        refreshData(now);
        refreshStats(now);
        dc.clearClip();
        if (_asleep) {
            // Seconds and heart rate are off to save battery.
            drawStatic(dc);
            return;
        }

        // Everything but seconds and heart rate is drawn once a minute into
        // memory; the other 59 updates only copy that picture.
        var frame = _useFrame ? frameFor(now / 60) : null;
        if (frame != null) {
            dc.drawBitmap(0, 0, frame);
        } else {
            drawStatic(dc);
        }
        if (design == 0) {
            drawHeart(dc);
            drawSeconds(dc);
        } else {
            drawLive(dc);
        }
    }

    // Lower edges of the rows, for the touch areas.
    function rows() as Array<Number> {
        return ROWS[design];
    }

    // The slow reads. Weather: every 30 minutes, or every 5 while it or the sun
    // times are missing. Activity history only changes after an activity, which
    // brings the face back through onShow, so otherwise every 6 hours is enough.
    // Both are read again on a new day.
    // The watch ignores buttons while they run, so they wait until it is idle.
    // Only a first start, with nothing saved to show, reads them right away.
    private function refreshData(now as Number) as Void {
        if (!_asleep && _cached) {
            return;
        }
        var today = Time.today().value();
        var age = now - _loadedAt;
        var missing = _sky[0].equals("--:--") || _sky[2].equals("NO WEATHER");
        var historyAge = now - _historyAt;
        var newDay = today != _loadedDay;
        var skyDue = newDay || age < 0 || age >= (missing ? 300 : 1800);
        var historyDue = newDay || historyAge < 0 || historyAge >= 21600;
        if (!skyDue && !historyDue) {
            return;
        }
        // Show the face first; read history and weather on the next update.
        if (_drawFirst) {
            _drawFirst = false;
            WatchUi.requestUpdate();
            return;
        }
        _loadedDay = today;
        if (historyDue) {
            _historyAt = now;
            _week = TriData.weekMetres();
            _cached = true;
            Application.Storage.setValue("week", _week as Array<Application.Storage.ValueType>);
        }
        if (skyDue) {
            _loadedAt = now;
            _sky = TriData.sky();
            _detail = TriData.detail();
            Application.Storage.setValue("sky", _sky as Array<Application.Storage.ValueType>);
            Application.Storage.setValue("detail", _detail);
        }
        _frameMinute = -1;
    }

    // Battery, steps, floors and calories: read at most once a minute while
    // awake and every 5 minutes while idle, and again on a new day.
    private function refreshStats(now as Number) as Void {
        var today = Time.today().value();
        var age = now - _statsAt;
        if (age >= 0 && age < (_asleep ? 300 : 60) && today == _statsDay) {
            return;
        }
        _statsAt = now;
        _statsDay = today;

        var info = ActivityMonitor.getInfo();
        if (design == DATA) {
            var health = TriData.health();
            var centimetres = info.distance;
            var distance = centimetres == null ? "--" : (centimetres / (_miles ? 160934.4 : 100000.0)).format("%.1f");
            if (!health.toString().equals(_health.toString()) || !distance.equals(_distance)) {
                _health = health;
                _distance = distance;
                _frameMinute = -1;
            }
        }

        var stepCount = info.steps;
        var floorCount = info.floorsClimbed;
        var burned = _activeOnly ? TriData.activeCalories() : info.calories;
        var charge = System.getSystemStats().battery;
        var battery = charge.format("%.0f") + "%";
        var steps = stepCount == null ? "--" : stepCount.toString();
        var floors = floorCount == null ? "--" : floorCount.toString();
        var calories = burned == null ? "--" : burned.toString();
        if (!battery.equals(_battery) || !steps.equals(_steps) || !floors.equals(_floors) || !calories.equals(_calories)) {
            _charge = charge.toNumber();
            _battery = battery;
            _steps = steps;
            _floors = floors;
            _calories = calories;
            _frameMinute = -1;
        }
    }

    private function frameFor(minute as Number) as Graphics.BufferedBitmap? {
        try {
            if (_frame == null) {
                // Keep the bitmap itself, so the system cannot drop it.
                _frame = Graphics.createBufferedBitmap({:width => 280, :height => 280}).get() as Graphics.BufferedBitmap?;
                _frameMinute = -1;
            }
            if (_frame != null && _frameMinute != minute) {
                drawStatic(_frame.getDc());
                _frameMinute = minute;
            }
        } catch (e) {
            // No graphics memory: draw straight to the screen from now on.
            _useFrame = false;
            _frame = null;
        }
        return _frame;
    }

    private function drawStatic(dc as Dc) as Void {
        dc.setColor(_bright, _back);
        dc.clear();
        if (design == TRI_COLOUR) {
            drawTriColour(dc);
            return;
        } else if (design == DIALS) {
            drawDials(dc);
            return;
        } else if (design == RING) {
            drawRing(dc);
            return;
        } else if (design == DATA) {
            drawData(dc);
            return;
        }
        drawFrame(dc);
        drawTop(dc);
        drawTime(dc);
        drawStats(dc, 183);
        for (var i = 0; i < 3; i++) {
            drawSport(dc, i);
        }
    }

    private function put(dc as Dc, x as Number, baseline as Number, font as WatchUi.FontResource, colour as Number, text as String, align as Graphics.TextJustification) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, baseline - Graphics.getFontAscent(font), font, text, align);
    }

    private function drawFrame(dc as Dc) as Void {
        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(133, 6, 14, 2);
        dc.fillRectangle(133, 272, 14, 2);
        dc.fillRectangle(6, 133, 2, 14);
        dc.fillRectangle(272, 133, 2, 14);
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
        var hours = (t.hour as Number).format("%02d");
        var minutes = (t.min as Number).format("%02d");
        // Fixed digit positions, so the time does not shift as it changes.
        put(dc, 71, 130, _time, _bright, hours.substring(0, 1) as String, CENTER);
        put(dc, 108, 130, _time, _bright, hours.substring(1, 2) as String, CENTER);
        put(dc, 140, 124, _time, _bright, ":", CENTER);
        put(dc, 172, 130, _time, _bright, minutes.substring(0, 1) as String, CENTER);
        put(dc, 209, 130, _time, _bright, minutes.substring(1, 2) as String, CENTER);

        put(dc, 140, 162, _text, _bright, dateText(t), CENTER);
    }

    // Weekday, date and day of the year.
    private function dateText(t as Gregorian.Info) as String {
        var month = t.month as Number;
        var year = t.year as Number;
        var before = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334] as Array<Number>;
        var leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
        var day = before[month - 1] + (t.day as Number) + (leap && month > 2 ? 1 : 0);
        return Lang.format("$1$ $2$ $3$ | D$4$",
            [DAYS[(t.day_of_week as Number) - 1], t.day, MONTHS[month - 1], day]);
    }

    private function drawSeconds(dc as Dc) as Void {
        var s = System.getClockTime().sec.format("%02d");
        put(dc, 239, 141, _seconds, _dim, s.substring(0, 1) as String, CENTER);
        put(dc, 256, 141, _seconds, _dim, s.substring(1, 2) as String, CENTER);
    }

    // Battery, steps, floors climbed, calories: centred as one row whatever the numbers.
    private function drawStats(dc as Dc, base as Number) as Void {
        var battery = _battery;
        var steps = _steps;
        var floors = _floors;

        // Each part is its icon's width plus its number; 12 px between parts.
        var batteryWidth = 19 + dc.getTextWidthInPixels(battery, _text);
        var stepsWidth = 16 + dc.getTextWidthInPixels(steps, _text);
        var floorsWidth = 21 + dc.getTextWidthInPixels(floors, _text);
        var caloriesWidth = 14 + dc.getTextWidthInPixels(_calories, _text);
        var x = 140 - (batteryWidth + stepsWidth + floorsWidth + caloriesWidth + 36) / 2;
        stepsX = x + batteryWidth + 6;
        floorsX = stepsX + stepsWidth + 12;
        caloriesX = floorsX + floorsWidth + 12;

        // Battery icon, filled to the charge level
        put(dc, x + 19, base, _text, _bright, battery, LEFT);
        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(x, base - 11, 14, 10);
        dc.fillRectangle(x + 14, base - 8, 2, 4);
        dc.fillRectangle(x + 2, base - 9, _charge / 10, 6);

        // Footprints
        x += batteryWidth + 12;
        dc.fillEllipse(x + 2, base - 9, 2, 4);
        dc.fillCircle(x + 2, base - 2, 1);
        dc.fillEllipse(x + 9, base - 12, 2, 4);
        dc.fillCircle(x + 9, base - 5, 1);
        put(dc, x + 16, base, _text, _bright, steps, LEFT);

        // Stairs
        x += stepsWidth + 12;
        dc.setColor(_dim, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            dc.fillRectangle(x + i * 4, base - 2 - i * 4, 5, 2);
            if (i > 0) {
                dc.fillRectangle(x + i * 4, base - 2 - i * 4, 2, 6);
            }
        }
        put(dc, x + 21, base, _text, _bright, floors, LEFT);

        // Flame and calories
        x += floorsWidth + 12;
        dc.setColor(_red, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + 5, base - 13], [x + 8, base - 8], [x + 10, base - 4], [x + 9, base - 1], [x + 7, base + 1], [x + 3, base + 1], [x + 1, base - 1], [x, base - 4], [x + 2, base - 9], [x + 4, base - 6]]);
        put(dc, x + 14, base, _text, _bright, _calories, LEFT);
    }

    private function drawSport(dc as Dc, i as Number) as Void {
        var y = 204 + i * 18;
        var metres = _week[i];
        var distance = metres == null ? 0.0 : metres / (_miles ? 1609.344 : 1000.0);
        var goal = _goals[i];
        var part = goal > 0 ? distance / goal : 0.0;
        if (part > 1) {
            part = 1.0;
        }
        put(dc, 54, y, _text, _dim, (["RUN", "BIKE", "SWIM"] as Array<String>)[i], LEFT);
        put(dc, 134, y, _text, _bright, metres == null ? "--" : distance.format("%.1f"), RIGHT);
        dc.setColor(_muted, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(142, y - 11, 51, 9);
        dc.setColor(_bright, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(144, y - 9, (47 * part).toNumber(), 5);
        put(dc, 198, y, _small, _muted, goal + (_miles ? "mi" : "km"), LEFT);
    }

    // The screen is redrawn every second; the sensor is read less often.
    private function heartText() as String {
        var now = Time.now().value();
        var age = now - _rateAt;
        if (age < 0 || age >= _rateEvery) {
            _rateAt = now;
            var rate = TriData.heartRate();
            _rate = rate == null ? "--" : rate.toString();
        }
        return _rate;
    }

    private function drawHeart(dc as Dc) as Void {
        var rate = heartText();
        dc.setColor(_red, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(121, 255, 4);
        dc.fillCircle(129, 255, 4);
        dc.fillPolygon([[117, 257], [133, 257], [125, 266]]);
        put(dc, 138, 266, _heart, _red, rate, LEFT);
    }

    // ---- Designs 1 to 3 ----

    // Sunrise, sunset and weather.
    private function drawSky(dc as Dc, base as Number, weather as Number) as Void {
        dc.setColor(0xFFAA00, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[87, base], [92, base - 9], [97, base]]);
        dc.setColor(0xFF5500, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[148, base - 9], [158, base - 9], [153, base]]);
        put(dc, 100, base, _text, _muted, _sky[0], LEFT);
        put(dc, 161, base, _text, _muted, _sky[1], LEFT);
        put(dc, 140, weather, _text, _bright, _sky[2], CENTER);
    }

    // Large time with fixed digit positions, and the date below it.
    private function drawClock(dc as Dc, base as Number, date as Number, dateColour as Number) as Void {
        var t = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var digits = (t.hour as Number).format("%02d") + (t.min as Number).format("%02d");
        var x = [48, 91, 165, 208] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            put(dc, x[i], base, _time, _bright, digits.substring(i, i + 1) as String, CENTER);
        }
        put(dc, 128, base - 7, _time, _bright, ":", CENTER);
        put(dc, 140, date, _text, dateColour, dateText(t), CENTER);
    }

    // Weekly distance of sport 0 swim, 1 bike, 2 run: text, goal and part done.
    private function sport(i as Number) as [String, Number, Float] {
        var metres = _week[2 - i];
        var distance = metres == null ? 0.0 : metres / (_miles ? 1609.344 : 1000.0);
        var goal = _goals[2 - i];
        var part = goal > 0 ? distance / goal : 0.0;
        if (part > 1) {
            part = 1.0;
        }
        return [metres == null ? "--" : distance.format("%.1f"), goal, part.toFloat()];
    }

    private function sportName(i as Number) as String {
        return (["SWIM", "BIKE", "RUN"] as Array<String>)[i];
    }

    private function drawTriColour(dc as Dc) as Void {
        drawSky(dc, 30, 52);
        drawClock(dc, 126, 148, _muted);
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(45, 156, 191, 1);
        dc.fillRectangle(45, 181, 191, 1);
        drawStats(dc, 174);
        for (var i = 0; i < 3; i++) {
            var data = sport(i);
            var y = 201 + i * 19;
            put(dc, 52, y, _text, SWIM_BIKE_RUN[i], sportName(i), LEFT);
            put(dc, 136, y, _text, _bright, data[0], RIGHT);
            var filled = Math.round(data[2] * 10).toNumber();
            for (var k = 0; k < 10; k++) {
                dc.setColor(k < filled ? SWIM_BIKE_RUN[i] : TRACK, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(143 + k * 6, y - 10, 5, 10);
            }
            put(dc, 207, y, _small, _muted, data[1].toString(), LEFT);
        }
    }

    // An arc running clockwise from start, part of sweep degrees long.
    private function arc(dc as Dc, x as Number, y as Number, radius as Number, colour as Number, start as Number, sweep as Number) as Void {
        if (sweep <= 0) {
            return;
        }
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(x, y, radius, Graphics.ARC_CLOCKWISE, start, (start - sweep + 360) % 360);
    }

    private function drawDials(dc as Dc) as Void {
        drawSky(dc, 27, 47);
        drawClock(dc, 115, 136, _bright);
        drawStats(dc, 157);
        for (var i = 0; i < 3; i++) {
            var data = sport(i);
            var x = 66 + i * 74;
            dc.setPenWidth(7);
            arc(dc, x, 199, 30, TRACK, 225, 270);
            arc(dc, x, 199, 30, SWIM_BIKE_RUN[i], 225, (data[2] * 270).toNumber());
            dc.setPenWidth(1);
            put(dc, x, 204, _heart, _bright, data[0], CENTER);
            put(dc, x, 219, _small, _muted, "/ " + data[1], CENTER);
            put(dc, x, 236, _small, SWIM_BIKE_RUN[i], sportName(i), CENTER);
        }
    }

    private function drawRing(dc as Dc) as Void {
        // A third of the edge for each sport: swim left, bike right, run below.
        var starts = [207, 87, 327] as Array<Number>;
        for (var i = 0; i < 3; i++) {
            var data = sport(i);
            var x = 72 + i * 68;
            dc.setPenWidth(8);
            arc(dc, 140, 140, 134, TRACK, starts[i], 114);
            arc(dc, 140, 140, 134, SWIM_BIKE_RUN[i], starts[i], (data[2] * 114).toNumber());
            dc.setPenWidth(1);
            put(dc, x, 203, _small, SWIM_BIKE_RUN[i], sportName(i), CENTER);
            put(dc, x, 224, _heart, _bright, data[0], CENTER);
            put(dc, x, 238, _small, _muted, data[1] + (_miles ? " mi" : " km"), CENTER);
        }
        drawSky(dc, 40, 59);
        drawClock(dc, 130, 156, _bright);
        drawStats(dc, 179);
    }

    // Everything: weather details, health numbers and the three sports.
    private function drawData(dc as Dc) as Void {
        drawSky(dc, 26, 44);
        put(dc, 140, 60, _small, _muted, _detail, CENTER);

        var t = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var digits = (t.hour as Number).format("%02d") + (t.min as Number).format("%02d");
        var x = [59, 96, 160, 197] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            put(dc, x[i], 118, _time, _bright, digits.substring(i, i + 1) as String, CENTER);
        }
        put(dc, 128, 112, _time, _bright, ":", CENTER);
        put(dc, 140, 137, _text, _bright, dateText(t), CENTER);
        drawStats(dc, 156);

        divider(dc, 162);
        for (var i = 0; i < 4; i++) {
            drawGauge(dc, i);
        }
        divider(dc, 200);

        for (var i = 0; i < 3; i++) {
            var data = sport(i);
            var column = 72 + i * 68;
            put(dc, column, 213, _small, SWIM_BIKE_RUN[i], sportName(i) + " /" + data[1], CENTER);
            put(dc, column, 229, _text, _bright, data[0], CENTER);
            dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(column - 24, 232, 48, 4);
            dc.setColor(SWIM_BIKE_RUN[i], Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(column - 24, 232, (data[2] * 48).toNumber(), 4);
        }

        put(dc, 140, 249, _small, _muted, "TRAIN " + trained() + " | " + _distance + (_miles ? " mi" : " km"), CENTER);
    }

    private function divider(dc as Dc, y as Number) as Void {
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(40, y, 200, 1);
    }

    // Hours and minutes of activities today.
    private function trained() as String {
        var seconds = _week[3];
        if (seconds == null) {
            return "--";
        }
        var minutes = seconds.toNumber() / 60;
        return (minutes / 60) + ":" + (minutes % 60).format("%02d");
    }

    // One of today's four numbers with a bar in green, orange or red.
    private function drawGauge(dc as Dc, i as Number) as Void {
        var x = 62 + i * 52;
        var value = _health[i];
        put(dc, x, 180, _heart, _bright, value == null ? "--" : value.format("%.0f"), CENTER);
        put(dc, x, 192, _small, _muted, (["BODY", "STRESS", "RECOV h", "TSS~"] as Array<String>)[i], CENTER);
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 18, 195, 36, 3);
        if (value == null) {
            return;
        }
        // Full bar, then where it turns orange and red. Body Battery counts
        // the other way: a low value is the bad one.
        var full = ([100, 100, 72, 150] as Array<Number>)[i];
        var colour = 0x55FF00;
        if (i == 0) {
            colour = value < 25 ? 0xFF0000 : (value < 50 ? 0xFFAA00 : colour);
        } else {
            var orange = ([0, 40, 12, 60] as Array<Number>)[i];
            var red = ([0, 70, 36, 120] as Array<Number>)[i];
            colour = value >= red ? 0xFF0000 : (value >= orange ? 0xFFAA00 : colour);
        }
        var part = value >= full ? 36 : (value.toFloat() * 36 / full).toNumber();
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 18, 195, part, 3);
    }

    // Seconds and heart rate for designs 1 to 4.
    private function drawLive(dc as Dc) as Void {
        var secondsY = design == DIALS ? 115 : (design == RING ? 130 : (design == DATA ? 118 : 126));
        var secondsX = design == DATA ? 228 : 238;
        var s = System.getClockTime().sec.format("%02d");
        var colour = design == DIALS ? 0xFF5500 : _muted;
        put(dc, secondsX, secondsY, _seconds, colour, s.substring(0, 1) as String, CENTER);
        put(dc, secondsX + 17, secondsY, _seconds, colour, s.substring(1, 2) as String, CENTER);

        var base = design == DIALS ? 262 : (design == RING ? 260 : 268);
        var rate = heartText();
        dc.setColor(_red, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(126, base - 8, 4);
        dc.fillCircle(133, base - 8, 4);
        dc.fillPolygon([[122, base - 7], [138, base - 7], [130, base + 1]]);
        put(dc, 142, base, _heart, _bright, rate, LEFT);
    }
}
