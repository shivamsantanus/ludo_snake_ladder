# Making a Release — Board Games (Ludo & Snakes and Ladders)

How to build an installable/shippable version of the app. Two paths:

1. **Quick APK for a device** — sideload onto a phone to test *real* ads. No
   keystore needed (uses the debug key). **Not** for the Play Store.
2. **Proper signed release** — a keystore-signed build you can publish on Google
   Play. Required for full ad revenue (lifts AdMob's "limited ad serving").

App facts (for reference):

| | |
|---|---|
| App name | Board Games |
| Application ID | `com.tristech.boardgames` |
| Flutter | 3.44.4 (Dart 3.12.2) |
| AdMob app ID | `ca-app-pub-6089854441357564~6251788973` (in `AndroidManifest.xml`) |
| Real banner unit | `ca-app-pub-6089854441357564/4938707302` (in `lib/core/ads_service.dart`) |

> **Ads by build mode:** `debug` builds show Google **test** ads; `release`
> builds show **real** ads. This is automatic — `AdsService.bannerAdUnitId`
> switches on `kReleaseMode`. So a release build is what you hand to a real user.

---

## Path 1 — Quick APK for a device (real ads, no keystore)

Use this to put the app on a phone and see live ads. The `release` build type is
currently configured to sign with the **debug key** (`build.gradle.kts`), so this
just works with no extra setup.

```bash
cd d:/Projects/ludo_snake_ladder
flutter build apk --release
```

Output APK:

```
build/app/outputs/flutter-apk/app-release.apk
```

Install it on a connected phone (USB debugging on):

```bash
flutter install --release
# or, directly:
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Or just copy `app-release.apk` to the phone and tap it (allow "install from
unknown sources").

**What you'll see:** real AdMob ads, but sparse — a brand-new ad unit is under
AdMob **limited ad serving** until the app is published on a store, and a fresh
unit can take up to ~1 hour (sometimes a day) to serve its first ad.

> ⚠️ **Don't click your own real ads** — it's an AdMob policy violation and can
> get the account banned. Others genuinely using the app is fine. To *test the ad
> UI* safely, use a **debug** build (`flutter run`), which serves test ads.

### Smaller downloads (optional): split per ABI

A single `app-release.apk` is a "fat" APK (all CPU architectures). To make it
smaller, build one APK per architecture:

```bash
flutter build apk --release --split-per-abi
# → app-armeabi-v7a-release.apk, app-arm64-v8a-release.apk, app-x86_64-release.apk
```

Most modern phones want `arm64-v8a`.

---

## Path 2 — Proper signed release (for the Play Store)

The Play Store will **not** accept a debug-signed build. You need your own
**upload keystore**. Do this once; reuse the same keystore for every future
update (losing it means you can't update the app — back it up).

### Step 1 — Create the keystore (one time)

```bash
keytool -genkey -v -keystore %USERPROFILE%\boardgames-upload.jks ^
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

(On Git Bash use `~/boardgames-upload.jks` and a single-line command.) It asks
for a password and a name/org — remember the password.

> 🔐 **Store the `.jks` file and its passwords somewhere safe and private** (a
> password manager). Do **not** commit it to git. If you lose it you can never
> ship an update to the same Play listing.

### Step 2 — Point the project at it

Create `android/key.properties` (this file is git-ignored / must never be
committed):

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=C:/Users/HP/boardgames-upload.jks
```

Then edit `android/app/build.gradle.kts` to load it and use it for `release`.
Add near the top (before the `android { }` block):

```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
```

Inside `android { }`, add a `signingConfigs` block and switch `release` to use it:

```kotlin
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String
        keyPassword = keystoreProperties["keyPassword"] as String
        storeFile = keystoreProperties["storeFile"]?.let { file(it) }
        storePassword = keystoreProperties["storePassword"] as String
    }
}

