# Ludo & Snakes and Ladders

A Flutter app with a shared board-game engine (dice, turn order, players)
and two pluggable games: Ludo and Snakes & Ladders. Local pass-and-play for
2-4 players; more games/features can be added as new modules under `lib/games/`.

## One-time setup

1. Install the Flutter SDK: https://docs.flutter.dev/get-started/install/windows
   (this also installs Dart). Verify with:
   ```
   flutter doctor
   ```
   Resolve any red items it flags (e.g. Android Studio/SDK, an emulator or a
   physical device with USB debugging enabled).

2. From this folder, generate the platform projects (Android/iOS/etc.) that
   aren't checked in yet — this won't touch the Dart source already here:
   ```
   flutter create .
   ```

3. Fetch dependencies:
   ```
   flutter pub get
   ```

## Run it

```
flutter devices        # confirm an emulator/device is available
flutter run
```

See [RUNNING.md](RUNNING.md) for the full emulator workflow — booting the
emulator on its own, the Quick Boot "it reopens my app" gotcha, viewing the
launcher icon/name, and `flutter install` vs `flutter run`.

## Project layout

- `lib/core/` — shared engine: `Player`, `Dice`, `TurnManager`.
- `lib/games/snake_and_ladder/` — board data, game state, screen.
- `lib/games/ludo/` — token/board model, game state, screen.
- `lib/screens/` — home menu and player name/count setup.
- `lib/widgets/` — shared UI (dice widget).

## Notes on this v1

- Ludo's rules are fully classic: 4 tokens per player, roll a 6 to leave the
  yard, captures on non-safe cells send a token back to the yard, an exact
  roll is needed to reach home, and rolling a 6 (or landing a capture) grants
  an extra turn — a 6 always rolls again, however many come up in a row.
- The Ludo board is rendered as a schematic list of each player's tokens and
  their status rather than the classic pixel-perfect cross board — the logic
  is solid; the visual board is the natural next thing to upgrade once you
  can run and iterate on it locally.
- Snakes & Ladders renders a real 10x10 grid with the classic
  boustrophedon numbering.
