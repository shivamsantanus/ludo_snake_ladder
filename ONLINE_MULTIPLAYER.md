# Online Multiplayer — Implementation Handoff

**Purpose of this file:** a self-contained brief for implementing online
multiplayer (Phases B–E below) in a **fresh conversation**, without needing the
planning/tracking conversation that wrote it. Give the new conversation this
file plus `PROJECT_PLAN.md` (for the rest of the app's context and
conventions) and it should be able to start Phase B directly.

Snapshot date: 2026-08-08 (Phase B part 1 landed). If this file and
`PROJECT_PLAN.md`'s "Online multiplayer" chunk ever disagree, treat
`PROJECT_PLAN.md` as the source of truth for current status — update both when
you make progress, but that one is checked first each session per this repo's
convention.

---

## Goal

Let people on **different devices** play the same match over the internet —
create/join a room, take turns remotely, see each other's rolls and moves
live. Today the app is **local hotseat only** (all seats share one phone via
`TurnManager`), now joined by **local bots** (seats the computer plays). This
is the biggest remaining feature and spans networking, backend, and UX, so
it's broken into phases. Do NOT try to do it in one pass.

## Current status — what already exists

- **Phase A (networking seam) is DONE.** `lib/core/game_session.dart` defines
  `GameSession` (abstract: `String? localPlayerId` + `isMyTurn(currentPlayerId)`
  = `localPlayerId == null || localPlayerId == currentPlayerId`) and
  `LocalSession` (hotseat: `localPlayerId` always null → every seat may always
  act, bit-for-bit unchanged behaviour). Both `LudoScreen` and
  `SnakeLadderScreen` take a `session` param (default `const LocalSession()`)
  and gate their dice `onRoll` / Ludo board `onTokenTap` on
  `session.isMyTurn(...)`. Tested: `test/game_session_test.dart` (a
  `_FixedSession` fake proves the die enables/disables correctly in both
  screens).
- **Two decisions are already settled with the user — do not re-litigate:**
  1. **Backend: Firebase**, specifically **Realtime Database** (not
     Firestore) — managed sync, presence/disconnect handling, anonymous auth,
     no server to run.
  2. **Authority: host-authoritative.** The room creator's device runs the
     one real, trusted engine instance. Backend security rules restrict
     writes to "only the player whose turn it is, only a legal next-state."
     See Phase C below for exactly how this plays out.
- **Phase B part 1 (backend-agnostic lobby) is DONE (2026-08-08).** Everything
  in Phase B that does *not* need a live Firebase project now exists and is
  tested:
  - `lib/core/online/room.dart` — `Room`, `RoomSeat`, `RoomStatus`,
    `RoomCode`. Seats are kept **contiguous** (0..n-1) so a seat's index is
    its position in the engine roster and its `Player.id` ('p0'..'p3') —
    downstream code can't tell a room-started match from a hotseat one.
    Removing a seat reindexes rather than leaving a hole. All mutators are
    pure (return a new `Room`), so a backend can validate a proposed
    next-state before committing — which is what host-authoritative needs.
    Room codes use an alphabet with no O/0/I/1.
  - `lib/core/online/online_backend.dart` — the `OnlineBackend` interface
    (sign in, create/join, add/remove seat, colours, start, leave,
    `watchRoom` stream) + `OnlineException` with player-readable messages.
    `isNetworked` tells the UI whether this backend actually reaches other
    devices.
  - `lib/core/online/memory_online_backend.dart` — a complete in-memory
    implementation. Used by every test, and by the app's lobby until Firebase
    is configured. `debugSignInAs(uid)` lets ONE instance stand in for several
    devices in a test.
  - `lib/core/online/network_session.dart` — `NetworkSession`, the online
    `GameSession`. `NetworkSession.forUid(room, uid)` builds it from room
    state. `localPlayerId` is deliberately **non-nullable** (narrowing the
    base class's nullable getter) — null would mean "every seat is local".
  - `lib/screens/lobby_screen.dart` — `OnlineLobbyScreen` (name, game, create
    or join by code) and `RoomLobbyScreen` (share code + copy, live seat
    list, host's add-bot/remove/start, guest's waiting state, room-closed
    state).
  - `home_screen.dart` — a "Play online" card, tagged **PREVIEW**.
  - Tests: `online_room_test.dart`, `online_backend_test.dart`,
    `network_session_test.dart`, `lobby_screen_test.dart`. Suite went
    **61 → 119 passing**, analyze clean.
- **Still missing (Phase B part 2):** the Firebase adapter itself — no
  Firebase dependency in `pubspec.yaml`, no `firebase_options.dart`, no
  `google-services.json`. That is the ONLY remaining piece of Phase B, and
  it's blocked on the user prerequisites below. When it lands it is one new
  class implementing `OnlineBackend`; nothing else in the lobby changes.
- **Bot seat authority: SETTLED (2026-08-08) — the host resolves bot seats.**
  A bot owns no device, so if every device resolved bot turns, four phones
  would each roll for it. `NetworkSession.isMyTurn` returns true for a bot
  seat only when `isHost`, and `network_session_test.dart` asserts the
  invariant that **exactly one device claims any given seat's turn**. Bots
  otherwise keep reusing the dice auto-roll + Ludo auto-move-on-idle
  machinery keyed off `Player.isBot`.
- **Known limitation, deliberate:** the host's Start button flips the room to
  `inProgress` and the lobby then shows an "Everyone is in" panel rather than
  launching the match. Launching now would give each device its own
  independent, diverging game — that hand-off is exactly what Phase C builds.

## Foundations to reuse — do NOT rebuild these

- **Serialization already exists.** `Player`, `LudoGame`, `SnakeLadderGame`,
  `BoardLayout`, and `TurnManager` all have `toJson`/`fromJson` (built for the
  local persistence feature). The same envelope that saves to
  `shared_preferences` can be the wire format for syncing state.
- **Pure, testable rule engines.** Games never touch UI/IO directly — they
  mutate state and emit a `Stream<GameEvent>`. Network code can sit *outside*
  the engine: apply a remote move → engine advances → UI + audio/haptics react
  through the SAME event stream already wired up. Little to no rules change
  needed.
- **Deterministic dice.** `Dice` takes an optional `{int? seed}`. Useful for
  tests; for live play see Phase C's replay design below (the host's real
  roll is broadcast and replayed, not re-rolled per device).