buildTypes {
    release {
        signingConfig = signingConfigs.getByName("release")
        // isMinifyEnabled = true  // optional: shrink code
    }
}
```

(Remove the old `signingConfig = signingConfigs.getByName("debug")` line.)

### Step 3 — Bump the version

Every Play upload needs a higher version code. Edit `pubspec.yaml`:

```yaml
version: 1.0.0+1   # format is name+buildNumber; bump the +N each upload
```

`flutter` maps `+N` → Android `versionCode` and the name → `versionName`.

### Step 4 — Build the App Bundle (what Google Play wants)

Google Play prefers an **`.aab`** (App Bundle), not an APK:

```bash
cd d:/Projects/ludo_snake_ladder
flutter build appbundle --release
```

Output:

```
build/app/outputs/bundle/release/app-release.aab
```

Upload that `.aab` in the Play Console. (You can still build a signed APK with
`flutter build apk --release` for direct sharing — it uses the same keystore.)

### Step 5 — Publish & finish AdMob setup (lifts limited ad serving)

To get **full** ad fill/revenue (not just limited serving):

1. Create the app in the **Google Play Console**, upload the `.aab`, complete the
   store listing + data-safety/content-rating forms, and publish.
2. In **AdMob**, link the "Board Games" app to the Play listing.
3. Host an **`app-ads.txt`** on your developer domain (declared in the Play
   listing) with the AdMob publisher line, so the inventory is authorised.
4. On a **release** build, confirm the real unit is serving (fill > 0).

See the "Ads go-live" chunk in `PROJECT_PLAN.md` for the tracked status.

---

## Troubleshooting

### Release APK installs but the app won't open (crash on launch)

Almost always an **R8/minification** problem — R8 runs only for `release`, never
for debug, so the app works via `flutter run` but the release APK dies instantly
on launch (on *every* device, not a specific one). **AGP 9 enables R8 by default.**

Known case in this project: R8 stripped **WorkManager**'s Room classes (pulled in
by `google_mobile_ads`), crashing at startup with
`Failed to create an instance of androidx.work.impl.WorkDatabase`. **Fixed** by
disabling R8 for release in `android/app/build.gradle.kts`
(`isMinifyEnabled = false`, `isShrinkResources = false`).

To diagnose any launch crash, read the device log:

```bash
adb logcat -c            # clear
# launch the app on the phone, then:
adb logcat -d | grep -iE "FATAL|AndroidRuntime|E flutter"
```

Look for the `Caused by:` line — that's the real reason. (No device? A release
fat APK includes x86_64, so you can install it on an emulator and read the log
there.) If you re-enable R8 later for a smaller Play bundle, add keep rules for
`androidx.work.**` / `androidx.room.**` / `androidx.startup.**` in
`android/app/proguard-rules.pro` and **re-test a release build** — don't assume.

### Windows dev machine

- **Native plugin build fails / symlink errors** → **Developer Mode must be ON**
  (Settings → Privacy & security → For developers). Required by
  `google_mobile_ads`, `audioplayers`, `vibration`, `shared_preferences`.
- **`google_mobile_ads` / Gradle config error** → keep it at `^9.0.0`. Older
  `5.x` uses `configurations.all`, removed in Gradle 9 (this project runs Gradle
  9.1.0 / AGP 9.0.1) and fails at config time.
- **`compileSdk` errors** → it's pinned to 36 in `build.gradle.kts` on purpose
  (AndroidX deps of the audio/vibration plugins need it).
- **Clean rebuild** when things get weird:
  ```bash
  flutter clean && flutter pub get && flutter build apk --release
  ```

---

## Cheat sheet

| Goal | Command |
|---|---|
| Test ad UI on device (test ads) | `flutter run` |
| Installable APK, real ads (debug-signed) | `flutter build apk --release` |
| Smaller per-architecture APKs | `flutter build apk --release --split-per-abi` |
| Play Store bundle (needs keystore) | `flutter build appbundle --release` |
| Install release build on phone | `flutter install --release` |

Output locations:
- APK → `build/app/outputs/flutter-apk/app-release.apk`
- AAB → `build/app/outputs/bundle/release/app-release.aab`
