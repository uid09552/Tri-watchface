import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

module TriData {
    const GARMIN_EPOCH = 631065600; // 1989-12-31 UTC in Unix seconds

    // Metres since Monday: [run, bike, swim]. Null means the watch gave no data.
    // Not DeviceSettings.firstDayOfWeek: set to Sunday, it hides the whole
    // training week on a Sunday.
    function weekMetres() as Array<Numeric?> {
        var sums = [0, 0, 0] as Array<Number>;
        var found = false;
        var now = Time.now().value();
        var weekday = Gregorian.info(Time.now(), Time.FORMAT_SHORT).day_of_week as Number;
        var back = (weekday + 5) % 7; // Sunday is 1, Monday is 2
        var start = Time.today().value() - back * Gregorian.SECONDS_PER_DAY;

        var history = UserProfile.getUserActivityHistory();
        var entry = history.next();
        while (entry != null) {
            found = true;
            var started = entry.startTime;
            var metres = entry.distance;
            if (started != null && metres != null) {
                var t = started.value();
                // Some firmware counts startTime from Garmin's 1989 epoch. Subtract
                // here: adding to a Unix time overflows a 32-bit Number.
                if (t <= now + Gregorian.SECONDS_PER_DAY - GARMIN_EPOCH) {
                    t += GARMIN_EPOCH;
                }
                if (t >= start) {
                    if (entry.type == Activity.SPORT_RUNNING) {
                        sums[0] += metres;
                    } else if (entry.type == Activity.SPORT_CYCLING || entry.type == Activity.SPORT_E_BIKING) {
                        sums[1] += metres;
                    } else if (entry.type == Activity.SPORT_SWIMMING) {
                        sums[2] += metres;
                    }
                }
            }
            entry = history.next();
        }
        if (!found) {
            // No history at all: use the watch's own totals (none for swims).
            return [
                complicationValue(Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE),
                complicationValue(Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE),
                null
            ] as Array<Numeric?>;
        }
        return sums as Array<Numeric?>;
    }

    function complicationValue(type as Complications.Type) as Numeric? {
        try {
            var value = Complications.getComplication(new Complications.Id(type)).value;
            if (value instanceof Float || value instanceof Number) {
                return value;
            }
        } catch (e) {
            // This watch does not offer it.
        }
        return null;
    }

    // For the Data design: [Body Battery, stress, recovery hours, VO2max,
    // resting heart rate, intensity minutes this week, altitude].
    function health() as Array<String> {
        var info = ActivityMonitor.getInfo();
        var profile = UserProfile.getProfile();
        var activity = Activity.getActivityInfo();
        var stress = info has :stressScore ? info.stressScore : null;
        var minutes = info.activeMinutesWeek;
        var altitude = activity != null ? activity.altitude : null;
        var metres = System.getDeviceSettings().elevationUnits == System.UNIT_METRIC;
        var recovery = info.timeToRecovery;
        return [
            number(complicationValue(Complications.COMPLICATION_TYPE_BODY_BATTERY)),
            number(stress),
            recovery == null ? "--" : recovery + "h",
            number(profile.vo2maxRunning),
            number(profile.restingHeartRate),
            number(minutes == null ? null : minutes.total),
            altitude == null ? "--" : (metres ? altitude : altitude * 3.28084).format("%.0f") + (metres ? "m" : "ft")
        ] as Array<String>;
    }

    function number(value as Numeric?) as String {
        return value == null ? "--" : value.format("%.0f");
    }

    // Today's high and low, chance of rain and wind, e.g.
    // "H 12° L 4° | RAIN 20% | 14 km/h"; empty without weather.
    function detail() as String {
        var now = Weather.getCurrentConditions();
        if (now == null) {
            return "";
        }
        var settings = System.getDeviceSettings();
        var parts = [] as Array<String>;
        var high = now.highTemperature;
        var low = now.lowTemperature;
        if (high != null && low != null) {
            if (settings.temperatureUnits == System.UNIT_STATUTE) {
                high = high * 1.8 + 32;
                low = low * 1.8 + 32;
            }
            parts.add("H " + high.format("%.0f") + "° L " + low.format("%.0f") + "°");
        }
        var rain = now.precipitationChance;
        if (rain != null) {
            parts.add("RAIN " + rain + "%");
        }
        var wind = now.windSpeed; // metres per second
        if (wind != null) {
            var miles = settings.distanceUnits == System.UNIT_STATUTE;
            parts.add((wind * (miles ? 2.23694 : 3.6)).format("%.0f") + (miles ? " mph" : " km/h"));
        }
        var text = "";
        for (var i = 0; i < parts.size(); i++) {
            text += (i > 0 ? " | " : "") + parts[i];
        }
        return text;
    }

