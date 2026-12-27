# How it works

KODUCK Quackmera is about 1,900 lines of Swift in five files, with no dependencies.

| File | What's in it |
| --- | --- |
| [`Engine.swift`](../Sources/Engine.swift) | Finding cameras, copying photos, settings, and opening automatically |
| [`App.swift`](../Sources/App.swift) | The import window and the settings window |
| [`Styles.swift`](../Sources/Styles.swift) | The fifteen camera designs |
| [`Logo.swift`](../Sources/Logo.swift) | The logo, as paths |
| [`main.swift`](../Sources/main.swift) | Starts the app |

## Opening when a camera is connected

The app doesn't run in the background. It installs a launch agent with `StartOnMount`, so macOS starts it whenever a drive is connected. It checks whether the drive is one of your cameras, and quits without showing anything if it isn't.

While your camera stays connected the app stays open, hidden if you closed the window. Otherwise it would pop up again each time another drive is connected.

## Recognising your camera

A drive can be added if it has a `DCIM` folder. It's then recognised by its volume ID and its size, not its name, so you can rename it. Formatting the card usually changes the ID.

The app also looks in `SPIDCIM`, where the Charmera keeps the photos in its internal storage.

## Deciding what's new

1. Every file on the camera is identified by its SHA-256 hash, so a photo is the same photo whatever it's called.
2. Hashes that are already in the camera's history are skipped. That's why moving, editing or deleting a copy doesn't bring it back.
3. The rest are compared with the files in the destination folder, and its year and month folders. Identical ones are added to the history and not copied again. Other folders in there are never opened.

Reading a whole card is slow, so the hashes are remembered. A file is only read in full again if its name, size, date or first 64 KB changed.

## Copying safely

Each photo is first written to a hidden `.partial` file, read back and compared with the original. Only then does it get its real name. If the camera is unplugged halfway, you're left with complete photos, and the rest are copied next time.

The camera is only ever read.

## File names

`2026-12-26_153012_PICT0042.jpg` is the date and time the photo was taken, according to the camera, followed by its original name. With month folders on, it goes in `2026/12`. If the name is taken by a different photo, `-2` is added.

## Files it keeps

| Where | What |
| --- | --- |
| `~/Library/LaunchAgents/io.github.poloq-instruments.koduck-quackmera.plist` | Opens the app when a drive is connected |
| `~/Library/Preferences/io.github.poloq-instruments.koduck-quackmera.plist` | Your settings |
| `~/Library/Application Support/KODUCK Quackmera/` | What was imported from each camera |
| `~/Library/Logs/KODUCK Quackmera.log` | Errors |

To remove everything, untick **Open automatically** in settings, quit the app, delete it, and then run:

```sh
defaults delete io.github.poloq-instruments.koduck-quackmera
rm -r ~/Library/Application\ Support/KODUCK\ Quackmera
rm -f ~/Library/Logs/KODUCK\ Quackmera.log
```

## A camera with the wrong clock

If a camera's clock was wrong for a while, the app can correct those dates as it imports. There's no button for it, because hardly anyone needs it. In the `cards` setting, which is JSON, two values per camera do the work: `clockFixDays` is the number of days to add, and photos dated before `clockFixBefore` (in seconds since 1 January 2001) are the ones corrected.
