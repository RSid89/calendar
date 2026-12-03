# Connecting Google Tasks (one-time setup, about 30 minutes)

Google only lets an app read your Tasks after you register it in your own
(free) Google Cloud project. Use the **personal Google account that has your
Tasks lists**.

Before starting, check the latest build's summary page shows the family
signing key for both apps (SHA-256 starting `49f37b49`). Google sign-in only
works if the phone app is signed with that key.

## 1. Create the project
1. Go to **console.cloud.google.com** and sign in with your personal Google account.
2. Top bar: **Select a project > New project**. Name: `Calendar App`. Click **Create**,
   then make sure it's selected in the top bar.

## 2. Turn on the Tasks API
1. Menu > **APIs & Services > Library**.
2. Search **Google Tasks API**, open it, click **Enable**.

## 3. Sign-in screen (Google Auth Platform)
1. Menu > **APIs & Services > OAuth consent screen** (or **Google Auth Platform**). Click **Get started**.
2. App name `Calendar App`, support email: yours. **Audience: External**. Contact email: yours. Finish/Create.
3. **Data access > Add or remove scopes**: tick `.../auth/tasks` (Google Tasks API). Save.
4. **Audience > Publish app** (to *In production*). Without this Google signs you out
   every 7 days. It stays an "unverified" personal app; that's fine for family use.

## 4. Android client (lets the phone app sign in)
1. **Clients > Create client**. Type: **Android**.
2. Package name: `com.example.calendarapp.calendar_app_phone`
3. SHA-1 certificate fingerprint:
   `E1:A3:63:14:5B:33:C4:98:47:54:01:A0:F8:83:CD:27:3F:44:BD:7A`
4. **Create**.

## 5. Web client (its ID goes into the build)
1. **Clients > Create client**. Type: **Web application**. Name `Calendar App web`. **Create**.
2. Copy the **Client ID** (ends in `.apps.googleusercontent.com`). The client secret isn't needed.

## 6. Give the ID to the GitHub build
1. GitHub repo > **Settings > Secrets and variables > Actions > Variables** tab.
2. **New repository variable**: name `GOOGLE_WEB_CLIENT_ID`, value: the Client ID. Save.
3. **Actions > Build Calendar App > Run workflow** to build with it.

## 7. Connect on the phone
1. Install the new `calendar-app-phone.apk`.
2. **Maintenance** tab > **Connect**, choose your account.
3. Google warns the app isn't verified: **Advanced > Go to Calendar App (unsafe)** > **Continue/Allow**.
4. Your lists appear within a few seconds, and on the TV right after.

The phone syncs Google Tasks when the app opens, every 5 minutes while it's
open, and right after you press Done. Done on the TV is sent to Google the
next time the phone app syncs.

**What Google doesn't share:** repeat rules and due times. Repeating tasks show
their next date; when one is ticked off, check the Tasks app makes the next one.
