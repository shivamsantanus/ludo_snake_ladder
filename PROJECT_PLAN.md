# Project Plan — Ludo & Snakes and Ladders

Status legend: `[ ]` todo · `[~]` in progress · `[x]` done

## Roadmap — remaining work, ONE phase per chat (reviewed 2026-12-05)

Every open item in this file, put in order. Do **one phase per conversation**,
then commit, update this list, and start a new chat for the next one. The
detailed history for each phase is in the chunk it names. An open chunk is in
this file. A finished one (R8 crash, bots, sound, persistence, top ad slot, …)
is in `PLAN_ARCHIVE.md`: search there by title when a phase needs its
background. R1–R4
get the app into the Play Store. F1–F9 are post-launch features: each stands
alone, so do them in any order.

State at review: `main` == `online-multiplayer` (Phases A–D merged, 150 tests).
`flutterfire configure` HAS been run (Firebase project `board-games-98059`), but
its output is **uncommitted**: `.firebaserc`, `firebase.json`,
`lib/firebase_options.dart`, `android/app/google-services.json`, plus the
google-services Gradle plugin lines in `android/settings.gradle.kts` and
`android/app/build.gradle.kts`.

### Launch track (in order)
- [ ] **R1 — Online go-live on real phones.** NEEDS USER: confirm Anonymous
      sign-in + Realtime Database are enabled and `firebase deploy --only
      database` was run; two Android devices (or one device + the emulator).
      Work: commit the FlutterFire output (`google-services.json` is not a
      secret for Firebase, because the DB rules protect the data, but say so
      before committing it). Pass `DefaultFirebaseOptions.currentPlatform` in
      `online_bootstrap.dart`. Play Ludo + S&L across two devices: join,
      bots, a guest dropping and rejoining, the host closing the room. Fix
      what breaks, then remove the **PREVIEW** tag on the home card. See the
      "Online multiplayer" chunk + `FIREBASE_SETUP.md`.
- [ ] **R2 — Release-candidate device pass.** One play-through of a RELEASE
      build on a physical phone, covering every item marked "not yet verified
      on device": persistence resume (background → kill → relaunch → Resume),
      immersive/predictive back, no-move linger, auto-roll/auto-pick pacing,
      bots on **Snakes & Ladders**, SFX/haptics, and both boards in dark mode.
      Fix only small bugs here. A big one gets its own chunk. See the
      "App-readiness backlog".
- [ ] **R3 — Store readiness (code side).** (a) **Persist settings**: the
      `SettingsController` is still in-memory, so dark mode and sound toggles
      reset on every launch. (b) Bump `version` off `0.1.0+1`. (c) Release
      signing: an upload keystore + `key.properties` (never committed); release
      APKs are still debug-signed today. (d) Regenerate the legacy
      `mipmap-*dpi/ic_launcher.png`. (e) **NEW, not tracked before: an EEA/UK
      ad-consent prompt** (Google UMP via `google_mobile_ads`'
      `ConsentInformation`). AdMob requires it for those regions. (f) Write a
      privacy policy covering AdMob and Firebase anonymous auth. (g) `flutter
      build appbundle`. Optional: R8 back on, with keep rules (see the R8
      chunk).
- [ ] **R4 — Publish (mostly the user; Claude drafts).** Play Console app,
      store listing text, data-safety and content-rating forms, upload the
      bundle. Check whether the account must run a closed test first (newer
      personal accounts: 12 testers for 14 days). Then link AdMob to the
      listing and host `app-ads.txt`, which lifts limited ad serving. See the
      "Ads go-live" chunk.

### Feature track (post-launch, any order, each one chat)
- [ ] **F1 — Themes, part 1: theme system + board skins.** Persisted theme
      choice (needs R3a), `AppPalette` set, Settings picker, both boards
      reading colours from the theme (this also closes the "dark board" gap).
      See the "Customization" chunk.
- [ ] **F2 — Themes, part 2: token styles + highlight animations.** A
      `tokenStyle` pref. Per-theme "ready to move" highlight: dashed spinner
      (current) / pulsing glow / bobbing / sweeping arc.
- [ ] **F3 — Sound & haptics coverage.** Every event (roll, move, extra turn,
      token home), haptics on the same events, optional music + volume.
- [ ] **F4 — Bot difficulty + "thinking" indicator.** Easy/normal/hard tiers
      (see the deferred notes in the "Bot / AI opponents" chunk).
