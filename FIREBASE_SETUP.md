# Firebase setup — the steps that need a human

Everything in the repo is ready for Firebase. What's left needs an
interactive Google login, so it can't be automated. Roughly 10 minutes.

## What's already done (no action needed)

- `firebase-tools` CLI installed globally (npm).
- `flutterfire_cli` installed (`dart pub global activate`).
- `firebase_core`, `firebase_auth`, `firebase_database` added to
  `pubspec.yaml`.
- `lib/core/online/firebase_online_backend.dart` — the full Realtime Database
  implementation of `OnlineBackend`.
- `lib/core/online/online_bootstrap.dart` — resolves Firebase when it's
  configured, and falls back to the in-memory preview backend when it isn't,
  so the app works either way.
- `database.rules.json` — the security rules.

## One gotcha before you start

The FlutterFire CLI installed into a directory that is **not on your PATH**:

```
C:\Users\HP\AppData\Local\Pub\Cache\bin
```

Either add that to your PATH (System → Environment Variables → Path), or use
the full path in step 4 below. The commands below use the full path so they
work as-is.

## Step 1 — Create the Firebase project

Go to <https://console.firebase.google.com> and create a project.

- Name it whatever you like (e.g. `board-games`).
- Google Analytics is optional — you can turn it off.
- The free **Spark** plan is fine; Realtime Database's free tier is far more
  than this game will use.

## Step 2 — Enable Anonymous sign-in

In the console: **Build → Authentication → Get started → Sign-in method →
Anonymous → Enable**.

This is what lets players join without making an account. If you skip it, the
lobby will say "Anonymous sign-in is not enabled for this app yet."

## Step 3 — Enable Realtime Database

In the console: **Build → Realtime Database → Create Database**.

- Pick a location near you (e.g. `asia-southeast1`).
- Start in **locked mode** — the real rules get deployed in step 5, and
  locked mode means nothing is exposed in between.

**Realtime Database, not Firestore.** They're different products; the code
targets Realtime Database.

## Step 4 — Link the project to this app

From `d:\Projects\ludo_snake_ladder`:

```sh
firebase login
```

That opens a browser for Google sign-in. Then:

```sh
"C:\Users\HP\AppData\Local\Pub\Cache\bin\flutterfire.bat" configure
```

It will ask you to:
- pick the Firebase project you made in step 1;
- pick platforms — **select android only** (that's the shipped target; adding
  more now just creates config you'd have to maintain).

This generates `lib/firebase_options.dart` and
`android/app/google-services.json`, and wires the Google Services Gradle
plugin.

## Step 5 — Deploy the security rules

Still from the project root:

```sh
firebase deploy --only database
```

If it complains it doesn't know which database, run `firebase init database`
first, point it at `database.rules.json` when asked, and **don't let it
overwrite that file** with the default rules.

These rules matter — see the comments at the top of `database.rules.json` for
exactly what they do and don't guarantee.

## Step 6 — Check it worked

```sh
flutter run
```

Open **Play online**. If it worked, the amber "Preview only — this device is
not connected to the internet lobby yet" banner is **gone**. If it's still
there, Firebase didn't initialize — check the console output for the line
starting `Firebase unavailable, using the offline lobby preview instead:`,
which prints the actual reason.

Best real test: `flutter build apk`, install on two phones, create a room on
one and join with the code on the other. Both should see the seat list update
live.

## After that

The lobby will be genuinely networked, and the last piece is **Phase C** —
actually playing the match across devices. Right now the host's Start button
flips the room to "in progress" and stops at an "Everyone is in" panel,
because launching the game without turn sync would give each phone its own
separate, diverging match. See `ONLINE_MULTIPLAYER.md` for the Phase C design.

## If something goes wrong

- **`flutterfire` not recognised** — use the full path shown above.
- **Gradle / build failures after configuring** — this machine has known
  Windows build quirks (Developer Mode must be on, `compileSdk` pinned to 36,
  Gradle home on `D:\`). See "Building on this Windows dev machine" in
  `PROJECT_PLAN.md`; the same fixes applied to `audioplayers`, `vibration`,
  and `google_mobile_ads`.
- **The app still runs regardless.** A Firebase failure is caught and falls
  back to the preview backend — it can't break the games or the home screen.