    function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return sample.heartRate;
        }
        return null;
    }

    // Today's calories from daily movement and activities. Garmin only gives the
    // total, so subtract the resting burn since midnight (Mifflin-St Jeor).
    function activeCalories() as Number? {
        var total = ActivityMonitor.getInfo().calories;
        var profile = UserProfile.getProfile();
        var grams = profile.weight;
        var height = profile.height;
        var born = profile.birthYear;
        if (total == null || grams == null || height == null || born == null) {
            return null;
        }
        var age = (Gregorian.info(Time.now(), Time.FORMAT_SHORT).year as Number) - born;
        var daily = grams / 100.0 + 6.25 * height - 5 * age + (profile.gender == UserProfile.GENDER_MALE ? 5 : -161);
        var clockTime = System.getClockTime();
        var active = total - (daily * (clockTime.hour * 60 + clockTime.min) / 1440).toNumber();
        return active > 0 ? active : 0;
    }

    function clock(moment as Time.Moment?) as String {
        if (moment == null) {
            return "--:--";
        }
        var t = Gregorian.info(moment, Time.FORMAT_SHORT);
        return Lang.format("$1$:$2$", [t.hour.format("%02d"), t.min.format("%02d")]);
    }

    // Where the weather was observed, else the last GPS fix, else the last
    // place seen. All need the Positioning permission; GPS is never started.
    function location(weather as Weather.CurrentConditions?) as Position.Location? {
        var place = weather != null ? weather.observationLocationPosition : null;
        if (place == null) {
            var info = Activity.getActivityInfo();
            place = info != null ? info.currentLocation : null;
        }
        var savedLat = Application.Storage.getValue("lat");
        var savedLon = Application.Storage.getValue("lon");
        if (place != null) {
            // Whole hundredths of a degree (about 1 km), saved only on change.
            var degrees = place.toDegrees();
            var lat = Math.round(degrees[0] * 100).toNumber();
            var lon = Math.round(degrees[1] * 100).toNumber();
            if (!lat.equals(savedLat) || !lon.equals(savedLon)) {
                Application.Storage.setValue("lat", lat);
                Application.Storage.setValue("lon", lon);
            }
            return place;
        }
        if (savedLat instanceof Number && savedLon instanceof Number) {
            return new Position.Location({
                :latitude => savedLat / 100.0,
                :longitude => savedLon / 100.0,
                :format => :degrees
            });
        }
        return null;
    }

    // [sunrise, sunset, "9°C | CLOUDY"]
    function sky() as Array<String> {
        var now = Weather.getCurrentConditions();
        var rise = null;
        var set = null;
        var place = location(now);
        if (place != null) {
            rise = Weather.getSunrise(place, Time.now());
            set = Weather.getSunset(place, Time.now());
        }
        if (now == null) {
            return [clock(rise), clock(set), "NO WEATHER"] as Array<String>;
        }
        var text = condition(now.condition);
        var degrees = now.temperature;
        if (degrees != null) {
            var unit = "C";
            if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
                degrees = degrees * 1.8 + 32;
                unit = "F";
            }
            var shown = Math.round(degrees.toFloat()).format("%.0f") + "°" + unit;
            text = text.equals("") ? shown : shown + " | " + text;
        }
        return [clock(rise), clock(set), text] as Array<String>;
    }

    function condition(code as Number?) as String {
        if (code == null) {
            return "";
        }
        switch (code) {
            case Weather.CONDITION_CLEAR:
            case Weather.CONDITION_MOSTLY_CLEAR:
            case Weather.CONDITION_FAIR:
                return "CLEAR";
            case Weather.CONDITION_PARTLY_CLOUDY:
            case Weather.CONDITION_PARTLY_CLEAR:
            case Weather.CONDITION_THIN_CLOUDS:
                return "PT.CLOUD";
            case Weather.CONDITION_CLOUDY:
            case Weather.CONDITION_MOSTLY_CLOUDY:
                return "CLOUDY";
            case Weather.CONDITION_WINDY:
            case Weather.CONDITION_SQUALL:
                return "WINDY";
            case Weather.CONDITION_FOG:
            case Weather.CONDITION_MIST:
            case Weather.CONDITION_HAZE:
            case Weather.CONDITION_HAZY:
                return "FOG";
            case Weather.CONDITION_LIGHT_RAIN:
            case Weather.CONDITION_DRIZZLE:
                return "LT.RAIN";
            case Weather.CONDITION_RAIN:
            case Weather.CONDITION_HEAVY_RAIN:
            case Weather.CONDITION_FREEZING_RAIN:
                return "RAIN";
            case Weather.CONDITION_SHOWERS:
            case Weather.CONDITION_LIGHT_SHOWERS:
            case Weather.CONDITION_HEAVY_SHOWERS:
            case Weather.CONDITION_SCATTERED_SHOWERS:
            case Weather.CONDITION_CHANCE_OF_SHOWERS:
                return "SHOWERS";
            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
            case Weather.CONDITION_CHANCE_OF_THUNDERSTORMS:
                return "STORM";
            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_FLURRIES:
            case Weather.CONDITION_ICE_SNOW:
                return "SNOW";
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_RAIN_SNOW:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_HEAVY_RAIN_SNOW:
            case Weather.CONDITION_SLEET:
                return "SLEET";
            case Weather.CONDITION_HAIL:
                return "HAIL";
        }
        return "";
    }
}