- [ ] **F5 — Online polish (Phase E), part 1.** Rematch keeps the room, plus
      quick emotes. Spectators and persistent accounts are a later chat if
      they're ever wanted.
- [ ] **F6 — Landscape layout** (board beside the controls), and optionally the
      compact player-status row that was deferred in the top-ad-slot chunk.
- [ ] **F7 — Rewarded ad.** Opt-in "watch to unlock a theme". Do it after F1/F2.
- [ ] **F8 — Additional game.** The user must pick the game and its rules
      first. Don't start without that.
- [ ] **F9 — Housekeeping (small).** Bump `firebase_database` /
      `device_info_plus` for the Kotlin Gradle Plugin deprecation warning on the
      next Flutter upgrade. (The plan/archive split is DONE, 2026-12-05: this
      file went from ~1,600 lines to ~330, and finished chunks are in
      `PLAN_ARCHIVE.md`.)

## What's built (summary — full history in `PLAN_ARCHIVE.md`)

Background for a fresh chat. Every finished chunk, with its design notes,
gotchas and test details, is in `PLAN_ARCHIVE.md`. Search there by chunk title
before re-deriving how something works.

- **Engines** (pure, no UI/IO; emit `Stream<GameEvent>`; full `toJson`/`fromJson`):
  shared `Player` / `Dice` / `TurnManager` (`lib/core/`); Ludo
  (`lib/games/ludo/ludo_game.dart`, classic rules; a 6 always rolls again, and a
  capture or getting a token home also grants an extra roll); Snakes & Ladders
  (`lib/games/snake_and_ladder/snake_ladder_game.dart`, seeded random board).
- **Look & pages:** centralized theme `lib/theme/app_theme.dart` (`AppColors`,
  `AppPalette` `ThemeExtension` via `context.palette`, light + dark chrome; the
  boards themselves are still light-painted). Home, player setup (Human/Bot
  toggle, per-seat colour picker), game screens (`PaperBackground`, `GameDock`),
  results view with Rematch, Settings (`SettingsController`, **in-memory, not
  persisted**), splash (in-app + native), How-to-play.
- **Game feel:** dice roll animation, step-by-step token hops, paced moves,
  star tokens and stacking on shared cells, 5s auto-roll and auto-pick on
  inactivity (countdown ring), a pause on a no-move roll, exit guard +
  immersive full-screen.
- **SFX + haptics** on capture/snake/ladder/win (`audio_service.dart`,
  `haptics_service.dart`; `audioplayers`, `vibration`).
- **Persistence:** single-slot save/resume of a local game (`game_storage.dart`,
  `shared_preferences`), plus a Resume card on home.
- **Bots:** `Player.isBot`. The Ludo token pick is a priority ladder in
  `ludo_strategy.dart` (capture > release > safe/home > advance), shared with
  idle-human auto-pick.
- **Ads:** AdMob banner (`banner_ad_slot.dart` in `ad_banner_slot.dart`) +
  one post-match interstitial (`ads_service.dart`). Release builds use real
  unit ids, debug always uses Google test ids.
- **Online:** Phases A–D; see the Online multiplayer chunk below.
- **Android:** app id `com.tristech.boardgames`, adaptive launcher icon,
  `minSdk` ≥ 23, `compileSdk` 36, **R8 disabled for release** (it stripped
  WorkManager and crashed on launch; re-enabling needs keep rules, see the R8
  chunk in the archive).
- **Tests:** 150 passing, analyze clean (as of 2026-12-04).

## Feature chunks (pick ONE per context — no cross-dependencies)

Each chunk below is scoped to be completed in its own conversation, without
needing state from any other chunk. Work through them in any order.

### Chunk: Ads go-live — make real ads actually serve (requested 2026-07-18)
- Context: the banner is already wired with the REAL AdMob app id + unit id (see
  the "Real ads via AdMob" chunk above) and the app now ships a real
  applicationId (`com.tristech.boardgames`). What's left before real ads serve at
  full fill is account/store setup, NOT code — a fresh unit stays under AdMob's
  *limited ad serving* until the app is published and verified.
