# Vizio TV Remote (phone app)

A Flutter app for Android (built for a Pixel 10) that pairs with a Vizio SmartCast TV over
your home Wi-Fi and turns it on and off.

## Before you start (on the TV)

1. **Menu > System > Power Mode > Quick Start.** In the default Eco mode the TV
   switches its network off when it's off, so nothing can turn it back on.
2. **Menu > Network > Network Information**: write down the IP address. Ideally
   reserve that address in your router so it doesn't change.

## Get it on your Pixel (no computer needed)

Every push to `main` builds the app on GitHub (`.github/workflows/build-apk.yml`)
and publishes `tv-remote.apk` under the repo's **Releases**.

1. On the Pixel, open the repo on github.com > **Releases** > latest build >
   tap `tv-remote.apk`.
2. Open the download. Android asks to allow your browser to "install unknown
   apps"; allow it, then tap **Install**.
3. To update later: uninstall the old version first (each build is signed with
   a fresh key), then install the new APK.

## Build it yourself instead

You build the app on a computer (Windows, Mac or Linux) and install it on the phone.

**One-time setup**
1. Install Flutter and Android Studio: https://docs.flutter.dev/get-started/install
   (pick your computer's OS, then "Android"). Run `flutter doctor` until the
   Android lines are green.
2. On the Pixel: **Settings > About phone**, tap **Build number** 7 times to
   unlock Developer options. Then **Settings > System > Developer options**
   and turn on **USB debugging**.

**Build and install**
```bash
cd vizio_remote
flutter create --platforms=android --org com.example.tvremote .
flutter pub get
flutter run --release        # Pixel plugged in by USB; tap "Allow" on the phone
```
`flutter create` fills in the rest of the Android project and keeps the
`AndroidManifest.xml` already here (it adds the internet permission).

After that the **TV Remote** icon stays on your phone; you don't need the
computer again unless you change the code.

**No-cable alternative:** `flutter build apk --release`, copy
`build/app/outputs/flutter-apk/app-release.apk` to the phone (Google Drive,
email, USB), open it and allow "install unknown apps" when asked.

## Using it

1. Enter the TV's IP address and tap **Pair with TV**.
2. A 4-digit PIN appears on the TV. Type it into the phone.
3. The app saves the pairing. Use the big button to toggle power, or **On** / **Off**.

## How it works

`lib/vizio_api.dart` calls the TV's local SmartCast API (HTTPS on port 7345, or
9000 on older TVs):

| Action  | Request |
|---------|---------|
| Pair    | `PUT /pairing/start`, then `PUT /pairing/pair` with the PIN, returning an auth token |
| Status  | `GET /state/device/power_mode` (`VALUE` 1 = on) |
| Power   | `PUT /key_command/` with codeset 11, code 0 = off, 1 = on, 2 = toggle |

The same client code can be reused for volume, input, and app launching later.
