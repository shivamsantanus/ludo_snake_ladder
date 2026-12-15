# Sound effects and music

Every clip wires up through `lib/core/audio_service.dart` (`AudioService.clips`,
event -> file) and `lib/core/music_service.dart` (the music). To replace one,
drop a file with the **same name** here; no code change needed. Keep effects
short (ideally < 1 s) and small, since they're bundled into the app.

The F3 clips and the music are synthesised by `tool/audio/make_sounds.py`
(run it from the repo root to rebuild them). capture/snake/ladder/win are the
earlier clips (`original/` holds their unedited versions; that folder isn't
bundled).

| File | Plays when |
|---|---|
| `roll.wav` | Either game: the die is rolled |
| `step.wav` | Either game: a token hops one square (quiet) |
| `token_out.wav` | Ludo: out of the yard on a 6 · S&L: out of the start house on a 1 |
| `token_home.wav` | Ludo: a token reaches the centre |
| `bonus.wav` | The gold burst: Ludo rolled a 6, S&L rolled a 1 |
| `capture.wav` | Ludo: a token is sent back to its yard |
| `snake.wav` | Snakes & Ladders: down a snake (fades out as the token lands) |
| `ladder.wav` | Snakes & Ladders: up a ladder (fades out as the token lands) |
| `placed.wav` | A player takes a place (1st, 2nd, ...) and the rest play on |
| `win.wav` | Either game: the match is won |
| `music.mp3` | Looping background music on the game screens |

To add a new moment: add a value to `GameEvent`, emit it from the game, and
add it to `AudioService.clips` and `HapticsService.patterns` (a test checks
every event has both).