- TO DO (in order):
  1. **Bump `version`** in `pubspec.yaml` off the default `0.1.0+1`, then build a
     signed release bundle (`flutter build appbundle`).
  2. **Publish on Google Play** — create the Play Console app, upload the signed
     bundle, complete the store listing + data-safety/content forms. Publication
     is the gate that lifts limited ad serving on the new unit.
  3. **Link the AdMob app to the Play listing** in the AdMob console.
  4. **`app-ads.txt`** — host it on the developer domain declared in the Play
     listing, containing the AdMob publisher line, so the inventory is authorised.
  5. Confirm the real unit is serving (fill > 0) on a RELEASE build; debug keeps
     test ids so we never click our own live ads (policy).
- BLOCKED ON USER: Google Play Console account + app signing key, the developer
  domain for `app-ads.txt`, and AdMob account access. Code side is done —
  banner AND the post-match interstitial (see that chunk below) both wired with
  real unit ids and verified on device; both are just waiting on Play
  publication to clear limited ad serving.

### Chunk: Additional game (not yet scoped)
- Not ready to work on standalone — needs a concrete game picked and its
  rules defined before it becomes its own chunk. Raise this with the user
  first; don't start speculative implementation.

### Chunk: Customization — themes & token/dot styles (FUTURE, requested 2026-07-12)
- Goal (user-requested): let players pick from **multiple visual themes** (board
  + app look) and **multiple token/"dot" styles** (the player pieces — the
  little numbered discs). Purely cosmetic; no rules change.
- Likely shape:
  - Themes: extend the existing `AppPalette` `ThemeExtension` / `AppTheme` (see
    Phase 5) into a set of selectable palettes (e.g. classic paper, dark, neon,
    wood), chosen in Settings and persisted via `SettingsController`.
  - Token styles: the S&L token is `_Token` in `snake_ladder_board_view.dart`
    (gradient disc + seat number); Ludo tokens are in `ludo_board.dart`. Add a
    `tokenStyle` preference (e.g. glossy disc / flat / ring / emoji) applied by
    both boards. Keep the seat-number-on-disc identity for clarity.
  - Board skins for S&L could vary cell colours, snake/ladder palettes, and the
    number halo — all already centralised in `_BoardPainter`.
- Touches (when scoped): `settings_controller.dart` (new prefs + persistence),
  `settings_screen.dart` (pickers), `app_theme.dart` (palette set), both board
  views/token widgets. Depends on nothing else; do after persistence exists so
  choices survive relaunch.

### Chunk: Online multiplayer — Phases A–D code done; live-network go-live = Roadmap R1
- **Where the detail lives:** the full phase-by-phase history is in
  `PLAN_ARCHIVE.md` (same chunk title). The implementation brief is in
  `ONLINE_MULTIPLAYER.md`, and the console steps are in `FIREBASE_SETUP.md`.
- **Decisions (settled 2026-07-21):** Firebase Realtime Database + anonymous
  auth. **Host-authoritative:** the host's device rolls the dice, validates
  guest intents and publishes an append-only action log. Every device,
  including the host, changes its engine ONLY by replaying that log, so the
  same animations and SFX play everywhere.
- **Code map:** `lib/core/game_session.dart` (`GameSession` / `LocalSession`);
  `lib/core/online/`: `room.dart`, `online_backend.dart` (interface),
  `memory_online_backend.dart` (tests + fallback), `firebase_online_backend.dart`,
  `online_bootstrap.dart` (Firebase is initialized lazily on first lobby open;
  on failure it falls back to memory, which shows "Preview only"),
  `network_session.dart`, `match_action.dart`, `match_sync.dart`,
  `online_match.dart`; `ludo_match_engine.dart` / `snake_ladder_match_engine.dart`
  beside each game; `lib/screens/lobby_screen.dart`;
  `lib/widgets/online_status_bar.dart` (status pill + `RoomClosedView`);
  `database.rules.json`.
- **Firebase layout:** `/rooms/<CODE>` = room JSON, every edit in a
  transaction. `/matches/<CODE>` = action log + intents, deliberately NOT
  nested under the room, because room writes rewrite the whole object.
  `/presence/<CODE>/<uid>` = true, with `onDisconnect().remove()`.
- **Behaviour:** the host plays bot seats, and plays an away player's turn
  after 3s (a seat never seen gets a 15s grace). Rejoin fast-forwards the log
  silently, and the lobby pre-fills the last room code. A guest leaving keeps
  its seat ("away"). The host closing the room shows guests `RoomClosedView`.
  Online games have no save/resume and no Rematch.
