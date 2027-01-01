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
The FlutterFire output (Firebase project `board-games-98059`) and the
device-found online fixes were COMMITTED 2026-12-05 (`1d0f619`, 151 tests).
R3 (store readiness, code side) DONE 2026-12-05: 167 tests, signed `.aab`.

### Launch track (in order)
R2 and R3 are DONE. R1 is parked (needs a second phone); when it passes, do
R4. While waiting, feature-track work can go ahead (code changes since the R3
bundle mean R4 rebuilds it with a bumped `+N` anyway).
- [~] **R1 — Online go-live on real phones.** PARKED 2026-12-05 — user has
      no second phone right now; resume when one is available (all code-side
      work is done, only the device pass + PREVIEW removal remain). Other
      phases go ahead meanwhile; R1 must still pass before R4 (publish).
      History: console
      setup DONE (Anonymous + RTDB enabled, rules deployed), a guest-join bug
      found and fixed, Ludo synced Redmi ↔ emulator. Left: two-REAL-phone
      play-through (emulator too slow to judge feel), S&L, bots,
      drop/rejoin, host-close, PREVIEW tag — see the Online chunk's Status.
      DONE since: `currentPlatform` passed, config + fixes committed
      (`1d0f619`). NORD DIAGNOSIS (2026-12-05 23:26): its panel showed
      sign-in timing out at 15s, yet the accounts DID appear server-side
      (`firebase auth:export`), and a later try signed in (slowly) while
      "Database link: NOT open" stayed and Join failed with "no answer to a
      room update". So the Nord's path to Google is very slow/lossy and the
      RTDB websocket never opens. Added `lib/core/online/network_probe.dart` +
      a "Run network test" button on the panel (test builds only): DNS for
      both hosts, a raw HTTPS sign-up call, and a raw RTDB REST GET, each with
      its time or the stage it got stuck at. Profile APK rebuilt 23:32
      (debug-key signed, so it will NOT install over the Redmi's upload-key
      release build without an uninstall). NEXT: the Nord's network-test
      screenshot, on Wi-Fi and on mobile data. 2026-12-11: user now OK with
      USB debugging. Debug APK built (`BoardGames-online-debug.apk`, project
      root, not committed, debug-key signed). Plan: attach each phone in
      turn with `flutter attach` / `adb logcat` and read the online errors.
      RESULT 2026-12-11: Redmi (uninstalled, debug build) + the second
      phone (debug build) created and joined a Ludo room and played, logs
      clean. Device-found fix: the tapping device's die tossed at once, landed
      ~0.56 s later before the room echoed the roll back (even the host's
      own roll goes through the log) and showed a BLANK face for the round
      trip. `DiceWidget` now shakes in place (faces flicking) after an online
      tap and tosses when the roll's `rollSignal` arrives; an intent timeout
      stops the shake (3 tests in `dice_widget_test.dart`, 212 pass).
      User then dropped the shake (the card's edge timer already shows the
      turn): the die just rests until its roll arrives (`73b7a97`).
      Device-found fix 2: a LOCKED phone kept its connection open (so stayed
      "present") while its frozen app couldn't auto-roll, so the die sat
      stuck on the other screen. `MatchSync.setForeground` now marks the
      device away on `paused`/`hidden` and present on `resumed` (Ludo + S&L
      screens), so the host covers the turn after `proxyDelay`; a locked
      HOST shows guests "Lost touch with the host" (no host migration, by
      design). Test in `match_sync_test.dart`, 220 pass. Lock test PASSED
      on the phones. Device-found fix 3: after several covered turns the
      match froze — a failed cover write rolled `_published` back but
      `_proxyFor` / `_autoPickFor` stayed set for that log position, so the
      host never retried. Now cleared + re-pumped on failure; `error` clears
      when the next move applies (it used to stay up forever). Test with a
      flaky backend (fails without the fix), 221 pass. Other possible
      freeze: the HOST phone's own screen timing out during long autoplay
      (nobody touches it) pauses everyone. FIXED (user OK'd): online
      Ludo/S&L screens keep the screen on while open — plugin-free
      `lib/core/screen_awake.dart` → `MainActivity` channel
      `boardgames/screen` (`FLAG_KEEP_SCREEN_ON`, no permission); hotseat
      untouched. Test in `online_game_screen_test.dart`; the retry test now
      polls (it flaked under a loaded suite). 222 pass. Device-checked
      2026-12-11: both phones stayed on past their screen timeout in a match.
      Left for R1: re-check on both phones with the new build, then S&L,
      bots, drop/rejoin, host-close, F15's 2-minute forfeit (deploy the
      rules first), F5's rematch (both phones back in the room, round 2
      starts) and emotes (bubble on the right card on both phones), PREVIEW
      tag. Smoothness asks → F14.
      Also seen in the log: AdMob UMP "no form(s) configured for the input
      app ID" — USER must create the consent message in AdMob → Privacy &
      messaging before R4.
      Original brief: NEEDS USER: confirm Anonymous
      sign-in + Realtime Database are enabled and `firebase deploy --only
      database` was run; two Android devices (or one device + the emulator).
      Work: commit the FlutterFire output (`google-services.json` is not a
      secret for Firebase, because the DB rules protect the data, but say so
      before committing it). Pass `DefaultFirebaseOptions.currentPlatform` in
      `online_bootstrap.dart`. Play Ludo + S&L across two devices: join,
      bots, a guest dropping and rejoining, the host closing the room. Fix
      what breaks, then remove the **PREVIEW** tag on the home card. See the
      "Online multiplayer" chunk + `FIREBASE_SETUP.md`.
- [x] **R2 — Release-candidate device pass.** DONE 2026-12-05 on the Redmi
      (M2004J19C, Android 12, gesture nav). Release `1.0.0+2`, upload-key
      signed; the old debug build was uninstalled first, and later rebuilds
      went on with `adb install -r` (same key, data kept). Driven over adb with
      screenshots plus the `dumpsys` audio/vibrator logs. VERIFIED: persistence
      (in-game → HOME → `am kill` → relaunch shows the Resume card → resumes
      the settled board, turn and immersive mode); immersive (bars hidden in
      both games) + back (system back AND an edge swipe in immersive both open
      "Leave the game?"); auto-roll ring + idle-human auto-pick + bot
      roll/pick pacing in Ludo; an all-bot **S&L** match ran to the result
      screen with no stall (including the exact-roll-on-99 no-move turns);
      settings survive force-stop AND the in-place upgrade (dark, sound off,
      vibration off); with sound/vibration off a whole S&L match logged no
      audio or vibration, while with them on (before, and again after
      re-enabling) Ludo captures and an S&L event each logged a vibration
      plus an audioplayers sound at the same instant (so SFX/haptics fire and
      both toggles work);
      both boards in dark (readable, the board itself stays light, the known
      gap F1 closes); the launcher icon is unchanged (brown 5-pip die, "Board
      Games"). Ads: the banner + interstitial REQUEST after the consent step
      (no form in India) and get `Ad failed to load : 3` (no fill), which is
      the expected limited serving until R4. The slot shows its placeholder,
      and the result screen shows normally with no ad.
      FIXED (small, tests added in `leave_dialog_hold_test.dart` and
      `dice_widget_test.dart`): (1) a local match KEPT PLAYING behind "Leave
      the game?" (the human's die auto-rolled, the token auto-picked, the bot
      moved). Now both screens hold it: `autoRollAfter: null` while the
      dialog is open, plus the new `LudoGame.autoMovePaused`, which re-arms a
      pending choice on "Keep playing". Online is unchanged on purpose (the
      other seats keep playing, and this device's timers are their
      anti-stall). (2) The dialog said the game "will be lost", but Quit keeps
      the resume slot (by design since persistence). A local match now says
      it can be picked up from "Resume game" (`confirmExitGame(resumable:)`);
      online keeps the old text. (3) The "Tap to roll" hint was a fixed
      `Colors.black54`, invisible on the dark dock; it now uses
      `AppPalette.inkSoft`. 171 tests, analyze clean.
      LEFT FOR THE USER (subjective, does not block R4): listen/feel once that
      the SFX volume and vibration strength feel right; whether 5s auto-roll /
      0.9s bot pacing feels good in a real game. Noted for F4: the die still
      reads "Tap to roll" on a BOT's turn (and a tap rolls for the bot), so
      the F4 "thinking" indicator should replace that hint. Not done: the EEA
      consent-form check (needs the AdMob GDPR message, R4).
