# Plan archive — Ludo & Snakes and Ladders

Finished chunks, moved verbatim out of `PROJECT_PLAN.md` on 2026-12-05 so the
live plan stays short. This is history and reference: design decisions,
gotchas, and test notes. Open work and the roadmap live in `PROJECT_PLAN.md`.
When a chunk there is finished, move it here (append under the matching section).

## Done
- [x] Shared engine: `Player`, `Dice`, `TurnManager` (`lib/core/`)
- [x] Snakes & Ladders: full rules + real 10x10 boustrophedon grid UI (`lib/games/snake_and_ladder/`)
- [x] Ludo: full classic rules engine — 4 tokens/player, roll-6-to-leave-yard,
      captures, safe cells, exact-roll-to-finish, extra turn on 6/capture/
      bringing a token home (`lib/games/ludo/ludo_game.dart`, `ludo_models.dart`).
      NOTE (2026-07-18): the old "three 6s in a row forfeits the turn" rule was
      **removed** — a 6 now always rolls again, however many come up in a row
      (see the rule-change chunk below). NOTE (2026-07-19): getting a token all
      the way home now ALSO grants an extra roll, like a 6 or a capture (see the
      "extra turn on reaching home" chunk below).
- [x] Home menu + player setup screens
- [x] Ludo visual board: real cross-shaped 15x15 board
      (`lib/games/ludo/ludo_board.dart`) positioning tokens from
      `LudoToken.sharedIndex` / `homeStretchIndex` / `isInYard` / `isHome`.
      Shared-path coords are ordered so indices 0/13/26/39 land on each
      color's start cell (== `LudoColorX.startIndex`). Tap a highlighted
      token to move it on multi-choice rolls. Smoke test in
      `test/ludo_board_test.dart`.

## UI / Page design phases

The game *boards* are polished; the pages wrapping them are still stock
Flutter. This track redesigns every page to one cohesive look. Direction
(confirmed 2026-07-12): **Playful board-game** style — warm, tactile, matching
the paper board (`0xFFF6F3EA`), rounded cards, big friendly buttons, dice/token
motifs — with a **centralized theme** so pages stay consistent and dark mode is
easy later.

Status legend as above: `[ ]` todo · `[~]` in progress · `[x]` done

- [x] **Phase 0 — Design system foundation.** Shared `lib/theme/app_theme.dart`:
      warm palette (`AppColors`: paper `0xFFF6F3EA`, wood/amber `primary`, the 4
      player colours), `AppTextStyles`, `AppRadii`, `kSoftShadow`, and
      `AppTheme.light` (dark-ready via `_textTheme(Brightness)`). Wired into
      `main.dart` (replaces the old deepPurple seed; `debugShowCheckedModeBanner`
      off). Pages read from `Theme.of(context)` / the `AppColors` helpers.
- [x] **Phase 1 — Home page** (`lib/screens/home_screen.dart`). Rebuilt: paper
      gradient background, brand lockup (die-face pip glyph + "Board Games"
      wordmark + tagline), two tactile press-animated game cards each with a
      motif (four Ludo tokens / a painted ladder+snake) and a glowing play
      button, footer caption. Smoke test updated (card titles "Ludo" /
      "Snakes & Ladders"). Settings entry deferred to Phase 5.
- [x] **Phase 2 — Player setup page** (`lib/screens/player_setup_screen.dart`).
      Rebuilt: paper-gradient background, a game chip (die icon + game name,
      tinted by game accent — amber for Ludo, green for S&L), a tactile 2/3/4
      segmented `_CountSelector` (selected pill fills the accent + glows), and
      `_PlayerNameCard`s with a numbered colour-token avatar + inline name field.
      Full-width accent Start button pinned to the bottom. Palette reconciled to
      `AppColors.players` (was raw `Colors.*`); safe because Ludo assigns seat
      colours by index and S&L reads `player.color` (now the themed set). Also
      added a shared `inputDecorationTheme` to `AppTheme`. Verified on emulator
      (2- and 4-player states), analyze clean, all 10 tests pass.
- [x] **Phase 3 — Game screen chrome** (`ludo_screen.dart`,
      `snake_ladder_screen.dart`). New shared `lib/widgets/game_dock.dart` with
      two widgets: `PaperBackground` (the warm paper→paperDeep gradient, shared
      with home/setup) and `GameDock` (a rounded-top surface "controls tray"
      pinned flush to the bottom, holding the dice / end action). Both screens
      now wrap their body in `PaperBackground`, keep the transparent themed app
      bar, centre the (untouched) board in an `Expanded`, and dock the
      `DiceWidget` in `GameDock`. Ludo's event-message line and S&L's
      `TurnBanner` retained. Boards + `DiceWidget` unchanged. Verified both
      screens on emulator, analyze clean, all 10 tests pass. (Full win-state
      celebration is Phase 4; the current back-to-menu winner UI still works.)
- [x] **Phase 4 — Results / win screen.** New shared
      `lib/widgets/game_result_view.dart` (`GameResultView` + `ResultStanding`):
      a trophy medallion in the winner's colour that pops in (elastic scale +
      glow ring), "{name} wins!", a final-standings card (rank · colour dot ·
      name · detail · winner trophy), and **Rematch** + **Back to menu** actions;
      elements stagger in via a shared controller. Wired into both game screens'
      winner branch — Ludo ranks by tokens home (`game.tokensHome`), S&L ranks by
      board position ("Finished" at 100). Rematch calls new `reset()` methods on
      `LudoGame` / `SnakeLadderGame` / `TurnManager` (same players, fresh board).
      S&L's `TurnBanner` winner path retired (results view owns the win state);
      Ludo no longer imports `TurnBanner`. Tests: `test/game_result_test.dart`
      (reset logic for both games + a result-view widget test). Verified design
      on emulator via a throwaway preview entrypoint (since removed); analyze
      clean, all 13 tests pass.
- [x] **Phase 5 — Settings page** (`lib/screens/settings_screen.dart`, new).
      Appearance selector (System / Light / Dark), Sound effects + Vibration
      toggles, and an About card. Backed by `lib/core/settings_controller.dart`
      (`SettingsController extends ChangeNotifier`, in-memory for now — a
      persistence layer drops into the constructor/setters later). Reachable via
      a gear on the home screen. **Dark mode works app-wide on the chrome**: this
      phase introduced `AppPalette` (a `ThemeExtension` with light/dark surface &
      ink tones) + `context.palette`, made `AppTextStyles` colour-agnostic, added
      `AppTheme.dark`, and wired `main.dart` to `SettingsController.themeMode`
      (`theme`/`darkTheme`/`themeMode`). All shared surfaces (home, setup,
      results, game dock/background, settings) migrated to `context.palette`.
      Tests: `test/settings_test.dart` (controller + screen). Sound/haptics
      toggles persist state but aren't wired to effects yet (no audio/haptics
      feature exists — see backlog). Verified light + dark on emulator; analyze
      clean, all 15 tests pass.
- [x] **Phase 6 — Splash / launch screen.** In-app: new
      `lib/screens/splash_screen.dart` — the amber dice mark pops in (elastic)
      and the "Board Games" wordmark fades up, then fade-transitions to the home
      screen (~1.35s). Set as `main.dart`'s `home:` ahead of `HomeScreen`;
      theme-aware. Native: `android/.../res` — new `splash_logo.xml` (vector
      dice), `values/colors.xml` + `values-night/colors.xml`
      (`splash_bg` paper light/dark), and both `launch_background.xml`
      (drawable + drawable-v21) now paint paper + centered logo instead of
      white. Boot smoke test updated to pass through the splash. Verified on
      emulator: **no white flash** (native window bg is warm paper) and the
      in-app splash renders correctly. Analyze clean, all 15 tests pass.
      KNOWN GAP: on Android 12+ the OS splash shows the *launcher icon*, which
      is still the default Flutter logo — fixed by the launcher-icon swap (see
      "App identity" backlog), not by the window background.
- [x] **Phase 7 — How-to-play / rules** (`lib/screens/how_to_play_screen.dart`).
      Per-game rules cards (`_Rule` = icon + title + body), themed, taking a
      `gameType` so Ludo and S&L each show their own rules. Reachable from the
      player-setup screen via a help button (`player_setup_screen.dart`
      `_openHowToPlay`). Test: `test/how_to_play_test.dart`. (Ludo's "a 6 rolls
      again" card was updated 2026-07-18 to drop the retired three-6s forfeit.)

Progress is tracked by ticking phases above in the same turn as the code lands.

### Chunk: In-game UX — exit guard + full-screen ✅ done (2026-07-12)
- Goal (user-requested): (a) confirm before leaving a match so a mis-tapped back
  can't destroy an in-progress game; (b) launch games full-screen (system bars
  hidden, swipe from an edge to reveal).
- DONE:
  - New shared `lib/widgets/exit_game_dialog.dart` (`confirmExitGame`): a themed
    AlertDialog ("Leave the game?" · Keep playing / Quit), Quit tinted with the
    current player's colour. Returns whether to leave.
  - Both game screens (`ludo_screen.dart`, `snake_ladder_screen.dart`) wrap their
    `Scaffold` in a `PopScope` — `canPop: game.winnerId != null`, so a finished
    game exits freely but an in-progress one intercepts back (AppBar button AND
    Android system/predictive back) and calls `confirmExitGame`. Navigator
    captured before the await to keep `use_build_context_synchronously` clean.
  - Full-screen: each screen sets `SystemUiMode.immersiveSticky` in `initState`
    and restores `edgeToEdge` in `dispose`.
  - Tests: `test/exit_confirmation_test.dart` (cancel keeps you in-game; Quit
    leaves). All 26 tests pass, analyze clean.
  - NOT yet verified on a physical device (immersive mode + predictive back are
    platform behaviours — confirm on the Redmi when convenient).

### Chunk: Auto-roll on inactivity ✅ done + verified on device (2026-07-13)
- Goal (user-requested): if a player leaves the dice untapped for a while, roll
  it automatically and apply the result — so a game never stalls on someone not
  tapping. Follow-up (user-requested): show a visible countdown so the player is
  aware auto-roll is coming.
- DONE — implemented entirely in the shared `lib/widgets/dice_widget.dart`:
  - New optional `Duration? autoRollAfter` param. While the die is *armed*
    (`onRoll != null` and not mid-animation) a countdown runs; on expiry it calls
    the same `_handleRoll()` a tap would, so the roll animates and the result
    applies identically. Null disables it (default → existing behaviour, existing
    tests untouched).
  - The countdown is driven by a dedicated `AnimationController`
    (`_autoRollController`, duration == `autoRollAfter`) rather than a bare
    `Timer`, so ONE source of truth drives both the timing (fires `_handleRoll`
    on `completed`) and the visual. State switched to `TickerProviderStateMixin`
    (two controllers now: roll animation + countdown).
  - **Countdown ring**: a `CircularProgressIndicator` in the current player's
    accent colour wraps the 64px die (in an 84px `Stack`) and shrinks
    (`value: 1 - controller.value`) as time runs down. Rendered only while armed.
  - Lifecycle is driven from `build` via `_syncAutoRoll()`: any state change that
    flips the armed status re-syncs (a tap, a pending move, the turn ending all
    reset it), idempotent so repeated rebuilds don't restart the countdown.
    Disarming stops it and winds the ring back to full; disposed in `dispose`.
  - Both screens opt in with `autoRollAfter: const Duration(seconds: 5)`
    (`ludo_screen.dart`, `snake_ladder_screen.dart`). Because `onRoll` is already
    non-null *only* when a roll is legal (S&L: not moving; Ludo: no movable token
    pending), auto-roll fires exactly when a manual tap would be accepted.
  - Tests: `test/dice_widget_test.dart` — auto-rolls after the delay; a tap
    cancels the pending countdown (no double roll); a disabled die never
    auto-rolls; ring shows only while armed; no ring when auto-roll is off.
    Harness gained `autoRollAfter` + `maxRolls` (disarms after N rolls so no
    timer is left pending at test end). All tests pass, analyze clean.
  - **VERIFIED on the Redmi (M2004J19C)**: user confirmed the animation/ring look
    good. 5s feels fine so far (revisit / lift into Settings if desired later).
- CAVEAT (Ludo multi-token) — RESOLVED 2026-07-18: auto-roll originally covered
  only the *dice*, so a Ludo roll that left >1 movable token still stalled on a
  tap that might never come. Token auto-pick on timeout now exists — see the
  "Ludo — auto-pick a token on inactivity" chunk below. (Single-choice moves
  already auto-resolve in `LudoGame`.)

### Chunk: Hold the die on a no-move roll before passing turn ✅ done (2026-07-13)
- Goal (user-requested): when a roll can't move (e.g. a token near the finish
  and the roll overshoots the exact number needed to win), the turn switched to
  the next player *instantly* — before you could even read the die. Let the
  rolled number linger for ~1s so you can see what you got and whose turn it was.
