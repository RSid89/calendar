# Calendar App

A family wall calendar for a TV (Google TV Streamer), with a phone app to add
events and notes over your home Wi-Fi.

| Folder | What it is |
|---|---|
| `tv_app/` | The calendar shown on the TV. Keeps the data, fetches weather, and runs a small server phones talk to. |
| `lib/` (repo root) | The phone companion app: calendar, notes, pairing, weather town. |
| `calendar_core/` | Code shared by both: data format, sync protocol, holidays, moon phases, weather parsing. |

GitHub Actions (`.github/workflows/main.yml`) tests everything and publishes
`calendar-app-tv.apk` and `calendar-app-phone.apk` under **Releases**.

## Install

**TV (Google TV Streamer):** in the Downloader app, open
`github.com/RSid89/tv-remote/releases/latest/download/calendar-app-tv.apk`
and install. Open **Calendar App** from the apps row.

**Phone (Android):** download `calendar-app-phone.apk` from the latest release
and install it. Open it, go to the **TV** tab, tap **Pair** next to the TV, and
type the 4-digit code the TV shows. Allow **Nearby devices** when asked.

## How sync works

The TV holds the calendar. Phones on the same Wi-Fi find it over mDNS
(`_calendarapp._tcp`, port 8787) and send changes as JSON (see
`calendar_core/lib/src/sync.dart`). If the TV is off, the phone keeps the
change and sends it next time the app is open and the TV is reachable.

Weather comes from Open-Meteo (free, no key): daily high/low in °C for the
month so far and about 16 days ahead.

## Later: iPhone

The phone app is Flutter, so it can be built for iOS. The iOS project's
`Info.plist` needs `NSLocalNetworkUsageDescription` and `NSBonjourServices`
containing `_calendarapp._tcp`. Building and installing on an iPhone requires
a Mac with Xcode (and an Apple developer account to keep it installed).
