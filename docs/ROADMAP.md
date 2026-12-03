# Roadmap

Done: maintenance scheduler (pop-up A, notes-panel section, phone tab),
Google Tasks sync (all lists; snooze is TV-only), webcal subscriptions.
App-added maintenance tasks stay in the app (not copied to Google Tasks).

# Earlier decisions

## Maintenance scheduler
- Pop-up style **A**: corner card over the calendar, one task at a time
  ("1 of N"), buttons **Done**, **Snooze**, **Add to notes**.
- **Snooze only hides the task on the TV** (until tomorrow); it does not
  change anything in Google Tasks.
- Due tasks also show as orange 🔧 labels on their day, and in a
  **Maintenance** section that **shares the notes panel**.
- Phone app gets a **Maintenance** tab: "Needs doing" / "Coming up", and an
  "Add task" form (every N weeks/months/years, from when done or fixed dates,
  last done, remind early, pop up on TV, notes such as filter size).

## Google Tasks sync
- **Every task on every Google Tasks list is a maintenance item.**
- Tasks can come from Google Tasks *or* be added in the app; both show together.
- Done on the TV or phone marks the task completed in Google Tasks.
- Google's API does not expose repeat rules or due times (date only); whether
  Google creates the next occurrence of a repeating task completed through the
  API needs testing.
- Needs a Google Cloud project (OAuth, Android client with the app's package
  name and the signing key's SHA-1), sign-in on the Android phone, which syncs
  in the background and relays to the TV. Same project can serve Google
  Calendar later.
- Decided for now: tasks added in the app stay in the app.
- Later: phone background sync (WorkManager) so Done on the TV reaches Google without opening the phone app.

## Also queued
- Two-way Google Calendar sync (phone as bridge, or Google API).
- Back up / Restore button.
- Confirm the signing step shows matching fingerprints (49f37b49...).
