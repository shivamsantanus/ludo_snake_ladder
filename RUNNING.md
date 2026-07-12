# Running the app & emulator

Practical reference for building, running, and inspecting the app on the
Android emulator (the primary target). Device id used below is
`emulator-5554` and the AVD is `Pixel_6_API_34` — adjust if yours differ
(`flutter devices` / `flutter emulators` to list).

> Shell note: examples work in PowerShell and Git Bash. `flutter` and `adb`
> commands are identical across both.

---

## TL;DR

| I want to… | Command |
|---|---|
| Boot **only** the emulator | `flutter emulators --launch Pixel_6_API_34` |
| Build + run the app (attached, hot reload) | `flutter run -d emulator-5554` |
| Install the app **without** attaching | `flutter install -d emulator-5554` |
| See the app **logo/name** (launcher) | boot emulator → Home → swipe up (app drawer) |
| List devices / emulators | `flutter devices` · `flutter emulators` |

---

## Run just the emulator (no app)

```bash
flutter emulators --launch Pixel_6_API_34
```

This boots **only** the emulator — it does **not** install or run the app.

### "But it reopens my app on its own!"

That's **Quick Boot**. The emulator saves a snapshot on exit and restores it on
launch, so if the app was in the foreground last time, it reappears — it is
**not** being re-run. Two ways past it:

- **Just leave the app:** press Home, then open the app drawer (below).
- **Cold boot** (starts fresh at the Android launcher, ignores the snapshot):

  ```bash
  # via the emulator binary (under $ANDROID_HOME/emulator, e.g.
  # C:\Users\<you>\AppData\Local\Android\Sdk\emulator\emulator.exe)
  emulator -avd Pixel_6_API_34 -no-snapshot-load
  ```

  Or in Android Studio: **Device Manager → ⋮ → Cold Boot Now**.

---

## See the app logo / name in the launcher

1. Boot the emulator (above).
2. Go to the home screen, then open the **app drawer**:
   ```bash
   adb -s emulator-5554 shell input keyevent KEYCODE_HOME
   adb -s emulator-5554 shell input swipe 540 2000 540 500 300   # swipe up
   ```
3. Find **"Board Games"** — it shows the amber dice icon.

⚠️ The launcher shows whatever build is **installed**. `flutter emulators
--launch` does not update it. After changing the icon, manifest label, or any
Android resource, refresh the install first:

```bash
flutter install -d emulator-5554
```

`flutter install` builds + installs the APK and **exits** (no attached session),
unlike `flutter run` which stays attached for hot reload.

---

## Build & run the app (development)

```bash
flutter run -d emulator-5554
```

While attached: `r` = hot reload, `R` = hot restart, `q` = quit.

- **Dart-only changes** (widgets, logic) → hot reload/restart is enough.
- **Android resource/manifest changes** (icon, splash, label, `styles.xml`) →
  do a full rebuild: quit and `flutter run` again, or `flutter install`.
  Hot reload will **not** pick these up.

---

## Useful adb one-liners

```bash
adb devices                                                   # list running devices
adb -s emulator-5554 exec-out screencap -p > shot.png         # screenshot to file
adb -s emulator-5554 shell input keyevent KEYCODE_HOME        # go home
adb -s emulator-5554 shell input keyevent 4                   # back
adb -s emulator-5554 shell am force-stop com.example.ludo_snake_ladder   # kill app
# cold-launch the app (fresh process — good for seeing the splash):
adb -s emulator-5554 shell monkey -p com.example.ludo_snake_ladder -c android.intent.category.LAUNCHER 1
```

Wait for a freshly-booted emulator to be ready before driving it:

```bash
adb -s emulator-5554 wait-for-device
# then poll until fully booted:
adb -s emulator-5554 shell getprop sys.boot_completed   # prints 1 when ready
```

---

## App identity (current values)

- **Package id:** `com.example.ludo_snake_ladder`
- **Display name:** `Board Games` (`android/app/src/main/AndroidManifest.xml`
  → `android:label`)
- **Launcher icon:** plugin-free adaptive icon —
  `res/drawable/ic_launcher_background.xml` (amber gradient) +
  `ic_launcher_foreground.xml` (white pips), wired via
  `res/mipmap-anydpi-v26/ic_launcher.xml` (+ `ic_launcher_round.xml`).
  Covers Android 8+ (API 26+). The legacy raster `mipmap-*dpi/ic_launcher.png`
  files are still the default Flutter logo (only used on API < 26).
- **Native launch background (no white flash):**
  `res/drawable{,-v21}/launch_background.xml` → `@color/splash_bg`
  (`values/colors.xml` light, `values-night/colors.xml` dark) + centered
  `splash_logo.xml`.

---

## Notes / gotchas

- **Plugins & Windows symlinks:** adding a Flutter plugin with native code
  (e.g. `shared_preferences`, `flutter_native_splash`, `flutter_launcher_icons`)
  triggers *"Building with plugins requires symlink support — enable Developer
  Mode."* Either enable Windows **Developer Mode**
  (`start ms-settings:developers`) or prefer plugin-free approaches (as done for
  the icon/splash).
- **Emulator not detected?** `flutter doctor` to diagnose; make sure only one
  emulator is running or always pass `-d emulator-5554`.
- **Tests don't need an emulator:** `flutter test` runs headless.