- [x] **R3 — Store readiness (code side).** DONE 2026-12-05.
      (a) `SettingsController.load()` reads/saves theme, sound and vibration
      in `shared_preferences` (keys `settings.*`, unknown values → defaults,
      errors swallowed); `main()` awaits it before `runApp`. The plain
      `SettingsController()` stays in-memory for tests. (b) `version:
      1.0.0+2`. (c) `build.gradle.kts` signs release from
      `android/key.properties` (git-ignored) and falls back to the debug key
      with a Gradle warning. Upload keystore generated:
      `C:\Users\HP\boardgames-upload.jks`, alias `upload`, PKCS12,
      `CN=Board Games, O=Tristech`; password only in `key.properties`.
      (d) Legacy `mipmap-*dpi/ic_launcher.png` regenerated from the adaptive
      icon, plus the `ic_launcher_round.png` that the manifest referenced
      but only existed for API 26+ (API 23–25 had no round icon). Also
      `store/play_icon_512.png` for the listing. (e) UMP consent:
      `lib/core/ad_consent.dart` (`AdConsent` + `ConsentPlatform` interface,
      `UmpConsentPlatform`); `AdsService.initialize()` gathers consent before
      `MobileAds.initialize()`, `adsReady` gates the banner and the
      interstitial, and Settings shows "Privacy choices (ads)" when UMP says
      it's required. Tests in `ad_consent_test.dart` + `settings_test.dart`.
      (f) `PRIVACY_POLICY.md` drafted (AdMob, Firebase anonymous auth + RTDB,
      on-device data), with placeholders. (g) `flutter build appbundle`
      → `build/app/outputs/bundle/release/app-release.aab` (57 MB), verified
      signed by the upload key (`jarsigner -verify`). R8 left off (optional,
      moved to F9). Docs: RELEASE.md updated.
      **NEEDS USER (do before R4, listed there too):** back up the `.jks` +
      `android/key.properties`; fill in and host the privacy policy; create
      the AdMob GDPR consent message.
- [~] **R4 — Publish (mostly the user; Claude drafts).** Play Console app,
      store listing text, data-safety and content-rating forms, upload the
      bundle. DONE 2026-12-20: AdMob REWARDED unit created
      (`ca-app-pub-6089854441357564/9183990219`, in `_releaseRewardedAndroid`).
      AdMob account = publisher `pub-6089854441357564` (Firebase CLI on this PC
      is `shivamsantanusahoo@gmail.com`; same Google account not confirmed).
      Privacy policy FILLED 2026-12-20: Shivam Sahoo (Tristech),
      shivam.tristech@outlook.com, effective 20 Dec 2026; brought up to date
      (coins, reward videos, emotes, rematch). Children = general audience
      13+ PROVISIONAL until the user confirms. HOSTED 2026-12-20 on GitHub
      Pages (public repo `shivamsantanus/shivamsantanus.github.io`, local
      `D:\Projects\shivamsantanus.github.io`, hand-written HTML: edit
      `privacy-policy/index.html` there whenever `PRIVACY_POLICY.md`
      changes). Privacy URL `https://shivamsantanus.github.io/privacy-policy/`;
      developer website `https://shivamsantanus.github.io`; `app-ads.txt`
      live at its root (`google.com, pub-6089854441357564, DIRECT,
      f08c47fec0942fa0`).
      USER DECISION 2026-12-22: **ship v1 with online play HIDDEN** (R1 not
      passed). `kOnlinePlayEnabled = false` in `home_screen.dart` drops the
      "Play online" card (and "online" from the footer); the online code
      stays in the app, unreachable, and Firebase only starts when the lobby
      opens, so v1 sends nothing to Firebase. Test in `home_screen_test.dart`
      (537 pass). When R1 passes: flip the flag, bump the version, and the
      data-safety form must then add Firebase's data.
      USER 2026-12-22: no Play Console account yet; it will be PERSONAL (so
      the 12-tester / 14-day closed test applies before production).
      Audience 13+ CONFIRMED. Countries: everywhere. Wants the ₹ coin
      replaced for a worldwide audience: options A–D in
      `screenshots/mockups/star_currency/options.png`
      (`tool/screenshots/mockup_star_currency_test.dart`), not picked yet;
      can ship in a closed-test update.
      AdMob GDPR message "Board Games GDPR" PUBLISHED 2026-12-22 (Consent,
      Manage options and Do not consent on for all countries, privacy URL
      above). EEA consent form not yet seen in the app: check with a
      debug geography EEA build.
      2026-12-27: Play Console account READY (user). Bundle rebuilt as
      `1.0.0+3` (59.4 MB, upload-key signature verified, targetSdk 36, 537
      tests pass, analyze clean). Form answers and listing text are in
      `store/PLAY_CONSOLE.md`; icon converted to 32-bit PNG. Internal test
      LIVE 2026-12-27. Feature graphic + 6 phone screenshots drawn 2027-01-01
      (`store/graphics/`, no coin shown). Store name is "Ludo & Snakes" (user,
      2027-01-01); banner matches. Dashboard forms filled; closed test being
      set up. LEFT: check the internal build on a real phone, the
      12-tester / 14-day closed test, coin symbol pick (A-D, can ship as an
      update). Found: Ludo's "Pick a token" label is cut to "Pick a to…" on
      360 dp wide phones; fix in the next build.
      FIRST (user, from R3): back up the upload keystore +
      `key.properties`; replace the `[PLACEHOLDERS]` in `PRIVACY_POLICY.md`
      (developer name, contact email, date, and the Children section: pick
      the target audience, since an audience with under-13s brings in the
      Families Policy and child-directed ad settings) and host it at a public
      URL; publish a GDPR message in AdMob → Privacy & messaging (until then
      the in-app consent flow shows nothing). Rebuild the bundle if any code
      changed since R3 (bump `+N`). Check whether the account must run a closed test first (newer
      personal accounts: 12 testers for 14 days). Then link AdMob to the
      listing and host `app-ads.txt`, which lifts limited ad serving. See the
      "Ads go-live" chunk.

### Feature track (post-launch, any order, each one chat)
**USER PRIORITY (2026-12-11):** finish all theme + animation work (F14 and
the theme loose ends) BEFORE the shop (F11/F7).
**Cosmetics + economy sequence (added 2026-12-05):** F1 → F2 → F10 → F11 → F7,
in that order. Each is still one chat. Build F1/F2/F10 so every skin is a
catalog item with an `id` from day one, which lets F11 lock them without a
rewrite. See the "Customization" and "Economy" chunks.
- [x] **F1 — Themes, part 1: theme system + board skins.** DONE 2026-12-09
      (193 tests, analyze clean). Every board colour is now on a `BoardSkin`
      (`lib/theme/board_skin.dart`, a `ThemeExtension`, read with
      `context.boardSkin`). Five board themes in the new
      `lib/cosmetics/cosmetic_catalog.dart`, all free: **Classic** (switches
      to Classic Night in dark mode, which closes the dark-board gap), **Wood**,
      **Neon**, **Candy**, **Ocean**. They were picked by the user from
      mockups. A skin recolours the board and the game screens' table, and can
      force the game screen light or dark (`BoardSkin.chrome` via
      `SkinChrome`). Neon is always dark; Wood, Candy and Ocean are always
      light. The choice is saved as an id (`settings.boardTheme`), and the
      picker is a "Board theme" grid of mini boards in Settings. Details:
      "Chunk: F1 Themes part 1" in `PLAN_ARCHIVE.md`. NOT yet checked on a
      phone: next device build, look at each skin in a real game. Known rough
      edge (the user accepted it): on Neon the app bar, ad slot and S&L dice
      tray keep the app's brown dark colours over a navy table.
- [x] **F2 — Themes, part 2: token styles + highlight animations.** DONE
      2026-12-11 (209 tests, analyze clean). USER DECISION: a theme is ONE
      bundle (board design + token design + "ready to move" animation) and
      the player picks only the theme; no separate token/highlight pickers.
      Bundles: Classic = glossy + Lift, Wood = glossy + Dashed ring, Neon =
      Neon tokens + Glow, Candy = Gem + Pointer, Ocean = glossy + Ping. The
      user picked token styles Classic, Gem, Neon and confirmed Wood and Ocean
      (and Neon tokens + Glow); Candy's Gem + Pointer is Claude's call, not
      yet confirmed. Sweep is built but no theme uses it yet (spare for a
      future theme). Settings: "Game theme" grid plus a live "<Theme> pieces"
      strip (tokens + looping animation). Details: "Chunk: F2 Themes part 2"
      in `PLAN_ARCHIVE.md`. NOT yet checked on a phone: next device build,
      play a turn in each theme and judge the animations' speed and size.
