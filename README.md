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
`github.com/RSid89/calendar/releases/latest/download/calendar-app-tv.apk`
(tip: make a short code for it at aftv.news and type that into Downloader)
and install. Open **Calendar App** from the apps row.

**Phone (Android):** download
`github.com/RSid89/calendar/releases/latest/download/calendar-app-phone.apk`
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

## Features

- Month calendar with weather (°C), moon phases and Canadian holidays.
- Events and notes from the phone app, the TV remote (keyboard or voice), or
  the iPhone web version served by the TV.
- Multi-day entries, weekly repeats with an end date.
- **Maintenance:** tasks with their own repeat schedule, plus every task on
  your Google Tasks lists. Due ones pop up in the corner of the TV
  (Done / Snooze until tomorrow / Add to notes) and show under the notes.
- **Subscribed calendars:** webcal / .ics links (school, sports, Google
  Calendar's secret iCal address), read-only, refreshed hourly by the TV.

Google Tasks needs a one-time Google Cloud setup: see
[docs/GOOGLE_SETUP.md](docs/GOOGLE_SETUP.md).