- **Status (2026-12-05):** Firebase project `board-games-98059` exists and
  `flutterfire configure` has been run, but its output is uncommitted.
  `firebase deploy --only database` is unconfirmed. Never run over a real
  network yet. The home card still says **PREVIEW**.
- **Known limits (by design):** if the host's app dies, the match pauses (no
  host migration). "Left" and "lost connection" both show as away. DB rules
  can't check turn order or move legality (the host's `MatchSync` does), and
  anyone who knows the room code can edit the seat list.
- **Gotchas:** the FlutterFire CLI lives in
  `C:\Users\HP\AppData\Local\Pub\Cache\bin`, which is not on PATH.
  `firebase_database` and `device_info_plus` trigger a Kotlin Gradle Plugin
  deprecation warning (Roadmap F9). Tests: `match_sync_test.dart` plays full
  matches on two engines over one in-memory backend. Follow its patterns.
- **Next:** Roadmap R1, then F5 (Phase E polish).

## App-readiness backlog

This is headed to being a shipped app, so track the cross-cutting concerns
that individual feature chunks don't cover. Not blocking early work, but decide
before release.

- [x] Accessibility: turn cue must not be colour-only. The blinking house +
      coloured die are colour cues; red/green players are indistinguishable to
      colourblind users. DONE for Ludo — each house shows its player's *name*,
      and the active house *brightens/dims* (a luminance change, not just hue),
      so a colourblind player can read which named house is pulsing. S&L already
      shows the turn as text ("X's turn").
- [~] Responsiveness: verified no overflow on both game screens across
      320x568 / 360x640 / 390x844 / 720x360 (landscape) / 768x1024 (tablet) —
      the `Expanded`-based layouts flex fine. Phone portrait looks good.
      REMAINING: landscape reuses the portrait column so the board is small with
      wide side margins; a landscape-specific layout (board beside controls)
      is a future enhancement, not a blocker.
- [x] Persistence (see chunk below) — DONE: single-slot save/resume via
      `shared_preferences`, Resume card on home. Needs on-device play-through.
- [~] App identity: splash DONE (Phase 6). Launcher icon DONE — plugin-free
      Android adaptive icon: `res/drawable/ic_launcher_background.xml` (amber
      gradient) + `ic_launcher_foreground.xml` (five white pips) wired via
      `res/mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_round.xml`. The die
      mark now appears as the launcher icon AND the Android 12+ OS splash icon
      (verified on emulator), closing the Phase 6 known gap. App display name set
      to "Board Games" (`AndroidManifest` label + `roundIcon`).
      Application ID / namespace changed off the placeholder
      `com.example.ludo_snake_ladder` to **`com.tristech.boardgames`**
      (`android/app/build.gradle.kts`; `MainActivity.kt` moved to
      `kotlin/com/tristech/boardgames/`), and `minSdk` is now
      `maxOf(flutter.minSdkVersion, 23)` (google_mobile_ads needs API 23+). You
      can't publish a `com.example.*` id to Play, so this unblocks release.
      REMAINING: the legacy raster `mipmap-*dpi/ic_launcher.png` files are still
      the default Flutter logo (only used on API < 26 — adaptive covers 26+);
      regenerate them for full coverage. Also bump `version` (still `0.1.0+1`)
      before release — see the "Ads go-live" chunk for the full publish checklist.
      NOTE: a RELEASE build (R8-minified) was crashing on launch entirely until
      2026-07-19 — see "Release APK crash-on-launch" below; fixed + verified, so
      release builds are launchable again, just unminified for now.
- [x] Platform targets: Android is the primary target for now (confirmed
      2026-07-10). Web/desktop are future work, not blockers; no iOS planned
      yet. Test on Android emulator/real device going forward, not Chrome.
      Prefer cross-platform packages for new features (storage, haptics, etc.)
      so web/desktop stay viable later without rework.
- [~] Dark mode: app CHROME now fully supports dark via `AppPalette`
      (`ThemeExtension`) + `AppTheme.dark`, switchable in Settings (Phase 5).
      REMAINING: the two game *boards* (`ludo_board.dart`,
      `snake_ladder_board_view.dart`) are still hardcoded light-painted — they
      render as a light board on the dark tabletop, which is acceptable but a
      dedicated dark-board pass could deepen them. Also the in-play `TurnBanner`
      / dice hint colours could be re-checked in dark.
