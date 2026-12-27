# Contributing

Thanks for helping. This is a small hobby project, so nothing here is formal.

## Ways to help

- **Tell us about your camera.** A [camera report](https://github.com/poloq-instruments/koduck-quackmera/issues/new?template=camera.yml) is useful even if everything worked, above all from an Intel Mac or an older macOS.
- **Report a bug** with the [bug form](https://github.com/poloq-instruments/koduck-quackmera/issues/new?template=bug.yml).
- **Draw a design.** See [adding a design](docs/adding-a-design.md).
- **Fix something.** For anything bigger than a small fix, open an issue first so you don't spend an evening on something that won't fit.

## Working on the code

You need a Mac with the Command Line Tools (`xcode-select --install`).

```sh
./scripts/test.sh   # a few seconds
./build.sh          # build/KODUCK Quackmera.app
```

[How it works](docs/how-it-works.md) explains where everything is.

macOS treats every build as a new app and asks for permissions again. If that gets tiring, set `SIGN_ID` to one of your own certificates, as explained in `build.sh`.

## Before you open a pull request

- The tests pass. If you changed how photos are imported, add a check to `Tests/main.swift`.
- If you changed a design or a window, run `./scripts/images.sh` and include the new pictures.
- There's a line about it in `CHANGELOG.md`, under *Unreleased*.

## What the project cares about

1. **Never risk anyone's photos.** The app doesn't write to the camera, and checks every copy.
2. **Stay small.** No dependencies, and a new setting only when many people need it.
3. **Stay simple to use.** Someone who has never seen the app should get it right the first time.

## Style

Follow the code around you. Comments explain why, not what. Text in the app is short, plain and friendly.

By contributing, you agree that your work is released under the [MIT licence](LICENSE), and to follow the [code of conduct](CODE_OF_CONDUCT.md).

## Making a release

For maintainers: move the *Unreleased* notes in `CHANGELOG.md` under a new version and commit. Then push a tag such as `v1.1.0`. GitHub builds the disk image and publishes the release with those notes.