- **Cross-platform packages preferred** (existing convention) — keeps
  web/desktop viable later even though Android is the only shipped target now.

## Prerequisites — BLOCKED ON USER, cannot be done headlessly

**See `FIREBASE_SETUP.md` for the step-by-step version with exact commands.**
Short form — the user must, outside this repo:

1. Create a Firebase project in the [Firebase console](https://console.firebase.google.com).
2. Enable **Anonymous** sign-in (Authentication → Sign-in method).
3. Enable **Realtime Database** (not Firestore).
4. ~~Install the Firebase CLI and the FlutterFire CLI~~ — DONE 2026-08-08.
   `firebase-tools` 15.26.0 (npm global) and `flutterfire_cli` 1.4.1. NOTE:
   the FlutterFire CLI landed in `C:\Users\HP\AppData\Local\Pub\Cache\bin`,
   which is **not on PATH** — invoke it by full path
   (`"C:\Users\HP\AppData\Local\Pub\Cache\bin\flutterfire.bat"`) or add that
   directory to PATH.
5. `firebase login`, then run `flutterfire configure` from the project root
   — an **interactive Google login** that generates `lib/firebase_options.dart`
   plus `android/app/google-services.json`. An agent cannot do this step.
6. `firebase deploy --only database` to publish `database.rules.json`.

**Code no longer waits on this.** `resolveOnlineBackend()` falls back to the
in-memory backend when Firebase can't initialize, so the app builds, runs and
tests green either way — the lobby just shows its "Preview only" notice. Steps
1–3, 5 and 6 are what flips it to genuinely networked.

## Phased plan

### Phase B part 1 — lobby, rooms, seats ✅ DONE (2026-08-08)

See "Current status" above for what shipped. Seat kinds were designed
explicitly rather than bolted on: a seat is a bot (`isBot`, no device) or a
human (`occupantUid`), and "local" is *derived per device* (`seat.occupantUid
== myUid`) rather than stored — storing it would have been wrong, since the
same shared room state is read by every device at once.

### Phase B part 2 — the Firebase adapter ✅ CODE DONE (2026-08-08), awaiting console setup

Written and analyzing clean; it cannot be *exercised* until the user finishes
the console steps above.

- `firebase_core` / `firebase_auth` / `firebase_database` in `pubspec.yaml`.
- `lib/core/online/firebase_online_backend.dart` — the full Realtime Database
  implementation. Rooms at `/rooms/<CODE>` stored as `Room.toJson`, so this
  maps calls onto refs rather than introducing a second model. Every mutation
  runs inside `runTransaction` — two people tapping "join" at the same instant
  would otherwise both read a 3-seat room and both write a 4th seat, losing
  one. `_roomFrom` normalizes RTDB's `Map<Object?, Object?>` (and its
  array-as-object seats) back into `Room`, returning null on an unparseable
  payload rather than crashing a watcher.
