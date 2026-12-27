# Tri Watch Face

Connect IQ watch face for the Garmin Enduro 3 (280 x 280 MIP, 64 colours).

Shows sunrise and sunset, weather, calories burned (total, or estimated active), 24-hour time with seconds, date and day of
year, battery %, steps, floors climbed, this week's run, bike and swim distance
against your goals, and heart rate in red.
Seconds and heart rate are hidden while the watch is idle, to save battery.

Settings, on the watch or in the Connect IQ phone app: colour (amber, Matrix
green, retro LCD grey or dark LCD), total or active calories, weekly goals, kilometres or miles. The week starts on Monday. Sideloaded builds only have the settings on the watch.

Touch and hold an element to open its app (heart rate, weather, sunrise, sunset,
date, calories, battery, steps, floors, weekly run and bike).

## Build

1. Install the Connect IQ SDK and the Enduro 3 device with Garmin's SDK Manager
   (needs a free Garmin account).
2. Create a developer key and keep it out of git:
   `openssl genrsa 4096 | openssl pkcs8 -topk8 -outform DER -nocrypt -out developer_key.der`
3. `monkeyc -d enduro3 -f monkey.jungle -o bin/TriWatchFace.prg -y developer_key.der -r -w -l 3`
4. Try it in the simulator (`connectiq`, then `monkeydo bin/TriWatchFace.prg enduro3`)
   or copy the `.prg` to `GARMIN/Apps` on the watch over USB.

## Files

- `source/`: the watch face
- `design/`: interactive mock-up and previews
- `tools/make_fonts.py`: rebuilds the bitmap fonts from Rajdhani Bold and
  Roboto Condensed Bold (both SIL Open Font License, from Google Fonts)
- `tools/preview.py`: approximate preview without Garmin's simulator (Pillow)