- DONE — both games:
  - **Snakes & Ladders** (`snake_ladder_game.dart`): `rollAndMove` now tracks a
    `moved` flag. A no-move roll (overshoot past 100, or still stuck in the start
    house without a 1) skips the step-by-step walk that normally gives reading
    time, so it now `await`s a new `noMoveLinger` (900ms) before `nextTurn()`.
  - **Ludo** (`ludo_game.dart`): the worse case — `_endTurn(forceAdvance: true)`
    ran synchronously and *overwrote* the "rolled N — no valid move" message with
    the next player's prompt, so you saw neither the roll nor the reason. Made
    `rollDice` async; no-move / three-6s-forfeit paths now go through
    `_lingerThenAdvance()` which shows the die + message, holds `noMoveLinger`
    (1300ms, covers the die's ~600ms roll animation + reading time), then
    advances. (SUPERSEDED 2026-07-18: the three-6s-forfeit rule was removed, so
    `_lingerThenAdvance` now handles only the no-move case — see the "a 6 always
    rolls again" chunk.) New `isResolving` flag blocks a fresh roll during the pause (the
    die is disabled in `ludo_screen.dart`; cleared in `reset()`). A 6 with no
    legal move keeps the turn as before (no advance → nothing to linger for).
  - `noMoveLinger` is mutable so tests can zero it; `game_audio_events_test.dart`
    "leave the start house" case does. analyze clean, all tests pass.
  - NOT yet verified on device — confirm the pause feels right on the Redmi.

### Chunk: Top ad slot (placeholder) ✅ done — real network is future (2026-07-13)
- Context (user-requested): the square boards leave vertical slack above/below on
  tall phones. User's call: use the TOP slack for ads.
- DONE (layout only): new shared `lib/widgets/ad_banner_slot.dart` (`AdBannerSlot`)
  — a themed (`context.palette`), fixed-height (~90px, ≈ large/adaptive banner)
  slot at the top of both game screens showing an "Advertisement" placeholder
  with an "AD" tag. It takes an optional `child` so a loaded real ad view drops
  straight in; the reserved height keeps the layout from jumping when an ad
  loads. Added as the first child of the body `Column` in `ludo_screen.dart` and
  `snake_ladder_screen.dart` (above the turn banner / event line). analyze clean.
- BOTTOM slack — attempted, then reverted (2026-07-13): tried closing the
  board→dock gap by enlarging the dice so the dock rises to meet the board.
  `DiceWidget` gained a `size` param (default 64; countdown ring = size + 20,
  padding/radius scale from it) — kept, it's a reasonable knob. But every size
  big enough to fill the gap read as an OVERSIZED die on-device: 92 → too big
  (crowded the dock, pushed the "Tap to roll" hint off), 76 → still too big.
  Reverted both screens to `size: 64` (the original, which the user was happy
  with). CONCLUSION: die size and filling the bottom gap are in tension — don't
  chase the gap with a bigger die. The board is UNCHANGED (width-bound square);
  the bottom is left as balanced whitespace. If we want to USE that space later,
  the right fix is a compact player-status row above the dock (colour dot + name
  + current square), NOT a large die — offered to the user, deferred for now.
  - Test fallout fixed: the countdown is an always-running 5s animation, so
    `pumpAndSettle` on a live game screen now spins the full 5s and fires an
    auto-roll, leaving the game's move `Timer` pending at dispose.
    `test/exit_confirmation_test.dart` switched from `pumpAndSettle()` to a
    bounded `_settle()` (pump ~600ms — covers route/dialog transitions, stays
    under the 5s window). Only that test pumps a live game screen. All 32 pass.
- UPDATE (2026-07-13): a real AdMob **banner** is now wired into this slot with
  test IDs — see the "Real ads via AdMob" chunk below. The placeholder is now the
  loading/fallback state rather than the only state.

### Chunk: Real ads via AdMob — BANNER done (test IDs), 2026-07-13
- Goal: fill the existing top `AdBannerSlot` with a live **banner** ad.
  (Interstitial was scoped OUT this round — user chose banner-only; see the
  future sub-bullet below if it's ever wanted.)
- Key facts (settled with user): apps use **Google AdMob**, not AdSense (AdSense
  = websites). Banner = a fixed inline space we own → no popup, shows throughout.
  We control format/placement; Google chooses the creative + handles the auction.
- DONE (2026-07-13) — live banner wired end-to-end with Google **test IDs**,
  **VERIFIED on the Redmi (M2004J19C)**: the top slot of both game screens shows
  a real AdMob test banner ("Test Ad — This is a 468x60 test ad") in place of the
  placeholder.
  - `google_mobile_ads: ^9.0.0` in `pubspec.yaml`. NOTE: started at `^5.2.0` but
    that resolved to 5.3.1, whose `android/build.gradle` uses `configurations.all`
    — removed in **Gradle 9** (this project runs Gradle 9.1.0 / AGP 9.0.1), so
    `assembleDebug` failed at config time. 9.0.0 uses `configurations.any {}` and
    builds cleanly. If you ever downgrade the Gradle/AGP toolchain, the plugin
    constraint can move too. Also: 9.0.0 deprecated
    `AdSize.getAnchoredAdaptiveBannerAdSize` → now using
    `getLargeAnchoredAdaptiveBannerAdSizeWithOrientation` (same args) in
    `banner_ad_slot.dart`.
  - Bumped `minSdk` to `maxOf(flutter.minSdkVersion, 23)` in
    `android/app/build.gradle.kts` (the plugin requires API 23+).
  - `AndroidManifest.xml` (main): added the `com.google.android.gms.ads.
    APPLICATION_ID` meta-data (Google's TEST app id `…~3347511713` — required or
    init crashes) plus an explicit `INTERNET` permission for release builds.
  - `MobileAds.instance.initialize()` fired from `main.dart` (unawaited).
  - New `lib/core/ads_service.dart`: singleton holding platform-/build-aware
    banner unit IDs (test in debug always; `_releaseBanner*` constants default
    to the test IDs with a `TODO(ads)` to swap) + an `isSupported` guard
    (`!kIsWeb && android/iOS`, via `defaultTargetPlatform`) so web/desktop/tests
    never hit the plugin channel.
  - New `lib/widgets/banner_ad_slot.dart` (`BannerAdSlot`): stateful, requests an
    anchored **adaptive** banner sized to screen width, feeds the loaded
    `AdWidget` into `AdBannerSlot(child:)`, and shows the placeholder while
    loading / on failure / when unsupported (no layout jump). Owns + disposes its
    own `BannerAd`. Both game screens now use `const BannerAdSlot()` in place of
    `const AdBannerSlot()`.
  - RETRY (added 2026-07-13 after seeing it live): the banner requests once on
    screen open, so a transient failure (observed `Ad failed to load : 2` =
    network error at that instant, even though the device had connectivity) used
    to strand the slot on the placeholder. `BannerAdSlot` now retries on
    `onAdFailedToLoad` with exponential backoff (2s/4s/8s/16s, up to 4 attempts),
    cancelled on dispose or once loaded. Verified recovering on the Redmi.
  - `flutter analyze` clean; all 37 tests pass (slot degrades to placeholder
    under `flutter test`, so no MissingPluginException).
- Windows build note: needs Developer Mode ON for the native plugin build (same
  caveat as audioplayers/vibration) — it's now enabled on this machine.
- REAL IDs wired (2026-07-13): AdMob "Board Games" Android app created; real
  **app id** `ca-app-pub-6089854441357564~6251788973` is in `AndroidManifest.xml`
  and the real **banner unit** `ca-app-pub-6089854441357564/4938707302` is in
  `ads_service.dart` (`_releaseBannerAndroid`). Debug still uses test IDs; only
  RELEASE builds use the real unit. iOS has no registered app → stays on test.
- STILL TO DO before real revenue flows: the app isn't on the Play Store yet, so
  AdMob applies **limited ad serving** to this new unit (real ads show but fill is
  throttled, and a fresh unit can take ~1h to start serving). To lift it: publish
  on Google Play, link the AdMob app to the listing, and add an `app-ads.txt` on
  the developer website. Not clicking your own live ads = policy (debug test IDs
  keep you safe while developing).
- DONE (2026-07-19): the deferred interstitial shipped — see the "Post-match
  interstitial ad" chunk below (ONE per match, rate-limited, real unit id,
  verified on device).

### Chunk: Release APK crash-on-launch (R8 vs WorkManager) ✅ fixed + verified (2026-07-19)
- Symptom (user report): the release APK installed but the app **wouldn't open**
  on a OnePlus Nord — it crashed instantly on launch. Debug builds (`flutter run`)
  and the previously-verified device runs were all fine, so it looked device- or
  Android-version-specific. It was NOT: `minSdk 24`/`targetSdk 36` covers the
  device, and all four bundled native libs are 16 KB-aligned (checked the ELF
  `p_align` — ruled out the 16 KB page-size issue).
- Root cause: **AGP 9.0.1 enables R8 minification by default for `release`**
  (build.gradle.kts set no `isMinifyEnabled` and there's no `proguard-rules.pro`,
  yet the crash's stack was fully obfuscated — `b4.h`, `w1.k`, `r8-map-id-…`). R8
  stripped **WorkManager**'s Room classes. WorkManager is pulled in transitively
  by `google_mobile_ads` (Play Services Ads' offline ad-ping worker) and
  auto-initializes at launch via `androidx.startup.InitializationProvider`, so the
  stripped Room DB blew up before the first frame:
  `java.lang.RuntimeException: Failed to create an instance of
  androidx.work.impl.WorkDatabase`. Debug never runs R8 → why it only bit release.
- Reproduced the exact crash on the x86_64 **emulator** (the release fat APK
  includes x86_64), which gave a fast fix→rebuild→verify loop without the device.
- Fix: disabled R8 for release in `android/app/build.gradle.kts`
  (`isMinifyEnabled = false`, `isShrinkResources = false`, with a comment on why).
  A Flutter app's real code is Dart in `libapp.so` (untouched by R8), so shrinking
  the thin Java/Kotlin layer saved ~1–2 MB and wasn't worth the breakage
  (APK 51.3 MB → 56.7 MB). VERIFIED: rebuilt, installed on the emulator that had
  crashed, app now launches to the home screen (screenshot confirmed).
- IF re-enabling R8 later (for a smaller Play bundle): add keep rules for
  `androidx.work.**` / `androidx.room.**` (+ `androidx.startup.**`) in a
  `proguard-rules.pro` referenced via `proguardFiles(...)`, and re-test a RELEASE
  build on a device/emulator — don't assume it works. Documented in `RELEASE.md`.
- Shipped APK (debug-signed, real-ads release): `BoardGames-v0.1.0-release.apk`
  in the project root + on the Desktop.

### Chunk: Post-match interstitial ad ✅ implemented (2026-07-19) — real unit id TODO
- Goal (user-requested): add the deferred **interstitial** — ONE full-screen ad
  at a natural break (when a match ends), never mid-game, rate-limited. Interstitials
  earn far more than the banner, so this is the biggest revenue bump on the current
  setup.
- DONE — all in `lib/core/ads_service.dart` + both game screens:
  - `AdsService` gained interstitial support alongside the banner: test + release
    unit-id constants (`interstitialAdUnitId`, build-/platform-aware like the
    banner), `loadInterstitial()` (preload; no-ops if already loaded/in-flight or
    unsupported), and `maybeShowInterstitial()` (shows IFF one is loaded AND the
    `minInterstitialGap` cooldown — default **2 min** — has elapsed; else no-ops
    and preloads the next). `initialize()` warms up the first one after SDK init.
    Every plugin call is behind the same `isSupported` gate the banner uses, so
    it's a safe no-op under `flutter test` / web / desktop.
  - Both screens (`ludo_screen.dart`, `snake_ladder_screen.dart`): call
    `loadInterstitial()` in `initState` (a match is starting → get one ready), and
    the game-state listener (`_persist` → renamed `_onGameChanged`) fires
    `maybeShowInterstitial()` the moment `winnerId` is set — ONCE per match via a
    `_matchEndAdShown` latch that re-arms when a rematch clears the winner. The ad
    shows full-screen over the (already-rendered) `GameResultView`; dismissing it
    reveals the results. The game flow NEVER depends on the ad — no ad / no fill /
    show-failure just means "no ad this time".
  - Rate-limit: a single quick S&L rematch inside 2 min won't trigger a second ad.
  - GOTCHA found here: `isSupported` is actually TRUE under `flutter test` (Flutter
    defaults `defaultTargetPlatform` to android in tests — an older ads_service
    comment implied "no platform"). Ad calls still don't crash tests because no ad
    can load without the plugin channel, so `show()` is never reached and the
    fire-and-forget `load()` error is swallowed — same as the banner. The
    game-screen widget tests cover that path (mount a screen → `loadInterstitial()`
    in initState).
  - Test: `test/interstitial_ads_test.dart` locks in the pure-Dart, policy-critical
    bit — debug/test always resolves a Google TEST interstitial id, never the real
    one. analyze clean; full suite green (41 pass).
- REAL unit wired (2026-07-19): AdMob Interstitial unit
  `ca-app-pub-6089854441357564/3245796779` is now in `_releaseInterstitialAndroid`
  (`ads_service.dart`). RELEASE builds serve the real interstitial; debug still
  uses the Google TEST id (policy). iOS stays on the test id (no iOS app). Same
  limited-ad-serving caveat as the banner until the app is published on Play.
- VERIFIED on a device end-to-end (2026-07-19): a real play-through with the
  interstitial serving — finishing a match shows the full-screen ad over the
  results screen, and the game flow proceeds normally after dismissing it. User
  confirmed it runs fine on device.
- FUTURE (optional): a **rewarded** ad (user opts in to watch for a reward, e.g.
  a theme/rematch) — highest eCPM, best UX; pairs well with the themes chunk.

## Feature chunks (pick ONE per context — no cross-dependencies)

Each chunk below is scoped to be completed in its own conversation, without
needing state from any other chunk. Work through them in any order.

### Chunk: Dice roll animation ✅ done
- Goal: `DiceWidget` animates (e.g. spin/cycle faces) when rolled, instead of
  snapping straight to the result.
- Touches only: `lib/widgets/dice_widget.dart`.
- Both games consume this widget as-is, so no other file needs to change.
- Done when: rolling in either game shows a brief animation before settling.
- DONE: `DiceWidget` is now stateful; a 600ms tap-driven animation cycles
  random faces (with a scale/rotate wobble) then settles on the result.
  Animation is tap-driven, not value-driven, so rolling the same number twice
  still animates; the button is disabled mid-roll. Tests in
  `test/dice_widget_test.dart`. Also replaced the stale template
  `test/widget_test.dart` (referenced a non-existent `MyApp`) with a real
  home-screen boot smoke test.

### Chunk: Shared turn banner widget ✅ done
- Goal: extract a single `TurnBanner` widget (new file, e.g.
  `lib/widgets/turn_banner.dart`) showing "X's turn" / "X wins!" with
  consistent styling, and use it from both game screens.
- Touches: new `lib/widgets/turn_banner.dart`,
  `lib/games/ludo/ludo_screen.dart`, `lib/games/snake_and_ladder/snake_ladder_screen.dart`.
- Independent of the dice animation and persistence chunks — purely a
  presentation swap, no game-state changes.
- Done when: both screens render the same banner widget with the same look.
- DONE: `TurnBanner` takes `text` + `accent` color + `isWinner`. In-play it
  shows a color swatch + the status text (Ludo passes its rich `game.message`,
  S&L passes "X's turn"); winner state swaps in a trophy icon and emphasized
  text. Wired into both screens. Tests in `test/turn_banner_test.dart`.

### Chunk: Ludo board visual polish ✅ done
- Goal: make the Ludo cross board look finished rather than schematic —
  glossy 3D tokens, star icons on safe cells, directional arrows on the four
  colored start cells, gradient corner yards, and a polished center home.
- Touched only: `lib/games/ludo/ludo_board.dart`.
- DONE: warm paper background; corner yards now gradient-filled with solid
  slot discs. Shared path unchanged; home-stretch lanes deepen in color toward
  the center. Safe cells draw a grey star; the four start cells fill in their
  color with a white arrow pointing the way tokens travel. Center home keeps
  the four color triangles (now gradient) plus a white medallion with a gold
  star. Tokens (`_TokenPiece`) are now stateful with a radial-gradient glossy
  disc; movable tokens pulse an outer glow. Existing `test/ludo_board_test.dart`
  still passes (8 GestureDetectors, tappable movable tokens keep their label).
- FOLLOW-UP polish (from live-device feedback): (a) yard token slots recentered
  in the white box via `_yardSlotCenters` (Offsets at cell 2/4, symmetric about
  the box centre) — they were shifted up-left before; (b) the dice is now rolled
  by tapping the die itself — the "Roll dice" button is gone (shared
  `DiceWidget`, so both games change), with a small "Tap to roll" hint; (c) Ludo
  no longer shows a turn banner or a current-player highlight — instead the
  active player's corner house blinks (`LudoBoard.activeColor` + a pulsing halo
  in `_paintYard`), and a small message line appears only for eventful states
  (choose a token / no valid move / extra turn / forfeit). `TurnBanner` is now
  used only for the Ludo winner screen and by S&L (which has no house).
- FOLLOW-UP 2 (from feedback "blink not visible, colour the dice, add
  animation"): (a) the active house blink is now unmistakable — the whole
  house frame brightens/dims with the blink plus a constant bright inner ring
  and a pulsing outer glow (`_paintYard`, 650ms controller); (b) `DiceWidget`
  gained an `accent` colour — the die face is now the current player's colour
  (gradient + shadow, pip colour auto-picks dark/light for contrast, e.g. dark
  pips on amber); both game screens pass their current player's colour; (c)
  tokens now glide to their new cell via `AnimatedPositioned` (stable per-token
  keys, 320ms easeOutCubic) instead of snapping.
- FOLLOW-UP 3 (from feedback "show player name in the box, drop the 0/4"):
  each Ludo house now shows its player's name (drawn in `_paintYard` in the
  clear band between the top/bottom token slots, auto-shrunk to fit via
  `_drawFittedText`; `LudoBoard` builds a `LudoColor -> name` map from
  `game.players`/`playerColors`). The top per-player scoreboard row
  (`_PlayerLegend`, name + `X/4` + turn arrow) is removed entirely. Whose-turn
  stays accessible for colourblind users because the brightening (not just
  colour-shifting) house now contains the readable name.

### Chunk: Snakes & Ladders board visual polish ✅ done
- Goal: draw the actual snakes and ladders as graphics overlaid on the grid
  (curved snake bodies head->tail, ladders with rails + rungs) instead of only
  tinting head/foot cells; refine cell colors and token rendering.
- User preference (confirmed 2026-07-07): DO draw real snake/ladder graphics.
- DONE: new `lib/games/snake_and_ladder/snake_ladder_board_view.dart`
  (`SnakeLadderBoardView` + `_BoardPainter`) replaces the inline `GridView` in
  the screen. Draws a checkerboard with START/FINISH cells and cell numbers;
  ladders as brown rails + rungs with a drop shadow; snakes as tapered wavy
  filled bodies (thick head -> thin tail) with a belly highlight, a shaded head
  with white eyes + pupils, and a red forked tongue, in a cycling colour
  palette. Tokens are glossy colour discs with the player's initial that glide
  via `AnimatedPositioned` (off-board players at pos 0 render nothing). Cell
  geometry shares one `_cellCenter` inverse-boustrophedon mapping so overlay and
  tokens line up exactly. The background painter is static (`shouldRepaint` =
  false). Smoke test: `test/snake_ladder_board_test.dart`. The old
  `snake_ladder_board.dart` (data maps) is unchanged.
- FOLLOW-UP (2026-07-12) — movement, entry rule & visual fixes, all verified on
  the Redmi device:
  - **Step-by-step movement**: `rollAndMove` is now async — it reveals the dice,
    waits for the roll animation (`diceSettle`), then walks the token ONE square
    at a time (`stepDelay`) and finally resolves the snake/ladder jump
    (`jumpDelay`, via `_resolveSnakeOrLadder`). Timings are mutable fields so
    tests zero them. `isMoving` blocks re-rolls; the screen disables the die
    while moving.
  - **Ludo-style entry (confirmed 2026-07-12)**: players wait in the start house
    (position 0) until they roll a **1** to enter (→ square 1); rolling a 1 also
    grants an extra turn (replaces the old roll-a-6 extra turn). The screen's
    turn banner shows "roll a 1 to start" while a player is in the house. NOTE:
    square 1 has a ladder (1→38), so entering immediately climbs to 38 — left as
    is; revisit if undesired.
  - **Start-house tokens**: off-board (pos 0) tokens now render fanned in the
    START cell (were invisible before), so pieces don't appear from nowhere.
  - **Token "ghost" fixed**: the bare blurry number left at a token's old cell
    was the token's blurred **text-shadow** sublayer being raster-cached and
    stranded when it moved. Fix = removed the text shadow AND the box shadow
    (replaced with a crisp dark ring via `foregroundDecoration`). Survived Skia
    GL, Impeller/Vulkan, RepaintBoundary, and plain Positioned — only removing
    the blur killed it. Also wrapped the static board `CustomPaint` in a
    `RepaintBoundary` (kept — good hygiene). Impeller was tried then reverted
    (didn't fix it, and Vulkan surfaces can't be `adb screencap`'d).
  - **Seat-number tokens**: tokens show the 1-based seat number (was
    `name.substring(0,1)` = "P" for every default "Player N").
  - **Board legibility**: cell numbers now painted LAST (on top of
    snakes/ladders) with a white halo; snakes slimmed (amp 0.45→0.30, width
    0.4→0.28 head / taper to 0.015 tail so the tail is a fine point not a flat
    "cut"; belly stripe stops at 78%); ladder rails/rungs slimmed.
  - Tests: `test/game_audio_events_test.dart` covers entry (roll≠1 stays home &
    passes turn; roll 1 enters + extra turn), on-board plain move, snake, ladder;
    `snake_ladder_board_test.dart` updated (seat numbers; pos-0 shows a token).
    22 tests pass, analyze clean.
- DONE (2026-07-12) — **randomised board per match**: `snake_ladder_board.dart`
  now defines a `BoardLayout` class (`.classic()` fixed board for tests;
  `.random(Random, {snakeCount, ladderCount})` generator). `SnakeLadderGame`
  holds a per-match `_layout` (getters `snakes`/`ladders`), randomised in the
  constructor and re-randomised on `reset()` (so each Rematch is a new board);
  tests inject `layout: BoardLayout.classic()` for determinism. The board view
  takes `snakes`/`ladders` params (passed from the screen); `_BoardPainter`
  repaints when they change (identity check). Generator fairness rules (test:
  `test/snake_ladder_layout_test.dart`, 80 seeds): snakes down / ladders up, all
  endpoints in 2..99, every endpoint unique (no shared cells / head-on-foot /
  chains), span ≥5 across rows. SIDE EFFECT: nothing sits on square 1, so the
  roll-a-1 entry no longer auto-climbs — resolves the earlier entry-ladder
  quirk. The old top-level `const snakes`/`ladders` maps are now private
  (`_classicSnakes`/`_classicLadders`) behind `BoardLayout.classic()`.
  - REFINED (same day): first random version looked "messed up" — unbounded-
    length snakes/ladders stretched across the whole board and tangled. Fixed by
    constraining each piece to be SHORT + LOCAL via a `compact()` check on the
    boustrophedon grid position (1–3 rows of vertical travel, ≤4 columns). Reads
    like a real board now. Count is fixed at 8 snakes + 8 ladders
    (`snakeCount`/`ladderCount` params) — tunable if a sparser board is wanted.
  - REFINED again (same day) from live feedback:
    - **crossing limit** — a new piece may cross at most ONE placed piece
      (segment-intersection test), so nothing slashes through a tangle;
    - **min-gap** — a new piece can't run alongside another closer than 1.2
      grid cells (segment-distance test), so two near-parallel ladders no longer
      merge into one fat piece;
    - **home-stretch snakes** — ≥2 snakes have heads in 91..99 so a near-win can
      be undone; placed FIRST (empty board) so they reliably fit under the
      gap/crossing constraints. `test/snake_ladder_layout_test.dart` asserts the
      ≥2 home-stretch rule across 80 seeds.
    - **mixed sizes** — `compact` (fixed 1–3 rows) replaced by parametrised
      `withinRows(min,max)` + a `grow(into, ladder, target, minR, maxR)` helper.
      ~40% of snakes/ladders are LARGE (3–5 rows), the rest SMALL (1–2 rows), so
      the board has variety instead of uniformly tiny pieces. Large placed first
      (fit under the gap/crossing rules), small fills the remainder.
  - REFINED (2026-07-12) from live feedback — **zero overlaps, clean board**:
    the earlier rules still let pieces touch, because (a) `maxCrossings=1`
    *allowed* one crossing per piece and (b) the collision test modelled each
    piece as a thin centreline with a flat 1.2-cell gap, ignoring that snakes
    are drawn as fat waves (amp ~0.30 cell + body + bulging head). Replaced with
    a **capsule model**: every piece carries a footprint radius (snake 0.46,
    ladder 0.20) stored alongside its segment in `placed`; `placeable` now
    rejects ANY crossing outright and requires segment distance ≥ the two
    radii's sum + margin. Ladders (thin) still pack densely, snakes keep clear.
    Boards still average ~7.7 snakes + 8 ladders (13–16 pieces). New test
    `no two pieces overlap on any board` (80 seeds) mirrors the render geometry
    and asserts no crossings + capsule clearance for every pair.

### Chunk: Sound effects + haptics (event → feedback) ✅ scaffolded (key moments)
- Goal: play a short SFX **and fire a vibration** at each "turning point" —
  starting with the dramatic ones (Ludo capture = the "faah!" kill, S&L snake
  slide, S&L ladder climb, and win). SFX only for now (no background music).
- Architecture (decoupled — games never call audio directly):
  - `lib/core/game_event.dart` — `GameEvent` enum (`capture`, `snakeBite`,
    `ladderClimb`, `win`). Growing it is: add value → emit → map to a clip.
  - Each game exposes a broadcast `Stream<GameEvent> events` and emits at the
    turning points (`LudoGame._moveToken` capture/win;
    `SnakeLadderGame.rollAndMove` snake/ladder/win). Rules stay pure/testable.
  - `lib/core/audio_service.dart` — `AudioService.instance` (singleton,
    `configure(settings)`d in `main`). Holds a 4-player `audioplayers` pool,
    round-robins so overlapping effects don't cut off, checks
    `SettingsController.soundEnabled`, and **swallows missing/failed clips** so
    a not-yet-added file can never crash the game (stays silent).
  - `lib/core/haptics_service.dart` — `HapticsService.instance` (same
    configure-in-`main` pattern, checks `SettingsController.hapticsEnabled`).
    Rides the *same* `GameEvent` stream. Drives the phone's vibrator **directly
    via the `vibration` package** (durations: ladder 60ms, capture 90ms, snake
    120ms, win = triple-pulse pattern), with a `HapticFeedback` fallback when no
    vibrator is present. WHY the package and not `HapticFeedback`: on MIUI/Xiaomi
    the engine's `HapticFeedback.*Impact()`/`vibrate()` is routed through the OS
    "touch feedback" setting and is silently suppressed — on the test Redmi
    (M2004J19C) it fired but produced no buzz. The `vibration` plugin uses the
    Vibrator service and ignores that setting. `configure()` caches
    `Vibration.hasVibrator()`. Verified firing on device (`vibrator=true`).
  - Each game screen subscribes `game.events` → a single `_onEvent` handler that
    fans out to `AudioService.instance.play` + `HapticsService.instance.feedback`
    in `initState`, cancels + `game.dispose()`s in `dispose` (screens now dispose
    the game — previously leaked).
  - `Dice` gained an optional `{int? seed}` (backward-compatible) so event
    emission is deterministically testable; both games take an optional `Dice`.
- Touches: new `game_event.dart`, `audio_service.dart`, `haptics_service.dart`;
  edited `dice.dart`, `ludo_game.dart`, `snake_ladder_game.dart`,
  `ludo_screen.dart`, `snake_ladder_screen.dart`, `main.dart`, `pubspec.yaml`
  (`audioplayers ^6.1.0` → 6.8.1; `vibration ^2.0.0` → 2.1.0; `assets/audio/`).
  Clips are **`.wav`** (uncompressed, zero decode latency, native-generatable) —
  `assets/audio/` ships **placeholder synth beeps** (`capture/snake/ladder/win.wav`,
  generated by a stdlib Python script in scratchpad) so the pipeline is audible
  on-device today; user overwrites them with real clips of the same name.
  `assets/audio/README.md` documents this. Test:
  `test/game_audio_events_test.dart` (S&L ladder/snake/plain emission via seeded
  dice). analyze clean, all tests pass. **Audio + haptics both verified on a
  physical device (Redmi M2004J19C, Android 12).**
- ALSO in this session — S&L token label fix: tokens showed
  `name.substring(0,1)` = "P" for every default "Player N", so all tokens read
  "P" (indistinguishable). Now show the **seat number** (1-based), matching the
  numbered avatars on the setup screen. `snake_ladder_board_view.dart` `_Token`
  takes a `label`; `test/snake_ladder_board_test.dart` updated (asserts '1'/'2'
  instead of 'R'/'G').
- DONE (2026-07-13) — **real audio files + timing tuned to the action, verified
  on the Redmi (M2004J19C)**:
  - User supplied real `.wav` SFX (16-bit PCM 44.1kHz stereo) for
    capture/snake/ladder/win, replacing the placeholder beeps. Confirmed audible
    on device.
  - Clips were **too long** — they kept playing after the on-screen action
    finished. Trimmed each to match its motion with an 80ms fade-out (stdlib
    Python `trim_audio.py` in scratchpad; **originals backed up in
    `assets/audio/original/`**, a non-recursive subdir Flutter's bundler
    ignores). Snake/ladder are now short **contact accents** (~0.35s) that fire
    on hitting the head/foot; capture ~0.55s; win ~2.0s. Idempotent (always
    trims from the backed-up original).
  - **Snake/ladder slide now scales with chute size.** The jump was a fixed
    ~170ms glide regardless of span, so a long snake felt as fast as a tiny one.
    Added span-proportional timing to `SnakeLadderGame`: `tokenAnimDuration`
    (hop for a walk step; `_slideDuration(from,to)` = `span * slidePerCell`
    clamped to [`minSlide` 260ms, `maxSlide` 900ms] for a jump), awaited so the
    turn waits for the slide. `SnakeLadderBoardView` gained an optional
    `moveDuration` param (default 170ms hop) wired from `game.tokenAnimDuration`.
    Removed the old fixed `jumpDelay`; tests zero `slidePerCell` instead. analyze
    clean, all 37 tests pass.
- DONE (2026-07-13) — **"whoosh" slide audio** (chosen over the short accent).
  Snake/ladder now play their **full-length** clip for the whole slide and fade
  out on arrival, so a long snake gives a longer whoosh than a short one — the
  sound lasts exactly as long as the motion. `AudioService` gained a dedicated
  `_slidePlayer` (kept out of the round-robin pool so stopping it can't clip
  other SFX) + `playSlide(event, slide)`: plays the clip, then a `Timer(slide)`
  triggers a quick 3-step volume fade + stop. The S&L screen routes
  snake/ladder events to `playSlide(event, game.tokenAnimDuration)` (the game
  sets that span-proportional duration just before emitting) and everything else
  to the pooled `play`. `snake.wav`/`ladder.wav` restored to full length from
  `assets/audio/original/` (the trim script no longer trims them; capture/win
  stay trimmed). analyze clean, all 37 tests pass. **Verified on the Redmi
  (M2004J19C) 2026-07-13 — user approved the whoosh feel.**
- REMAINING / follow-ups:
  - Broaden coverage later ("every event": dice roll, move, extra turn,
    token-home, forfeit) and add haptics on the same events (backlog below).
  - Optional: background music + separate volume/toggle in Settings.

### Chunk: Persist/resume a game in progress ✅ done (2026-07-13)
- Goal: save in-progress game state and offer "Resume game" from the home screen.
- DONE:
  - Dependency: `shared_preferences ^2.3.0` (cross-platform key-value; single
    JSON slot). Native plugin — builds fine on this machine (Developer Mode; the
    first `pub get` symlink warning was transient, retry succeeded).
  - `lib/core/game_storage.dart` — `SavedGameEnvelope` (gameType + players +
    game blob) and `GameStorage` (save/load/clear one slot, key `saved_game_v1`).
    EVERY method swallows errors (missing plugin in tests, corrupt/old data, full
    disk) so persistence can never crash the game — same stance as `AudioService`.
    `load()` drops a corrupt/outdated save instead of wedging the home screen.
  - Serialization: `Player.toJson/fromJson` (colour via `toARGB32()`);
    `BoardLayout.toJson/fromJson` (int cell keys stringified for JSON);
    `LudoGame.toJson/fromJson/toEnvelope` (token steps, turn, roll, 6-streak,
    winner, message); `SnakeLadderGame.toJson/fromJson/toEnvelope` (positions,
    turn, roll, winner, **and the per-match `_layout`** so the SAME board
    resumes). `TurnManager` gained `currentIndex` + `restoreIndex`. Restores fall
    back to fresh-game defaults for missing fields; transient fields
    (`movableTokens`/`isResolving`/`isMoving`) are NOT saved — a resumed game
    rolls again from the last settled turn. `fromJson` restores the S&L layout
    into mutable `_layout` (not `_fixedLayout`), so a later Rematch still
    re-randomises.
  - Save cadence (both screens, now `WidgetsBindingObserver`): a `game`
    listener saves on STABLE states only (S&L skips `isMoving`; Ludo skips
    `isResolving` + pending `movableTokens`), saves once in `initState` to claim
    the slot when a new game starts, saves again on `AppLifecycleState.paused`/
    `hidden` (the background-then-killed path), and CLEARS the slot when a winner
    is set. Both screens gained an optional `existingGame` to resume into.
  - Home screen is now stateful: loads the save on init + after returning from a
    game, and shows a `_ResumeCard` (game name · N players, tap to resume, × to
    discard) above "Choose a game" when a save exists. Resume rebuilds the game
    via `LudoGame/SnakeLadderGame.fromJson` and jumps straight to the board.
  - Tests: `test/persistence_test.dart` (Ludo + S&L round-trips incl. board;
    rematch still re-randomises; GameStorage save/load/clear + single-slot
    overwrite via `SharedPreferences.setMockInitialValues`). 37 tests pass,
    analyze clean, release APK built + installed on the Redmi.
- NOT yet verified on-device end-to-end (background → kill → relaunch → Resume);
  built & installed, needs a real play-through check.

### Chunk: Bot / AI opponents ✅ done (2026-07-19) — not yet device-verified
- Goal (user-requested): let **bots play too** — fill empty seats with computer
  players so someone can play solo, or top up a 1–2 human game to a full table.
  Applies to both Ludo and S&L.
- DESIGN (chosen): a bot is NOT a separate controller — it's the existing
  auto-player with a **short delay**. The plan framed a bot as "act promptly +
  choose well", which maps exactly onto the machinery already built: the
  `DiceWidget` auto-roll (rolls an untouched die) + Ludo's auto-move-on-idle. So
  no `bot_controller.dart` was needed; instead the delays became bot-aware and
  the token pick was upgraded to a real strategy. Far less code, no new turn
  plumbing, and the SAME smart pick now serves both a bot AND a human who lets
  the "choose a token" prompt time out.
- DONE:
  - **`Player.isBot`** (`core/models/player.dart`, default false) + `copyWith`;
    round-trips through `toJson`/`fromJson` (absent → human, so pre-bot saves
    load fine — a resumed game keeps its bot seats). Test: `bot_strategy_test.dart`.
  - **Setup UI** (`player_setup_screen.dart`): each seat row has a Human/Bot
    toggle (`_HumanBotToggle`, person/robot icons, fills with the game accent).
    A bot seat shows a robot glyph in its coloured avatar; toggling swaps the
    still-default name across ("Player N" ↔ "Bot N") but leaves a custom name
    alone. `_start()` builds each `Player` with its `isBot`.
  - **Ludo move strategy** — new pure `chooseLudoToken(...)` in
    `games/ludo/ludo_strategy.dart`, a fixed priority ladder (see below).
    `LudoGame._autoPickToken` now delegates to it (passing `_opponentTokens` so
    it can spot captures); the old "first exposed token" heuristic is gone. Used
    by both bot turns and idle-human auto-move.
  - **Bot-aware delays**: `LudoGame.botMoveDelay` (700ms, mutable) replaces the
    5s `autoMoveAfter` when `currentPlayer.isBot`, so a bot's token choice plays
    after a short "thinking" beat. Both game screens pass a short
    `_botRollDelay` (900ms) to `DiceWidget.autoRollAfter` on a bot's turn instead
    of the 5s human anti-stall, so the die rolls itself promptly. The countdown
    ring doubles as a "bot thinking" cue.
  - S&L needed NO engine change — no token choice, so a bot there is just the
    fast auto-roll.
- PRIORITY LADDER (`chooseLudoToken`, highest first) — user-specified 2026-07-19:
  1. **Capture/kill** an opponent (prefer the move that sends back the
     most-advanced victim). Landing on a safe cell is never a capture.
  2. **Release** a token from the yard (only on a 6).
  3. **Reach safety or home** — land on a **safe star cell** (can't be captured
     there) OR move into the home stretch / all the way home. Implemented as one
     tier sorted by landing distance, so home progress (steps ≥ 52) naturally
     outranks a plain safe-cell landing (steps ≤ 51), furthest-along first within
     each. (User clarified 2026-07-19 that "cross home" was really *land on a
     safe spot* AND keep the near-home preference — both live here.)
  4. **Advance** — otherwise move a board token, preferring one currently
     *exposed* (not on a safe cell) and, failing that, the furthest along.
  NOTE: user explicitly ranked release (2) ABOVE tier 3; easy to swap if they
  later prefer finishing over releasing.
- Tests: `test/bot_strategy_test.dart` — Player.isBot round-trip (incl. legacy
  default) + every priority tier (capture, release, safe-cell landing, home
  progress, exposed/furthest advance), most-advanced-victim tie-break,
  safe-cell-isn't-a-capture exclusion, and home-outranks-safe ordering. analyze
  clean.
- VERIFIED on the Android emulator (Pixel 6 API 34), 2026-07-22: set up a 2-player
  Ludo match (1 human + 1 bot seat via the setup screen's Human/Bot toggle) and
  played it live — the bot rolled itself and picked tokens promptly with no
  stalls. User confirmed "bot is working fine." (Not yet re-checked on a
  physical device, or for Snakes & Ladders specifically — S&L needed no token
  strategy so is lower-risk, but hasn't had its own live play-through.)
- FUTURE (deferred): difficulty tiers (e.g. an "easy" bot that sometimes plays a
  random legal move; a "hard" bot that also blocks an opponent near its home
  stretch or avoids landing exposed); a distinct on-screen "Bot is thinking…"
  indicator instead of reusing the countdown ring. When online multiplayer lands,
  the same "only the active seat may act" guard covers bots too.

### Chunk: Player setup — per-seat colour picker ✅ done + tested (2026-12-04)
- What's in the code (`lib/screens/player_setup_screen.dart`), landed alongside
  the Bot chunk's setup-UI work but never written up: each `_PlayerNameCard` now
  shows a row of small colour dots (`_ColorSwatchRow`, one per `AppColors.players`
  entry) below the name field. Tapping a dot assigns that colour to the seat; if
  another seat already holds it, `_setColor` swaps the two seats' colours so
  every colour stays assigned to exactly one seat regardless of `playerCount`.
  Colours are tracked in a new `seatColors` list (`List.of(AppColors.players)`,
  independent of seat index) instead of the old fixed `AppColors.players[i]`.
  `_start()` builds each `Player` with `color: seatColors[i]`.
- STATUS: present and reachable in the UI (seen live on the emulator this
  session), but UNCOMMITTED (`git status` shows `player_setup_screen.dart`
  modified, not staged) and has NO dedicated test — `bot_strategy_test.dart` /
  `game_session_test.dart` don't touch colour assignment. `flutter test` /
  `analyze` are clean only because nothing currently asserts on seat colours.
- DONE (2026-12-04): `test/player_setup_colors_test.dart` — default order;
  tapping another seat's colour swaps the two; tapping a colour held only by a
  hidden seat assigns it (hidden seat inherits the old one, never a duplicate);
  tapping your own colour is a no-op. Reads each seat's colour from the dot
  carrying the check mark. analyze clean, full suite 123 passing.
  (Test-writing gotcha: the check is a shared `const Icon`, so
  `find.byWidget(icon)` matches every seat — index `find.byIcon(...).at(k)`.)

### Chunk: Online multiplayer (large, multi-phase; requested 2026-07-13, re-confirmed 2026-07-18, Phase A DONE 2026-07-21, Phase B DONE 2026-08-08, Phases C + D CODE DONE 2026-12-04)
- **STATUS IN ONE LINE:** Phases A–D are written and tested against the
  in-memory backend — a room opens a real shared match on every device, and
  it survives players dropping, rejoining, or the host closing it. Not yet
  exercised over a live network. UPDATE 2026-12-05: the Firebase project
  (`board-games-98059`) exists and `flutterfire configure` has been run (output
  not yet committed). Whether `firebase deploy --only database` was run is
  unconfirmed. That deploy also ships the `/matches` and `/presence` rules
  (**see `FIREBASE_SETUP.md`**). Next step: Roadmap **R1**. Only optional
  Phase E polish remains after that (Roadmap F5).
- **Full implementation handoff: see `ONLINE_MULTIPLAYER.md`** (updated
  2026-08-08) — a self-contained brief for the rest of Phases B–E, meant to be
  handed to a fresh conversation. This chunk stays the short status summary;
  that file has the phase-by-phase detail, prerequisites, testing traps, and
  touches list.
- Goal (user-requested): let people on **different devices** play the same match
  over the internet — create/join a room, take turns remotely, see each other's
  rolls and moves live. Today the app is **local hotseat only** (all seats share
  one phone via `TurnManager`). This is the biggest feature on the roadmap and
  spans networking, backend, and UX — so it is broken into phases below and is
  NOT a single-context chunk.
- DECISIONS SETTLED (2026-07-21, via AskUserQuestion): **backend = Firebase**
  (Realtime Database — managed sync, presence, anonymous auth, no server to
  run); **authority = host-authoritative** — the room creator's device runs
  the one real, trusted engine instance; backend rules restrict writes to
  "only the player whose turn it is, only a legal next-state." See the
  refined Phase C design below for exactly how that plays out with the
  existing step-by-step move animations.

- Why we're well-positioned (existing foundations to reuse — do NOT rebuild):
  - **Serialization already exists.** The persistence chunk gave both engines
    full `toJson`/`fromJson` (`LudoGame`, `SnakeLadderGame`, `Player`,
    `BoardLayout`, `TurnManager.currentIndex/restoreIndex`). The same envelope
    that saves to `shared_preferences` can be the wire format for syncing state.
  - **Pure, testable rule engines.** Games never touch UI/IO directly — they
    mutate state + emit a `Stream<GameEvent>`. Network code can sit *outside* the
    engine: apply a remote move → engine advances → UI + audio/haptics react
    through the SAME event stream they already use. Little/no rules change.
  - **Deterministic dice.** `Dice` takes an optional `{int? seed}`. A
    server/host-chosen seed (or server-sent roll results) makes every client
    reproduce identical rolls — key for a fair, low-bandwidth sync.
  - **Cross-platform packages preferred** (already a stated convention), so the
    backend SDK choice keeps web/desktop viable later.

- Phased plan (each phase is roughly one context once its prerequisites land):
  - **Phase A — Networking seam (no backend yet) ✅ DONE (2026-07-21).** New
    `lib/core/game_session.dart`: `GameSession` (abstract — `String?
    localPlayerId` + a default `isMyTurn(currentPlayerId)`, true iff
    `localPlayerId == null || localPlayerId == currentPlayerId`) and
    `LocalSession` (hotseat: `localPlayerId` is always null, so every seat may
    always act — bit-for-bit unchanged behaviour). Both `LudoScreen` and
    `SnakeLadderScreen` gained a `session` constructor param (defaults to
    `const LocalSession()`, so no existing call site changed) and now fold
    `session.isMyTurn(...)` into their existing dice `onRoll` / Ludo board
    `onTokenTap` enable-checks. Bonus: `DiceWidget` already only arms its
    auto-roll-on-inactivity countdown while `onRoll != null`, so gating
    `onRoll` on `isMyTurn` *also* stops a device auto-rolling a turn it
    doesn't own, for free — this is why Phase D's anti-stall note below needs
    no extra work. Tests: `test/game_session_test.dart` (`LocalSession`
    always-true; a fixed-seat fake session enables/disables the die in both
    screens). `flutter analyze` clean; full suite (62 tests) passes. A future
    `NetworkSession` (Phase B/C) is a second `GameSession` implementation —
    the game screens don't need to change again to support it.
  - **Phase B part 1 — lobby, rooms, seats ✅ DONE (2026-08-08).** Everything
    in Phase B that doesn't need a live Firebase project, built against an
    injected backend interface so none of it had to wait on account setup:
    - `lib/core/online/room.dart` — `Room` / `RoomSeat` / `RoomStatus` /
      `RoomCode`. Seats stay **contiguous** (0..n-1) so a seat's index is its
      position in the engine roster AND its `Player.id` ('p0'..'p3') —
      nothing downstream can tell a room-started match from a hotseat one.
      Removing a seat reindexes instead of leaving a hole. Every mutator is
      pure (returns a new `Room`), so a backend can validate a proposed
      next-state before committing — exactly what host-authoritative needs.
      Codes avoid O/0/I/1 since they get read aloud.
    - `lib/core/online/online_backend.dart` — the `OnlineBackend` interface
      (sign in, create/join, add/remove seat, colours, start, leave, a
      `watchRoom` stream) + `OnlineException` carrying player-readable text.
      `isNetworked` lets the UI admit when it can't reach anyone.
    - `lib/core/online/memory_online_backend.dart` — a full in-memory
      implementation: what every test runs against, and what the app's lobby
      uses until Firebase lands. `debugSignInAs(uid)` lets one instance stand
      in for several devices in a test.
    - `lib/core/online/network_session.dart` — `NetworkSession`, the online
      `GameSession`, built from room state via `NetworkSession.forUid`.
      `localPlayerId` is deliberately **non-nullable** (narrowing the base
      class's nullable getter) — null there means "every seat is local",
      which would hand a remote player the whole board.
    - `lib/screens/lobby_screen.dart` — `OnlineLobbyScreen` (name, game,
      create or join by code) + `RoomLobbyScreen` (share code with copy, live
      seat list, host's add-bot/remove/start, guest waiting state,
      room-closed state).
    - `home_screen.dart` — a "Play online" card, tagged **PREVIEW**, and the
      footer caption now reads "Pass-and-play or online".
    - **Bot-seat authority SETTLED here:** a bot owns no device, so if every
      device resolved bot turns, four phones would each roll for it. The host
      resolves them — `isMyTurn` is true for a bot seat only when `isHost`,
      and a test asserts the invariant that *exactly one device claims any
      given seat's turn*.
    - Tests: `online_room_test.dart`, `online_backend_test.dart`,
      `network_session_test.dart`, `lobby_screen_test.dart`. Suite **61 →
      119 passing**, analyze clean.
    - DELIBERATE GAP: Start flips the room to `inProgress` and shows an
      "Everyone is in" panel rather than launching the match — launching now
      would give each device its own diverging game. That hand-off is Phase C.
  - **Phase B part 2 — the Firebase adapter ✅ CODE DONE (2026-08-08),
    awaiting console setup.** Written, analyzing clean, Android build
    verified; it can't be *exercised* until the user finishes the console
    steps. **`FIREBASE_SETUP.md` has the step-by-step with exact commands.**
    - Tooling installed: `firebase-tools` 15.26.0 (npm global) and
      `flutterfire_cli` 1.4.1. GOTCHA: the FlutterFire CLI lives in
      `C:\Users\HP\AppData\Local\Pub\Cache\bin`, which is **not on PATH** —
      call it by full path or add that directory to PATH.
    - `firebase_core` / `firebase_auth` / `firebase_database` in
      `pubspec.yaml`.
    - `lib/core/online/firebase_online_backend.dart` — the full Realtime
      Database implementation. Rooms at `/rooms/<CODE>` stored as
      `Room.toJson`, so it maps calls onto refs rather than adding a second
      model. Every mutation runs in `runTransaction`: two people tapping
      "join" at the same instant would otherwise both read a 3-seat room and
      both write a 4th seat, losing one.
    - `lib/core/online/online_bootstrap.dart` — `resolveOnlineBackend()`,
      cached, initializing Firebase **lazily on first lobby open** (not in
      `main()` — the games must never wait on the network) and falling back
      to `MemoryOnlineBackend` on any failure. That fallback is why the app
      still builds, runs and tests green with no Firebase project: the lobby
      just shows its "Preview only" notice.
    - `database.rules.json` — security rules. They enforce: you can only
      write your own uid into a seat (no impersonation), `hostUid` can't
      change (no room takeover), only the host changes `status` or deletes
      the room, no unknown fields. They deliberately DON'T stop someone who
      knows the room code from editing the seat list — fine for a casual
      game, and stated plainly in the file's header so nobody assumes more.
      Phase C must add rules for `/rooms/<CODE>/actions`; the `$other: false`
      guards reject it today.
    - BUILD NOTE (new, 2026-08-08): `flutter build apk --debug` succeeds, but
      Flutter now warns that `firebase_database` (and the pre-existing
      `device_info_plus`) apply the Kotlin Gradle Plugin, which **future
      Flutter versions will fail to build**. Not breaking today; revisit on
      the next Flutter upgrade by bumping those plugins.
    - REMAINING FOR THE USER: create the Firebase project, enable Anonymous
      sign-in + Realtime Database, `firebase login`, `flutterfire configure`,
      `firebase deploy --only database`. Then drop the PREVIEW tag on the
      home card once it's confirmed networked on a device.
  - **Phase C — DONE (code + tests) 2026-12-04, branch `online-multiplayer`.**
    What landed (design notes kept below for context):
    - `core/online/match_action.dart` — `MatchAction` (host's settled
      step: seq · playerId · roll|select · value) and `MatchIntent` (guest's
      request: uid · playerId · type · tokenId · `basedOn` = log length when
      asked). Both parse defensively (`tryParse` → null on garbage).
    - `OnlineBackend` gained `publishAction` / `watchActions` (append-only,
      gap-free log, replayed from 0 on listen) and `sendIntent` /
      `watchIntents`; memory + Firebase implementations. **Firebase stores it
      at `/matches/<CODE>`, NOT `/rooms/<CODE>/actions`** — every room edit
      rewrites the whole room object in a transaction, so anything nested
      under it would be wiped by the next join/leave. Host closing a room
      deletes the match log first (rules need the room's hostUid to exist).
    - `core/online/match_sync.dart` — `MatchSync` + `MatchEngine` adapter
      interface (`LudoMatchEngine`, `SnakeLadderMatchEngine` beside each
      game). Every device, host included, changes its engine ONLY by
      replaying the log in order, once the engine has settled from the last
      action. Host rolls its own `Dice` and publishes (own seat, bots, and
      validated guest intents: right uid for the seat, that seat's turn,
      legal move, `basedOn` == current log length → drops duplicates/stale).
      An out-of-place log entry is consumed as a no-op identically on every
      device, so it can't split engines. Guest intent unanswered for 4s →
      die unlocks to retry.
    - **Ludo's auto-pick timer moved out of the engine for online play**
      (`LudoGame.autoMoveEnabled = false`): every device runs an engine copy,
      so the timer would fire on all of them. `MatchSync` runs it only on the
      turn owner's device (bot → host, 700ms; human → 5s) and broadcasts the
      pick like a tap.
    - Engines: additive `rollDice({forceRoll})` / `rollAndMove({forceRoll})`,
      `canRoll` getters, Ludo `awaitingTokenChoice` / `movableTokenById` /
      `autoPickToken()`. Hotseat behaviour unchanged.
    - **Shared S&L board:** `Room.matchSeed` (set by the host in
      `startMatch`, host-only in the rules); the S&L screen seeds
      `SnakeLadderGame(rng: Random(seed))` online. Rolls are NOT seeded —
      the host rolls live.
    - `DiceWidget.rollSignal` — bumps per applied roll so the die spins for
      other players' rolls; a roll this die was tapped for isn't spun twice.
    - Screens take `OnlineMatch? online` (backend + started room + uid →
      `session`, `connect(engine)`). Online: no local save/resume, no
      Rematch button (`GameResultView.onRematch` now nullable).
    - Lobby: on `inProgress` + seed, every seated device pushes the board
      (roster `room.players`, session from its seat); leaving the board
      leaves the room. "Everyone is in" placeholder retired.
    - `database.rules.json`: `matchSeed`, and `/matches/<CODE>` — actions
      append-only + host-only + key format `a000000`; intents own-uid only;
      both only while the room is `inProgress`. (Seat ownership / turn /
      legality can't be checked by rules — the host's `MatchSync` does it.)
    - Tests: `match_sync_test.dart` (two engines on one backend — full Ludo
      and S&L matches played to a winner with engines compared after every
      step; forged-seat and duplicate intents dropped; bot seats host-only;
      idle auto-pick only on the turn owner), `online_game_screen_test.dart`,
      lobby launch tests. **141 passing, analyze clean.**
    - Gaps handed to Phase D — all closed there (see below).
  - **Phase D — DONE (code + tests) 2026-12-04, branch `online-multiplayer`.**
    - **Presence:** `OnlineBackend.setPresence(code, uid, online:)` /
      `watchPresence(code)`. Firebase: `/presence/<CODE>/<uid> = true` with
      `onDisconnect().remove()`, re-registered on every `.info/connected`
      → true (otherwise a phone whose Wi-Fi blipped would stay "away"
      forever). `MatchSync` marks present on start, absent on dispose.
    - **Nobody can freeze the match:** when a human seat's device is away on
      its turn, the HOST plays that turn like a bot after `proxyDelay` (3s) —
      rolls and Ludo picks alike, re-checked when the timer fires so a
      returning player takes their own turn. A device seen once then gone is
      away immediately; one that never appeared only after `absentGrace`
      (15s), so players opening the board a beat apart aren't skipped.
    - **Rejoin:** `joinRoom` now returns the room for an already-seated device
      even mid-match (strangers still refused). `MatchSync` reads
      `actionCount` on start and replays up to it with the engine
      fast-forwarded (`MatchEngine.fastForward` zeroes every pacing delay,
      then restores it) — no dice spins, no sounds/haptics (screens mute
      `GameEvent`s while `isCatchingUp`). The lobby remembers the last room
      code (`GameStorage.saveLastRoom/loadLastRoom`) and pre-fills the join
      field, so rejoining after the app is killed = open lobby → Join.
    - **Seats survive the match:** a guest's `leaveRoom` mid-match no longer
      removes (and reindexes) its seat — leaving just means "away".
    - **Host closing the room:** `MatchSync.roomClosed` (watches the room) →
      guests' boards switch to `RoomClosedView` ("The match has ended") and
      exit freely; their die locks.
    - **Status line:** new `lib/widgets/online_status_bar.dart`
      (`OnlineStatusBar`) above both online boards, from
      `MatchSync.statusText`: "Waiting for X…", "X is away — playing for
      them" (host) / "…the host is playing for them" (guests), "Lost touch
      with the host — waiting for them to come back…", "Catching up…";
      backend errors show in red.
    - Rules: `/presence/<CODE>/<uid>` — own entry only, boolean.
    - Tests (+9 → **150 passing**, analyze clean): rejoin fast-forward to an
      identical engine with pacing restored; a full Ludo match finishing
      with the guest gone (host covers every turn); grace period; status
      texts; host-closed; keep-seat + rejoin; stranger refused; screen
      tests for the status pill and the room-closed view.
    - STILL NOT DONE: real-network verification on two phones (needs the
      Firebase project); if the HOST's app dies, the match pauses until the
      host comes back (by design — host-authoritative, no host migration);
      no explicit "X left" vs "X lost connection" distinction (both = away).
  - *(Original Phase C design notes.)* Concretely, with
    host-authoritative: the **host's device** holds the one authoritative
    engine instance and, on its own turn, calls `rollDice`/`selectToken`/
    `rollAndMove` exactly as today using its own real `Dice`. A **guest**
    device, on its own turn, does NOT call the engine directly — it sends an
    intent ("roll", or "select token 2") to the host over Firebase and shows
    a brief waiting state. The host executes that action on the real engine
    (its own randomness — a guest never supplies a roll value), then
    broadcasts the resulting **roll value / chosen token id** (not just a
    state snapshot) to every device. Every device — host included, for one
    consistent code path — replays that exact input through its own local
    engine instance, so the SAME step-by-step hop animation and `GameEvent`
    stream (SFX/haptics) that already exist play identically on every phone.
    Needs one small, additive engine change: `rollDice({int? forceRoll})` /
    `rollAndMove({int? forceRoll})` so a replay uses the host's real roll
    instead of calling `dice.roll()` again (`selectToken` already takes an
    explicit token; the host just needs a "find this seat's token by id"
    lookup). Enforce "only the active seat may act" via `GameSession.isMyTurn`
    — already wired in Phase A, and `NetworkSession` (Phase B part 1) already
    implements it including host-drives-bots — plus backend security rules
    server-side. This phase also replaces the lobby's "Everyone is in" panel
    with the real hand-off: roster from `room.players`, session from
    `NetworkSession.forUid(room, uid)`, push the game screen with both.
  - **Phase D — Robustness UX.** Presence/disconnect ("Waiting for X…"),
    reconnect into an in-progress match (the save/resume machinery
    generalises), a player quitting mid-game. The **auto-roll on inactivity**
    anti-stall for an absent remote player needs NO extra work — see the
    Phase A note above (gating `onRoll` on `isMyTurn` already prevents a
    device from arming the countdown for a seat it doesn't own, so each
    player's own device is naturally the one that auto-rolls for them).
    Loading/error states.
  - **Phase E — Polish.** Optional: rematch keeps the room, simple chat or
    emotes, spectators, basic accounts/persistent identity.

- Touches — DONE: `lib/core/game_session.dart` (Phase A); `lib/core/online/`
  (room model, backend interface, in-memory backend, `NetworkSession`),
  `lib/screens/lobby_screen.dart`, `home_screen.dart`'s Play online entry
  (Phase B part 1). REMAINING: NEW
  `lib/core/online/firebase_online_backend.dart`; EDITS to
  `lobby_screen.dart` (default to Firebase, launch the match on start), both
  game screens (accept the `NetworkSession`, wire the `forceRoll` replay
  path), `main.dart` (init the SDK), `pubspec.yaml` (plugins), Android config.
  The engines themselves need only the additive `forceRoll` param — that's the
  payoff of the pure-engine + serialization + event-stream design.
- DEPENDENCIES: Phases A and B-part-1 are done and unblock everything after.
  Phase B part 2 is BLOCKED ON USER for the Firebase project +
  `flutterfire configure` setup described above — and there is no
  backend-agnostic work left to do in the meantime, so that setup is now the
  critical path. Otherwise independent of the other open chunks. Interacts
  with: Settings (an online section), and "remove ads"/accounts if those land.

### Chunk: Ludo token movement — step-by-step, not a jump ✅ done (2026-07-15)
- Goal (user-requested): a Ludo move used to relocate a token in one jump —
  `_moveToken` set `token.steps` straight to its final value, so the board's
  `AnimatedPositioned` glided in one straight line from the old cell to the new
  one (cutting across the board rather than following the L-shaped path).
  Wanted: hop one cell at a time along the path. Follow-up (user-requested,
  same turn): a captured token should likewise retreat back to its yard
  through the cells it passed, not teleport home.
- DONE — `lib/games/ludo/ludo_game.dart`:
  - `_moveToken` is now `async` and increments `token.steps` one at a time from
    its current value up to the roll's target, `notifyListeners()`-ing and
    awaiting a new `stepDelay` (180ms, mutable for tests) between each hop.
    Entering from the yard is still a single hop (yard → start cell), same as
    real Ludo.
  - New `_sendTokenToYard(token)` retreats a captured token from its current
    `steps` down to 0 one cell at a time, awaiting a new, quicker
    `captureStepDelay` (35ms, mutable for tests) between hops — a full-board
    capture (~50 cells) would take too long at the normal move pace. Multiple
    tokens captured in the same landing (stacked same-color opponents) retreat
    concurrently via `Future.wait`.
  - New `isAnimating` flag is true for the whole move (forward hops + any
    capture retreat); mirrors `isResolving`'s role of disabling the die mid-turn.
    `rollDice`'s guard, `reset()`, `ludo_screen.dart`'s `DiceWidget.onRoll`
    condition, and its `_persist()` gate all check it too, so a fresh roll can't
    land mid-animation and a save can't be written mid-hop.
  - `lib/games/ludo/ludo_board.dart`: `AnimatedPositioned` duration shortened
    320ms → 150ms (curve `easeOut`) since it now only ever animates a single
    hop; kept shorter than `stepDelay` so each hop visibly settles before the
    next starts, reading as discrete steps rather than one continuous glide.
  - Capture/win/message logic unchanged — still evaluated once, after the
    token reaches its final landed cell.
  - Existing tests unaffected (`test/ludo_board_test.dart`,
    `test/persistence_test.dart`, `test/game_result_test.dart` all still pass);
    none of them exercised move timing directly. analyze clean.
  - VERIFIED on the Android emulator (Pixel 6 API 34): tokens hop cell-by-cell
    and settle cleanly; board stays ghost-free through the stepped movement.

### Chunk: Ludo token rendering — legible numbers + cleaner stacks ✅ done + verified (2026-07-18)
- Goal (user-requested, from an emulator screenshot): the numeral inside a
  token shrank to an illegible dot "on 6" (really: whenever a token became
  *movable*, which a 6 does to several at once), and stacked tokens "looked
  odd" — several pieces piled almost exactly on top of each other.
- ROOT CAUSES (both in `lib/games/ludo/ludo_board.dart`, `_TokenPiece` +
  the board's token layout):
  - The number sat in a `FittedBox(scaleDown)` whose space was eaten by a
    layout `Border.all` (width 3 when movable vs 2 otherwise) PLUS an inner
    `Padding(all: 2)` PLUS a 1px foreground border. On a ~20px token the digit
    scaled down to a few px, and got *smaller still* the moment a token became
    movable — exactly the "on 6" case.
  - Stacked tokens fanned out by only `cell * 0.2` at full size, so 3–6 pieces
    on one cell (e.g. the centre safe cell) overlapped into an illegible heap.
- DONE:
  - `_TokenPiece` now takes a `size` and renders the numeral at an explicit
    `fontSize: size * 0.46` (no `FittedBox`), so it never depends on border /
    padding and stays the same size whether or not the token is movable. The
    white/white70 highlight ring moved from a layout `border` to a
    `foregroundDecoration` (painted *over* the disc, ring width `size*0.13`
    movable / `size*0.08` not) so switching rings never resizes the glyph.
  - Board layout: tokens sharing a cell now shrink to `cell*0.5` (vs `cell*0.66`
    solo) and fan around a wider `cell*0.28` circle starting from the top, so a
    stack reads as distinct pieces with readable numbers.
  - REGRESSION caught + fixed during verification: a first pass added a blurred
    `Shadow` to the numeral for contrast — but a blurred sublayer on a token
    that glides via `AnimatedPositioned` gets raster-cached and stranded (the
    same failure the file's BoxShadow comment warns about). With the new
    cell-by-cell hopping (far more movement) it left dark ghost numerals at
    every cell a token passed through. Removed the shadow; the bold white
    numeral is legible on all four disc colours without it.
- VERIFIED on the Android emulator (Pixel 6 API 34): yard/board/movable/stacked
  numbers all legible and consistent; centre-cell stack of ~6 tokens reads
  clearly; board is ghost-free through stepped moves. analyze clean;
  `test/ludo_board_test.dart` still passes (8 pieces, movable token tappable).
- FOLLOW-UP (user: "on 6 the dots are AGAIN getting smaller"): the number font
  was already fixed, but the *movable highlight* was a fat white ring
  (`size*0.13`) painted over the disc — on a 6 every token becomes movable at
  once, so all four got the fat ring and their visible coloured disc shrank,
  reading as smaller dots. Fix in `ludo_board.dart`: movable is now signalled by
  rendering the token slightly LARGER (`renderSize = size * 1.12`, animated via
  the same `AnimatedPositioned`) with a THIN ring (`size*0.085` movable /
  `size*0.075` not, pure-white vs white70) instead of a thick one — so a movable
  token is bigger, never smaller, and the coloured disc stays full. Verified on
  emulator: a side-by-side of a movable vs resting token shows the movable one
  clearly larger with a clean thin ring and a big legible numeral. Same code
  path covers yard tokens on a 6. analyze clean; board + move tests pass.
- FOLLOW-UP 2 (user: "instead of white, a same-colour dotted-line circle through
  the dots — looks better"): replaced the solid white/white70 ring with a DOTTED
  ring in the token's own hue. New `_DottedRingPainter` (in `ludo_board.dart`)
  draws 12 evenly-spaced dots just inside the token edge, painted as the
  `CustomPaint.foregroundPainter` of `_TokenPiece`; the old `foregroundDecoration`
  white border is gone. Ring colour = `Color.lerp(base, black, 0.34)` (0.5 when
  movable) so it reads on every disc colour; dot radius `size*0.046` (0.058
  movable). Movable now = bigger token (`renderSize`) + darker/bigger dots, no
  white anywhere. Dots are solid fills (no blur/maskFilter) so they do NOT
  raster-cache/strand — verified ghost-free across many stepped moves on the
  emulator. Looks like a stitched rim in each piece's colour; numbers stay
  legible. analyze clean; board test passes.
  NOTE: the earlier ghost report this session was a STALE build on a since-closed
  emulator (dark stranded numerals = the old blurred black text shadow, already
  removed); a fresh rebuild is ghost-free.
- FOLLOW-UP 3 (user: show the ready-indicator ONLY on tokens that can play this
  roll, and animate it): the ring now appears ONLY on **movable** tokens (the
  current player's pieces that can legally play the roll — e.g. red rolls a 2, so
  its board tokens get it but a yard token, which needs a 6, does not), and it
  SPINS. `_TokenPiece` became a `StatefulWidget` with a repeating `_spin`
  controller (rotation) + a one-shot `_enter` controller (fade/grow-in "arrival"
  when a token becomes ready). Resting tokens = plain disc, no ring. Verified on
  emulator: red rolled 4 → only the two on-board red tokens got the spinning
  ring, the yard token did not. GOTCHA fixed: the controllers were `late final`
  with lazy initialisers, so a non-movable token that never touched them made
  `dispose()` instantiate a controller during teardown → "deactivated ancestor"
  crash; now created eagerly in `initState`.
- FOLLOW-UP 4 (user: "the moving circle should be a BORDER, not on the dot
  itself; make the tokens bigger; the dots don't look good"): (a) discs are
  bigger — solo `cell*0.72` (was 0.66), stacked `cell*0.54`; (b) the ready
  indicator is now a spinning **dashed border OUTSIDE the disc**, not dots on its
  face. New `_ReadyBorderPainter` draws 9 stroked arcs (55% dash / 45% gap) just
  outside the disc edge. To fit the border without shrinking the disc, the board
  now gives a movable token a LARGER box (`boxSize = discSize*1.34`) and centres
  the fixed-size disc in it; `_TokenPiece` takes `discSize` (disc diameter) and
  paints the border in the surrounding margin. Stroke arcs (no blur) → ghost-safe.
  Verified on emulator: border sits around the disc and spins; disc never shrinks.
  Tunables: `discSize` multipliers, `_ReadyBorderPainter` `_dashes`/`strokeWidth`,
  `_spin` duration (3200ms). analyze clean; all 38 tests pass.
- FOLLOW-UP 5 (user picked, via AskUserQuestion, from a "what else" menu — keep
  the current dashed-border highlight for THIS look; add **token depth shadow** +
  **hop arc on moves**; the pulsing/bobbing/sweeping highlight alternates are
  deferred to future board *themes* — see the `ludo-theming-idea` memory):
  - Depth shadow: every piece now sits on a soft contact shadow — a
    radial-gradient ellipse (`_TokenPiece`, a `DecoratedBox` with a
    black→transparent `RadialGradient`, NOT a blurred `BoxShadow`, so it can't
    raster-cache/strand as a ghost) just under the disc.
  - Hop arc: each forward cell-hop lifts the disc in a small arc while the shadow
    shrinks/fades beneath it, so a move reads as the piece physically hopping. A
    new `_hop` controller (200ms, ≈ the board's per-hop glide) fires from
    `didUpdateWidget` when the token's `steps` (now passed into `_TokenPiece`)
    increases; retreats (steps decreasing on capture) are left unarced since
    they zip back fast. Lift = `sin(π·t)·discSize·0.34`, applied as a
    `Transform.translate` — no blur, ghost-safe.
  - Verified on emulator: shadows give clear depth; movement stays ghost-free
    across finely-sampled frames. The ~200ms arc is hard to freeze in an adb
    screenshot but is deterministic; best judged in live play (easy to make more
    pronounced via the lift factor / `_hop` duration). analyze clean; 38 tests pass.

### Chunk: Ludo star tokens + blank-on-handoff + circular countdown ring + smaller die ✅ done + tested (2026-07-19)
- Two user asks, both about clarity/polish:
  1. "Withdraw the numbers, draw a star inside instead." Done in `_TokenPiece`:
     the centred numeral is now `Icon(Icons.star_rounded, white, discSize*0.62)`.
     Tokens are unnumbered like real Ludo pieces; reads on all four colours.
     `test/ludo_board_test.dart` no longer finds tokens by digit text — it taps
     the movable piece by its stable board key `ValueKey('red-0')` (seat 0 =
     LudoColor.red, token 0).
  2. "Turn hand-off feels sudden/confusing — the die recolours to the next player
     but keeps the previous number and the ring timer restarts; hard to tell
     whose turn." Also: "make the timer reference a progress bar — the container
     stays and its colour reduces over time" (NOT a literal separate bar).
     Fixes (see iteration note below for the final visual):
     - `dice_widget.dart`: a value of 0 now renders a **blank** face (was a
       resting "1"), so a handed-over die shows a clear "roll me" state, not a
       number. `LudoGame._endTurn` sets `lastRoll = 0` on every turn end, so the
       next roller's die starts blank instead of carrying the played number.
     - The auto-roll countdown indicator went through two iterations (below).
- ITERATION on the countdown + turn cue (user feedback across a few rounds):
  - First pass: a linear "colour drain" on the die (pale wash growing down) plus
    a coloured turn/status text line above the dock. User rejected BOTH — wanted
    the timer to reference a **circular** progress bar, not a die-fill, and did
    not want the text line.
  - FINAL (current): `dice_widget.dart` draws a **circular countdown ring**
    around the die via `_CountdownRingPainter` — a faint full-circle *track* (the
    visible round "empty space", `color @ alpha 0.2`) with a coloured arc on top
    that depletes from a full circle to nothing (`progress = 1 - controller`),
    round cap, starting at 12 o'clock. Keyed `ValueKey('dice-timer-ring')`, shown
    only while armed. The die itself is the previous solid accent square (blank
    when 0). Ring box = `dieSize + 18` so the track sits clearly outside the die.
  - "Add some good animation": a gentle **idle breathing pulse** (`_idle`
    controller, repeat-reverse ~1.1s, scale ±5%) plays only while the die is
    armed and waiting — invites a tap and quietly marks the active die. Disabled
    mid-roll (roll wobble owns the transform then).
  - Die made **smaller**: Ludo passes `size: 54` (was 64). (S&L still 64 — bump
    if desired for consistency.)
  - The colour-dot + `game.message` **turn label was removed** from
    `ludo_screen.dart` per user; whose-turn now reads from the die's colour +
    the coloured ring + the blinking house.
- Tests: `test/dice_widget_test.dart` — rest state is 0 pips (blank); the two
  ring tests find the ring by `ValueKey('dice-timer-ring')`. analyze clean; all
  38 tests pass. Verified on emulator: smaller blank die in the player's colour,
  a visible round track with a depleting coloured arc, idle breathing while
  waiting. NOTE: a resumed pre-fix save still shows its saved `lastRoll` until
  the first new turn; fresh turns are blank. DECISION: kept the blank-on-handoff
  (fixes the original "stale previous number" complaint) even though the user
  said "the previous dice we have" — interpreted that as the solid die *visual*,
  not re-introducing the number carry-over. Easy to flip to showing the number
  if they meant otherwise.

### Chunk: Snakes & Ladders — animation/look parity with Ludo ✅ done + tested (2026-07-19)
- User: "the changes we made animation-wise, add the same to Snakes & Ladders
  too" + "S&L tokens should follow the star pattern like the Ludo board."
- Most of the dice polish was already shared (both games use `DiceWidget`): the
  circular countdown ring, idle breathing pulse, blank-at-0 face all applied to
  S&L for free. S&L also already had settle-before-move (`diceSettle` 650ms) and
  a step-by-step walk. So the gaps were the token look + motion.
- Done in `snake_ladder_board_view.dart` (`_Token` is now a `StatefulWidget`):
  - **Contact shadow**: a soft radial-gradient ellipse under each disc (no blur
    → ghost-safe), shrinking/fading during a hop — same as Ludo.
  - **Hop arc**: each single-square WALK step lifts the disc in a ~200ms arc
    (`_hop` controller fired from `didUpdateWidget` on a `position` change).
    Snake/ladder JUMPS don't arc — they slide along the chute; distinguished by
    `hopOnMove = moveDuration <= 210ms` (walk hop is 170ms, shortest chute slide
    260ms).
  - **Star instead of seat number**: the numeral is now
    `Icon(Icons.star_rounded, white, size*0.6)`, matching Ludo. Players stay
    distinct by colour. Removed the now-unused `seatOf`/`label`.
- `snake_ladder_screen.dart`: die `size` 64 → 54 (matches Ludo).
- Tests: `snake_ladder_board_test.dart` no longer finds tokens by seat-number
  text — finds them by `ValueKey(playerId)` and asserts 2 `star_rounded` icons.
  analyze clean; all 41 tests pass. (Note: `interstitial_ads_test` flaked once on
  a shared-state assertion during this work but passes on re-run — unrelated to
  these edits; it's from the separate ads track that added `core/ads_service.dart`
  + an import in `ludo_screen.dart`.)

### Chunk: Ludo shared-cell tokens — stack, don't fan (except safe cells) ✅ done + tested (2026-07-19)
- User: "when a dot is crossing another keep it above it, no need to adjust 2 in
  one; same for killing — it shows above." I.e. tokens sharing a cell should
  simply STACK (the crossing/capturing piece on top) instead of the earlier
  fan-out (shrink + spread both around a small circle to keep both visible).
- Done in `ludo_board.dart` build: removed the `byCell` grouping / fan-out /
  stacked-shrink entirely. Every token now renders at the SAME full size
  (`cell*0.72`) at its own cell centre — overlapping pieces just stack, top one
  covering the rest. Z-order = child paint order, so tokens are now ordered with
  the **current player's pieces last (on top)**: a moving piece crossing over,
  or a capturing piece landing on, another shares the cell and sits above it.
  Stable tiebreak (colour index, then id) keeps the rest flicker-free. This
  reverses the "fan out stacked tokens" bit of the earlier token-rendering
  chunk (that fanned + shrank; superseded). analyze clean; all 38 tests pass
  (`ludo_board_test` taps the movable piece by `ValueKey('red-0')`, unaffected).
- FOLLOW-UP (user): "on a safe cell (star) where pieces can't kill, if multiple
  DIFFERENT colours are there, show them properly so a player can find their
  piece." So plain stacking got one exception: when a cell is a **safe shared
  cell** (`token.sharedIndex ∈ safeCells`) AND holds **>1 distinct colour**, its
  tokens **fan out** (shrink to `cell*0.46`, spread around a `cell*0.26` circle,
  stable slot order by colour+id so they don't jump on turn changes). Everywhere
  else — non-safe cells (transient / one colour, since a capture clears an
  opponent) and same-colour stacks — still plain-stacks with the current player
  on top. This is exactly the safe-cell case where different colours legitimately
  coexist. Tests added to `ludo_board_test.dart`: different colours on a safe
  cell get different positions (fanned); same colour shares one position
  (stacked). analyze clean; all 40 tests pass. (Same-colour on a safe cell still
  shows as one — a "×2" block indicator remains a possible separate feature.)

### Chunk: Ludo move pacing — settle the die first, slower steps ✅ done + tested (2026-07-18)
- Goal (user-requested): "one thing at a time" — the die should finish rolling
  and *stop* before the token starts moving (they overlapped), and the
  cell-by-cell hop was too fast to follow.
- CAUSE: `DiceWidget._handleRoll` calls `onRoll` (→ `LudoGame.rollDice`) at the
  same instant it starts its ~600ms spin, and `rollDice` began moving the token
  immediately — so the token moved *while the die was still spinning*. And
  `stepDelay` (180ms) was barely above the board's 150ms per-hop glide, so hops
  ran back-to-back into one fast slide.
- DONE — `lib/games/ludo/ludo_game.dart`:
  - New `rollRevealDelay` (750ms, mutable): `rollDice` now sets `lastRoll`, flips
    `isAnimating` (blocks a re-roll / mid-roll save), `await`s the delay so the
    die visibly settles, and only THEN computes `movableTokens` / moves. Mirrors
    Snakes & Ladders' existing `diceSettle` beat.
  - `stepDelay` 180ms → 300ms, comfortably above the 150ms glide so each hop
    lands and rests before the next — reads as discrete steps, not a slide.
- TESTED: new `test/ludo_move_animation_test.dart` drives a forced roll under
  the widget-tester fake clock and asserts (a) the token stays put until
  `rollRevealDelay` elapses, then (b) advances exactly one cell per `stepDelay`
  (5 → holds → 6 → 7 → 8). Deterministic, not a screenshot. All 38 tests pass,
  analyze clean. Rebuilt + ran on the emulator; the die-then-move sequencing and
  slower cadence are live. Final feel is easy to retune via the two Durations.

### Chunk: Ludo — getting a token home grants an extra roll ✅ done (2026-07-19)
- Change (user-requested): bringing a token all the way home (into the centre)
  now earns another roll, like a 6 or a capture. Before, a move that finished a
  token just passed the turn (unless it was also a 6/capture).
- DONE — `lib/games/ludo/ludo_game.dart` `_moveToken`: after the move resolves
  (and the all-tokens-home **win** short-circuit above), a `reachedHome =
  token.isHome` flag joins the extra-turn condition —
  `_endTurn(forceAdvance: lastRoll != 6 && !captured && !reachedHome)` — with a
  "got a token home — roll again" message. Class doc + the "Enter home exactly"
  card in `how_to_play_screen.dart` updated. Synergises with the bot strategy
  (tier 3 already finishes tokens, so a bot naturally banks these extra rolls).
- Tests: `test/ludo_extra_turn_test.dart` — reaching home (not a win) keeps the
  turn; a plain move still passes it.

### Chunk: Ludo — a 6 always rolls again (three-6s forfeit removed) ✅ done (2026-07-18)
- Change (user-driven): the classic "three 6s in a row forfeits your turn" rule
  is gone. A 6 now ALWAYS grants another roll, however many come up in a row.
- DONE — `lib/games/ludo/ludo_game.dart`: removed the `_consecutiveSixes` field
  and every use — the forfeit branch in `rollDice`, the resets in `_endTurn` /
  `reset()`, and the `consecutiveSixes` key in `toJson`/`fromJson` (old saves
  that still carry the key just load and ignore it). The class doc comment and
  the "A 6 rolls again" card in `how_to_play_screen.dart` were reworded to match.
  With no forfeit path, `_lingerThenAdvance` is now reached only by a genuine
  no-valid-move roll.

### Chunk: Ludo — auto-pick a token on inactivity ✅ done (2026-07-18)
- Goal: close the long-standing auto-roll CAVEAT. Auto-roll only ever rolled the
  *dice*; a Ludo roll that left >1 movable token still stalled forever waiting
  for a tap. Now an idle "choose a token" prompt auto-resolves too.
- DONE — `lib/games/ludo/ludo_game.dart`:
  - `autoMoveAfter` (5s, mutable; matches `DiceWidget.autoRollAfter` so both
    idle-timeouts feel the same). When a roll leaves a multi-token choice,
    `_scheduleAutoMove` arms a `Timer`; if it fires untouched, one token is
    picked and moved. A tap (`selectToken`), the turn ending (`_endTurn`),
    `reset()`, and `dispose` all cancel it.
  - `_autoPickToken` chooses well rather than "first": prefer a token already on
    the board and NOT on a safe cell (make progress + reduce exposure) → else any
    on-board token → else a fresh token from the yard, only as a last resort.
- Together with the existing dice auto-roll, an idle/absent player can no longer
  stall a Ludo match — this also becomes the anti-stall for an absent REMOTE
  player once online multiplayer lands (see that chunk's Phase D).
- SUPERSEDED 2026-07-19: this three-tier heuristic was replaced by the fuller
  `chooseLudoToken` priority ladder (capture › release › safety-or-home ›
  advance) built for the Bot / AI opponents chunk above, which now backs BOTH
  bot turns and this same idle-human fallback — one strategy, two callers.
- NOT yet verified on device — confirm the 5s auto-pick feels right on the Redmi.


### Chunk: F12 Ludo screen redesign ✅ done + tested (2026-12-06)
Approved spec (moved verbatim from the roadmap):

- [ ] **F12 — Ludo screen redesign (design APPROVED 2026-12-05 via mockups).**
      The user found the Ludo screen dull and the dice tray too big. Picked
      design, rendered in `tool/screenshots/mockup_ludo_redesign_test.dart`
      (see `screenshots/mockups/final/*`, regenerate with `flutter test` on
      that file). The mockup is a stand-in drawing; build the real thing in
      `ludo_screen.dart`, `ludo_board.dart`, `dice_widget.dart`:
      (a) **Layout:** remove the bottom `GameDock` on Ludo. Four corner player
      cards (TL red, TR green, BL blue, BR yellow = their yards), 2 above and
      2 below the board. Card: avatar (initial, or robot icon for a bot), name,
      4 "tokens home" dots. Active card widens (flex 3:2), tints in the
      player colour, shows status ("Your roll" / "Pick a token" / "Rolled a
      6!" / "Thinking…") and holds the die. Keep ONE `DiceWidget` with a
      `GlobalKey` so it reparents between cards (keeps roll/online-signal
      state). Empty seats (2–3 players) keep their space. (b) **Board:**
      vivid colours (mockup: red E53935, green 43A047, yellow FBC02D, blue
      1E88E5), solid home lanes deepening inward, solid start squares, warm
      grid lines DCD3C1, tinted safe squares, white-rimmed tokens. Frame =
      **A clean**: no wood frame, rounded corners (14), soft shadow, hairline
      edge; slightly deeper page background. Names move off the board into
      the cards. (c) **Active yard:** NO white ring/glow. **Colour ring**: a
      thick player-colour ring round the active yard's inner box, pulsing
      gently. (d) **Movable token:** **Lift** (token hovers and bobs over a
      landing ring) replaces the spinning dashed ring (dashed/glow/sweep/
      ping/pointer stay as F2 per-theme alternates). (e) **Dice roll:** **D3
      toss & bounce** (~800 ms: flips up, spins, two small bounces) + on a 6 a
      gold burst and an "Again!" tag. (f) **Timer:** **T2 card-edge** — the
      active card's border runs down clockwise from top-centre (no ring round
      the die), orange under 50%, red under 25%; ADD a pulse in the last
      seconds, because red-on-red is invisible for the red player. Human
      auto-roll goes **5 s → 10 s** (`_humanAutoRollDelay`); bots stay 0.9 s.
      Update tests that find the dock / "Tap to roll". Re-render
      `flutter test tool/screenshots` and compare with the mockups.

Implementation notes:
- Files: `ludo_screen.dart` (layout, timers, status), new
  `ludo_player_card.dart` (`LudoPlayerCard` + the card-edge painter),
  `ludo_board.dart` (vivid painter, clean frame, colour ring, Lift),
  `dice_widget.dart` (opt-in compact/toss/burst), `ludo_models.dart` (vivid
  `LudoColor.color`), `ludo_game.dart` (timings), `game_dock.dart`
  (`PaperBackground(deep: true)`). S&L is untouched: every new `DiceWidget`
  option defaults to the old behaviour.
- `DiceWidget` new options: `rollStyle` (`DiceRollStyle.toss` = 800 ms, the
  real face shows from the landing at 70%), `showTimerRing`, `showHint`,
  `countdown` (a `ValueNotifier<double?>` the die writes: time left while
  armed, null otherwise), `celebrateSix` (burst, key `dice-six-burst`),
  `onSettled` (face the die landed on).
- Card-edge timer: the screen merges the die's roll countdown with its own
  visual pick countdown (`_pickTimer`, same duration as the engine's
  auto-pick) into one notifier the card painter repaints from. Only shown for
  THIS device's human; bots and remote players get a solid border.
- Status line: "Rolled a 6!" (only after the die has landed, tracked with
  `onSettled`) › bot "Thinking…" › "Your roll" (`canRoll`) › "No move" ›
  "Pick a token" › "Rolling…" / "Rolled N". Online, another device's player
  reads "Their roll" / "Picking…".
- Timings: human auto-roll 10 s, `LudoGame.autoMoveAfter` 10 s (kept equal so
  the edge runs at one pace; MatchSync gets it through `humanAutoPick`),
  `rollRevealDelay` 750 → 950 ms to cover the longer toss.
- Layout: card rows match the board width on a phone but never go below 340
  dp (a short screen shrinks the board first); the active card's 3:2 share
  animates. Dots scale down on very narrow cards.
- Lift highlight: the disc hovers ~0.28 disc-heights up, bobbing, over an
  oval landing ring + gradient shadow (no blur, ghost-safe). The token's tap
  area is its whole box. The board `Stack` no longer clips, so a lifted token
  on the top row can rise past the edge.
- Gotcha (tests/screenshots): a single long `pump` renders one frame, so an
  animation started by a tap only begins at that frame. Pump once, then the
  duration. Same for a bot's 0.9 s auto-roll.
- Tests: `test/ludo_redesign_test.dart` (7): compact die ring/hint/notifier,
  toss timing + burst, cards replace the dock, die reparents with the same
  State, 10 s auto-roll, "Rolled a 6!"/"Again!" only after landing, bot
  "Thinking…". Screenshots 14–16 added (rolled six, timer running out, bot
  turn), matching `screenshots/mockups/final/*`.

### Chunk: F13 Home screen redesign ✅ done + tested (2026-12-07)
Approved spec (moved verbatim from the roadmap):

- [ ] **F13 — Home screen redesign (design APPROVED 2026-12-07 after the
      user watched the animated demo).** Demo:
      `screenshots/mockups/home/home_demo_{light,dark}.{mp4,gif}`, from
      `tool/screenshots/mockup_home_anim_test.dart` (time-driven stand-in;
      rebuild: `flutter test` on it, then `sh tool/screenshots/make_home_demo.sh`).
      Build in `lib/screens/home_screen.dart`:
      (a) **Background "scattered pieces":** paper gradient plus ~32 faint
      dice outlines / tokens / stars (4 player colours + brand brown, alpha
      ~0.13 light / 0.16 dark) on a jittered 4×8 grid, floating slowly
      upward and turning, wrapping at the top (the demo's 14–26 px/s is
      faster than the real app should be; aim ~6–10 px/s). One
      `CustomPainter` driven by a single repeating controller.
      (b) **Opening animation, once per app launch:** logo die drops in
      spinning (~1 s, faces flicker, squash + bounce, lands on 5), title then
      subtitle fade/slide up, "Choose a game", then the three cards slide up
      staggered (~150 ms apart, easeOutBack), footer + settings last. Total
      ≈2 s. Skip it when the system "reduce motion" setting is on and when
      coming back from a game (only the first show).
      (c) **One card style for all three buttons:** "Play online" becomes a
      `_GameCard` like Ludo / S&L (blue tinted tile with the globe, title,
      subtitle "Create a room, share the code", blue play button), solid
      surface (today's card is see-through). PREVIEW tag sits on the tile,
      under the globe, so the title stays on one line.

Implementation notes (2026-12-07):
- All in `lib/screens/home_screen.dart`. The timeline follows the demo
  (`tool/screenshots/mockup_home_anim_test.dart`): die 0.1–1.1 s, title 0.75,
  subtitle 0.9, Resume card (if any) 1.0, "Choose a game" 1.05, cards 1.15 /
  1.3 / 1.45 (+0.55 s each, easeOutBack, rise 48 px), settings 1.6, footer
  1.7–2.2 s. One `AnimationController` (`_intro`, 2.2 s); each piece is an
  `_IntroStep` (start/duration in seconds), which returns its child bare once
  done, so the page at rest has no Opacity wrappers.
- Once per launch: static `HomeScreen._introPlayed`, decided in
  `didChangeDependencies` (it needs `MediaQuery.disableAnimationsOf`). With
  reduce motion, or on any later HomeScreen, `_intro` jumps to 1. Coming back
  from a game keeps the same State, so it never replays. Tests reset it with
  `HomeScreen.debugResetIntro()`.
- Background: `_FloatingPieces`, a `Ticker` (not a repeating controller:
  each piece's wrap period differs, so a looping controller would jump)
  feeding elapsed seconds through a `ValueNotifier` used as the painter's
  `repaint`, behind a `RepaintBoundary` so the page above doesn't repaint.
  Covered routes mute it (Overlay TickerMode), so it pauses during a game.
  Reduce motion: ticker stopped, pieces drawn still. 32 pieces, seeded
  `Random(11)`, jittered 4×8 grid in screen fractions; 6–10 px/s, spin
  ±0.2 rad/s (the demo used 14–26 px/s, ±0.25); player colours from
  `AppColors` + brand brown; alpha 0.13 light / 0.16 dark; they fade in over
  0.8 s only when the intro plays.
- Cards: `_OnlineCard` removed; `_GameCard` gained an optional `tag` drawn at
  the bottom of the picture tile (`_PreviewTag`, the pale-yellow pill from the
  demo). The Resume card's tint now sits over a solid `surface`
  (`Color.alphaBlend`), so the floating pieces don't show through it either.
- Gotcha: home never settles now (the background ticks forever), so
  `pumpAndSettle` on a live HomeScreen hangs. `widget_test.dart` pumps fixed
  durations instead; use reduce motion (`disableAnimations: true`) when a
  test needs to settle. The screenshot harness settles home shots 2.5 s.
- Tests: `test/home_screen_test.dart` (4): one card style + PREVIEW on the
  tile, intro plays once then the page is at rest, reduce motion (no intro,
  page settles), background keeps scheduling frames. Screenshots 02/03
  regenerated and match the demo's end frame.

### Chunk: F1 Themes part 1 — theme system + board skins ✅ done + tested (2026-12-09)
- **How it was decided:** the board colours were first moved onto a
  `BoardSkin` whose `classic` values copy the old painters exactly. All 58
  `tool/screenshots` PNGs were pixel-identical before and after, so the
  refactor changed nothing. Then six candidate skins were rendered on the
  real game screens (`tool/screenshots/mockup_board_skins_test.dart` +
  `make_skin_sheets.py`). The user picked: Classic switches to Classic Night in
  dark mode (one catalog item, not a separate skin); all four extras ship
  (Wood, Neon, Candy, Ocean); a skin reaches board + table (option "board +
  table", not "board only" and not "full chrome").
- **Code map:**
  - `lib/theme/board_skin.dart`: `BoardSkin` `ThemeExtension`. Ludo fields
    (`ludoTrack/Line/SafeFill/SafeStar/YardBox/Arrow/Medallion*/Shadow/Edge`),
    S&L fields (`snl*`, incl. `snlSnakes` list), the table (`tableTop/Bottom`,
    null = the app palette), `chrome` (a forced light/dark look for the game
    screens, null = follow the app), and `playerToneTarget/Amount`.
    `tonePlayer()` shifts the player colours on the board's FILLS only
    (yards, lanes, start squares, centre). Tokens and the player cards keep
    the true player colours. `lerp` swaps the whole skin at t=0.5 (no
    blending). Statics: `classic`, `classicNight`, `wood`, `neon`, `candy`,
    `ocean`. `context.boardSkin` falls back to classic when the theme has
    none (bare test `MaterialApp`s).
  - `lib/cosmetics/cosmetic_catalog.dart`: `CosmeticType` (board / token /
    dice / highlight), `CosmeticUnlock` (free / coins / ad), `CosmeticItem {id,
    type, name, unlock, price}`, `BoardThemeItem {skin, darkSkin, skinFor()}`,
    `CosmeticCatalog.boards` / `all` / `board(id)` (unknown → classic) /
    `hasBoard`. All items are free with price 0.
  - `lib/cosmetics/board_theme_preview.dart`: `BoardThemePreview(skin:)`, a
    mini Ludo board on the skin's table, used by the picker. F11's shop can
    reuse it.
  - `AppTheme.build(brightness, {skin})` (the `light` / `dark` getters remain
    for classic). `main.dart` builds `theme` / `darkTheme` from
    `settings.boardTheme.skinFor(...)`.
  - `SkinChrome` (in `app_theme.dart`): when the skin's `chrome` differs from
    the app's brightness, it wraps its child in `AppTheme.build(chrome)`. Both
    game screens' `build` is `SkinChrome(child: Builder(builder:
    _buildScreen))`, so everything inside sees the forced look. Dialogs pushed
    from the screen (Leave the game?) use the app theme, not the skin's.
  - `PaperBackground(table: true)` on both game screens uses the skin's table
    colours.
  - `SettingsController`: `boardThemeKey = 'settings.boardTheme'`,
    `boardThemeId`, `boardTheme`, `setBoardThemeId` (unknown ids ignored); a
    stale saved id loads as classic.
  - Settings: a "Board theme" section (between Appearance and Sound), a
    3-per-row grid of `BoardThemePreview` tiles keyed `board-theme-<id>`.
    Each tile shows the skin for the current mode.
- **Tests:** `test/board_theme_test.dart` (11 tests: catalog integrity +
  fallback, Classic→Night, settings equip/ignore/persist/stale id, app theme
  carries the skin per mode, Settings picker equips, Ludo + Neon forces dark,
  Classic follows the app, S&L + Wood stays light in dark mode).
  `settings_test` and `ad_consent_test` now scroll, because the new section
  pushes Sound/Privacy below the 800x600 test viewport (the privacy "hidden"
  test scrolls to the bottom so it can't pass just because the row is off
  screen).
- **Gotcha:** adding a section to Settings moves later rows off the default
  test viewport, and `ListView` doesn't build them. Use `scrollUntilVisible`.
- **Not done / open:** no device check yet. On Neon, the app bar, banner slot
  and S&L dock keep the app's brown dark palette over the navy table (the user
  accepted it; the fix would be a per-skin `AppPalette`). Token styles,
  highlights and dice are F2/F10.

### Chunk: F2 Themes part 2 — token styles + highlight animations ✅ done + tested (2026-12-11)
- **How it was decided:** six "ready to move" highlights (from the F12
  mockups) were built first, with Settings pickers for a token style and a
  highlight. Eight token-style candidates (A Classic, B Flat, C Pawn, D Gem,
  E Chip, F Ring, G Face, H Neon) were rendered on the real screens
  (`tool/screenshots/mockup_tokens_test.dart`). The user picked A, D, H, and
  then DECIDED: a theme is one bundle (board design + token design + token
  animation) and the player selects only the theme, never the parts. So the
  separate pickers and prefs were removed before shipping.
- **Bundles:** Classic = Classic tokens + Lift; Wood = Classic + Dashed ring;
  Neon = Neon tokens + Glow; Candy = Gem + Pointer; Ocean = Classic + Ping.
  User-confirmed: the token picks, Wood + Dashed, Ocean + Ping, Neon tokens +
  Glow. Candy's pairing is Claude's call. Sweep is built but unused.
- **Code map:**
  - `lib/cosmetics/token_skin.dart`: `TokenBoard { ludo, snakes }`; abstract
    `TokenStyle.buildDisc(color, size, board)` with `TokenStyle.classic` (the
    F12 glossy disc; the Ludo and S&L variants are kept exactly);
    `TokenHighlight` enum (lift, dashed, glow, sweep, ping, pointer; each
    with its loop `period` and `reverse`); `TokenSkin` `ThemeExtension`
    (style + highlight), read with `context.tokenSkin` (standard = classic +
    lift when absent).
  - `lib/cosmetics/token_styles.dart`: `PaintedTokenStyle` (a painter-backed
    style), `GemTokenStyle`, `NeonTokenStyle`.
  - `lib/cosmetics/token_piece.dart`: `TokenPiece`, the animated Ludo token
    (hop arc, contact shadow, the highlight; it replaced `_TokenPiece` in
    `ludo_board.dart`). Lift keeps the F12 widget tree exactly; the other
    highlights are `_HighlightPainter` (behind or in front of the disc).
    `TokenPiece.inkFor(color, track)`: highlight strokes are a deep shade on
    light tracks, a light one on dark tracks (Neon, Classic Night). Optional
    `style` / `highlight` / `skin` overrides are for previews.
  - `lib/cosmetics/token_previews.dart`: `TokenStylePreview`,
    `HighlightPreview` (live), on a 3x3 patch of a skin's track.
  - Catalog: `BoardThemeItem` gained `tokenStyle`, `highlight` and a
    `tokenSkin` getter. `CosmeticType` is now `board | dice`.
  - `SettingsController.tokenSkin` = the equipped theme's; no new prefs.
    `main.dart` passes it to `AppTheme.build(..., tokens:)`; `SkinChrome`
    keeps it when it forces a light/dark look.
  - Snakes & Ladders draws its disc with the equipped style too (no
    highlight there: S&L has no token choice).
  - Settings: the section is now "Game theme"; under the grid a "<Theme>
    pieces" strip shows the tokens and the looping animation
    (`theme-pieces-tokens` / `theme-pieces-highlight` keys).
- **Verification:** all 58 `tool/screenshots` renders compared as RGB with
  the pre-F2 commit: every game screen pixel-identical, only Settings
  changed. `mockup_board_skins_test.dart` now renders each theme's tokens too.
- **Tests:** `test/token_style_test.dart` (bundles, settings → token skin, no
  extra prefs saved, app theme in both modes, SkinChrome keeps the pieces,
  Gem/Neon on both boards, Settings strip swaps with the theme, ink on light
  vs dark tracks, every highlight on the board + tap still works, highlight
  off when nothing is movable, swapping the highlight mid-turn).
  `settings_test` now drags to the very top before tapping "Dark" (the
  longer page left it under the transparent app bar).
- **Gotchas:** Pillow's `getbbox()` on an RGBA difference image only reads
  alpha, so it calls any two opaque images identical; compare as RGB.
  `scrollUntilVisible` stops once a widget is BUILT (cache extent), not
  on screen; follow it with `ensureVisible` before a tap.
- **Not done / open:** no device check. Candy's Gem + Pointer unconfirmed.
  F10 must ask whether dice join the theme bundle.

### Chunk: F10 Themes part 3 — dice skins ✅ done + tested (2026-12-11)
- **User decisions:** dice join the theme bundle (theme = board + tokens +
  "ready to move" highlight + dice); no dice pref, picker or catalog type.
  The die still shows whose turn it is by taking the active player's colour.
  Picks from `tool/screenshots/mockup_dice_skins_test.dart` (three
  candidates per theme, A/B/C): Classic = C Bevel (also in Classic Night),
  Wood = B Stained, Neon = C Tubes, Candy = C Striped, Ocean = B Pearl.
  The old glossy die (Classic A) is gone from lib/; it is still drawn in
  that mockup.
- **Code:** `lib/cosmetics/dice_styles.dart` holds `DiceStyle` (abstract
  `paint(canvas, size, color, face)`, face 0 = blank) with the five
  styles as constants, `DicePainter`, `DiceSkin` (`ThemeExtension`, read
  with `context.diceSkin`; standard = Bevel), and `DiceStylePreview` (a red
  6 and a blue 3 on the skin's table gradient). `BoardThemeItem.diceStyle`
  (default Bevel) plus a `diceSkin` getter; `SettingsController.diceSkin`;
  `AppTheme.build(dice:)`, `SkinChrome` and `main.dart` carry it like
  `TokenSkin`. `CosmeticType` is now just `board`.
- **DiceWidget:** the die body is one `CustomPaint` (key `dice-face`) with a
  `DicePainter` in place of the old `Container` + `_DiceFace` pip widgets.
  Colour = `context.boardSkin.tonePlayer(accent)` (Wood browns it, Candy
  pastels it, like the board fills); a null accent paints white. Roll
  animation, countdown ring (still raw accent colour), 6 burst and the R1
  online shake are untouched. Pips keep the pre-F10 layout (15% padding,
  3x3 grid, pip 60% of a cell).
- **Drawing notes:** each style paints its own drop shadow (`MaskFilter`
  blur on the canvas; the die moves by `Transform`, not
  `AnimatedPositioned`, so the token ghosting issue doesn't apply). Neon
  Tubes' glow is widening translucent strokes, no blur. Stained's grain
  uses a fixed seed so it doesn't shimmer between frames. Bevel's pips sit
  4% higher to centre on the top face over the darker base.
- **Settings:** the "<Theme> pieces" strip has a third tile, "Dice"
  (key `theme-pieces-dice`).
- **Tests:** new `test/dice_skin_test.dart` (catalog picks, no dice type,
  settings follow the theme, every style paints faces 0-6 at 20-120 px, app
  theme carries the dice in both modes, the die paints the theme's style
  in the toned colour, bare-app fallback, Settings strip swaps). The
  dice-widget tests read the shown face from the painter instead of
  counting `FractionallySizedBox` pips. 219 pass, analyze clean.
- **Review renders:** `mockup_board_skins_test.dart` now passes each
  theme's `diceSkin`, so its real-screen sheets show the real die.
- **Not done / open:** no device check yet.

### Chunk: F15 Theme loose ends ✅ done + tested (2026-12-11)
Roadmap entry as planned:
- [~] **F15 — Theme loose ends** (user, 2026-12-11: do this first, then
      F14, then one phone pass over F1/F2/F10/F12/F13). Mockups first for
      anything visual (see the UI screenshots section), user picks, then
      `lib/`. (1) **Candy's pieces:** Gem tokens + Pointer highlight were
      Claude's call; show Candy on the real Ludo screen with the other
      highlight options (`mockup_tokens_test.dart` draws them) and let the
      user confirm or swap. (2) **Neon chrome:** on Neon the app bar, ad
      slot and S&L dice tray (`GameDock`) keep the app's brown dark
      palette over a navy table (accepted in F1, now to fix): give
      `BoardSkin` optional chrome colours (or an `AppPalette` override)
      so `SkinChrome` recolours them; check Classic Night is unchanged.
      (3) **Sweep highlight:** built in `TokenPiece` but no theme uses it.
      Ask: give it to a theme, keep it for a future theme, or delete it.
      MOCKUPS DONE 2026-12-11, awaiting the user's picks (lib/ untouched):
      `flutter test tool/screenshots/mockup_f15_test.dart` then
      `sh tool/screenshots/make_f15_demos.sh` → `screenshots/mockups/f15/`:
      `demo_candy.mp4/.gif` (six real Candy Ludo screens, one per highlight,
      Sweep included, so a Sweep pick for Candy also settles (3)),
      `demo_candy_zoom.*` (red's corner 2x), and
      `neon_chrome_{ludo,snakes}.png` (Neon now / A Navy / B Cyan edge /
      C Violet / Classic Night reference). The candidate palettes are
      `_neonNavy` / `_neonCyan` / `_neonViolet` in the mockup file; the
      planned lib/ change is an optional `AppPalette? palette` on `BoardSkin`
      that `AppTheme.build` uses in place of the stock light/dark palette,
      with `SkinChrome` rebuilding the theme when a skin has one (Classic has
      none, so Classic Night stays as it is).
- **User decisions (2026-12-11):** (1) Candy keeps Gem tokens; its
  highlight changes from Pointer to **Dashed ring** (Wood uses it too).
  (2) Neon chrome = **C · Violet** (over A Navy, B Cyan edge, or keeping the
  brown palette). (3) **Sweep** stays in `TokenPiece` / `TokenHighlight`
  for a future theme (e.g. one sold in the F11 shop); no theme uses it.
- **Implementation:** `AppPalette.neon` (`lib/theme/app_theme.dart`: paper
  `#16142E`, paperDeep `#0B0A1C`, ink `#EDE8FF`, inkSoft `#A79BD0`, surface
  `#1F1A3E`, surfaceLine `#473A7E`). `BoardSkin` gained an optional
  `palette` (`BoardSkin.neon.palette = AppPalette.neon`; `board_skin.dart`
  imports `AppPalette` from `app_theme.dart`, a circular import Dart
  allows). `AppTheme.build` takes an optional `palette` in place of the
  stock light/dark one. `SkinChrome` now rebuilds the theme when the skin's
  chrome brightness differs OR the skin has a palette the current theme
  doesn't carry. It applies only on the game screens: `main.dart` still
  builds the app theme with the stock palette, so home and Settings are
  untouched on Neon. Candy: `highlight: TokenHighlight.dashed` in
  `cosmetic_catalog.dart`.
- **Tests:** `board_theme_test.dart` checks that Neon's S&L screen is dark
  with `AppPalette.neon` in both app modes, and that Classic Night keeps
  `AppPalette.dark`. `token_style_test.dart` checks Candy = Dashed and that
  no theme uses Sweep. 225 pass, analyze clean.
- **Review renders:** `mockup_f15_test.dart` + `make_f15_demos.sh`. Because
  `SkinChrome` now applies Neon's own palette, the sheet's A/B columns
  render violet too (kept only as a record).
- **Not done / open:** no device check yet (part of the phone pass after
  F14).


### Chunk: F14 Ludo motion polish ✅ done + tested (2026-12-11)
- **Ask + brief (verbatim from the roadmap):**
- [~] **F14 — Ludo motion polish** (asked 2026-12-11 after the two-phone
      play-through: "every animation needs to be smooth and sleek"). Animated,
      so make a playable demo first (MP4/GIF, see the UI screenshots section)
      and let the user pick before touching `lib/`. What's there now:
      (1) **Die handoff on a turn change:** `ludo_screen.dart` builds one
      `DiceWidget` with a `GlobalKey` and hands it to the active
      `LudoPlayerCard`, so it TELEPORTS to the next card while the cards
      re-tint (220 ms) and the row split re-flexes (260 ms). Options: the die
      glides/arcs between cards (overlay), or shrinks out + pops in.
      (2) **Token moves** (`ludo_board.dart` `AnimatedPositioned` 150 ms
      easeOut per hop + `LudoGame.stepDelay` 300 ms rest) read as
      stop-start. Options: a continuous glide along the path with a small hop
      arc per cell. (3) **Leaving the yard** is one 150 ms straight jump from
      the yard slot to the start cell, and (4) **reaching home** is one hop
      into the centre: both want a proper entrance/finish (arc, squash, a
      small burst). (5) **Capture retreat** retargets every 35 ms
      (`captureStepDelay`) under a 150 ms glide. Keep the engine's timing in
      step with the board (online devices replay the same delays), and
      check `fastForward` catch-up still skips the animation.
      DEMO BUILT 2026-12-11 (no `lib/` change yet): `mockup_f14_test.dart` +
      `make_f14_demos.sh` (see UI screenshots). Five sheets, each "Now"
      (today's exact timings) beside options: **dice** A Glide 420 ms ·
      B Toss (arc over the board, spin, 550 ms) · C Pop (shrink out, pop
      in); **moves** A Glide (one eased run, 140 ms/cell) · B Hops (a hop
      per cell, no rests, 180 ms) · C Skip (low hops, 130 ms); **enter**
      A Leap (high arc, squash, colour ripple) · B Pop (+ sparks); **home**
      A Leap + gold burst · B Swirl (circles the centre, ring pulse);
      **capture** A Rewind (one smooth run back along the path, 0.75 s) ·
      B Knock-out (spinning arc straight to the yard, 0.6 s). In enter/home/
      capture the option columns move the mover with "Hops". NEXT: the
      user's pick per sheet, then implement. Implementation notes: the
      engine's `stepDelay` becomes the per-cell time with no rest; the board
      needs its own per-token motion (not `AnimatedPositioned` retargets) so a
      move/retreat runs as one path animation; drop the 300 ms wait between
      the last hop and a capture; the die handoff needs an overlay above the
      cards (the `GlobalKey` die stays, drawn in a flight layer meanwhile).
- **Demo:** `tool/screenshots/mockup_f14_test.dart` + `make_f14_demos.sh`.
  Five 50 fps sheets on the real board/cards/die painter/token style, each a
  "Now" column copying the pre-F14 timings (`_nowMove`: 150 ms easeOut glide
  + 200 ms sin arc of 0.34 disc every 300 ms; `_implicit` emulates
  `AnimatedPositioned` retargets for the old 35 ms capture retreat) beside
  2–3 options. Frames are a time-driven overlay over a `LudoBoard` whose
  moving tokens are removed from `game.tokens` (the overlay draws them).
  The die sheet reads the card die-slot positions per frame via GlobalKeys
  (pump → read → pump(Duration.zero) → snap). Since F14 it also renders
  `real`: the actual `LudoScreen` driven by `rollDice(forceRoll:)` /
  `selectToken`.
- **User picks (2026-12-11): 1C 2C 3A 4A 5B**: die **Pop**, moves **Skip**,
  yard **Leap**, home **Leap + burst**, capture **Knock-out**. Rejected:
  die Glide/Toss, moves Glide/Hops, yard Pop, home Swirl, capture Rewind.
- **Engine (`ludo_game.dart`):** `stepDelay` 300 → **130 ms**, no rest (the
  board's hop lasts exactly that). New `enterDelay` **450 ms** (the yard
  leap; the engine now notifies and waits after `steps = 1`). The cell into
  the centre waits `homeLeapDelay` **360 ms** instead of `stepDelay`.
  `captureStepDelay` (35 ms a cell) and `_sendTokenToYard` are gone: captured
  tokens go to `steps = 0` at once and the engine waits `captureDelay`
  **720 ms** (120 ms jolt + 600 ms flight). The capture now lands right as
  the capturer's last hop ends (that hop's `stepDelay` IS its animation).
  `LudoMatchEngine.fastForward` zeroes and restores all six delays.
- **Board (`ludo_board.dart`):** `AnimatedPositioned` replaced by a keyed
  `_TokenMover` per token (positions in CELLS, so a board resize never reads
  as a move). On a change of `steps` while `game.isAnimating` it classifies
  the motion: +1 from 0 = **enter**, +1 into 57 = **home**, other +1 =
  **hop**, >0 → 0 = **knock**; anything else (reset, restore, safe-cell fan)
  = a 150 ms easeOut **glide**. Each runs over the engine's matching delay
  (`_MoveTiming.of(game)`), so zero delays (fast-forward) and "reduce
  motion" (`_MoveTiming.instant`) snap with no effects. A new motion starts
  from wherever the token is drawn; a hop cut short carries its height
  (`_carryLift`) so the disc never dips between cells. Landing: a 220 ms
  squash (hop 0.28, leap/knock 0.45, home 0.4) and effects painted by
  `_MoveFxPainter` (no blur): enter = colour ripple; home = gold glow + ring
  + 10 star sparks (600 ms); knock = grey puff at the hit cell + a ring at
  the yard slot. Pose values: hop lift 0.18 disc; enter lift 1.5, scale
  +0.25; home lift 0.9, scale +0.2; knock jolt shake 0.25 + squash 0.7,
  flight lift 2.4, scale +0.3, one full turn (easeOut).
- **TokenPiece:** lost its own `steps`-triggered 200 ms hop. It now takes a
  `TokenPose pose` (lift, scale, squash, turn, shake) from the board and
  draws the disc in it; the contact shadow shrinks with lift (full at half
  a disc). Lift highlight hovers on top of the pose's lift.
- **Die (`ludo_screen.dart`):** `_handoff` controller (430 ms) starts in the
  game listener when `currentColor` changes (not during catch-up or with
  "reduce motion", cached in `didChangeDependencies`). Over the first 30 %
  the old card shows a blank `DicePainter` copy in its old colour shrinking
  (easeIn); then the real (GlobalKey) die, wrapped in
  `Transform.scale(key: 'ludo-die-pop')`, pops in with easeOutBack. The card
  rows are rebuilt through an `AnimatedBuilder` on `_handoff`. The card
  re-tint (220 ms) and row split (260 ms) run alongside unchanged.
- **Tests:** new `test/ludo_motion_test.dart` (10): default delays, leaving
  the yard waits for the leap, the home cell waits for the home leap, a
  capture knocks the token home at once then waits, fast-forward zeroes and
  restores, board leap arc, knock-out jolt then spinning flight, zero
  delays snap, reduce motion snaps, die pops out/in. Updated:
  `match_sync_test` (new delay names, 130 ms), `leave_dialog_hold_test`
  (zeroes `enterDelay`). 235 pass, analyze clean.
- **Gotchas:** in a widget test, the frame that starts an animation is its
  t = 0, so `pump(); pump(d)` and not one `pump(d)`. `Transform.scale`
  leaves z at 1, so `getMaxScaleOnAxis()` is always ≥ 1: read `entry(0, 0)`.
  `find.ancestor(...).first` is the OUTERMOST match (tree order), not the
  nearest. Don't run `dart format lib`: it reformats untouched files and
  the hand-aligned board coordinate tables.
- **Not done / open:** a knocked-out token in flight is drawn in the board's
  z-order (under the current player's tokens), so it can pass under one;
  fine so far. No device check yet (the phone pass in the roadmap).
- **Phone follow-up (2026-12-11, Redmi, profile build):** moves judged good.
  The user asked to drop the card's "Rolling…" / "Rolled N" status (it
  flipped Your roll → Rolling… → Rolled N within a second). `_status` in
  `ludo_screen.dart` now returns only steady prompts and null (home dots)
  while the die rolls and the token moves. `ludo_redesign_test` updated.

### Chunk: F16 Ludo — see every token + play on for places ✅ done + tested (2026-12-12)

Roadmap entry as it stood when the work started (verbatim):

- [ ] **F16 — Ludo: see every token + play on for places** (asked
      2026-12-11 on the Redmi after F14; user decisions from a question
      dialog). Board changes first as MOCKUPS (PNG, see UI screenshots) for
      the user to approve, then code.
      1. **Shared cells → FAN OUT.** Today tokens on one cell stack (only the
         top one shows) unless it is a safe star with 2+ colours
         (`ludo_board.dart` `byCell` / `fanOffset` / `fannedSize`, discs
         0.46 cell). Decision: fan EVERY cell holding 2+ tokens, same colour
         too (2 side by side, 3 a triangle, 4 a 2x2), each still tappable when
         movable (its highlight box must not swallow a neighbour's tap). The
         F14 `_TokenMover` already glides between fan slots (`_Move.glide`).
      2. **Home → each colour's finished tokens in ITS OWN TRIANGLE** of the
         centre (red left, green top, yellow right, blue bottom), up to 4
         small discs in a row along the triangle, clear of the medallion. Today
         every finished token sits on (7.5, 7.5), so only the last shows.
         `_centerFor` needs the token's place in its colour's finish order
         (or its id) for the slot. The F14 home leap should land on that slot
         and the gold burst stay at the centre or move with it (mockup).
      3. **Placements → PLAY ON.** Today the match ends when the first player
         has 4 home (`LudoGame._moveToken` sets `winnerId`) and the rest are
         sorted by `tokensHome` only, with no real tiebreak (`ludo_screen.dart`
         ~390, and `List.sort` isn't stable). Decision: a player who finishes
         gets the next place (1st, 2nd, …) and drops out of the turn order;
         the rest keep playing until ONE is left, who is last. With 2 players
         it still ends at the first finish. Engine: a `finishOrder` list
         (in `toJson`/`fromJson`; old saves → empty), skip finished seats in
         `_endTurn`, the finisher's own extra roll is dropped (turn passes),
         `winnerId` (= 1st) set only when the match is over so `isFinished`,
         persistence and online `MatchSync` keep working unchanged. Card: a
         finished player's card shows its place ("1st") instead of a status.
         Results: rank by `finishOrder`, then the unfinished by tokens home,
         then total steps; detail "Finished" vs "N / 4 home". Decide in the
         chat: a celebration/sound at each finish (GameEvent) or only at the
         end. Make "seat is out of the turn order" one shared concept, since
         the open online-forfeit item (F15 online) also needs it. Not asked
         for S&L; ask before changing it.
      Tests: fan positions (same-colour stack, 3 and 4 tokens), home slots
      per colour, placements over a 3–4 player game incl. save/restore and an
      online two-device replay (`match_sync_test`).
      MOCKUPS rendered 2026-12-11 (`tool/screenshots/mockup_f16_test.dart`,
      demo via `make_f16_demos.sh`, output `screenshots/mockups/f16/`; real
      LudoBoard drawn token-less with TokenPiece discs laid over it, lib/
      untouched): fan A Small (0.46 discs, ±0.23) / B Big (0.58, overlap) /
      C Coin stack; home A Row on the edge / B Arc round the star / C 2x2
      block; burst at the medallion vs on the slot (animated); finished card
      A Place pill / B Medal / C Faded + tag, plus the results screen.
      PICKS (user, 2026-12-11): fan **A Small fan** (2 side by side, 3
      triangle, 4 square, discs 0.46 cell, offsets ±0.23; on EVERY shared
      cell and checked on EVERY token style/theme: `themes.png`); home **B Arc
      round the star** (radius 1.05 cell, angles ±10.5°/±31.5°, discs 0.32,
      slot = place in the colour's finish order, fixed slots); burst **on
      the slot**. Finished player: a numbered award (1 gold, 2 silver, 3
      bronze) POPS into their empty yard with a celebration (gold ring,
      sparks, confetti; a sound) and STAYS there (the yard's slot circles are
      not drawn for a finished colour); the card takes the **B Medal** look
      (medal with the number in place of the avatar, "1st place", light
      medal tint). Round 2 renders: `themes.png`, `demo_finish.gif` (award
      looks A Medal with ribbon / B Trophy cup with number). Award: **A
      Medal** (ribbon in the player's colour). Design APPROVED → code.

**What was built (2026-12-12):**
- **Engine** (`ludo_game.dart`): `finishOrder` (player ids, 1st first) and
  `homeOrder` (per player, token ids in the order they got home; the id is
  added as the token takes its last step, so the leap lands on its slot).
  Both in `toJson`/`fromJson`; an old save without them → empty, and an old
  FINISHED save gets `[winnerId]`. `isOut(id)` (finished) is the one rule
  `_endTurn` uses to skip seats. `placeOf`, `homeSlot` (unordered home
  tokens fall back to id order), `ranking` (finish order, then tokens home,
  total steps, seat; explicit seat key since `List.sort` isn't stable).
  A finish: add to `finishOrder`; if ≤ 1 player is left, `winnerId` =
  `finishOrder.first` + `GameEvent.win`; else `GameEvent.placed`, the turn
  passes (extra roll dropped) and the message reads "A finished 1st — B's
  turn". `reset` clears both lists.
- **Events:** `GameEvent.placed` plays `audio/win.wav` and the win haptic.
- **Board** (`ludo_board.dart`): `_fan(n)` for every non-home cell with 2+
  tokens (stable colour/id slot order). Home: `_homeArc` (red's offsets,
  radius 1.05, ±10.5°/±31.5°) turned per colour by `_turn`, discs 0.32.
  `_TokenMover` lerps the disc size along a move (`_fromDisc`, `_discAt`),
  so a token shrinks as it leaps home or fans out. Fanned tokens pass
  `tapRadius` (0.55 × disc) to `TokenPiece`, which wraps its detector in
  `_CircleHit` (hits only inside that circle). Finished colours:
  `_BoardPainter.finished` skips their yard slots; `_YardMedal` shows
  `PlaceMedal` with a ribbon, 3 cells, in the yard box. A NEW finish (the
  board compares `finishOrder.length` with `_finishedSeen`, which starts at
  the restored count) runs `_award` (1.9 s): 0.24 of it waits for the home
  burst, then an easeOutBack pop, and `_CelebratePainter` (gold glow +
  ring, 14 star sparks, 30 seeded confetti pieces) over the tokens. No pop
  with reduce motion or zero `homeLeapDelay` (fast-forward catch-up).
- **Medal** (`ludo_medal.dart`): `PlaceMedal` (metal by place, number,
  optional ribbon) + `ordinal`. Card (`ludo_player_card.dart`): `place` →
  medal instead of the avatar, "1st place", medal-tinted fill and border.
  Screen: passes `placeOf`, results use `ranking`, detail "Finished" vs
  "N / 4 home".
- **Tests:** new `ludo_placements_test.dart` (7: 3-player play-on + events,
  2 players end at once, home order, ranking ties, save/restore, old save,
  reset), `ludo_card_place_test.dart` (2), `ludo_board_test.dart` (old
  "same colour stacks" replaced: side-by-side pair, triangle + square, each
  fanned token takes its own tap, home arc per colour and order, yard medal,
  medal pop timing + no pop on restore), `match_sync_test.dart` (3 seats
  online: play-on identical on both devices, finisher skipped). 250 pass.
- **Mockups / checks:** `mockup_f16_test.dart` + `make_f16_demos.sh` (fan,
  home, burst, placements, themes, finish demo) and "real classic/neon"
  renders of the shipped screens from lib/.
- **Gotchas:** awaiting `StreamSubscription.cancel()` inside `testWidgets`
  hung the test (fake clock): use `unawaited`. Starting an
  `AnimationController` during the board's build is fine here because only
  the board's own descendants listen to it.
- **Not done / open:** when the LAST place is decided the results screen
  replaces the board at once (as a win always did), so that finisher's
  medal pop isn't seen; the results view is the celebration. No device
  check yet (in the roadmap's phone pass).
- **Medal redesign (2026-12-12):** the user sent a reference sheet of ornate
  gold medals. Six original designs in that style were rendered
  (`mockup_f16_test.dart` "medal designs": `medals_closeup.png`,
  `medals_board.png`): A Laurel, B Star, C Octagon, D Rosette, E Seal,
  F Wreath. Picked **D · Rosette**. `PlaceMedal` is now painted
  (`_RosettePainter`): 40-point saw-tooth edge, metallic sheen gradient
  (5 shades per metal), recessed centre, laurel, engraved number; with
  `ribbon` two notched tails (yard, 3.2 cells), without it the bare medal
  (card, 38 px). The number is painted, so tests read `PlaceMedal.place`
  (a `Semantics` label carries "1st place").

### Chunk: F17 Ludo screen — backgrounds + slim header + in-game settings ✅ done + tested (2026-12-12)
- **The roadmap entry as planned (verbatim, decisions from the mockups):**

- [ ] **F17 — Ludo screen: backgrounds + slim header + in-game settings.**
      Mockups DONE 2026-12-12, user approved; NEXT chat implements. Problem:
      on a tall phone the board is width-bound, so the screen has an empty
      band above and below it; the user's diagnosis: "there is no
      background, that's why it feels empty". Mockups:
      `tool/screenshots/mockup_layout_test.dart` (round 1, layout) and
      `tool/screenshots/mockup_background_test.dart` (rounds 2–3,
      backdrops + settings); renders under `screenshots/mockups/layout/`
      and `screenshots/mockups/background3/` (git-ignored; rerun the tests
      to see them). Decisions (user, 2026-12-12):
      - **Backdrop behind the whole Ludo screen, user-selectable: ship ALL
        of the round-3 designs** and let the player pick (a new "Background"
        picker, next to the board theme in Settings → Customize; add it as
        a catalog item with an `id` so F11 can lock some later). The set
        (`_Bg` in `mockup_background_test.dart`, painters `_BgPainter`):
        wood table (light oak), walnut, maple planks, green felt, doodles,
        doodles dense, doodles colour (player tints), doodles on wood,
        doodles big + sparse, constellation, chalk doodles. Each has a light
        and a dark rendering (dark = Classic Night tones; walnut/felt/maple
        need DARK chrome in light mode too, the way `BoardSkin.chrome`
        already does for Wood/Neon, or the header ink is unreadable). Keep
        a plain "None" (today's paper). Default: TBD by user; suggest
        doodles. Also decided: the user's earlier theming idea applies —
        a theme may later bundle a backdrop; for now it's a separate pick.
      - **Header:** drop the Material app bar for a 44-px row: back ·
        "Ludo" · Help (opens How to play) · ONE Settings gear.
      - **Settings gear → popover "B"** (not a sheet): a small card hanging
        under the gear with three round icon toggles in a row — Sound,
        Music, Vibration — tap to mute (crossed-out icon, greyed label),
        tap outside to close. Music is NEW: add `musicEnabled` to
        `SettingsController` (+ the main Settings screen row); a real
        background track is a separate later item (F3 territory) — the
        toggle can exist first.
      - **Layout:** stack pinned to the top under the ad (no more vertical
        centring); player cards grow with the room, `68 → up to ~96`:
        past ~84 they show the "rich" row — four token slots (filled =
        home, ring = out, faint = in yard) + a captures tag. Captures
        aren't counted today: add `captures` per player to `LudoGame`
        (serialise it; online: it's derived from applied moves, so no
        protocol change). NO last-move tray (user: "not necessary").
      - S&L screen: same header + backdrop + gear for consistency (cheap,
        shares the widgets); not mocked, so keep its layout otherwise.
      Touches: `ludo_screen.dart`, `ludo_player_card.dart`, `ludo_game.dart`
      (captures), `settings_controller.dart` (music, backdropId),
      `cosmetic_catalog.dart` (+ a new `lib/cosmetics/backdrops.dart` with
      the painters, ported from the mockup), `settings_screen.dart` (picker
      + Music row), `snake_ladder_screen.dart` (header/backdrop). Tests:
      painter smoke tests per backdrop (light + dark), header/popover
      widget tests, captures count, settings persistence. Update
      `screenshots_test.dart` shots 10–16.

- **Built:**
  - `lib/cosmetics/backdrops.dart`: `BackdropPattern` (plain + the 11
    designs), `BackdropSkin` (`ThemeExtension`, `context.backdrop`, swaps
    whole like `BoardSkin`; `chrome` = forced panel brightness),
    `BackdropPainter` (the mockup's `_BgPainter`, verbatim colours and
    seeds; every count is per 360×800 and scales with area or length, so a
    phone that size gets exactly the approved picture; felt's specks are
    batched into two paths), `BackdropView` (own `RepaintBoundary`,
    `isComplex`, so board animations never repaint it), `GameBackdrop`
    (paints behind the whole screen and wraps the screen in the forced
    chrome theme; always a `Theme`, so a chrome switch doesn't remount the
    subtree), `BackdropPreview` (Settings tile: pattern at 0.5 scale under
    `SkinChrome`, so it shows the equipped theme's table, plus a small
    board-only `BoardThemePreview(table: false)`).
  - "None" is painted by the same painter (the old `PaperBackground`
    gradient, `deep` on Ludo), so nothing else had to change for it.
  - Doodle patterns' vignette = the board theme's `tableTop/tableBottom`
    (else paper/paperDeep): on Classic exactly the mockup, on Wood/Candy/
    Ocean/Neon the doodles sit on that theme's table.
  - Chrome: the backdrop's own rendering follows the BOARD THEME's
    brightness (`SkinChrome`), the panels follow `BackdropSkin.chrome`. So
    walnut in light mode = the approved light walnut under dark panels
    (cards, ad slot, header ink). Only walnut + felt force dark; the plan
    listed maple too, but its light render reads fine (pale planks).
  - Catalog: `CosmeticType.backdrop`, `BackdropItem`, ids `bg-none`,
    `bg-oak`, `bg-walnut`, `bg-maple`, `bg-felt`, `bg-doodles` (default),
    `bg-doodles-dense`, `bg-doodles-colour`, `bg-doodles-oak`,
    `bg-doodles-big`, `bg-constellation`, `bg-chalk` (prefixed: ids must
    be unique across types and `wood` is a theme). All free.
  - `SettingsController`: `backdropId` / `setBackdropId` (key
    `settings.backdrop`, unknown → default), `musicEnabled` /
    `setMusicEnabled` (key `settings.music`, default on, nothing plays
    yet). `SettingsScope` (`InheritedNotifier`) wraps the app in
    `main.dart`; `SettingsScope.of(context)` is null in a bare test app,
    and then the header has no gear. `AppTheme.build(backdrop:)`;
    `SkinChrome` carries it through.
  - `lib/widgets/game_header.dart`: `GameHeader` (44 px; back =
    `Navigator.maybePop`, so `PopScope`'s "Leave the game?" still guards;
    tooltip "Back", so old tests' `find.byTooltip('Back')` still work),
    `showGameSettings` (a `showGeneralDialog` positioned under the gear,
    12 px from the right edge like the mockup, scrim 12 %, fade + scale
    from the top right, themes captured so Neon/dark panels carry over),
    `GameSettingsPopover` (keys `game-settings-sound|music|vibration`).
  - Both game screens: `SkinChrome(GameBackdrop(Scaffold(transparent,
    SafeArea(Column[GameHeader, body]))))`. S&L's SafeArea leaves the
    bottom to `GameDock` (it pads itself, as before). How to play from the
    header holds a local match (Ludo `_setOnHold`, S&L `_onHold`), like
    the leave dialog; online keeps running.
  - Ludo layout: pinned under the ad (top 6, gaps 10, bottom 6); card
    height = 68 + half the slack, clamped to 96; `LudoPlayerCard.minHeight /
    maxHeight / richFrom (84)`, `dieSizeFor` (38 → 46 rich), avatar 38 → 44.
    Rich row: four 13 px slots (tick = home, ring = `tokensInPlay`, faint
    = yard) + bolt tag with `captures`. `LudoGame.captures` counts tokens
    knocked out (a two-token cell counts 2), in `toJson` (older saves → 0),
    reset by `reset()`; online needs no protocol change (replayed).
- **Tests (+66):** `backdrop_test.dart` (catalog, every pattern × light/dark
  × four sizes painting, every catalog item through `GameBackdrop`, the
  walnut/maple/felt-on-Neon chrome rules, theme table colours, Ludo screen
  paints the equipped one, persistence, Settings picker + Music, app
  provides scope + backdrop), `game_header_test.dart` (header, no gear
  without scope, back still guarded, popover toggles + icons + tap-outside,
  How to play hold on both screens), `ludo_cards_grow_test.dart` (captures
  count/save/rematch/old save, `tokensInPlay`, compact vs rich card, 96 on
  360×800 pinned 6 px under the ad, 68 on 360×600). `dice_skin_test` now
  expects `[board, backdrop]` types.
- **Review renders:** `backdrop_gallery_test.dart` (every backdrop on the
  real screens) + shots 17–19 in the main harness. Settings tiles first used
  a 48 % board at 0.6 scale: the faint doodle variants were
  indistinguishable, so the board went to 34 % and the pattern to 0.5.
- **Gotchas:** `MaterialApp` animates a theme change, so a test that
  re-pumps with another brightness must pump ~400 ms before reading the
  theme. The Settings Background picker is ONE list item: `scrollUntilVisible`
  finds a tile before it's on screen; follow it with `ensureVisible`.
  `Brightness.values` is `[dark, light]`.
- **Open:** default backdrop needs the user's OK (Doodles now). F3's music
  must honour `musicEnabled`. A theme may later bundle a backdrop (user's
  idea); F11's shop can lock `bg-*` items. Not checked on a phone yet.

### Chunk: F15 Online — a player gone 2 minutes is out ✅ done + tested (2026-12-12)
- **Asked 2026-12-11** (user's decisions, verbatim intent): a guest away ≥ 2
  min without a break is out of the match; any return resets the clock;
  "away" = presence, including the `setForeground` lock/background mark. 2
  players → the one left wins (normal result screen). 3–4 → the seat is out:
  card says **"Left"**, its tokens vanish, turn order skips it, play goes on.
  While away, everyone sees the card count down **"Away · 1:45"**. The
  removed player reopening the app stays out: "You were away too long and
  left the match", back to home. Host away ≥ 2 min → the match ENDS for every
  guest with "The host left" and NO winner (only the host may write the log;
  no host migration). Ludo AND Snakes & Ladders.
- **Wire:** `MatchActionType.forfeit` (`match_action.dart`), `playerId` = the
  removed seat, `value` 0. Older builds' `tryParse` returns null for it (drop,
  no crash; they'd then wait on that log position, but no online build has
  shipped). `database.rules.json`: `'forfeit'` added to the **actions** `type`
  rule only — NOT intents, since a guest may never send one (the host's
  `_isValidIntent` also rejects it). **USER must run `firebase deploy --only
  database`**, or the host's forfeit write is rejected.
- **Engines:** `LudoGame.forfeited` + `forfeit(id)` + `hasLeft(id)`; `isOut`
  now = finished OR left (so F16's `_endTurn` skip and the "one left → over"
  check cover it). Forfeit zeroes the seat's tokens and its `homeOrder`; if
  it held the turn, `_endTurn(forceAdvance: true)` (clears a pending choice).
  One left → winner = first finisher, else the survivor; `GameEvent.win`.
  `ranking`: finishers, the rest, then leavers (last to leave first).
  `SnakeLadderGame.forfeited` + `forfeit` + `hasLeft`; turn passes via
  `_nextTurn()` (skips leavers), one left wins. Both serialise `forfeited`
  and clear it on `reset()`. Only safe at a settled point; `MatchSync` only
  applies log entries there.
- **`MatchEngine`** gained `isOut`, `hasLeft`, `applyForfeit` (both adapters).
- **`MatchSync`:** `forfeitAfter` (default 2 min). `_trackAway()` runs every
  pump: per seat in `seatOwners`, if `_uidAway(uid)` (never this device) and
  the seat is still in (the host's seat counts even once finished) it keeps
  `_awaySince[playerId]`, else drops it. `awayLeft(playerId)` → the
  countdown (clamped at zero) or null. A 1 s `_countdownTicker` notifies
  while any clock runs (repaints the countdowns); a `_deadlineTimer` wakes
  the pump at the next clock's end. A clock already at zero gets NO timer
  (the host serves it at its next settled point; re-arming a zero timer
  would spin while the forfeit is in flight). Host: `_serveForfeit()` before
  `_serveIntents()`, only when `_settled && _atDecision`, one per pump.
  Guest: the host's seat at zero → `hostLeft` (timers stop, `_live` false,
  `statusText` "The host left."). `removed` = `engine.hasLeft(my seat)`;
  `endedHere` = roomClosed || hostLeft || removed (screens exit freely).
  `_apply` handles a forfeit before the "is it this player's turn" check.
- **UI:** `LudoPlayerCard(away:, hasLeft:)` — away line in amber
  (`ludo-card-away`) replaces dots/status (slots stay on a rich card);
  "Left" (`ludo-card-left`) on a card at 0.45 opacity, no dots/slots.
  `LudoBoard` draws no tokens for a seat that left. S&L has no player cards,
  so a second `OnlineStatusBar` line reads "Gus · Away · 1:45  ·  Ivy left";
  its board view gets only seats still in. `RoomClosedView` takes
  title/message/icon, with `.hostLeft` and `.removed` constructors; both
  screens show `.removed` first (even after a 2-player match ended by it),
  then room-closed / host-left when there's no winner. Results: "Left" as
  the detail; S&L ranks leavers last. `awayLabel(Duration)` in
  `online_status_bar.dart`. No mockups: the user specified the texts; the
  away line reuses the card's status-line style.
- **Tests (+23):** `test/forfeit_test.dart` (engine rules both games, save/
  restore, label); `match_sync_test.dart` group "F15" (wire format; 2
  players → host wins + guest `removed`; 3 players → skipped, engines agree,
  everyone counts down; return resets the clock; host gone → `hostLeft`, no
  winner; S&L; a guest's forfeit intent is ignored) with `forfeitAfter`
  300 ms and polling waits; `online_game_screen_test.dart` (removed view,
  "Left" card, countdown text).
- **Open:** deploy the rules (user); check on two phones in R1 (lock one
  phone > 2 min: its card counts down then "Left" / the 2-player result;
  unlock: "You left the match"; lock the HOST > 2 min: guest sees "The host
  left").

### Chunk: F18 Ludo — diagonal seats, own colours, own yard bottom-left ✅ done + tested (2026-12-13)
- **Asked** (2026-12-12/13): "too much empty space in the bottom" on a
  2-player game; then "a colour is paint only, not a seat" and "player should
  see him in bottom left". Saved games: "forget about saved games".
- **Picks (mockups):** layout C of `tool/screenshots/mockup_two_player_test.dart`
  (diagonal seats, corner cards, the block centred). From
  `tool/screenshots/mockup_f18_test.dart` → `screenshots/mockups/f18/`:
  Q1 online colour pick = **A**, a swatch row on your own seat in the room
  (not a Settings "My colour"); Q2 shared phone = **1**, the board stays put
  with the first human bottom-left (not turning to whoever's turn it is).
  The same file's `built.png` sheet renders the real screen (2/3/4 players).
- **Seats** (`ludo_game.dart`): `LudoGame.seatsFor(count)`: 2 players → red +
  yellow (opposite corners), 3–4 → in order. `playerColors` is player → SEAT.
  An old 2-player save loads with player 2's steps on the yellow seat
  (accepted). Online: both devices must run this build (seat of player 2
  changed), else a 2-player match drifts apart.
- **View** (`ludo_view.dart`): `LudoView(paint, quarterTurns)`, display only.
  `LudoView.forMatch(players, seats, me:)`: `me` = the online session's
  `localPlayerId`; null (shared phone) = first human, else seat 0. Paint: the
  resolved player colours (below) mapped `AppColors.players[i]` →
  `LudoColor.values[i]`; empty seats take the colours left, so the board
  always shows four. Turn: `(blue.index - mySeat.index) % 4` clockwise
  quarter turns. `turn(Offset)` / `turnDir(Offset)` map unturned board cells
  to the screen; `cornerOf(seat)` / `seatAt(corner)` place the cards.
- **Board** (`ludo_board.dart`): `LudoBoard.view`. The geometry tables stay
  unturned; every point goes through `view.turn` (cells, yards, slots, centre
  triangles, start arrows via `turnDir`, token centres, medals, celebration).
  So the LAYOUT turns, not the picture: stars, tokens, the yard gradient and
  box shadow stay upright. (The first mockup used a `RotatedBox`, which lays
  them on their side.) Colours via `view.colorOf(seat)`.
- **Screen** (`ludo_screen.dart`): `_view` built once in `initState`. Card
  rows are `seatAt(topLeft/topRight)` and `seatAt(bottomLeft/bottomRight)`;
  a card alone in its row keeps the 3:2 share all game; the stack is
  `Center`ed (was pinned under the ad, F17). Die, ghost die, exit dialog and
  result colours come from the view. Widget keys stay SEAT names
  (`ludo-card-yellow`, `yellow-0`, `ludo-medal-red`) whatever the paint.
- **Colours** (`lib/core/player_colors.dart`): `resolvePlayerColors(picks,
  me:)`: my pick first, then seat order, first claim wins; losers get the
  first palette colour nobody holds (never one somebody else picked).
  `playersAsSeenBy(players, me)` / `Room.playersAsSeenBy(uid)` return the
  roster recoloured for one device; the lobby launches BOTH games with it
  (so S&L online never shows two same-coloured tokens) and paints its seat
  avatars with it. `Room.withSeatColor` no longer swaps: two seats may hold
  one colour. `Player.copyWith(color:)` added. Rules file unchanged (`color`
  was already any number).
- **Lobby** (`lobby_screen.dart`): `_SeatTile.onColor` shows "Your colour" +
  four `_Swatch` dots (keys `seat-colour-0..3`, 40 dp tap area) on your own
  seat while the room is waiting → `backend.setSeatColor`.
- **Tests:** `test/ludo_f18_test.dart` (16: seats, resolver, view, turned
  board, 2- and 4-player screen, lobby row, both phones of an online match).
  Updated for the yellow seat / centring / no swap: `ludo_board_test`,
  `ludo_cards_grow_test`, `ludo_motion_test`, `ludo_redesign_test`,
  `online_room_test`. 356 pass.
- **Open:** phone check (2-player look, setup colours, the room's colour
  row; online with R1).

### Chunk: F19 Snakes & Ladders — level with Ludo ✅ done + tested (2026-12-15)

- [x] **F19 — Snakes & Ladders: bring it level with Ludo** (asked
      2026-12-13: "integrating same things in the snake board"; all four
      parts picked). S&L already has F17's backdrop, slim header and gear
      popover; it still has the bottom `GameDock` with the die, the plain
      roll, and it ends at the first player on 100. Parts:
      (1) **Player cards** instead of the dock: Ludo-style cards
      (`lib/games/ludo/ludo_player_card.dart`; move it to `lib/widgets/` if
      shared) round the board, the active one holding the one die (GlobalKey
      reparent + pop handoff, as `ludo_screen.dart`), its edge running the
      auto-roll timer (S&L: 5 s today, a ring round the die), "Thinking…"
      for a bot. (2) **Dice + token motion:** `DiceRollStyle.toss` with the
      6 burst, hop-per-cell token moves, a livelier snake slide and ladder
      climb. (3) **Play on for places:** after the first player reaches 100
      the rest play on for 2nd, 3rd… (engine: a `finishOrder` like
      `LudoGame`'s; `winnerId` set only when the match is over; finished
      players skip turns; medals on cards + results; online forfeit and the
      `SnakeLadderMatchEngine` must stay in step on every device).
      (4) **Colours:** tokens, cards and die all in the player's pick (the
      room's "Your colour" row and `Room.playersAsSeenBy` already cover S&L
      since F18; verify), and tokens sharing a square fan out so each shows.
      Files: `lib/games/snake_and_ladder/*`, `lib/widgets/game_dock.dart`
      (the dock goes; `PaperBackground` stays), tests + screenshots.
      **MOCKUPS FIRST** (user's rule): card placement round a 10×10 board
      for 2/3/4 players on the Redmi (393×851), and a playable demo of the
      slide/climb motion; no `lib/` edits until a design is picked. May
      need two chats (cards + motion, then places).
      **MOCKUPS RENDERED 2026-12-13, DESIGN PICKED** (no
      `lib/` change yet). `tool/screenshots/mockup_f19_test.dart` +
      `make_f19_demos.sh` → `screenshots/mockups/f19/`:
      Q1 card placement, 2/3/4 players each: `layout_a.png` **A · Corners,
      as Ludo** (rows above and below the board, die moves to the active
      card), `layout_b.png` **B · All below** (board under the ad, cards in
      a grid beneath), `layout_c.png` **C · Chips + turn card** (slim chips
      above, one big card with a fixed die below). The mock card shows
      "Square N" / "At start" and a 0–100 progress bar where Ludo has token
      slots, and a medal + "1st place" for a finisher.
      Q2 `fan.png`: today's ring vs Ludo's fan (0.46-cell discs).
      Q3 `demo_motion.mp4` / `_slow.mp4` / `.gif`: **Now** vs **A · Rungs +
      Ride** (skip per cell, hop up rung by rung + sparks, ride the snake's
      curves spinning) vs **B · Zip + Swallow** (skip per cell, shoot up
      with a trail + ripple, swallowed and a lump travels to the tail).
      Ladder and snake can be picked separately.
      Q4 (no picture): S&L's extra roll is on a **1**, so the gold burst +
      "Again!" should fire on a 1 here, not a 6 (Claude's recommendation).
      **USER'S PICKS (2026-12-13):** Q1 = **A · Corners, as Ludo**; Q2 =
      **Fan** (same as Ludo); Q3 = **B · Zip + Swallow** for both ladder
      and snake, with the skip-per-cell walk. Q4 = the burst + "Again!"
      fire on a **1** (user confirmed). The mock card (square line + progress bar, medal for a
      finisher) drew no objection.
      **PARTS 1, 2 AND 4 BUILT 2026-12-13** (370 tests, analyze clean;
      NOT yet on a phone). Part 3 (places) is the next chat.
      (1) Cards: `snake_ladder_screen.dart` is laid out as the Ludo screen.
      It reuses `LudoPlayerCard` (still in `lib/games/ludo/`, not moved)
      with two new optional fields: `idleLine` ("Square 41" / "At start",
      where Ludo has home dots) and `richRow` (the 0–100 progress bar, where
      Ludo has token slots). `PlayerCardRow` (was `_CardRow` in
      `ludo_screen.dart`) now lives in `ludo_player_card.dart` and both
      screens use it. Seats: this device's own player bottom-left (online:
      its seat; one shared phone: seat 1), the rest clockwise in turn
      order; 2 players sit diagonally. The one die reparents with a
      `GlobalKey` and pops across on a turn change; the active card's edge
      is the 5 s auto-roll timer (own human only); a bot shows "Thinking…";
      status is "Your roll" / "Their roll" / "Roll a 1" (in the start
      house; shortened from the mock's "Roll a 1 to start", which did not
      fit the card). Online, "Away · 1:45" and "Left" are on the cards, so
      the second status line is gone. `GameDock`, `TurnBanner` and
      `turn_banner_test.dart` are deleted (`PaperBackground` stays in
      `game_dock.dart`).
      (2) Dice + motion: the die is the Ludo one (`DiceRollStyle.toss`);
      `DiceWidget.celebrateFace` (default 6) is 1 here, so the gold burst
      and "Again!" fire on a 1. Engine (`snake_ladder_game.dart`):
      `stepDelay` 240 → 130 ms, `diceSettle` 650 → 800 ms (the toss),
      `ladderClimb` 710 ms and `snakeSlide` 1150 ms replace
      `slidePerCell` / `minSlide` / `maxSlide` / `tokenAnimDuration`
      (fixed times, as the approved demo; zero = instant, used by
      fast-forward and tests), new `movingId` (the token walking or
      jumping), and `lastRoll` resets to 0 when the turn passes (blank die
      for the next player, as Ludo). `SnakeLadderBoardView` is now stateful
      and works out each token's move from how its square changed: +1 = a
      skip, foot → top = the zip (crouch, flight with a trail, bounce +
      ripple), head → tail = the swallow (shrinks into the head, a lump in
      the snake's colour travels the body's curve, pops out spinning),
      anything else = instant. "Remove animations" makes every move
      instant.
      (4) Colours + fan: tokens, cards and die all use `Player.color`
      (online that is already `Room.playersAsSeenBy`, verified in
      `lobby_screen.dart`). Sharing tokens fan as Ludo (2 side by side, 3 a
      triangle, 4 a square, 0.46 of a cell; `fanOffset`); the mover stays
      out of the fan, full size and on top, until it lands, and the others
      shuffle over 160 ms.
      Tests: `test/snake_ladder_f19_test.dart` (16). Screenshots
      `20_snakes_2p_start`, `21_snakes_mid_game`, `44_online_snakes`
      re-rendered and checked (light + dark).
      Not done / to judge on the phone: the feel of the zip and swallow at
      real speed; a short ladder or snake takes the same time as a long
      one; no "No move" line on the card after an overshoot (Ludo has
      one). The F19 mockup file still draws its own mock cards.
      Part 3 brief (as planned): Engine: a `finishOrder`
      like `LudoGame`'s (`placeOf`, `ranking`); `winnerId` set only when
      the match is over (one player left); finished players skip turns
      (`_nextTurn`) and their token stays on 100; `forfeit` and
      `SnakeLadderMatchEngine.isFinished` / `isOut` stay in step on every
      device; save/restore the order. Screen: pass `place:` to the card
      (medal + "1st place" are already in `LudoPlayerCard`), results from
      the ranking.
      **PART 3 BUILT 2026-12-15** (381 tests, analyze clean; NOT yet on
      a phone). Engine (`snake_ladder_game.dart`): `finishOrder`,
      `placeOf`, `isOut` (finished or left), `ranking` (places, then the
      rest furthest up the board, seat order on a tie, then those who
      left, the last to leave first). Reaching 100 adds a place and emits
      `GameEvent.placed`; the turn passes even on a finishing 1; the token
      stays on 100; `_nextTurn` skips anyone out. `winnerId` (= 1st place)
      is set only when one player is left (2 players: the first to 100
      ends it at once, as before). `forfeit` ignores a finished player and
      ends the match as Ludo's does. `finishOrder` is saved; an older save
      with only `winnerId` gets it as the one finisher.
      `SnakeLadderMatchEngine.isOut` now uses `game.isOut`, so `MatchSync`
      stops waiting on a finished seat. Screen: `place:` on the card
      (medal + "1st place"), results from `ranking` ("Finished" /
      "Square N" / "Left"). The card's place line now shrinks to fit
      instead of cutting to "1st pla…" (shared card, so Ludo too).
      Tests: `test/snake_ladder_places_test.dart` (10) + an online
      3-seat places test in `match_sync_test.dart`. Screenshot
      `22_snakes_places` (Bot 4 finished 1st, light + dark) checked.

### Chunk: F3 Sound & haptics coverage ✅ done + tested (2026-12-15)
- **Events** (`lib/core/game_event.dart`): added `diceRoll`, `step`,
  `tokenOut`, `tokenHome`, `bonusRoll`. The older five (capture, snakeBite,
  ladderClimb, win, placed) are flagged `turningPoint: true`; tests that
  compared whole event lists now compare `events.where((e) => e.turningPoint)`.
  - Ludo engine: `diceRoll` as `rollDice` sets `lastRoll` (the die's toss
    starts on that notify); `tokenOut` at the yard leap; one `step` per cell
    and `tokenHome` instead of the last step on the home leap.
  - S&L engine: `diceRoll`, `tokenOut` on the 1 out of the start house, one
    `step` per square of the walk.
  - `bonusRoll` is NOT from the engine: the screens' `_onDieSettled` cue it
    when the die settles on the bonus face (Ludo 6, S&L 1), because Ludo's
    `rollRevealDelay` (950 ms) outlasts the 800 ms toss and the sound would
    trail the gold burst.
- **Audio** (`audio_service.dart`): `AudioService.clips` maps every event to
  an `SfxClip(asset, gain, quick)`. Quick clips (roll, step, out, home,
  bonus) play from a pool of 3 `PlayerMode.lowLatency` players (Android
  SoundPool; the normal player prepares the file each play and would lag a
  130 ms hop). `AudioCache.instance.loadAll` warms them at start. Volume =
  clip gain × `settings.soundVolume` (step gain 0.45 so hops stay quiet).
  GOTCHA: audioplayers' default Android audio context asks for exclusive
  focus (`AUDIOFOCUS_GAIN`) on every play, which would pause the music player
  at each hop. `configure` sets `AudioPlayer.global` to
  `AudioContextConfigFocus.mixWithOthers` (focus none), so effects and music
  mix, and the app no longer pauses the user's own music app either.
- **Haptics** (`haptics_service.dart`): `HapticsService.patterns` maps every
  event to a `HapticPattern` (vibrator pattern, amplitude where the motor
  supports it, and a fallback `HapticWeight` for `HapticFeedback`). Routine
  beats are short and soft (step 10 ms at 45/255); turning points keep the
  pre-F3 buzzes. The screens send routine beats only when the turn is a human's
  on this device (`!isBot && session.isMyTurn`); turning points always buzz.
- **Music** (`music_service.dart`): `MusicService.instance`, configured in
  `main`. Plays `assets/audio/music.mp3` looped while ≥1 game screen has
  called `enterGame` (Ludo + S&L `initState`; `leaveGame` in `dispose`),
  music is on, `musicVolume > 0`, and the app is in front (its own
  `WidgetsBindingObserver`: paused/hidden/detached pause it; `inactive`
  doesn't). Pauses and resumes rather than restarting. Changes are queued so
  plugin calls never interleave. A `MusicPort` interface (fake in tests,
  `AudioplayersMusicPort` in the app). Unconfigured (widget tests) it does
  nothing. Home/settings are silent by design.
- **Settings**: `soundVolume` (default 1.0) and `musicVolume` (default 0.5),
  keys `settings.soundVolume` / `settings.musicVolume`, clamped to 0–1; a
  non-number saved value falls back to its default without resetting the
  rest. Settings screen: a `_VolumeRow` slider under "Sound effects" and
  under "Music", shown only while that switch is on; it follows the finger
  locally and saves once on release (and plays the home chime as a sample
  for the effects slider). The game screens' gear popover has no sliders (just
  the switches).
- **Clips**: `tool/audio/make_sounds.py` (stdlib only + ffmpeg for the MP3)
  synthesises roll, step, token_out, token_home, bonus, placed (.wav, 22 kHz
  mono, 3–44 KB each) and music.mp3 (16 bars at 96 bpm in C, I–vi–IV–V…,
  40 s, 64 kbps, 313 KB). Original, so free to ship. To swap any of them for a
  recorded clip, drop a file with the same name into `assets/audio/`.
- **Tests**: `test/sound_haptics_test.dart` (17): every event has a clip on
  disk and a pattern; placed ≠ win clip; the turning-point set; Ludo out /
  steps / home and S&L out / no-move sequences; volume defaults, clamping,
  reload and bad saved values; the Settings sliders; music play / pause /
  resume / switch / volume / lifecycle / two screens / unconfigured.
  Screenshot `08_settings` checked in light + dark.
- Not phone-checked: see the phone-pass item in the Roadmap (SoundPool tick
  timing, mixing, loop seam, buzz strength, levels).
- **Device-found fix (2026-12-16): the Ludo capture sound was ~1.1 s late.**
  The engine emitted `capture` after `captureDelay` (720 ms, the whole F14
  knock-out flight), and `capture.wav` began with 0.36 s of silence. The
  event now fires as the hit lands (sound and buzz), the lead-in is cut (the
  audible part is unchanged), and the clip plays from the quick pool. Two
  tests: the event comes before the flight ends, and no quick clip may start
  with over 20 ms of silence. `original/capture.wav` still has the silence,
  so trim the start too if it is ever re-cut. `win.wav` has a 0.25 s lead-in
  (left alone: nobody found it late).

### Chunk: F4 Bot difficulty + taps ignored on bot turns ✅ done + tested (2026-12-16)
- **Model:** `enum BotLevel { easy, normal, hard }` in
  `lib/core/models/player.dart`, on `Player.botLevel` (default normal, in
  `toJson`; absent or unknown → normal, so older saves load). Ignored for a
  human seat.
- **Strategy** (`chooseLudoToken(level:, random:)` in `ludo_strategy.dart`):
  - normal: the priority ladder, unchanged. An idle human's auto-pick always
    uses it, whatever level is on the seat.
  - easy: a random legal token `easyRandomShare` (75%) of the time, else the
    ladder. `LudoGame.botRandom` feeds it (seedable in tests).
  - hard: `_hardScore` per move, best wins (first of equals): capture
    45 + victim's steps; home 50; into the home lane 26; out of the yard 24
    (40 when no token is out); onto a star 14; minus `_threats × _stake` for
    landing in reach (an opponent 1–6 cells behind that doesn't turn into
    its lane first; stake = 6 + 0.45 × steps), plus the same for leaving a
    cell in reach; +12 per opponent left 1–6 cells ahead off a star
    (hunting); + 0.1 × landing steps as the tie-break.
- **Tuning** (`tool/sim/bot_levels_test.dart`, real engine, delays zero,
  the starting seat alternates): without danger terms hard was BELOW normal
  (47%); danger + escape gave 56%; hunting lifted it to ~62% (flat from +8
  to +22). Home/star/yard weights barely move the result. Ludo is mostly
  dice, so ~62% in a 2-player match is about what one-move look-ahead buys.
  Final run: hard–normal 61.8%, normal–easy 81.5%, hard–easy 90.8%.
- **Setup UI:** mockups A (row per bot card) / B (beside the colours) / C
  (one switch for all) in `tool/screenshots/mockup_f4_test.dart`; user picked
  **C**. `_BotLevelSelector` in `player_setup_screen.dart` (keys
  `bot-level-easy|normal|hard`), under the cards, only for Ludo with a bot
  among the seats in play. Every `Player` gets the level (humans ignore it).
- **Taps:** `DiceWidget.tapEnabled` (false on a bot's turn on both screens;
  the auto-roll still fires), and `LudoScreen._onTokenTap` returns on a
  bot's turn. Covers the online host too (it owns the bot seats).
- **Not done / open:** online bots have no level (the room's `Seat` has only
  `isBot`), so they play normal; adding it means a seat field + lobby UI.
  The level isn't remembered between matches (setup starts at Normal). No
  new "thinking" animation: the card's "Thinking…" line is the indicator.
- **Tests:** `test/bot_levels_test.dart` (13): serialisation, easy misses a
  capture ~3 in 8, hard avoids reach / escapes / hunts, the game uses the
  seat's level, die + both screens ignore a tap on a bot's turn, the setup
  switch (shown, hidden, sets the players, absent on S&L).

### Chunk: F21 + F22 Themed boards — pieces, surfaces, small effects ✅ done + tested (2026-12-17)
- **User decisions:** F21 "keep all designs" (every mocked pair goes in). F22:
  the animation belongs to the theme, for both games, with no setting and no
  preview; small (mostly inside the square) and at low opacity; ladders get
  one too; anything that could slow the game waits for later. A first demo
  with big effects, POW lettering and a moving sea was turned down.
- **Carried by the theme:** `BoardSkin.surface` + `playerFillOpacity`, and
  `BoardLook` (`lib/cosmetics/board_look.dart`, `context.boardLook`: pairs +
  effects) from `BoardThemeItem.look` through `SettingsController.boardLook`
  and `AppTheme.build(look:)`. `SkinChrome` and `GameBackdrop` rebuild the
  theme, so both pass it on (a test holds that).
- **Pieces (F21):** `SnakeStyle` / `LadderStyle`
  (`lib/cosmetics/{snake,ladder}_styles.dart`), drawn in cells. Snake +
  ladder: Classic Storybook + Timber, Diamondback + Painted, Coral bands +
  Brass; Wood Carved + Planks, Toy blocks + Dowels, Vine + Branches; Neon
  Glass tube + Neon tubes, LED chain + LED strips, Plasma + Lift beam; Candy
  Striped + Candy cane, Gummy + Wafer, Gumballs + Liquorice; Ocean Reef eel +
  Ship rope, Sea serpent + Coral, Tentacle + Pearls. `BoardLook.pairFor`
  picks from the layout's own numbers, so a resumed match and the other
  phones in an online one agree without storing anything. `SnakeSpine` is the
  centreline for the body AND the swallow's lump: change them together. Stay
  inside `BoardLayout.random`'s footprint (snake 0.46, ladder 0.20 cells).
- **Surfaces (F22):** `BoardSurface` (`lib/theme/board_surface.dart`): card,
  cardNight (new, for Classic Night), planks, circuit, icing, sea. The frame
  is drawn OUTSIDE the board's square, in the page margin (at most 8 px), so
  squares, tokens and tap areas keep their size. Ludo's track is painted cell
  by cell now, and the lane's 6th cell isn't painted, because everything is a
  little see-through. Keep the Ludo yards near solid (`playerFillOpacity`):
  the sea turned red mauve and yellow olive at 0.8, so Ocean is 0.88 with its
  light net drawn over the fills (`paintOver`).
- **`StillPaint`** (`lib/widgets/still_paint.dart`): paints a detailed picture
  once into an image. A `RepaintBoundary` alone saves the recording, not the
  drawing. It paints directly until the image is ready, so no empty frame.
- **Effects:** `MoveEffects` (`lib/cosmetics/move_effects.dart`) played by the
  board's one `MoveFx` ticker (idle between effects), in two `MoveFxLayer`s,
  under and over the tokens. Unit 0.42 of a square, opacity 0.55 (water 0.75,
  climb 0.7) baked into the colours, no `saveLayer`. Stars / crack + chips /
  spark / splat + sprinkles / splash; up a ladder: gold stars / leaves / lit
  rungs / sugar / bubbles. They replaced Ludo's grey puff, S&L's ghost trail
  and the zip's landing ring.
- **Timing is unchanged** (capture 720 ms, climb 710 ms, swallow 1150 ms).
  `KnockMotion`: Ocean's captured token sinks and surfaces at home, Neon's
  fades out and back in, the rest fly as in F14, all inside the 720 ms. With
  "Remove animations" or a zero delay (online catch-up) nothing plays.
- **Gotcha:** `MoveFx` is created in `initState`: a lazy one could first be
  made in `dispose`. `LudoBoard` only plays a knock-out while
  `game.isAnimating` (a render or test must set it).
- **Tests:** `test/board_looks_test.dart` (15).
- **Not phone-checked.** Left out on purpose: the moving sea, fish and circuit
  lights (see the phone pass in the Roadmap).

### Chunk: F20 Pause button for offline games ✅ done + tested (2026-12-18)
- **Asked 2026-12-16.** Mockups (`tool/screenshots/mockup_f20_test.dart`,
  over the real game screens): A centred card, B full-screen cover, C bottom
  sheet. User picked **A**, said the music keeps playing, and asked for an
  animation on the pause screen ("snake peeking from the corner, blinking
  eyes, or running from one corner to another"). Three demos (1 Peek,
  2 Slither, 3 Round the card); the user kept **all three, dealt at random**,
  and asked for the snake's **colour to change from time to time**.
- **Not answered, Claude's defaults:** a local match pauses itself when the
  app goes to the background; no Restart button.
- **Header:** `GameHeader.onPause` (null → no button): online, and on the
  results (each screen wraps the header in a `ListenableBuilder` on the game).
- **Card:** `lib/widgets/pause_card.dart`. `pauseRoute` is a `RawDialogRoute`
  that keeps the screen's theme (`InheritedTheme.capture`, as the settings
  popover). A tap outside does nothing; system back = Resume; pops `true` for
  Quit. Its turn line listens to the game, since a move under way can end the
  turn after the pause began. Keys `pause-card`, `pause-resume`, `pause-help`,
  `pause-quit`, `game-header-pause`.
- **Hold:** `_pause` in `ludo_screen.dart` / `snake_ladder_screen.dart` sets
  the existing `_onHold` (no auto-roll; Ludo also `autoMovePaused`). A move
  under way finishes, then everything waits; timers restart from full. How to
  play from the card leaves the hold alone (`_openHelp` skips when already on
  hold). Quit pops the screen while still on hold; the resume slot already
  has the last settled turn.
- **Winning move while paused:** `_onGameChanged` calls `_closePause`
  (`navigator.removeRoute`, which completes the push with null) before the
  interstitial, so the results show with no card over them.
- **Background:** `didChangeAppLifecycleState` paused/hidden → `_pause()`
  (local only; does nothing if already on hold). GOTCHA: back from the
  background, the die's countdown controller sees all the time away in the
  first frame and completed BEFORE the held screen was rebuilt, so it rolled.
  `DiceWidget.autoRollHeld` (asked when the countdown ends) stops it. The
  background test fails without it.
- **Snake:** `lib/widgets/pause_snake.dart`. `PauseSnake { peek, slither,
  round }`, `PauseSnake.deal()` never repeats the last one. `PauseSnakeBehind`
  puts a `RepaintBoundary`ed `CustomPaint` behind the card (the scroll view
  around it has `clipBehavior: Clip.none`), drawing outside its bounds; a
  `Ticker` drives it (muted under How to play). Colours: the board skin's
  `snlSnakes`, shuffled; peek / slither take the next one each time they come
  out, round fades (HSV, not through grey) once per 10 s lap. "Remove
  animations" → one still pose (`stillAt`). Kept off the ad: the peek rises
  70 px, and the slither's high end is 60 px above the card. On a short phone
  the card itself reaches the ad (as every dialog does).
- **Seen, not fixed (older than F20):** leaving while a token is mid-move
  disposes the engine under its own `await`, which logs a "used after being
  disposed" error. Nothing shows on screen.
- **Tests:** `test/pause_test.dart` (16: both games, human + bot, token
  choice, move under way, winning move, back, How to play, Quit + save,
  background, online) and `test/pause_snake_test.dart` (5).
- **Not phone-checked.**

### Chunk: F6 Landscape layout ✅ done + tested (2026-12-18)
- **Problem:** on a phone turned sideways (800×360) the portrait column left
  the board a speck: header 44 + ad 90 + two card rows took the whole height.
- **Mockups** (`tool/screenshots/mockup_f6_test.dart`, renders to
  `screenshots/mockups/f6/`): A = board in the middle, two cards a side, ad in
  the header strip; B = board left, header + ad + 2×2 cards right; C = board
  left, compact status row per player + one big die. User picked A, then
  said "the name cards are too big"; size variants A1 (compact card 68×220),
  A2 (A1 at 85%, 58×187), A3 (72%). User picked **A2**. The status bar stays
  (asked; no answer, so no change).
- **Built:** `lib/widgets/flanked_board.dart`: `useFlankedLayout(context)`
  (screen width ≥ 1.2 × height; an unfolded foldable near square keeps the
  portrait column, which gives it the bigger board) and `FlankedBoard`
  (board square at full height but never so wide a side column can't hold
  its cards, so a tablet on its side shrinks it; cards in a `FittedBox`:
  laid out at `LudoPlayerCard.minHeight` × 220, drawn at 0.85, aligned
  against the board, top card level with the board's top edge, bottom with
  its bottom). Hit testing goes through the `FittedBox` transform, so the die
  and timers work unchanged; the die keeps its `GlobalKey`, so a rotation
  mid-turn keeps its state.
- **Ad:** `BannerAdSlot.strip()` asks for a fixed `AdSize.banner` (320×50) in
  a 344-wide slot (`stripWidth`) with tighter padding (`AdBannerSlot.padding`
  is new). `GameHeader.middle` puts it between the title (moved left, max 180
  wide, ellipsis) and the icons; the strip is `GameHeader.stripHeight` (58).
  Only while the board is in play (`_inPlay`: not results, not a closed or
  left room), so the results keep the plain 44 header and no ad, as in
  portrait. The header now also listens to the online sync for that.
- **Screens:** `ludo_screen.dart` and `snake_ladder_screen.dart` build the
  die (`makeDie`) and the board once, then either the landscape branch
  (no body ad, status bar if online, `FlankedBoard` under an
  `AnimatedBuilder` on `_handoff`) or the old portrait column.
- **Test surface:** the default 800×600 test window now counts as landscape,
  so most existing screen tests run the flanked layout; all passed
  unchanged. Portrait-specific tests already set a phone size.
- **Tests:** `test/landscape_layout_test.dart` (9: both games' layout
  geometry at 800×360, die taps through the scaled card, portrait keeps the
  column, near-square stays portrait, tablet on its side keeps cards off the
  board, landscape results have no ad).
- **Not phone-checked.** Rotate mid-match in both games; check a live
  320×50 banner in the strip.


### Chunk: F5 Online polish part 1 — rematch + quick emotes ✅ done + tested (2026-12-18)
- **Mockups** (`tool/screenshots/mockup_f5_test.dart` → `screenshots/mockups/f5/`;
  emoji from Windows' `seguiemj.ttf`, loaded as family `Emoji`): `rematch_*`
  (Now · A host/guest/then-the-room · B ready-ticks host/guest), `emotes_*`
  (button on your card, tray, header, bubble vs float-over-yard, the three
  sets), `placement_*` (round 2 after the user said "not near the dice": B
  header, C bottom centre, D card's name side, E board frame top; 4-player).
  User picked rematch **A** and placement **B**. Bubble + mixed set: Claude's
  recommendation, the user didn't choose between them.
- **Rematch (A):** `OnlineBackend.finishMatch` (host only, inProgress →
  `finished`; the host's `MatchSync._sendFinish` calls it once when the
  engine has a result) and `OnlineBackend.rematch(code, winner:)` (host only:
  drops `/matches/<CODE>` FIRST, then `Room.rematched`: waiting, `round` + 1,
  `lastWinner`, no seed). `Room.round` (default 1, not written in round 1, so
  older rooms read the same) + `Room.lastWinner`. `MatchSync.round` comes from
  `OnlineMatch`; `rematched` turns true when the room is on another round or
  back to waiting (also in `endedHere`, and stops `_live`). Both game screens
  pop with `OnlineMatch.rematchResult` on it; `RoomLobbyScreen` keeps the
  room open on that result (resets `_launched`, re-checks `_latest` in case
  the host already started round 2) instead of `_leave()`. The room shows
  `_RoundBanner` ("Round 2 · Hana won round 1. Change colours or bots, then
  start." / guests: "Pick your colour while Hana gets ready."), and a finished
  room's panel says "Match over". `leaveRoom`: a guest leaving a FINISHED room
  frees its seat (only inProgress keeps it).
- **Result view:** `GameResultView` gained `rematchNote`, `waitingText`
  (+ spinner), `backLabel`/`backIcon`. `lib/widgets/online_result.dart`:
  `OnlineResult.of(online, sync)` picks the wording (host: Rematch, "Everyone
  goes back to room CODE", Close room; guest: "Waiting for Hana to call a
  rematch…" / "Hana closed the room." / "The host left.", Leave room), and
  `RematchCaller` sends once and snackbars a failure.
- **Emotes:** `lib/core/emotes.dart` (`Emote` enum: id + text + phrase;
  ids thumbs, laugh, wow, cry, angry, party, nice, lucky, hurry, gg — the
  rules list them too). Wire: `MatchEmote` in `match_action.dart`, at
  `/matches/<CODE>/emotes/<pushId>` (not the move log). Backends:
  `sendEmote` / `watchEmotes` — only emotes sent after listening (Firebase:
  `orderByKey().startAfter(<a push key minted now>)`; memory: a live
  broadcast). `lib/core/online/emote_feed.dart` (`EmoteFeed`, from
  `OnlineMatch.emotes()`): drops an emote whose uid doesn't hold the seat,
  shows each for 2.5 s per player (`ShownEmote.serial` re-pops a repeat),
  3 s send cooldown (`canSend`). UI in `lib/widgets/emotes.dart`:
  `showEmoteTray` (under the header button, like the settings popover),
  `EmoteTray`, `EmoteAnchor` (an `OverlayPortal` + `CompositedTransformFollower`
  on each card: bottom cards get the bubble above, top ones below, lined up
  with the card's outer edge; works in landscape too), `EmoteBubble` (pop
  in, fade over the last 18%, edged in the player's colour, IgnorePointer).
  `GameHeader.onEmote` / `emoteReady` (`game-header-emote`, greyed while
  cooling down); screens pass it online while `_inPlay` and not removed.
- **Gotchas:** `OverlayPortalController.show()` can't run during build, so
  each anchor shows its portal once after the first frame and keeps it up
  (it draws nothing without an emote). An overlay child gets the whole
  screen's constraints: the follower sits in an `Align` so its anchors work
  from the bubble's own size. A `Container` with `alignment` fills its
  width (the tray's phrase keys stretched until it was dropped for them).
- **Rules** (`database.rules.json`, NEEDS a deploy): room `round` and
  `lastWinner` (host only); `/matches/$code/emotes/$id` (own uid, known id,
  room in progress); and a fix found on the way: `occupantUid` may now be any
  uid already in the room's seats, because a guest leaving a waiting room
  reindexes the seats after it, which the old rule refused unless the host
  did it.
- **Tests (+23 → 481):** `online_room_test` (rounds), `online_backend_test`
  (finish/rematch/leave), `match_sync_test` (host marks finished; a rematch
  ends both boards, round 2 starts clean), `online_game_screen_test` (host
  and guest result views, the board pops for the room), `lobby_screen_test`
  (rematch → same room with the banner → new board), `emote_test` (wire,
  feed: both devices, hide, cooldown, forged seat, no replay, no seat; Ludo
  tray → bubble above your card + cooldown; S&L bubble below a top card;
  no button locally). Real-screen shots: `45_online_result_host`,
  `46_room_round2`, `47_online_emote_bubbles`, `48_online_emote_tray`.
- **Not phone-checked** (needs two phones, with R1).
- **Roadmap entry as it stood while in progress:**
  - [~] **F5 — Online polish (Phase E), part 1.** Rematch keeps the room, plus
        quick emotes. Spectators and persistent accounts are a later chat if
        they're ever wanted. Mockups: `tool/screenshots/mockup_f5_test.dart` →
        `screenshots/mockups/f5/` (rematch, emotes, placement sheets).
        **Rematch: DONE 2026-12-18** (user's pick A, 471 tests, analyze clean).
        The host's result view has Rematch ("Everyone goes back to room CODE")
        and Close room; a guest's says "Waiting for Hana to call a rematch…"
        (or "Hana closed the room.") and Leave room. Rematch drops the match
        log, then puts the room back to waiting on `Room.round` + 1 with
        `lastWinner`; every board sees the new round (`MatchSync.rematched`)
        and pops with `OnlineMatch.rematchResult`, so `RoomLobbyScreen` stays
        open (a "Round 2 · Hana won round 1" banner) instead of leaving. Seats,
        bots and code are kept; colours/bots can change and new players may
        join; the host taps Start. The host's `MatchSync` marks the room
        `finished` when the match has a result, so a guest leaving from the
        result screen frees its seat (mid-match it still keeps it). Helpers:
        `lib/widgets/online_result.dart`. Rules: new `round` + `lastWinner`
        (host only), and a fix found on the way: a guest leaving a waiting room
        reindexes the seats after it, which the `occupantUid` rule refused (a
        uid already in the room may now move seats).
        **NEEDS USER: `firebase deploy --only database`** before rematch works on
        phones (old rules reject `round`).
        **Emotes: NOT built yet.** User (2026-12-18): keep the button AWAY from
        the die (so not on your own card). Round-2 placements rendered in
        `placement_{light,dark}.png`, 4-player game: B header (beside How to
        play), C bottom centre under the cards, D your card's name side, E the
        board frame's top edge. WAITING for the pick, plus still open: shown as
        bubble on the sender's card vs floating over their yard, and the set
        (emoji only / words only / mixed 6 emoji + 4 phrases; Claude
        recommends bubble + mixed). Build notes: a new `/matches/<CODE>/emotes`
        path (own uid, an emote id from a fixed list, client cooldown ~3 s), so
        another rules deploy; S&L gets the same (it has corner cards since F19).

### Chunk: F11 Economy part 1 — coins, Customize shop, unlocks, daily bonus ✅ done + tested (2026-12-19)
- **Roadmap entry while in progress (verbatim, 2026-12-18):**

- [~] **F11 — Economy, part 1: coins + Customize shop + unlocks.**
      PROGRESS 2026-12-18. USER PICKS from the mockups: coin chip = coin +
      number only, NO arrow, anywhere the balance shows; chip top-left on
      home (taps through to Customize); shop themes two a row, a tap opens
      the theme's preview screen (the "B showcase": big board, its tokens /
      ready-to-move / dice, Equip or "Buy for N"), Buy asks for confirmation
      in a sheet; results = one big "+N coins" line above Rematch, just the
      amount, no breakdown; prices and payouts as listed in the Economy chunk.
      BUILT (517 tests then, analyze clean): `lib/economy/` (wallet, rules,
      `coin_widgets.dart` = `CoinIcon` / `CoinChip` / `CoinAmount`,
      `match_coins.dart` = `payMatch`, `WalletScope`), `main.dart` loads the
      wallet (first run keeps the equipped items, then `keepOwned`),
      `lib/screens/customize_screen.dart` (`CustomizeScreen`,
      `ThemePreviewScreen`, `showBuySheet`), the home chip, Settings' single
      "Look → Customize" row (the theme / background pickers are gone from
      Settings), both game screens pay once per finished match (not while
      catching up on rejoin, not if this device's player had left; a rematch
      re-arms) and pass `coinsEarned` to `GameResultView`.
      Tests: `test/wallet_test.dart`, `test/customize_screen_test.dart`;
      the old Settings-picker tests were removed.
      Renders: `tool/screenshots/mockup_f11_test.dart` (incl. `built_*` =
      the real screens, `double_*` = F7 options) and the daily bonus demo
      `tool/screenshots/mockup_f11_bonus_test.dart` +
      `make_f11_bonus_demo.sh` → `screenshots/mockups/f11/bonus_demo_*.mp4`.
      LEFT: the DAILY BONUS (user: mid-screen and it must feel rewarding).
      The demo is a centred popup over home: rays + a coin that flips in,
      "+25" counting up, a 7-day streak row (past ticked, today glowing),
      "Collect" → coins fly to the top-left chip, which counts up. WAITING
      for approval; then build it (claim on the first home visit of the day
      with `wallet.claimDaily(DateTime.now())`, skip the animation with
      reduce motion), test it, phone-check and commit F11. A
      persisted coin wallet, coins earned per match, locked/owned/equipped
      state for every catalog item, a Customize screen (Themes only: since
      F2/F10 a theme bundles board + tokens + animation + dice) with previews and "buy for N coins", and a coin chip on home plus
      a "+N coins" line on the results view. No ads yet (that's F7). See the
      "Economy" chunk. NEEDS USER first: the open questions listed there.

- **Finished 2026-12-19.** User approved the daily bonus demo ("build the
  bonus popup") and picked **B** for F7's double-coins button (full-width,
  recorded on F7 in the plan).
- **Daily bonus, built:** `lib/economy/daily_bonus_popup.dart`
  (`showDailyBonus` → `DailyBonusPopup`), a see-through `showGeneralDialog`
  route, so Back works: Back = Collect (`PopScope`), never leaves the app.
  One `Ticker` drives the demo's timeline (intro 2.1 s; outro from the tap:
  card out 0.05–0.45 s, 8 coins fly 0.15 s + 0.05 s stagger over 0.75 s,
  `onLanded` at 0.6 s, route pops at 1.3 s). Collect before the intro ends
  skips to its end. Coins fly to the home chip's centre (a `GlobalKey` on
  the chip; falls back to the top-left). Reduce motion: no ticker, card at
  rest, Collect closes at once. Past day 7 the streak row keeps today on
  D7 (6 ticks); day 1 says "Come back tomorrow for +25".
- **Home wiring** (`home_screen.dart`): `_maybeDailyBonus()` runs when the
  opening animation ends (post-frame if skipped), after every screen opened
  from home returns, and on app resume (`WidgetsBindingObserver`, for a
  phone left open past midnight); skipped while another route is on top.
  `claimDaily` pays straight away (safe if the app is killed mid-popup);
  the chip holds back the amount (`_held`) and `_BonusChip` counts it on
  over 600 ms with a gold glow when the coins land.
- **Tests:** `test/daily_bonus_test.dart` (8): first visit pays + chip
  holds then counts, already paid today = no popup, streak ticks and
  tomorrow's amount, day 9 stays on D7, a missed day restarts, reduce
  motion, Back collects, early Collect. Any test or mockup that shows home
  with a fresh wallet now gets the popup: pass `lastDaily: DateTime.now()`
  to the `WalletController` to keep it away (done in
  `customize_screen_test.dart` and the F11 mockups).
- **Renders:** `mockup_f11_bonus_test.dart` now also films the BUILT popup
  over the real home ("real popup frames"), `make_f11_bonus_demo.sh` →
  `screenshots/mockups/f11/bonus_real_{light,dark}.{mp4,gif}`.
- **Gotcha:** `showGeneralDialog` on this Flutter has no
  `reverseTransitionDuration`; `transitionDuration: Duration.zero` is
  enough since the popup animates itself.


### Chunk: F7 Economy part 2 — rewarded videos (DONE 2026-12-20)
Roadmap entry as it stood before it was ticked:

- [ ] **F7 — Economy, part 2: rewarded ads.** Opt-in rewarded video (a new
      AdMob rewarded unit): "watch to unlock this item", "watch to double this
      match's coins", "watch for a free daily coin bonus", with a daily cap.
      Do it after F11. See the "Economy" chunk. FIRST ITEM (user, at F11):
      "watch an ad to double this match's coins" on the results view, next
      to the "+N coins" line. USER PICKED **B** (2026-12-19): its own
      full-width button under the coins line, "Watch an ad: double to +90"
      (mockup `screenshots/mockups/f11/double_*.png`, right half; render
      with `tool/screenshots/mockup_f11_test.dart`). Plays the full ad;
      pays the match's coins again only in `onUserEarnedReward`. Needs a
      rewarded unit the USER creates in AdMob, and the R3e consent prompt.
      **F7 DECISIONS (user, 2026-12-19):** (1) No rewarded unit yet: build on
      Google's test rewarded id with a marked TODO for the release id; the
      USER creates the unit before R4 and Claude swaps it in. (2) Daily bonus
      ad = a "Watch an ad: double to +N" button in the F11 bonus popup, under
      Collect (no separate +50 tile). (3) Cap: **5 rewarded ads a day, shared**
      by double-coins, double-bonus and item unlocks; once it's used up, the
      buttons read "Come back tomorrow". (4) No interstitial after a match
      whose rewarded ad was watched. Claude's defaults (not asked): online
      matches can double too; no button when the match paid 0; one double
      per match and per day's bonus; no "try it for one match".
      Mockups rendered (awaiting the user's pick, no lib/ changes yet):
      `flutter test tool/screenshots/mockup_f7_test.dart` (~5 s) →
      `screenshots/mockups/f7/{results,bonus,unlock}_{light,dark}.png`:
      results states (offer, doubled, cap used, no video), bonus popup
      A (ad under Collect, lighter) vs B (ad first, "Just collect" link) +
      the doubled state, and the watch-to-unlock tile pill (▶ 0/3 → 2/3 →
      On) + sheet (progress dots, "Watch video N of 3", unlocked → Equip,
      cap → "Come back tomorrow").

**As built (2026-12-20):**
- User's change at the mockups: "no need to tell watch ad to get, just show
  get 2x, don't show ad anywhere". So the buttons read "Get 2× · +N" with a
  ▶ icon; the shop's unlock sheet keeps "Watch video N of 3" (user: the rest
  looked fine). Bonus popup: option A (2× under Collect, gold outline).
- `lib/core/rewarded_ads.dart`: `RewardedResult` (rewarded / dismissed /
  unavailable), `RewardedSource` (available, load, show(onReward)),
  `AdMobRewarded` (loads after the SDK starts and after each show; `show`
  with nothing loaded returns unavailable and starts a load).
  `AdsService.rewarded` (tests swap in a fake; `resetForTest` restores it),
  `rewardedAdUnitId` (Google TEST ids; release id is a TODO(R4)).
- Wallet: `adsWatchedToday`, `canWatchAd`, `earnRewarded`, `adProgress`,
  `watchedForItem` → `AdUnlockResult`; saved as `wallet.adsDay`,
  `wallet.adsCount`, `wallet.adProgress` ("id:n" list).
- `lib/economy/rewarded_offers.dart`: `watchForCoins` / `watchForItem`
  (one video at a time), `rewardedOffersAvailable`, `DoubleCoinsButton`,
  `DoubledTag`, `rewardedUnavailableText`.
- Results: `GameResultView.coinsDoubled` + `onDoubleCoins`; both game
  screens keep `_coinsDoubled` and arm the interstitial at match end
  (`_matchEndAdPending`), showing it from `_showMatchEndAd()` on reset
  (rematch) or dispose (back), unless doubled. The deferral has no test
  (`maybeShowInterstitial` is a no-op without the plugin).
- Daily popup: `showDailyBonus(onDouble:)`; home's `_doubleBonus` raises
  `_held` so the chip counts the doubled amount on.
- Shop: `_StatePill` / `_ActionButton` show "▶ n/K"; `showBuySheet` sends
  ad items to `_VideoUnlockSheet` (dots, Watch video N of K, Equip / Later,
  cap → Come back tomorrow).
- Tests: `test/rewarded_test.dart` (12). Renders:
  `flutter test tool/screenshots/mockup_f7_test.dart` →
  `screenshots/mockups/f7/{built,results,bonus,unlock}_{light,dark}.png`.