- `lib/core/online/online_bootstrap.dart` — `resolveOnlineBackend()`, cached,
  initializing Firebase **lazily on first lobby open** (not in `main()`: the
  games must never wait on the network) and falling back to
  `MemoryOnlineBackend` on any failure. This is why the app still builds and
  runs before the console setup exists.
- `database.rules.json` — the security rules, with a header comment stating
  exactly what they do and do NOT guarantee. They enforce: you can only write
  your own uid into a seat (no impersonation), `hostUid` can't change (no room
  takeover), only the host changes `status` or deletes the room, no unknown
  fields. They deliberately DON'T stop someone who knows the room code from
  editing the seat list — acceptable for a casual game, and called out in the
  file so nobody assumes otherwise. **Phase C must add rules for
  `/rooms/<CODE>/actions`** — the `$other: false` guards reject it today.
- REMAINING after console setup: drop the PREVIEW tag on the home card once
  it's confirmed networked on a device.
- **Windows build caveat**: Firebase is a **native plugin**, same class of
  issue as `audioplayers`/`vibration`/`google_mobile_ads` already hit on this
  machine — Developer Mode must be on, `compileSdk` is pinned to 36, Gradle
  home lives on `D:\`. See "Building on this Windows dev machine" in
  `PROJECT_PLAN.md`.

### Phase C — State sync + turn handoff ✅ CODE DONE (2026-12-04)

Built and tested against the in-memory backend; see the Phase C entry in
`PROJECT_PLAN.md`'s "Online multiplayer" chunk for the full list of what
landed, and the gaps handed to Phase D. Two deviations from the plan below:
match traffic lives at **`/matches/<CODE>`** (not `/rooms/<CODE>/actions` —
room transactions rewrite the whole room and would wipe it), and Ludo's
idle/bot auto-pick moved from the engine into `MatchSync` so only the turn
owner's device runs it. Original design notes follow.

Concretely, with host-authoritative:

- The **host's device** holds the one authoritative engine instance and, on
  its own turn, calls `rollDice` / `selectToken` / `rollAndMove` exactly as
  today, using its own real `Dice`.
- A **guest** device, on its own turn, does NOT call the engine directly — it
  sends an intent ("roll", or "select token 2") to the host over Firebase and
  shows a brief waiting state.
- The host executes that action on the real engine (its own randomness — a
  guest never supplies a roll value), then broadcasts the resulting **roll
  value / chosen token id** (not just a state snapshot) to every device.
- Every device — host included, for one consistent code path — replays that
  exact input through its own local engine instance, so the SAME step-by-step
  hop animation and `GameEvent` stream (SFX/haptics) that already exist play
  identically on every phone.
- Needs one small, additive engine change: `rollDice({int? forceRoll})` /
  `rollAndMove({int? forceRoll})` so a replay uses the host's real roll
  instead of calling `dice.roll()` again. (`selectToken` already takes an
  explicit token; the host just needs a "find this seat's token by id"
  lookup for the network message.)
- Enforce "only the active seat may act" via `GameSession.isMyTurn` — already
  wired in Phase A, and `NetworkSession` (Phase B) already implements it
  including the host-drives-bots rule — plus backend security rules
  server-side (defense in depth: the client check is UX, the rules are the
  real enforcement).
- The lobby's Start button currently stops at an "Everyone is in" panel. This
  phase replaces that with the actual hand-off: build the roster from
  `room.players`, the session from `NetworkSession.forUid(room, uid)`, and
  push `LudoScreen`/`SnakeLadderScreen` with both.

### Phase D — Robustness UX ✅ CODE DONE (2026-12-04)

Built and tested against the in-memory backend — presence (with
`.info/connected` re-registration on Firebase), the host covering away
players' turns, rejoin with silent fast-forward catch-up, seats kept for the
whole match, a clear "match has ended" when the host closes the room, and an
`OnlineStatusBar` saying what the match is waiting on. Full detail in the
Phase D entry of `PROJECT_PLAN.md`'s "Online multiplayer" chunk. Known
limit: the host is the single authority, so if the host's app dies the match
waits for the host to return (no host migration). Original notes follow.

- Presence/disconnect ("Waiting for X…").
- Reconnect into an in-progress match — the save/resume machinery
  (`GameStorage`, `toEnvelope`/`fromJson`) generalises to this; don't rebuild
  it.
- A player quitting mid-game.
- **Auto-roll anti-stall for an absent remote player needs NO extra work** —
  Phase A already gates `onRoll` on `isMyTurn`, so a device never arms its
  auto-roll countdown for a seat it doesn't own. Each player's own device is
  naturally the one that auto-rolls for them if they go idle. Confirm this
  still holds once Phase C's network latency is in the picture (a slow
  network round-trip is not the same as a player being idle).
- Loading/error states for network hiccups.

### Phase E — Polish (optional)

Rematch keeps the room, simple chat or emotes, spectators, basic
accounts/persistent identity.

## Touches (files you'll create or edit)

DONE already: `lib/core/online/` (room model, backend interface, in-memory
backend, `NetworkSession`), `lib/screens/lobby_screen.dart`,
`home_screen.dart`'s "Play online" entry.

REMAINING:
- NEW `lib/core/online/firebase_online_backend.dart` — the Realtime Database
  implementation of `OnlineBackend` (Phase B part 2).
- EDIT `lib/screens/lobby_screen.dart` — default to the Firebase backend;
  launch the match on start (Phase C).
- EDIT both game screens — accept the `NetworkSession` (the `session` param
  already exists from Phase A) and wire the `forceRoll` replay path (Phase C).
- EDIT `main.dart` — initialize the Firebase SDK.
- EDIT `pubspec.yaml` — add the Firebase plugin(s).
- EDIT Android config (`AndroidManifest.xml` / `build.gradle.kts`) as the
  Firebase plugin's setup docs require.
- The **engines themselves** (`ludo_game.dart`, `snake_ladder_game.dart`)
  need only the additive `forceRoll` param — that's the payoff of the
  pure-engine + serialization + event-stream design work already done.

## Testing conventions already established (follow these)

- Seeded `Dice(seed: ...)` for deterministic rolls in tests (see
  `test/ludo_extra_turn_test.dart`, `test/ludo_move_animation_test.dart` for
  the "smallest seed whose first roll equals N" pattern).
- Fake `GameSession` subclasses for widget tests (see `_FixedSession` in
  `test/game_session_test.dart`).
- **Inject an `OnlineBackend`** rather than reaching for a global — every
  online screen takes one, so `MemoryOnlineBackend` covers the UI without a
  network. `debugSignInAs(uid)` makes one instance play several devices in a
  single test (see the guest-view cases in `lobby_screen_test.dart`).
- Mutable `Duration` fields on games so tests can zero timing delays
  (`rollRevealDelay`, `stepDelay`, `botMoveDelay`, etc.) — apply the same
  pattern to any new network-latency simulation.
- **Two widget-test traps this feature already hit**, both live in
  `lobby_screen_test.dart` with comments:
  1. The default 800x600 test surface clips these scrolling screens, and a
     `ListView` never builds off-screen children — so a button below the fold
     doesn't just fail to tap, it isn't findable at all. `_useTallScreen`
     sets a 1000x2200 surface.
  2. The guest's "Waiting for <host> to start…" spins a
     `CircularProgressIndicator` forever, so `pumpAndSettle` never returns.
     Use the bounded `_settle` pump (same trick as
     `exit_confirmation_test.dart`).
- Baseline: **150 tests passing, `flutter analyze` clean** (confirmed
  2026-12-04, after Phase D; 141 after Phase C, 119 after Phase B part 1,
  61 before this feature started).
- Two-device tests: `test/match_sync_test.dart` runs a host and a guest
  `MatchSync` against ONE `MemoryOnlineBackend` (pass each its own
  `localUid` — the backend's single `currentUid` can't tell them apart) and
  zeroes engine delays; `settle()` drains the async hops between them.

## Before you start

- **Check `git status`.** As of 2026-08-08 the last commit is `5d1b817`, and
  everything since — Phase A (`game_session.dart`), the bot opponents, the
  per-seat colour picker, and all of Phase B part 1 (`lib/core/online/`,
  `lobby_screen.dart`, four new test files) — is **uncommitted**. Worth
  asking the user to commit before Phase C so there's a clean baseline to
  diff against.
- **Confirm the Firebase prerequisites** (above) are done before writing code
  that imports `firebase_options.dart` — if they aren't, that's the actual
  next task. Everything that could be built without them already has been, so
  there is no longer any backend-agnostic work left to fall back on.
- Run `flutter test && flutter analyze` first to confirm you're starting from
  a green baseline.
- Read `PROJECT_PLAN.md`'s "Online multiplayer" chunk for the latest status
  snapshot in case it has moved since this file was written, and update
  **both** documents as you make progress — tick phases here for narrative
  detail, and keep the `PROJECT_PLAN.md` chunk's status line accurate since
  that's what the rest of the app's tracking reads.