**NEXT UP:** F23 (paid "remove ads") or the phone pass; F7 is done
(2026-12-20) and its real rewarded unit is wired (R4).
- [x] **F19 — Snakes & Ladders: bring it level with Ludo.** DONE
      2026-12-15 (381 tests, analyze clean). Corner player cards holding
      the die (as Ludo), the toss die with the burst + "Again!" on a 1,
      skip / ladder zip / snake swallow motion, tokens fanned on a shared
      square, own colours, and play on for places (medals, ranked
      results). Details: "Chunk: F19" in `PLAN_ARCHIVE.md`. NOT yet
      checked on a phone: judge the zip and swallow at real speed, the
      cards on the Redmi, and a 3–4 player match playing on after 1st.
- [x] **F3 — Sound & haptics coverage.** DONE 2026-12-15 (398 tests,
      analyze clean). New `GameEvent`s: `diceRoll`, `step` (each hop, both
      games), `tokenOut` (Ludo yard / S&L start house), `tokenHome`,
      `bonusRoll` (the burst on Ludo's 6 / S&L's 1, cued by the screen when
      the die settles), plus `placed` now has its own smaller fanfare. Each
      has a clip and a buzz; routine beats buzz only on a turn played on this
      device (not bots or remote players). Background music: one 40 s loop
      on the game screens (`MusicService`), follows the Music switch, pauses
      in the background. Volume sliders for effects and music under their
      switches in Settings (saved). The new clips and the music are
      synthesised by `tool/audio/make_sounds.py` (original, replaceable).
      Details: "Chunk: F3" in `PLAN_ARCHIVE.md`. NOT yet checked on a phone
      (see the phone pass below).