- [~] Polish/feel: sound effects + haptics on roll/move/capture/win; a settings
      screen; bot/AI opponents (online multiplayer is separately planned, see
      the "Online multiplayer" FUTURE chunk). SFX + haptics pipeline DONE for the
      key moments (capture/snake/ladder/win — see "Sound effects + haptics"
      chunk). Haptics fully functional (built-in `HapticFeedback`); SFX needs
      real audio files dropped in. Both need on-device verify. Broader event
      coverage still open. Bot opponents DONE (see "Bot / AI opponents" chunk) —
      verified live on the emulator 2026-07-22 (a 1-human + 1-bot Ludo match
      played cleanly; user confirmed). Settings screen done (Phase 5).
- [~] Run on a real device/emulator before release — recent Ludo work has been
      run interactively on the Android emulator (Pixel 6 API 34), including a
      live bot match 2026-07-22; earlier chunks verified on the Redmi
      (M2004J19C); a full RELEASE-build play-through (interstitial ad
      end-to-end) was verified on device 2026-07-19. REMAINING: a
      release-candidate pass covering persistence resume, immersive/predictive
      back, the auto-pick + move pacing, and bot opponents on Snakes & Ladders
      specifically, all in one play-through on a physical device before shipping.

## Building on this Windows dev machine (important gotchas)

Adding the first native plugins (`audioplayers`, then `vibration`) surfaced
several Windows-specific build blockers. Committed fixes (in the repo):
- `android/gradle.properties`: `kotlin.incremental=false` — the project is on
  `D:\` but the pub cache (plugin Kotlin sources) is on `C:\`; Kotlin's
  incremental cache computes a cross-drive relative path and crashes with
  "different roots". Non-incremental sidesteps it.
- `android/app/build.gradle.kts`: `compileSdk = 36` (was `flutter.compileSdkVersion`
  = 33) — audioplayers/vibration AndroidX deps require it.
- `android/build.gradle.kts`: a `subprojects { afterEvaluate { … } }` block
  (registered BEFORE the `evaluationDependsOn(":app")` block, else Gradle throws
  "already evaluated") forces `compileSdkVersion(36)` on every plugin subproject
  via reflection — plugins otherwise default to 33.

Environment-specific (NOT committed — machine setup):
- **Gradle home relocated permanently to `D:\gradle-home` (2026-07-12).** `C:\`
  hit 0 bytes free mid-build, which corrupted the Gradle transforms cache and
  failed the build with "not enough space on the disk". Fix: moved
  `C:\Users\HP\.gradle` → `D:\gradle-home` (robocopy /MOVE, kept downloaded
  deps) and set `GRADLE_USER_HOME=D:\gradle-home` persistently via `setx` (user
  scope). So `flutter run` no longer needs the env var passed each run — future
  builds write to `D:\` automatically. Freed C: from 0.04 GB → ~2.9 GB.
- Still worth passing when C: is tight: `TMP='D:\temp' TEMP='D:\temp'` so the
  Dart compiler temp also lands on `D:\`.
- Also required: Windows **Developer Mode** on (plugin symlinks), and on the
  Redmi test phone **Install via USB** enabled (MIUI blocks USB installs →
  `INSTALL_FAILED_USER_RESTRICTED`).
- Longer-term: free up `C:\` (it hit 0 bytes — even breaks tool output); Storage
  Sense / move Downloads to `D:\`.

## Conventions
- This file is the single source of truth for what's next and what's in
  progress — check it before starting non-trivial work.
- Update it in the same turn as the code change it reflects: tick items done,
  add newly discovered ones. Plan and code move together.
- Each "Feature chunks" entry is self-contained by design: a fresh
  conversation should be able to read just its bullet points (plus the
  "What's built" summary for background) and implement it without pulling in context
  from another chunk. When adding a new chunk, keep it that way — call out
  exactly which files it touches and confirm it has no dependency on other
  open chunks.
- **Keep this file short.** When a phase or chunk is finished: tick it in the
  Roadmap, add a line to "What's built" if it changes the picture, and move the
  chunk's full write-up to `PLAN_ARCHIVE.md` (verbatim, appended). Open
  follow-ups go into the Roadmap, not left buried in an archived chunk.
  `PLAN_ARCHIVE.md` is reference only. Read it on demand, not at chat start.
