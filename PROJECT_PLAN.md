# Project Plan — Ludo & Snakes and Ladders

Status legend: `[ ]` todo · `[~]` in progress · `[x]` done

## Done
- [x] Shared engine: `Player`, `Dice`, `TurnManager` (`lib/core/`)
- [x] Snakes & Ladders: full rules + real 10x10 boustrophedon grid UI (`lib/games/snake_and_ladder/`)
- [x] Ludo: full classic rules engine — 4 tokens/player, roll-6-to-leave-yard,
      captures, safe cells, exact-roll-to-finish, extra turn on 6/capture,
      three-6s forfeits (`lib/games/ludo/ludo_game.dart`, `ludo_models.dart`)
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
- [ ] **Phase 7 — How-to-play / rules** (new, optional). Per-game rules cards.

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
- CAVEAT (Ludo multi-token): auto-roll only covers the *dice*. After a Ludo roll
  that leaves >1 movable token, the die goes inert and the player must still tap
  a token — auto-roll won't pick one (single-choice moves already auto-resolve
  in `LudoGame`). Auto-selecting a token on timeout would be a separate feature;
  raise with the user if wanted.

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
    advances. New `isResolving` flag blocks a fresh roll during the pause (the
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
- NOT DONE / see future chunk below: no real ad network is wired — it's a
  placeholder box.

### Chunk: Real ads via AdMob (FUTURE, requested 2026-07-13)
- Goal: fill the existing top `AdBannerSlot` with a live **banner** ad, and
  optionally show ONE **interstitial** at a natural break (after a match ends —
  never mid-game). No other ad formats for now; no mid-game popups.
- Key facts (settled with user): apps use **Google AdMob**, not AdSense (AdSense
  = websites). Banner = a fixed inline space we own → no popup, shows throughout.
  Interstitial = full-screen but only fires when OUR code triggers it. We control
  format/placement/timing; Google chooses the creative + handles the auction.
- Likely shape when scoped:
  - Add `google_mobile_ads` to `pubspec.yaml`; put the AdMob **app ID** in
    `AndroidManifest.xml`; `MobileAds.instance.initialize()` in `main.dart`.
  - A small `lib/core/ads_service.dart` (load/dispose banner + interstitial,
    respect a future "remove ads" / settings flag). Feed the loaded `AdWidget`
    into `AdBannerSlot(child: ...)` — the slot already supports it.
  - Fire an interstitial from the game screens' winner branch (before
    showing `GameResultView`), rate-limited so it doesn't show every single game.
  - Use Google **test ad unit IDs** in debug (showing real ads to yourself =
    policy strike). Real unit IDs from the user's AdMob account for release.
- BLOCKED ON USER: needs an AdMob account, the app registered, and real app/unit
  IDs before it can ship. `google_mobile_ads` is a native plugin → same Windows
  build caveats as audioplayers/vibration (Developer Mode, SDK 36, D:\ caches).
- Depends on nothing else; the placeholder slot is already in place to host it.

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
- REMAINING / follow-ups:
  - Broaden coverage later ("every event": dice roll, move, extra turn,
    token-home, forfeit) and add haptics on the same events (backlog below).
  - Optional: **deluxe slide audio** — instead of the short contact accent, play
    a longer whoosh that runs for the whole (now variable-length) slide and stop
    it exactly on arrival. Deferred; the accent + proportional slide reads well.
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
      REMAINING: the legacy raster `mipmap-*dpi/ic_launcher.png` files are still
      the default Flutter logo (only used on API < 26 — adaptive covers 26+);
      regenerate them for full coverage. Also bump `version` before release.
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
      screen; possibly AI opponents (currently local hotseat only). SFX +
      haptics pipeline DONE for the key moments (capture/snake/ladder/win — see
      "Sound effects + haptics" chunk). Haptics fully functional (built-in
      `HapticFeedback`); SFX needs real audio files dropped in. Both need
      on-device verify. Broader event coverage and AI opponents still open.
      Settings screen done (Phase 5).
- [ ] Run on a real device/emulator before release — captures so far are
      rendered frames, not an interactive run.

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
  `Done` list for background) and implement it without pulling in context
  from another chunk. When adding a new chunk, keep it that way — call out
  exactly which files it touches and confirm it has no dependency on other
  open chunks.