- [x] **F4 — Bot difficulty + "thinking" indicator.** DONE 2026-12-16
      (411 tests, analyze clean). `BotLevel` easy / normal / hard on
      `Player.botLevel` (saved; an older save is normal). Ludo only, as S&L
      has no choice for a bot to make. Easy plays a random token 75% of the
      time, normal is the old ladder, hard scores every move (stays out of
      opponents' reach, runs from danger, closes in behind them). Measured
      over 400 two-player matches: hard beats normal ~62%, normal beats easy
      ~82%, hard beats easy ~91% (`flutter test tool/sim/bot_levels_test.dart`).
      Setup: one "Bot level" switch for all bots under the player list
      (user's pick C from `mockup_f4_test.dart`), shown on Ludo when a seat
      in play is a bot. Bot turns ignore taps on both games
      (`DiceWidget.tapEnabled`; Ludo token taps too). The indicator stays
      the card's "Thinking…" line (F12/F19). Online bots stay normal (no
      level in the room). Details: "Chunk: F4" in `PLAN_ARCHIVE.md`. NOT
      yet checked on a phone: play a match against each level.
- [x] **F20 — Pause button for offline games.** DONE 2026-12-18 (449
      tests, analyze clean). A pause icon in the game header (local matches
      only) opens a centred card (user's pick A): Resume, How to play, Quit
      to home (the save is kept). The match holds still meanwhile; a local
      match also pauses itself when the app goes to the background. Music
      keeps playing. A snake keeps the card company, one of three picked at
      random each pause (user: "keep all three, random"): Peek, Slither or
      Round the card, in the theme's snake colours, changing colour as it
      goes. Details: "Chunk: F20" in `PLAN_ARCHIVE.md`. NOT yet checked on a
      phone.
- [x] **F21 + F22 — Each theme gets its own snakes, ladders, board surface and
      small move effects.** Requested 2026-12-16, DONE 2026-12-17 (444 tests,
      analyze clean). Three snake + ladder pairs per theme (all the mocked
      designs, user's call), one pair a board, picked by the layout. Both
      games' boards lie on a themed surface with a themed frame. Small
      see-through effects on a Ludo capture, a snake's tail and a ladder
      climb, attached to the theme (no setting, no preview). Details: "Chunk:
      F21 + F22" in `PLAN_ARCHIVE.md`. NOT yet checked on a phone: see the
      phone pass below.
- [x] **F5 — Online polish (Phase E), part 1.** DONE 2026-12-18 (481
      tests, analyze clean). User's picks from mockups
      (`mockup_f5_test.dart`). **Rematch keeps the room** (pick A): the
      host's result view has Rematch and Close room, a guest's waits for the
      host's call or leaves; every phone goes back to the same room (seats,
      bots, code kept; a "Round 2" banner), where colours and bots can
      change before the host starts again. **Quick emotes**: a button in the
      game header (pick B, "away from the die") opens a tray of 6 emoji + 4
      phrases (Nice move!, Lucky!, Hurry up!, Good game); what anyone sends
      shows for 2.5 s in a bubble on their card, both games; one every 3 s.
      Bubble + mixed set were Claude's recommendation (the user only picked
      the placement): easy to swap. Details: "Chunk: F5" in
      `PLAN_ARCHIVE.md`. **NEEDS USER: `firebase deploy --only database`**
      (the rules now take `round`, `lastWinner` and `/emotes`; until then
      rematch and emotes are refused on phones). Phone check goes with R1
      (needs two phones).
- [x] **F6 — Landscape layout.** DONE 2026-12-18 (458 tests, analyze
      clean). User's pick A2 from mockups: on a screen at least 1.2× as wide
      as tall, the board sits in the middle at full height with two player
      cards stacked each side against it, beside their yards; the cards are
      the compact card drawn at 85% (58 × 187; "the name cards are too big"
      at full size). The ad moves into the header strip as a fixed 320×50
      banner while the board is in play. Status bar kept. Portrait and
      near-square screens keep the column. The compact player-status row
      (option C) was not picked. Details: "Chunk: F6" in `PLAN_ARCHIVE.md`.
      NOT yet checked on a phone: turn the phone mid-match (both games), and
      check a real 320×50 banner fills the strip.
- [x] **F7 — Economy, part 2: rewarded videos.** DONE 2026-12-20 (536
      tests, analyze clean). Opt-in rewarded videos (`RewardedSource` /
      `AdMobRewarded` in `lib/core/rewarded_ads.dart`, `AdsService.rewarded`),
      paying only from `onUserEarnedReward`: **Get 2×** on the results view
      (user's pick B, its own button under "+N coins") and under Collect in
      the daily bonus popup (A), plus **watch-to-unlock** for Constellation
      and Chalk (3 videos each, progress kept, tile shows "▶ 1/3"). **5
      videos a day, shared** (`RewardRules.dailyAdCap`); then the buttons
      grey out ("2× is back tomorrow" / "Come back tomorrow"). No video
      loaded → "Not available right now. Try again later." USER
      (2026-12-20): the buttons say what you get ("Get 2× · +90"), never
      "watch an ad"; only the ▶ icon marks a video. The post-match
      interstitial now shows when the player LEAVES the results (Rematch /
      Back) and is skipped if they took 2× (it used to fire as the match
      ended, before 2× could be tapped). Details: "Chunk: F7" in
      `PLAN_ARCHIVE.md`. Real rewarded unit wired 2026-12-20 (R4). NOT yet checked on
      a phone: watch a test video for each offer, and see that a match you
      doubled shows no interstitial when you leave the results.
- [ ] **F23 — Paid "remove ads" (Play Billing).** Wanted by the user
      (2026-12-18, at F11's questions). A one-off in-app purchase that turns
      off the banner and interstitial ads (rewarded ads stay available, since
      they're opt-in). Coin packs could come with it if the user wants them.
      Needs its own policy work (Play Billing, data-safety form, privacy
      policy, restoring purchases after a reinstall). Do it after F7.
- [ ] **F8 — Additional game.** The user must pick the game and its rules
      first. Don't start without that.
- [ ] **F9 — Housekeeping (small).** Bump `firebase_database` /
      `device_info_plus` for the Kotlin Gradle Plugin deprecation warning on the
      next Flutter upgrade. Optional (from R3): R8 back on with keep rules for
      `androidx.work.**` / `androidx.room.**` / `androidx.startup.**`, then
      re-test a release build on a device (see the R8 chunk in the archive). (The plan/archive split is DONE, 2026-12-05: this
      file went from ~1,600 lines to ~330, and finished chunks are in
      `PLAN_ARCHIVE.md`.)
- [x] **F10 — Themes, part 3: dice skins.** DONE 2026-12-11 (219 tests,
      analyze clean). USER DECISION: dice join the theme bundle, so there is
      no dice pref or picker and no `dice` cosmetic type. The die keeps the
      active player's colour (toned like the board's player fills), drawn in
      the theme's `DiceStyle` (`lib/cosmetics/dice_styles.dart`, a
      `DiceSkin` `ThemeExtension` read with `context.diceSkin`). User's
      picks from mockups: Classic = Bevel, Wood = Stained, Neon = Tubes,
      Candy = Striped, Ocean = Pearl. Settings' "<Theme> pieces" strip now
      has a Dice tile. Details: "Chunk: F10 Themes part 3" in
      `PLAN_ARCHIVE.md`. NOT yet checked on a phone: next device build, look
      at the die in each theme mid-roll and on a 6.
- [x] **F11 — Economy, part 1: coins + Customize shop + unlocks.** DONE
      2026-12-19 (525 tests, analyze clean). Coins (a ₹ coin painted in
      code), a local `WalletController` (`lib/economy/`), payouts per finished
      match (halved vs bots only, nothing for a player who left), a big
      "+N coins" line on the results view, a coin chip top-left on home that
      opens the new Customize shop (themes two a row → a theme preview screen
      → Buy with a confirmation sheet; backgrounds three a row), Classic free
      and the other themes locked, backdrops sold too, Constellation and Chalk
      reserved for ads (F7). Settings lost its pickers for a single Customize
      row. Daily bonus: a mid-screen popup on the first home visit of the day
      (rays, flipping coin, count-up, 7-day streak, Collect → coins fly to the
      chip), at rest with reduce motion. Details: "Chunk: F11" in
      `PLAN_ARCHIVE.md`. NOT yet checked on a phone: buy a theme, finish a
      match vs a bot and vs a friend, and see the bonus popup on a new day
      (or after clearing app data).
- [x] **F12 — Ludo screen redesign.** DONE 2026-12-06 (178 tests, analyze
      clean). Corner player cards replace the dock on Ludo; one die
      (`GlobalKey`) moves into the active card; card-edge idle timer with a
      last-3 s pulse; vivid board, clean frame, pulsing colour ring on the
      active yard; Lift highlight on movable tokens; toss-and-bounce die with a
      gold burst + "Again!" on a 6; human auto-roll AND auto-pick 5 s → 10 s.
      Tweak 2026-12-07 (user): no "Rolled a 6!" status text — the burst +
      "Again!" already mark it; the card shows the home dots until it's
      "Pick a token" / "Your roll" (`_status` returns null for a landed 6).
      Spec + implementation notes: "Chunk: F12 Ludo screen redesign" in
      `PLAN_ARCHIVE.md`. NOT yet checked on a phone: next time a device build
      is made, judge the toss height (the die flies ~1 die-height above its
      card, over the board edge for bottom cards), the 10 s timeouts, and the
      red player's last-seconds pulse.
- [x] **F13 — Home screen redesign.** DONE 2026-12-07 (182 tests, analyze
      clean). In `lib/screens/home_screen.dart`: faint dice/tokens/stars
      drifting up (6–10 px/s) behind the page, a once-per-launch ~2.2 s
      opening animation (logo die drops and bounces onto 5, then title,
      cards, footer; skipped with "reduce motion"), and "Play online" is now a
      `_GameCard` like Ludo / S&L, with PREVIEW on its tile. Spec +
      implementation notes: "Chunk: F13 Home screen redesign" in
      `PLAN_ARCHIVE.md`. NOT yet checked on a phone: next device build, judge
      the drift speed and the intro's feel, and check that home doesn't
      noticeably drain the battery (it repaints every frame while open).
- [x] **F15 — Theme loose ends.** DONE 2026-12-11 (225 tests, analyze
      clean). User picks from `tool/screenshots/mockup_f15_test.dart`:
      Candy's highlight Pointer → **Dashed ring** (Gem tokens kept); Neon's
      game chrome (app bar, ad slot, player cards, S&L dice tray, dialogs)
      is now **C · Violet** (`AppPalette.neon` via the new
      `BoardSkin.palette`, applied by `SkinChrome`; Classic Night unchanged);
      **Sweep** kept unused for a future theme. Details: "Chunk: F15 Theme
      loose ends" in `PLAN_ARCHIVE.md`. F14 is done too; next is the phone
      pass below.
- [x] **F14 — Ludo motion polish.** DONE 2026-12-11 (235 tests, analyze
      clean). User's picks from the motion demo (`mockup_f14_test.dart`):
      die handoff **Pop** (a copy shrinks out of the old card, the die pops
      into the new one, 430 ms); moves **Skip** (a low hop per cell, 130 ms,
      no rests); leaving the yard **Leap** (450 ms arc, squash, colour
      ripple); reaching home **Leap + burst** (360 ms leap, gold burst);
      capture **Knock-out** (jolt, then one spinning 600 ms arc to the yard).
      The engine's delays (`stepDelay`, new `enterDelay`, `homeLeapDelay`,
      `captureDelay`) ARE the animation lengths, so online stays in step and
      fast-forward snaps. Details: "Chunk: F14 Ludo motion polish" in
      `PLAN_ARCHIVE.md`. PHONE (Redmi, profile build, 2026-12-11): user
      says the moves are good. Fix from that test: the active card no longer
      shows "Rolling…" / "Rolled N" (the line flipped too fast); only steady
      prompts remain (Your/Their roll, Pick a token/Picking…, Thinking…, No
      move), home dots otherwise. Rest of the motion: in the phone pass below.
- [x] **F16 — Ludo: see every token + play on for places.** DONE
      2026-12-12 (250 tests, analyze clean). User's picks from the mockups
      (`mockup_f16_test.dart`): every cell with 2+ tokens **fans out** (2 side
      by side, 3 a triangle, 4 a square, 0.46-cell discs; a fanned token's
      tap is its disc only), on every theme; finished tokens sit on an **arc
      round the medallion** in their colour's triangle, in the order they got
      home (`LudoGame.homeOrder`), the home leap's burst on that slot.
      **Play on:** a finisher takes the next place (`finishOrder`), drops out
      of the turn order (`isOut`, the one rule `_endTurn` uses: F15's forfeit
      should join it) and loses its extra roll; the rest play on until one is
      left; 2 players end at the first finish as before. A **numbered medal**
      (gold/silver/bronze; since 2026-12-12 the ornate **"D · Rosette"**:
      saw-tooth edge, laurel, two notched ribbon tails in the player's
      colour, picked from 6 designs after the user's reference) pops into the
      finisher's empty yard with a celebration (`GameEvent.placed`: win sound
      + haptics) and stays; their card shows the medal and "1st place".
      Results rank by finish order, then tokens home, steps, seat. Details:
      "Chunk: F16" in `PLAN_ARCHIVE.md`. Not changed: S&L (not asked).
- [x] **F17 — Ludo screen: backgrounds + slim header + in-game settings.**
      DONE 2026-12-12 (316 tests, analyze clean). Built from the approved
      mockups (`mockup_background_test.dart`). **Backdrops:** all 11
      round-3 designs + "None" in `lib/cosmetics/backdrops.dart`
      (`BackdropPainter` ported from `_BgPainter`, counts scaled by area so
      360×800 is the approved picture), catalog items `bg-*`
      (`CosmeticType.backdrop`), a `BackdropSkin` theme extension
      (`context.backdrop`), saved as `settings.backdrop`; a "Background"
      grid under "Game theme" in Settings. Doodles sit on the theme's own
      table colours. Walnut + felt turn the panels dark in light mode
      (`BackdropSkin.chrome`; maple reads fine light, checked on the render,
      so it doesn't). **Header:** `lib/widgets/game_header.dart` (back ·
      title · How to play · gear) on Ludo AND S&L; the gear opens popover
      "B" (Sound · Music · Vibration). New `musicEnabled` (+ Settings row;
      no music plays yet). How to play holds a local match like "Leave the
      game?". `SettingsScope` (InheritedNotifier) gives screens the
      controller. **Layout:** stack pinned under the ad; cards grow
      68 → 96 and are "rich" from 84 (token slots + captures tag);
      `LudoGame.captures` (serialised, reset on rematch). Details: "Chunk:
      F17" in `PLAN_ARCHIVE.md`. **NEEDS USER:** confirm the default
      backdrop (Doodles for now, one constant:
      `CosmeticCatalog.defaultBackdropId`). NOT yet checked on a phone (in
      the phone pass below).
- [ ] **Phone pass over F1/F2/F3/F4/F10/F12/F13/F14/F15/F16/F17/F18/F20/F21/F22** (next device build): look
      at each theme in a real game, play a turn per theme, and judge the F14
      motion's speed (130 ms a cell may feel fast or slow on a real screen;
      every timing is one constant in `ludo_game.dart` / `ludo_screen.dart`).
      F17: a few backdrops on the phone (felt's 9,000 specks and the
      doodles are drawn once into their own layer, so they shouldn't cost
      frames, but check), the gear popover's position under the gear, and
      whether the cards reach 96 on the Redmi. F18: a 2-player game (you
      bottom-left, the other top-right, the block centred), a 4-player game
      with swapped colours in setup, and the room's "Your colour" row.
      F3: user's first listen 2026-12-16, debug build: both games sound
      good, except the Ludo capture sound came late. FIXED the same day (it
      now fires as the hit lands, and the clip's 0.36 s of leading silence is
      gone; 400 tests): re-check it on the next build. Still to confirm: does the per-hop tick keep up at 130 ms (it plays
      through SoundPool, which hasn't been tried on a device yet)? Do the
      effects play over the music without stopping it? Does the loop have an
      audible gap at the seam (it's an MP3)? Does music stop on HOME and
      when the phone locks? Are the step/roll buzzes too weak or too strong on
      the Redmi? Are the volume levels right (effects 100%, music 50%)? The
      user may want to swap the synth clips or music for recorded ones (same
      file names in `assets/audio/`).
      F20: pause in both games, and leave the app mid-turn: is it paused on
      return, with no roll gone? Do the snakes look right and run smoothly?
      F4: a Ludo match against each bot level. Does Easy feel beatable
      and Hard feel sharper, without either looking broken?
      F21/F22: both games in all five themes plus Classic Night. Are the
      effects the right size and strength, do the numbers read over every
      pair, do Ocean's and Candy's yards still say red/green/yellow/blue, and
      is it smooth on the Redmi? Only if it is: moving sea, fish and circuit
      lights (they were in the first demo; left out so the game stays fast).
- [x] **F15 — Online: a player gone 2 minutes is out.** DONE 2026-12-12
      (339 tests, analyze clean). A guest whose device is away 2 min without
      a break is removed: the host appends a new `forfeit` log action, so
      every device drops the seat at the same point (tokens vanish, card
      "Left", turn order skips it; 2 players → the other wins). Cards count
      down "Away · 1:45" (S&L: one status line). The removed player sees
      "You were away too long and left the match". Host away 2 min → guests
      get "The host left", no winner. Details: "Chunk: F15 Online — a player
      gone 2 minutes is out" in `PLAN_ARCHIVE.md`. **NEEDS USER:** run
      `firebase deploy --only database` (the rules now accept `'forfeit'`
      actions; until then the host's forfeit write is rejected). Phone check
      goes with R1 (see that chunk's Open line).
- [x] **F18 — Ludo: 2 players sit diagonally + everyone keeps their own
      colour + your yard bottom-left.** DONE 2026-12-13 (356 tests, analyze
      clean). Layout C. 2 players take opposite seats (red + yellow,
      `LudoGame.seatsFor`). A `LudoColor` in the engine is a SEAT; what a
      seat looks like on one device is `LudoView`
      (`lib/games/ludo/ludo_view.dart`): seat → colour, and the board's
      quarter turns so this device's player is bottom-left (shared phone:
      the first human, and the board stays put all game; user's pick).
      Local Ludo honours the setup picker. Online: a "Your colour" row on
      your own seat in the room (user's pick A); two may pick the same, and
      each phone shows its own player in their pick and moves the clashing
      seat to a free colour (`lib/core/player_colors.dart`). Cards + board
      are centred under the ad. Details: "Chunk: F18" in `PLAN_ARCHIVE.md`.
      No rules deploy needed. **Open:** phone check (in the phone pass
      below; online part with R1). Both phones in an online Ludo match must
      run a build with F18 (an older build seats player 2 on green, so a
      2-player match would drift apart).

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
  `AppPalette` `ThemeExtension` via `context.palette`, light + dark chrome).
  Board themes (F1): `BoardSkin` (`context.boardSkin`) + the cosmetic catalog
  (`lib/cosmetics/`), picked in Settings, saved by id. Token look (F2):
  `TokenSkin` (`context.tokenSkin`: token style + "ready to move"
  highlight, six animated highlights in `TokenPiece`), also in the catalog
  and Settings; the highlight follows the board theme unless one is picked.
  Dice look (F10): `DiceSkin` (`context.diceSkin`), one `DiceStyle` per
  theme, painted in the player's colour by `DiceWidget`. Boards (F21, F22):
  `BoardSkin.surface` (`BoardSurface`: what both boards are made of, and the
  frame just outside their square) under see-through track/cell colours, and
  `BoardLook` (`context.boardLook`): the S&L snake + ladder pairs and the
  theme's `MoveEffects`. The boards are still pictures (`StillPaint`). A skin
  may carry its own
  chrome `AppPalette` (`BoardSkin.palette`, F15: Neon's violet panels), which
  `SkinChrome` applies on the game screens only. Backdrop (F17):
  `BackdropSkin` (`context.backdrop`), picked on its own in Settings (the one
  cosmetic outside the theme bundle), painted behind both game screens by
  `GameBackdrop`, which can also force dark panels (walnut, felt). Game
  screens have a slim `GameHeader` (back · title · How to play · settings
  gear → Sound/Music/Vibration popover) instead of an app bar; screens reach
  the settings through `SettingsScope`. Home (floating-pieces
  background + once-per-launch opening animation, three matching cards; F13), player setup (Human/Bot
  toggle, per-seat colour picker), game screens (backdrop since F17; both
  have corner player cards, Ludo since F12 and S&L since F19, which
  grow 68 → 96 on a tall phone and then show token slots + captures, or on
  S&L a progress bar),
  results view with Rematch, Settings (`SettingsController`, persisted via
  `shared_preferences` since R3), splash (in-app + native), How-to-play.
- **Game feel:** dice roll animation (Ludo: toss & bounce + 6 burst),
  step-by-step token hops (Ludo since F14: a skipping 130 ms hop per cell,
  a leap out of the yard, a leap + gold burst into home, a spinning
  knock-out back to the yard on a capture, and the die popping between
  cards), paced moves, star tokens fanned out on shared cells and on an
  arc in their home triangle (F16), auto-roll and auto-pick on inactivity (S&L: 5 s, ring round the die;
  Ludo: 10 s, run down round the active player card's edge), a pause on a
  no-move roll, exit guard + immersive full-screen.
- **SFX + haptics** on every game event (F3: roll, each hop, out, home,
  bonus burst, capture, snake, ladder, place, win; `audio_service.dart`,
  `haptics_service.dart`; `audioplayers`, `vibration`), background music on
  the game screens (`music_service.dart`), effects + music volume in
  Settings. Clips made by `tool/audio/make_sounds.py`.
- **Persistence:** single-slot save/resume of a local game (`game_storage.dart`,
  `shared_preferences`), plus a Resume card on home.
- **Bots:** `Player.isBot` + `Player.botLevel` (F4: easy / normal / hard,
  one level for all bots, picked in Ludo setup). The Ludo token pick is in
  `ludo_strategy.dart`: normal is a priority ladder (capture > release >
  safe/home > advance), shared with idle-human auto-pick; easy is mostly
  random; hard scores each move. Bot turns ignore taps.
- **Ads:** AdMob banner (`banner_ad_slot.dart` in `ad_banner_slot.dart`) +
  one post-match interstitial (`ads_service.dart`). Release builds use real
  unit ids, debug always uses Google test ids. UMP consent runs first
  (`ad_consent.dart`); nothing loads until `AdsService.adsReady`.
- **Online:** Phases A–D; see the Online multiplayer chunk below. F15: a
  seat away 2 min is out (`forfeit` log action; host away 2 min ends the
  match for guests), `MatchSync.forfeitAfter`. F5: rematch in the same room
  (`OnlineBackend.rematch` / `finishMatch`, `Room.round`) and quick emotes
  (`EmoteFeed`, header button → tray, bubble on the sender's card).
- **Android:** app id `com.tristech.boardgames`, adaptive + legacy launcher
  icons, version `1.0.0+2`, release signed with the upload key via
  `android/key.properties`, `minSdk` ≥ 23, `compileSdk` 36, **R8 disabled for
  release** (it stripped
  WorkManager and crashed on launch; re-enabling needs keep rules, see the R8
  chunk in the archive).
- **Ludo seats vs colours (F18):** the engine's `LudoColor` is a seat
  (2 players: red + yellow, opposite corners). `LudoView` is one device's
  look: each seat's colour (the player's own pick; local from setup, online
  from the room's "Your colour" row, clashes moved to a free colour on that
  device only) and the board's turn (own player bottom-left). `LudoBoard`
  and `LudoScreen` take everything visual from it; keys stay seat names
  (`ludo-card-red`, `red-0`).
- **Pause (F20):** local matches only. `pause_card.dart` (route + card),
  `pause_snake.dart` (the snake behind it), `_pause` in each game screen on
  the same `_onHold` as "Leave the game?" and How to play.
- **Economy (F11):** `lib/economy/`: `WalletController` + `WalletScope`
  (coins, owned ids, daily streak, ledger; `shared_preferences`),
  `RewardRules`, `payMatch` (called once per finished match by both game
  screens), `CoinIcon` / `CoinChip` / `CoinAmount`, `showDailyBonus`
  (popup on home). Catalog items carry `unlock` + `price`. Shop:
  `lib/screens/customize_screen.dart` (opened from the home chip and the
  Settings "Customize" row); `settings.keepOwned` drops unowned picks.
  Rewarded videos (F7): `lib/economy/rewarded_offers.dart` (`watchForCoins`,
  `watchForItem`, `DoubleCoinsButton`), the wallet's shared daily cap and
  per-item video progress; tests fake `AdsService.rewarded`.
- **Tests:** 536 passing, analyze clean (as of 2026-12-20, after F7).
- **Nightly auto-save:** `tool/auto_commit.ps1`, Windows task "BoardGames
  auto-commit" at 23:00 (see CLAUDE.md).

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
  1. DONE (R3, 2026-12-05): `version` is `1.0.0+2` and the signed release
     bundle builds (`flutter build appbundle`).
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
  - **Dice skins (F10, added 2026-12-05):** a `diceStyle` pref (face colour,
    pip colour/shape, edge/shadow). The dice widget reads it, so both games
    get it.
  - "Ready to move" highlight per theme: dashed spinner (current) / pulsing
    glow / bobbing / sweeping arc (user's call, 2026-07).
- **F1 DONE (2026-12-09):** the catalog exists with five free board themes;
  see "Chunk: F1 Themes part 1" in `PLAN_ARCHIVE.md`. Two changes from the
  sketch below: (1) there is no `previewBuilder` on `CosmeticItem`, since the
  catalog stays plain data and `BoardThemePreview(skin:)` draws a board tile
  from the skin itself (F2/F10 can add their own preview widgets); (2) there is
  no `AppPalette` set: a board theme recolours the board and the game screens'
  table, and may force those screens light or dark (`BoardSkin.chrome`), while
  the rest of the app follows the light/dark setting.
- **F2 DONE (2026-12-11), and it changed the model (user decision):** a
  theme bundles board + token design + highlight, and players pick ONLY
  themes. So there are no token/highlight catalog items or prefs, and
  `CosmeticType` was `board | dice`. F11's shop: a Themes tab, not
  Board/Tokens/Effects tabs. Previews:
  `TokenStylePreview`, `HighlightPreview` in `lib/cosmetics/token_previews.dart`.
- **F10 DONE (2026-12-11):** dice joined the bundle too (user decision), so
  `CosmeticType` is now just `board`, and a theme = board + tokens +
  highlight + dice. Preview: `DiceStylePreview` in
  `lib/cosmetics/dice_styles.dart`. See "Chunk: F10 Themes part 3" in
  `PLAN_ARCHIVE.md`.
- **Catalog from day one (so the Economy chunk can lock items later):** a
  data-driven `lib/cosmetics/cosmetic_catalog.dart` with `CosmeticItem { id,
  type (board | token | dice | highlight), name, price, unlock (free | coins |
  ad), previewBuilder }`. Prefs store the equipped item **id** per type, not
  raw colours. In F1/F2/F10 every item is free and unlocked, and the picker
  just lists the catalog, so F11 only has to add owned/locked state on top.
  Unknown or removed ids fall back to the default item.
- Touches (when scoped): `settings_controller.dart` (new prefs + persistence),
  `settings_screen.dart` (pickers), `app_theme.dart` (palette set), both board
  views/token widgets, the dice widget, the new catalog file. Depends on
  nothing else; do after persistence exists (R3a) so choices survive
  relaunch.

### Chunk: Economy — coins, rewards & unlockable cosmetics (FUTURE, requested 2026-12-05)
- Goal (user-requested): an in-game currency plus rewards, used to unlock the
  cosmetics from the Customization chunk: board themes, token/"dot" styles,
  dice skins, highlight animations. Example flow: "watch an ad → get this
  board theme". Purely cosmetic: coins never change game rules or odds.
- **Roadmap split:** F11 = wallet, earning, shop and locks (no ads). F7 =
  rewarded ads on top. Needs F1/F2/F10 first (there must be items to unlock)
  and R3a (persisted prefs).
- **Currency:** one soft currency, working name "coins" (user to confirm the
  name and icon). Stored locally in `shared_preferences` via a new
  `WalletController` (`lib/economy/wallet_controller.dart`): balance, owned
  item ids, equipped id per type, and a ledger of the last N grants for
  debugging. All writes go through `earn(amount, reason)` /
  `spend(itemId)`, which are atomic and never let the balance go negative.
- **Earning (starting numbers, tune later):**
  - Finish a match: +10. Win: +25 extra (scaled by number of opponents).
  - Vs bots only: reduced reward (e.g. half) so bot farming isn't the best
    route. Online wins pay full.
  - Daily login bonus: +20, streak bonus up to day 7 (local date, ignore clock
    tampering, since it's only cosmetics).
  - Rewarded ad (F7): double the match's coins, or a flat +50, max ~5 ads/day.
  - Later idea: achievements (first capture, first win online, 10 wins, …).
- **Spending / unlock paths per item** (`unlock` field in the catalog):
  - `free`: the default board/token/dice, always owned.
  - `coins`: buy for N coins (e.g. 100–500 by rarity).
  - `ad`: unlocked by watching K rewarded ads for that item, with progress
    saved ("2/3 ads watched"). Optional: "try it for one match" with one ad.
  - Shown on the item tile as a lock with price or "▶ x3".
- **UI:**
  - Coin chip on the home screen (taps through to Customize).
  - **Customize screen** (new, from home + Settings): a Themes grid (each
    theme = board + tokens + animation + dice since F2/F10), a grid of
    live previews. States: Equipped / Owned (tap to equip) / Locked (buy or watch).
    Moves the F1/F2/F10 pickers out of Settings into here.
  - Results view: "+35 coins" with a count-up (built in F11), plus the F7
    "Watch an ad: double to +N" full-width button (user picked B).
  - Daily bonus (built in F11): a mid-screen popup, not a toast (user).
- **Rewarded ads (F7):** `RewardedAd` from `google_mobile_ads` (already a
  dependency). A new rewarded unit id in AdMob (USER creates it); debug uses
  Google's test rewarded id like the banner/interstitial already do. Add
  `ads_service.dart` methods `loadRewarded()` / `showRewarded(onReward)`.
  Grant only in `onUserEarnedReward`, never on load or click. If no ad loads,
  show "No video available right now, try later", never a broken button.
  Pre-load one after each use. Keep the post-match interstitial out of the
  way when a rewarded ad was just shown (no ad stacking). Needs the R3e
  consent prompt in place first.
- **Online:** coins are per device. When online, award at match end on each
  device from the replayed log, so no extra DB writes. Whether opponents see
  your token/dice skin in online play is a LATER decision (it needs the
  equipped ids in the room's seat data). For F11, online shows the local
  player's own skin to themselves only.
- **Known limits (accepted for v1):** the wallet is local, so uninstalling
  or clearing data loses coins and unlocks. Anonymous Firebase auth doesn't
  survive reinstall either. Cloud save needs real accounts (Google sign-in),
  which is a later phase if wanted. Local tampering is possible but harmless
  (cosmetics only).
- **Policy notes:** rewarded ads must be opt-in and clearly labelled, with the
  reward stated before the ad plays. Update the privacy policy (R3f) and Play
  data-safety form if anything new is collected (nothing new is planned).
  Real-money purchases (IAP / Play Billing, "remove ads", coin packs) are OUT
  of scope here and would be their own phase with their own policy work.
- **F11 DECISIONS (user, 2026-12-18), replacing the open questions:**
  - Currency: **Coins**. Icon (user, 2026-12-18, from a reference picture):
    a flat gold coin (light rim, two-tone face) with a raised **₹** instead
    of a $. Painted in code (`_CoinPainter` in `lib/economy/coin_widgets.dart`; the ₹ is a
    path, not a font glyph). Close-up: `screenshots/mockups/f11/coin.png`.
  - Themes: **Classic (+ Classic Night) is free; Wood, Neon, Candy and Ocean
    are locked** behind coins.
  - Backdrops **join the shop** as their own tab: None, Oak and Doodles are
    free (Doodles is the default), the rest are cheap.
  - Numbers: **keep the plan's starting numbers above** and tune them later
    (they live in one rules file).
  - Existing players: **whatever is equipped when F11 first runs stays owned
    for good**; everything else locks. A fresh install equips the free
    defaults, so nothing extra is granted.
  - **Reserve some items for ads now**: they show "▶ x3" but stay locked
    until F7 adds rewarded ads. All other locked items cost coins.
  - Shop location: **coin chip on home → Customize screen**, plus a
    "Customize" row in Settings. The theme and backdrop pickers **move out of
    Settings** into Customize.
  - A paid **"remove ads" purchase is wanted later**: a new phase, F23.
- **Starting numbers chosen by Claude within those decisions (not yet seen
  by the user, all in `lib/economy/reward_rules.dart` / the catalog):**
  finish +10; win +25, plus 10 for each opponent after the first; half (rounded
  up) when every opponent is a bot; a forfeit or quit pays nothing. Daily bonus
  20, 25, 30 … up to 50 on day 7 and after; a missed day restarts the streak.
  Theme prices: Wood 150, Candy 250, Ocean 300, Neon 400. Backdrops cost 50
  (Maple, Dense doodles, Big doodles) or 75 (Walnut, Felt, Colour doodles,
  Doodles on oak). Ad-reserved: Constellation and Chalk, 3 ads each.
- **Tests:** `WalletController` unit tests (earn/spend/insufficient funds/
  persistence round-trip/daily bonus across dates/unknown ids), a widget test
  for the Customize screen's lock → buy → equip flow, and a fake ad service so
  the rewarded flow is testable without AdMob.
- Touches: new `lib/economy/` (wallet controller, reward rules), new
  `lib/screens/customize_screen.dart`, `cosmetic_catalog.dart` (unlock data),
  home screen (coin chip), results view (coins earned), `ads_service.dart`
  (F7), `settings_screen.dart` (link to Customize).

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
  Online games have no save/resume. Rematch (F5) keeps the room: the host's
  Rematch sends everyone back to it for the next `Room.round`.
- **Status (2026-12-05): Firebase LIVE, partly verified.** Project
  `board-games-98059` (created via `firebase projects:create`), Anonymous auth
  on, RTDB in `asia-southeast1`
  (`https://board-games-98059-default-rtdb.asia-southeast1.firebasedatabase.app`
  — present in `google-services.json` because the DB was created BEFORE
  `flutterfire configure`; the reverse order leaves the URL out and the app
  would hit the US default). `firebase.json` has a `database.rules` entry and
  `.firebaserc` pins the project, so `firebase deploy --only database` needs no
  `firebase init`. Rules deployed. Config files + fixes COMMITTED (`1d0f619`);
  `online_bootstrap.dart` now passes `DefaultFirebaseOptions.currentPlatform`.
  - VERIFIED Redmi (host) + Pixel 6 emulator (guest): no "Preview only" on
    either; create → join by code → start → 15 Ludo moves synced, identical
    boards, presence for both. Inspect live state with
    `firebase database:get /rooms/<CODE>` (or `/matches/`, `/presence/`).
  - BUG FIXED (device-found): a guest joining by code got "That room code
    doesn't exist." RTDB runs a transaction handler first on the LOCAL cache;
    a device that never read the room sees `null`, and `_mutate` aborted on
    null, so nothing reached the server. Memory backend can't reproduce it.
    `firebase_online_backend.dart` now proposes "no change" on null
    (`Transaction.success(null)`) so the server re-runs the handler with the
    real room; if the room is really gone the rules refuse the null write and
    a server `get()` maps that to "doesn't exist". Same in `leaveRoom`.
    Device-verified only (no Firebase fake in the suite).
  - The emulator is NOT a fair feel test here: Skia on emulated GL over Intel
    UHD, 99th-pct GPU frame ~4.9s — the stalls ate token taps and caused
    duplicate intents. A "die goes black" report is suspected to be the same;
    confirm whether it ever happens on a real phone.
  - Test build: `BoardGames-online-test-profile.apk` (project root + Desktop,
    not committed). PROFILE mode = AOT speed but `kReleaseMode` false →
    Google TEST ads, so no live-ad clicks on test phones.
  - SECOND PHONE FAILED (2026-12-05, 19:12): "can't create or join", nothing
    reached `/rooms`, yet `firebase auth:export` showed it signing in —
    six fresh anonymous accounts in 8s. So auth (a googleapis.com host) worked
    and the database (`*.firebasedatabase.app`) didn't answer. Root cause on
    that phone still UNCONFIRMED (suspect network/DNS blocking the RTDB host —
    test by opening `https://board-games-98059-default-rtdb.asia-southeast1.firebasedatabase.app/.json`
    in its browser: `Permission denied` = reachable). Three app bugs it
    exposed, FIXED: (1) the lobby caught only `OnlineException`, so any raw
    error stopped the spinner and showed NOTHING → now shows
    `OnlineException.unexpected` (+ `debugPrint`), test in
    `lobby_screen_test.dart`; (2) RTDB queues writes forever while it can't
    connect → room transactions now time out after 15s with
    `OnlineException.unreachable` ("Can't reach the game server…");
    (3) the lobby's sign-in-on-open raced the Create/Join sign-in, minting a
    throwaway account per tap → `signIn()` shares the in-flight attempt.
    151 tests pass.
  - The failing phone is a **OnePlus Nord 6, Android 16, OxygenOS**: its
    browser DOES reach the RTDB host (`Permission denied`), yet Create/Join
    just disabled the button. The six accounts mean `signInAnonymously`
    succeeds server-side but never completes in the app — so `signIn()` now
    also has the 15s limit. User declined USB debugging, so the lobby got a
    **test-build-only "Connection check" panel** (`!kReleaseMode` +
    `FirebaseOnlineBackend`): signed in yes/no + uid prefix, live
    `.info/connected` ("Database link: open / NOT open"), and the last
    error's technical `OnlineException.detail` (new optional field; auth /
    database codes and which step timed out). Verified rendering on the Redmi
    (signed in, link open). Test APK rebuilt 2026-12-05 after the
    `currentPlatform` change. Next: screenshot of that panel from the Nord
    after tapping Create. Read it as: "Signed in: no" + an `auth:` timeout
    detail = the native Auth call never returns on that phone (check OxygenOS
    per-app network/battery limits, Private DNS / ad-block VPN, Play
    services up to date); "Signed in: yes" but "Database link: NOT open" =
    the RTDB websocket is blocked there (same DNS/VPN suspects). If the Nord
    can't be fixed from the app side, do the two-phone pass on any other
    phone and record the Nord as a device-specific known issue.
  - The home card still says **PREVIEW** (drop it once two real phones pass).
- **Known limits (by design):** if the host's app dies, the match pauses (no
  host migration). "Left" and "lost connection" both show as away. DB rules
  can't check turn order or move legality (the host's `MatchSync` does), and
  anyone who knows the room code can edit the seat list.
- **Gotchas:** the FlutterFire CLI lives in
  `C:\Users\HP\AppData\Local\Pub\Cache\bin`, which is not on PATH.
  `firebase_database` and `device_info_plus` trigger a Kotlin Gradle Plugin
  deprecation warning (Roadmap F9). Tests: `match_sync_test.dart` plays full
  matches on two engines over one in-memory backend. Follow its patterns.
- **Next:** Roadmap R1 (F5 rematch + emotes are done; their phone check goes with it).

## App-readiness backlog

This is headed to being a shipped app, so track the cross-cutting concerns
that individual feature chunks don't cover. Not blocking early work, but decide
before release.

- [x] Accessibility: turn cue must not be colour-only. The blinking house +
      coloured die are colour cues; red/green players are indistinguishable to
      colourblind users. DONE for Ludo — since F12 each player's *name* is on
      a corner card beside their house, and the active card widens, holds the
      die and shows a status line ("Your roll", "Thinking…"), so the turn
      reads without colour. S&L already shows the turn as text ("X's turn").
- [x] Responsiveness: verified no overflow on both game screens across
      320x568 / 360x640 / 390x844 / 720x360 (landscape) / 768x1024 (tablet) —
      the `Expanded`-based layouts flex fine. Phone portrait looks good.
      Landscape has its own layout since F6 (board in the middle, cards
      either side, ad in the header strip).
- [x] Persistence (see chunk below) — DONE: single-slot save/resume via
      `shared_preferences`, Resume card on home. Device-verified in R2.
- [x] App identity: splash DONE (Phase 6). Launcher icon DONE — plugin-free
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
      DONE (R3): legacy `mipmap-*dpi/ic_launcher.png` + `ic_launcher_round.png`
      regenerated from the die mark, and `version` bumped to `1.0.0+2`.
      NOTE: a RELEASE build (R8-minified) was crashing on launch entirely until
      2026-07-19 — see "Release APK crash-on-launch" below; fixed + verified, so
      release builds are launchable again, just unminified for now.
- [x] Platform targets: Android is the primary target for now (confirmed
      2026-07-10). Web/desktop are future work, not blockers; no iOS planned
      yet. Test on Android emulator/real device going forward, not Chrome.
      Prefer cross-platform packages for new features (storage, haptics, etc.)
      so web/desktop stay viable later without rework.
- [x] Dark mode: app CHROME supports dark via `AppPalette`
      (`ThemeExtension`) + `AppTheme.dark`, switchable in Settings (Phase 5).
      DONE (F1, 2026-12-09): both boards paint from `BoardSkin`, and the
      Classic theme switches to Classic Night (charcoal board) in dark mode.
      (The in-play `TurnBanner` and dice hint are gone from both games
      since F19.)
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

## UI screenshots (local review tool, added 2026-12-05)
`flutter test tool/screenshots` renders every screen to
`screenshots/light/*.png` + `screenshots/dark/*.png` (git-ignored, overwritten
each run, ~40s). Use it to review UI in chat without a phone: regenerate, then
open the PNGs. Phone surface 360x800 dp @2x with a status/gesture bar; scrolling
pages also get a tall `*_full.png`. Lives outside `test/`, so the normal suite
skips it. Fixtures (players, mid-game boards, in-memory rooms) are at the top of
`tool/screenshots/screenshots_test.dart`; add a `shot(...)` per new screen/state.
- Fonts: it loads Roboto + Material Icons from the Flutter SDK. The test engine
  draws any style with NO `fontFamily` as boxes (its fallback can't be
  overridden), so styles that don't inherit from the theme (AppBar title,
  button `textStyle`, board `TextPainter`s) must set
  `fontFamily: AppTextStyles.fontFamily` ('Roboto', Android's default, so no
  on-device change). New standalone styles need it too, or they render as boxes.
- Known gaps: emoji render as a box (no emoji font); ads never load, so the
  banner slot shows its placeholder.
- Board themes (F1): `flutter test tool/screenshots/mockup_board_skins_test.dart`
  then `python tool/screenshots/make_skin_sheets.py` renders every catalog
  board theme on the real Ludo + S&L screens in light and dark mode, plus
  `sheet_ludo.png` / `sheet_snakes.png`, in `screenshots/mockups/board_skins/`.
  Use it to review a new skin before adding it.
- Tokens (F2): `flutter test tool/screenshots/mockup_tokens_test.dart` then
  `sh tool/screenshots/make_token_demos.sh` renders the highlight demos
  (animated GIF + MP4 from the real `TokenPiece` / `LudoBoard`) and the token
  style candidates on the real screens, in `screenshots/mockups/tokens/`.
- Theme loose ends (F15): `flutter test tool/screenshots/mockup_f15_test.dart`
  then `sh tool/screenshots/make_f15_demos.sh` renders six real Candy Ludo
  screens, one per highlight (GIF + MP4, whole and zoomed), and the Neon
  chrome candidates on the real Ludo + S&L screens, in
  `screenshots/mockups/f15/`.
  `make_skin_sheets.py` now takes a folder argument for other sheets.
- Motion (F14): `flutter test tool/screenshots/mockup_f14_test.dart` (~4 min)
  then `sh tool/screenshots/make_f14_demos.sh` renders five 50 fps option
  sheets (dice, moves, enter, home, capture), each the pre-F14 "Now" beside
  the options, plus `real`: the REAL Ludo screen playing a scripted turn
  (capture, yard leap, home burst, die pop). Output: `demo_<sheet>.mp4`,
  `demo_<sheet>_slow.mp4` (half speed) and `.gif` in
  `screenshots/mockups/f14/`. Re-render `real` after changing any motion.
- Backdrops (F17): `flutter test tool/screenshots/backdrop_gallery_test.dart`
  then `python tool/screenshots/make_skin_sheets.py screenshots/mockups/backdrops`
  renders every catalog backdrop on the REAL Ludo + S&L screens (Classic,
  light and dark) and joins them into `sheet_ludo.png` / `sheet_snakes.png`.
  Use it to review a new backdrop before adding it. The main harness has
  `17_ludo_settings_popover`, `18_ludo_backdrop_walnut`, `19_ludo_backdrop_none`
  (its `shot()` takes a `backdrop:`; `_app` adds a `SettingsScope`).
- S&L level with Ludo (F19): `flutter test tool/screenshots/mockup_f19_test.dart`
  (~30 s) then `sh tool/screenshots/make_f19_demos.sh` renders the three
  card-placement options, the fan sheet and the walk/ladder/snake motion
  demo (50 fps frames → MP4 + GIF) to `screenshots/mockups/f19/`. The board
  is the real `SnakeLadderBoardView` with no players; tokens, cards and
  effects are mock widgets drawn over it.
- Dice (F10): `flutter test tool/screenshots/mockup_dice_skins_test.dart`
  renders the dice-skin candidates (three per theme, picked ones in lib/)
  to `screenshots/mockups/dice_skins/<theme>.png`. The board-skins render
  above now draws each theme's real die on the game screens too.
- Bot level picker (F4): `flutter test tool/screenshots/mockup_f4_test.dart`
  renders the three placements on a stand-in setup screen to
  `screenshots/mockups/f4/{light,dark}.png`.
- Pause button + paused view (F20): `flutter test
  tool/screenshots/mockup_f20_test.dart` draws the options over the real game
  screens to `screenshots/mockups/f20/{ludo,snakes}_{light,dark}.png`.
  The pause snakes as built (the real `PauseSnakePainter`, two laps):
  `flutter test tool/screenshots/mockup_f20_snake_test.dart` (~3 min), then
  `sh tool/screenshots/make_f20_demos.sh` → `demo_{snakes_light,ludo_dark}`
  `.{mp4,gif}` in the same folder.
- Themed boards (F21, F22): `flutter test
  tool/screenshots/board_looks_test.dart` (3-8 min) then
  `sh tool/screenshots/make_boards_demos.sh` plays a capture, a bite and a
  climb on the REAL boards in every theme, to
  `screenshots/mockups/boards/<theme>.{mp4,gif,png}` + `all_themes.mp4`.
  The candidate pieces, all picked: `flutter test
  tool/screenshots/mockup_snl_pieces_test.dart`.
- Landscape (F6): `flutter test tool/screenshots/mockup_f6_test.dart`
  (~5 s) renders "Now" (the real screens at 800×360) beside layouts A, B
  and C built from the real board, cards, header, die and ad slot, to
  `screenshots/mockups/f6/{ludo,snakes}_{light,dark}.png`, plus A's card
  sizes to `a_sizes_{ludo,snakes}_{light,dark}.png`.
- Online rematch + emotes (F5): `flutter test tool/screenshots/mockup_f5_test.dart`
  (~5 s) draws the options over the real result view, room screen and an
  online Ludo screen, to `screenshots/mockups/f5/{rematch,emotes}_{light,dark}.png`.
  Emoji come from Windows' `seguiemj.ttf` (loaded as family `Emoji`), so
  mockups can show emoji; the real widgets' own emoji still draw as boxes.
  The main harness has `45_online_result_host`, `46_room_round2`,
  `47_online_emote_bubbles` and `48_online_emote_tray` (the real screens as
  built).
- Not a render, but the same idea: `flutter test tool/sim/bot_levels_test.dart`
  (~20 s) plays 400 matches per pair of bot levels on the real engine and
  prints who won. Run it after changing `chooseLudoToken`.
- Diffing renders: compare as RGB (`.convert('RGB')`). Pillow's `getbbox()`
  on an RGBA difference image only looks at alpha, so it reports identical
  images whatever the colours.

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
