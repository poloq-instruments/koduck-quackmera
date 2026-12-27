# Adding a design

Each design is one `CameraStyle` in [`Styles.swift`](../Sources/Styles.swift), drawn in code with a few helpers. There are no image files.

![All the designs](images/designs.png)

## The canvas

Everything is drawn in a space of 460 × 256 points, with (0, 0) at the **top left**.

| Part | Where |
| --- | --- |
| Flash | centred on (68, 35) |
| Name | x 119 to 364, y 15 to 55 |
| Photo counter | (372, 15), 73 × 48 |
| Lens | centred on (256, 123), radius 44 |
| Your artwork | mostly y 64 to 180 |
| Message and buttons | y 193 and below, so keep it plain |

The app draws the flash, the name, the counter and the lens for you, on top of your artwork. In settings, the design is cropped at y 193.

## A complete example

```swift
static let sunset = CameraStyle(id: "sunset", name: "Sunset", body: (0xFFE3C2, 0xF7C58F)) {
    clipped(rounded(15, 70, 430, 110, 8)) {
        for (i, color) in [0x5B2A86, 0xB83280, 0xF0563F, 0xFFB03A].enumerated() {
            fill(rgb(color), 15, 70 + CGFloat(i) * 27.5, 430, 27.5)
        }
    }
    circle(380, 125, 30, rgb(0xFFF1C9))
}
```

Then add it to `CameraStyle.all`, next to its edition.

## Options

| Option | What it changes |
| --- | --- |
| `body` | The top and bottom colours of the camera |
| `textColor` | The message, and "Quackmera" in the name |
| `brand` | "Koduck" in the name |
| `button`, `buttonText` | The buttons |
| `silverLens` | The Millennium lens, flash and counter instead of the 1987 ones |
| `header` | The size of the name: `.large`, `.small`, `.tagline`, or `.none` |
| `texture` | A pattern over the whole body, like the stripes on Millennium Orange |

The last block is the artwork. **It fades in from left to right as photos are copied,** so put the interesting parts there. Anything in `texture` stays solid.

The helpers are `fill`, `circle`, `polygon`, `rounded`, `clipped`, `text`, `lettering` (text stretched to fit a box), `pixels` and `Logo.draw`. Reading a design close to what you want is the quickest way to learn them.

## Checking it

```sh
./scripts/images.sh
```

This redraws `docs/images/designs.png` with your design in it. Include the new pictures in your pull request. Before you send it, please check that:

- the message at the bottom is easy to read,
- the lens doesn't hide anything important,
- it still looks good at the small size used in settings,
- it uses only fonts that come with macOS,
- it doesn't include anyone's real logo. The duck is as close as we get.
