<p align="center">
  <img src="docs/images/banner.png" alt="Koduck Quackmera: plug in your keychain camera, your photos copy themselves" width="100%">
</p>

<p align="center">
  <a href="https://github.com/poloq-instruments/koduck-quackmera/releases/latest"><img src="https://img.shields.io/github/v/release/poloq-instruments/koduck-quackmera?color=D9000D&label=download" alt="Latest release"></a>
  <a href="https://github.com/poloq-instruments/koduck-quackmera/actions/workflows/build.yml"><img src="https://github.com/poloq-instruments/koduck-quackmera/actions/workflows/build.yml/badge.svg" alt="Build status"></a>
  <img src="https://img.shields.io/badge/macOS-12%2B-1E1C1D" alt="macOS 12 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-FDB813" alt="MIT licence"></a>
</p>

<p align="center">
  A small Mac app for the Kodak Charmera and other cameras that show up as a drive.<br>
  Connect the camera, and new photos land in the folder you chose, named by date.
</p>

<p align="center">
  <img src="docs/images/import.png" alt="The import window counting 12 photos as they are copied, then ejecting the camera" width="520">
</p>

## What it does

- **Opens by itself** when you connect a camera you've added, and ignores every other drive.
- **Copies only what's new.** Photos you've already imported are skipped, even if you renamed, edited or moved the copies.
- **Names photos by date,** such as `2026-12-26_153012_PICT0042.jpg`, so they sort properly. Month folders are optional.
- **Never deletes or changes anything on the camera.**
- **Saves anywhere:** a folder on your Mac, an external disk, or a network share, which it reconnects to when needed.
- **Handles several cameras,** each with its own name, folder and design. Or give them the same folder to keep the photos together.
- **Ejects the camera** when you're done.

## Pick your camera

Fourteen designs inspired by the 1987 and Millennium editions, and a classic compact for everything else.

<p align="center">
  <img src="docs/images/designs.png" alt="The fifteen designs: Classic, Yellow, Red, Grey, Cream, Space, Blue, Clear, and Millennium Silver, Pink, Orange, Green, Gold, Blue and Chrome" width="100%">
</p>

The artwork fills in from left to right as your photos are copied. Every design is drawn in code, and [adding one](docs/adding-a-design.md) is a good first contribution.

## Install

1. Download **KODUCK-Quackmera.dmg** from the [latest release](https://github.com/poloq-instruments/koduck-quackmera/releases/latest), open it, and drag the app onto Applications.
2. Open the app from Applications. macOS will say it couldn't verify the app. That's expected: click **Done**, not Move to Trash.
3. Go to **System Settings › Privacy & Security**, scroll down to the message about KODUCK Quackmera, and click **Open Anyway**. You only do this once per version.
4. Connect your camera and click **Add** next to it. Choose a design and a folder, then click **Start**. If macOS asks for access to the camera or the folder, click **Allow**.

On macOS 14 or earlier, you can replace steps 2 and 3 by right-clicking the app and choosing **Open**.

> [!NOTE]
> **Why the warning?** Apple only vouches for apps from developers who pay for a yearly membership, and this is a free hobby project. If you'd rather not trust a stranger's download, that's sensible: all the code is here, and [building it yourself](#build-it-yourself) takes one command.

## Settings

Click the gear in the import window. **Cameras** has each camera's own settings, and **General** has the few that apply to the whole app.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
    <img src="docs/images/settings-light.png" alt="The settings window, with a list of cameras on the left and the selected camera's name, folder and design on the right" width="820">
  </picture>
</p>

## Questions

<details>
<summary><b>Will it work with my camera?</b></summary><br>

It should, if the camera or its memory card shows up in Finder with a `DCIM` folder, which is how almost all cameras store photos. Phones and cameras that connect in another way (PTP or MTP) won't appear, but their memory card will if you use a card reader.

So far it has been used with a Kodak Charmera. If you try another camera, please [tell us how it went](https://github.com/poloq-instruments/koduck-quackmera/issues/new?template=camera.yml).
</details>

<details>
<summary><b>Which files does it copy?</b></summary><br>

The common photo, RAW and video formats, including JPG, HEIC, PNG, TIFF, DNG, CR3, NEF, ARW, RAF, AVI, MOV and MP4. If a card has files it doesn't know, it tells you instead of quietly leaving them behind.
</details>

<details>
<summary><b>My photos have the wrong date. Why?</b></summary><br>

The date comes from the camera's own clock. Set it on the camera before you take more photos. If the newest photo's date looks wrong, the app says so after importing.
</details>

<details>
<summary><b>I formatted the card, and the camera isn't recognised any more.</b></summary><br>

Formatting usually gives the card a new identity. Open settings and add it again.
</details>

<details>
<summary><b>Does it send anything anywhere?</b></summary><br>

No. There are no accounts, analytics or update checks. The only network connection it makes is to your own network folder, if you chose one.
</details>

<details>
<summary><b>Is there a Windows or Linux version?</b></summary><br>

No. The app is built on parts of macOS, so those would be separate apps. If you make one, open an issue and we'll link to it.
</details>

<details>
<summary><b>How do I remove it?</b></summary><br>

In settings, under **General**, untick **Open automatically**. Then put the app in the Bin. Your photos stay where they are. To remove its settings and history too, see [the files it keeps](docs/how-it-works.md#files-it-keeps).
</details>

Something else? See [troubleshooting](docs/troubleshooting.md).

## Build it yourself

You need a Mac with Apple's Command Line Tools (`xcode-select --install`). Xcode isn't necessary, and there are no other dependencies.

```sh
git clone https://github.com/poloq-instruments/koduck-quackmera.git
cd koduck-quackmera
./build.sh
open build
```

Then drag the app to Applications. An app you built yourself opens without the warning.

| Command | What it does |
| --- | --- |
| `./build.sh` | Builds the app for Apple silicon and Intel |
| `./build.sh --dmg` | Also makes the disk image |
| `./scripts/test.sh` | Imports from a made-up camera and checks the result |
| `./scripts/images.sh` | Redraws the pictures on this page |

Curious how it works inside? Read [how it works](docs/how-it-works.md).

## Contributing

Bug reports, camera reports, new designs and fixes are all welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how.

**What's been tested:** the app has been used with a Kodak Charmera, on an Apple silicon Mac with macOS 26. It's built for Intel Macs and for macOS 12 and later too, but those are waiting for someone to try them. If that's you, please [say how it went](https://github.com/poloq-instruments/koduck-quackmera/issues/new?template=camera.yml).

## Buy me a coffee

The app is free and stays free. If it saved you some time and you'd like to say thanks:

<a href="https://buymeacoffee.com/poloq"><img src="https://img.shields.io/badge/Buy_me_a_coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>

## Licence

[MIT](LICENSE). Do what you like with it.

This is a free fan project and a bit of a joke. It isn't made by, endorsed by or connected with Kodak, the makers of the Charmera, or anyone who owns a more famous yellow duck. Kodak and Charmera are trademarks of their owners, and are named here only to say what the app works with.
