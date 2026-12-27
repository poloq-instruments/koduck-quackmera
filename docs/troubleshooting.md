# Troubleshooting

## The app doesn't open when I connect my camera

- Open the app yourself and click the gear. Is the camera in the list, and does it say **Connected**? If there's an **Add** button next to it, add it. Formatting or replacing the card makes it a new one.
- In the **General** tab, check that **Open automatically** is ticked.
- If you moved the app, open it once from its new place.
- Check that Finder shows the camera as a drive with a `DCIM` folder. If it doesn't, try another cable, as some only charge.

## "macOS is blocking access"

Open **System Settings › Privacy & Security › Files and Folders**, find KODUCK Quackmera, and switch on the drive or folder it needs. The settings window has a button that takes you there.

## macOS keeps asking for permission

It asks once for each version of the app, because hobby apps aren't registered with Apple. If you build the app yourself, that means after every build. Setting `SIGN_ID` avoids it, as explained in [`build.sh`](../build.sh).

## "The folder was not found"

The folder was moved, renamed, or is on a disk that isn't connected. Reconnect it and click **Try Again**, or choose another folder in settings. Nothing is lost: the photos are still on the camera.

## "Could not connect to" my server

Open the folder in Finder first and save the password in your keychain when asked. The app can then reconnect by itself.

## Photos I already have were copied again

The app recognises identical files only. If you edited or converted the copies before the app first saw them, they count as different photos. It also looks only in the folder you chose and its year and month folders, not in others.

## "Could not eject"

Another app is using the camera, often Photos or Preview. Close it and try again.

## Still stuck?

[Open an issue](https://github.com/poloq-instruments/koduck-quackmera/issues/new?template=bug.yml). The log at `~/Library/Logs/KODUCK Quackmera.log` often says what went wrong. It can contain folder and server names, so read it before you share it.
