# Tri Watch Face

A triathlon watch face for the Garmin Enduro 3 (280 × 280 MIP display), written
in Monkey C with Connect IQ.

| Amber | Matrix green | Retro LCD grey | Dark LCD |
|:---:|:---:|:---:|:---:|
| <img src="design/screenshots/amber.png" width="200" alt="Amber style"> | <img src="design/screenshots/matrix.png" width="200" alt="Matrix green style"> | <img src="design/screenshots/lcd-grey.png" width="200" alt="Retro LCD grey style"> | <img src="design/screenshots/lcd-dark.png" width="200" alt="Dark LCD style"> |

Four more designs give each sport its own colour:

| Tri Colour | Three Dials | Race Ring | Data |
|:---:|:---:|:---:|:---:|
| <img src="design/screenshots/tri-colour.png" width="200" alt="Tri Colour design"> | <img src="design/screenshots/dials.png" width="200" alt="Three Dials design"> | <img src="design/screenshots/ring.png" width="200" alt="Race Ring design"> | <img src="design/screenshots/data.png" width="200" alt="Data design with health and weather details"> |

While the watch is idle, seconds and heart rate are hidden:

<img src="design/screenshots/idle.png" width="200" alt="Idle view without seconds and heart rate">

*Screenshots are rendered by `tools/screenshots.py` with sample values; they are
not photos of a watch.*

## Features

- Sunrise, sunset, temperature and weather
- 24-hour time, date and day of the year
- Battery, steps, floors climbed and calories
- This week's run, bike and swim distance against your goals
- Seconds and heart rate, shown only while the watch is awake
- Five designs: Classic, Tri Colour, Three Dials, Race Ring, Data
- Data design adds high and low, chance of rain, wind, and today's Body
  Battery, stress, recovery time, estimated TSS, training time and distance
- Four colours for Classic: amber, Matrix green, retro LCD grey, dark LCD
- Touch and hold an item to open its app

## Settings

On the watch (watch face settings), or in the Connect IQ phone app for store
installs. Sideloaded builds can only be set on the watch.

| Setting | Choices | Default |
|---|---|---|
| Design | Classic, Tri Colour, Three Dials, Race Ring, Data | Classic |
| Colour (Classic only) | Amber, Matrix green, Retro LCD grey, Dark LCD | Amber |
| Weekly run / bike / swim goal | 0–999 | 40 / 150 / 6 |
| Distance unit | Kilometres, Miles | Kilometres |
| Calories | Total, Active (estimate) | Total |
| Heart rate update | Every 1, 5, 10 or 30 seconds | 5 seconds |

## Build

1. Install the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/)
   and, in its SDK Manager, the Enduro 3 device (needs a free Garmin account).
2. Create a developer key. Keep it private; `.gitignore` excludes it.

   ```sh
   openssl genrsa 4096 | openssl pkcs8 -topk8 -outform DER -nocrypt -out developer_key.der
   ```

3. Compile:

   ```sh
   monkeyc -d enduro3 -f monkey.jungle -o bin/TriWatchFace.prg -y developer_key.der -r -w -l 3
   ```

4. Try it in the simulator (`connectiq`, then `monkeydo bin/TriWatchFace.prg enduro3`),
   or copy the `.prg` to `GARMIN/Apps` on the watch over USB.

If you publish your own version, give it a new application `id` in
`manifest.xml`.

## CI and releases

Every push and pull request builds the face with `ci/build.sh`; the `.prg` is
attached to the workflow run. A tag such as `v1.0.0` also creates a GitHub
release with the file:

```sh
git tag v1.0.0 && git push origin v1.0.0
```

You can also create the release on GitHub (**Releases → Draft a new release**,
with a new tag); CI then attaches the file to it.

The tag must be three numbers after the `v`. To sign builds with your own key,
add a repository secret `CIQ_DEVELOPER_KEY` containing
`base64 -w0 developer_key.der`.

CI has no Garmin login, so it compiles against the stand-in device file
`ci/enduro3-compiler.json`, not Garmin's own.

## Project layout

| Path | Contents |
|---|---|
| `source/` | View, data, settings and touch handling |
| `resources/` | Strings, settings, bitmap fonts, icon |
| `tools/make_fonts.py` | Rebuilds fonts and icon: `python3 tools/make_fonts.py Rajdhani-Bold.ttf RobotoCondensed-Bold.ttf` |
| `tools/preview.py` | Approximate preview without the simulator: `python3 tools/preview.py out.png [style 0-3]` |
| `tools/screenshots.py` | Rebuilds the screenshots above |
| `design/` | Screenshots and an HTML mock-up |

Both tools need Python 3 and [Pillow](https://pypi.org/project/pillow/). The
layout is fixed for 280 × 280, so other screen sizes need new coordinates.

## Battery

While idle the face redraws once a minute, without seconds or heart rate. While
awake, everything else is drawn into a buffer and copied each second.

| Data | Read at most every |
|---|---|
| Battery, steps, floors, calories | 1 minute awake, 5 minutes idle |
| Weather, sun times | 30 minutes (5 if weather is missing), and after returning to the face |
| Activity history | 6 hours, after returning to the face, and on a new day |
| Heart rate, awake only | 5 seconds, or 1, 10 or 30 in the settings |

Weather and history are read only while the watch is idle, because buttons do not respond
while it is being read. After an activity, the new totals appear once the watch
goes idle.

## Privacy and permissions

The face has no network permission and sends nothing anywhere.

| Permission | Used for |
|---|---|
| UserProfile | Weekly distances from activity history; resting-calorie estimate |
| Positioning | Sunrise and sunset. A position rounded to about 1 km is stored on the watch. GPS is never started |
| ComplicationSubscriber | Opening apps on touch and hold; fallback weekly totals |

## Limitations

- Developed for and installed only on the Enduro 3.
- Weekly distances count only activities stored on the watch, from Monday.
  Multisport activities may not be counted.
- "TSS~" is an estimate from today's moderate and vigorous heart-rate minutes,
  not the Training Stress Score from power or pace.
- Garmin reports only total calories. "Active" subtracts a resting estimate
  (Mifflin-St Jeor) based on your watch profile.

## License

[MIT](LICENSE). The bitmap fonts made from Rajdhani and Roboto Condensed stay
under the SIL Open Font License; see [licenses](licenses/README.md).

This is an independent project, not affiliated with or endorsed by Garmin.
