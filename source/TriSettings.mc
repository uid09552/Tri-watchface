import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// On-watch settings: design, colour, weekly goals, distance unit and calories.
class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => Rez.Strings.AppName});
        addItem(new MenuItem(Rez.Strings.Design, null, "Design", null));
        addItem(new MenuItem(Rez.Strings.Colour, null, "Colour", null));
        addItem(new MenuItem(Rez.Strings.GoalRun, null, "GoalRun", null));
        addItem(new MenuItem(Rez.Strings.GoalBike, null, "GoalBike", null));
        addItem(new MenuItem(Rez.Strings.GoalSwim, null, "GoalSwim", null));
        addItem(new MenuItem(Rez.Strings.Units, null, "Units", null));
        addItem(new MenuItem(Rez.Strings.Calories, null, "Calories", null));
        addItem(new MenuItem(Rez.Strings.HeartRate, null, "HeartRate", null));
        refresh();
    }

    // Show the current value under each entry.
    function refresh() as Void {
        var unit = numberSetting("Units", 0) == 1 ? " mi" : " km";
        var keys = ["Design", "Colour", "GoalRun", "GoalBike", "GoalSwim", "Units", "Calories", "HeartRate"];
        for (var i = 0; i < keys.size(); i++) {
            var item = getItem(i);
            if (item != null) {
                var value = numberSetting(keys[i], 0);
                var names = choiceNames(keys[i]);
                if (names == null) {
                    item.setSubLabel(value + unit);
                } else if (value >= 0 && value < names.size()) {
                    item.setSubLabel(names[value]);
                }
            }
        }
    }
}

function choiceNames(key as String) as Array<ResourceId>? {
    if (key.equals("Design")) {
        return [Rez.Strings.Classic, Rez.Strings.TriColour, Rez.Strings.Dials, Rez.Strings.Ring, Rez.Strings.Data] as Array<ResourceId>;
    }
    if (key.equals("Colour")) {
        return [Rez.Strings.Amber, Rez.Strings.Matrix, Rez.Strings.RetroLcd, Rez.Strings.DarkLcd] as Array<ResourceId>;
    }
    if (key.equals("Units")) {
        return [Rez.Strings.Km, Rez.Strings.Mi] as Array<ResourceId>;
    }
    if (key.equals("HeartRate")) {
        return [Rez.Strings.Every1, Rez.Strings.Every5, Rez.Strings.Every10, Rez.Strings.Every30] as Array<ResourceId>;
    }
    if (key.equals("Calories")) {
        return [Rez.Strings.Total, Rez.Strings.Active] as Array<ResourceId>;
    }
    return null;
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as SettingsMenu;

    function initialize(menu as SettingsMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as MenuItem) as Void {
        var key = item.getId() as String;
        var current = numberSetting(key, 0);
        var menu = new WatchUi.Menu2({:title => item.getLabel()});
        var names = choiceNames(key);
        if (names != null) {
            for (var i = 0; i < names.size(); i++) {
                menu.addItem(new MenuItem(names[i], null, i, null));
            }
            menu.setFocus(current);
        } else {
            var step = key.equals("GoalSwim") ? 1 : (key.equals("GoalBike") ? 10 : 5);
            for (var i = 0; i <= 40; i++) {
                menu.addItem(new MenuItem((i * step).toString(), null, i * step, null));
            }
            var focus = current / step;
            menu.setFocus(focus > 40 ? 40 : focus);
        }
        WatchUi.pushView(menu, new ChoiceDelegate(key, _menu), WatchUi.SLIDE_LEFT);
    }
}

class ChoiceDelegate extends WatchUi.Menu2InputDelegate {
    private var _key as String;
    private var _menu as SettingsMenu;

    function initialize(key as String, menu as SettingsMenu) {
        Menu2InputDelegate.initialize();
        _key = key;
        _menu = menu;
    }

    function onSelect(item as MenuItem) as Void {
        Application.Properties.setValue(_key, item.getId() as Number);
        Application.getApp().onSettingsChanged();
        _menu.refresh();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
