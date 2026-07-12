# Sound effects

The `.wav` files here are **placeholder beeps** (synthetic tones) that prove the
audio pipeline works. Replace each with a real clip of the **same name** — short
(ideally < 1s), `.wav`. They wire up automatically via `AudioService`; no code
change needed. (Every free SFX library — Pixabay, Mixkit, Freesound, Zapsplat —
offers WAV downloads. If you only have an `.mp3`, either update the extensions
in `_assets` in `lib/core/audio_service.dart`, or convert it to `.wav`.)

| File | Plays when | Feel |
|---|---|---|
| `capture.wav` | Ludo: a token is sent home (the "faah!" kill) | punchy / comedic |
| `snake.wav` | Snakes & Ladders: slid down a snake | descending "wheee"/hiss |
| `ladder.wav` | Snakes & Ladders: climbed a ladder | rising sparkle |
| `win.wav` | Either game: someone wins | short fanfare |

The event → file mapping lives in `lib/core/audio_service.dart`. To add a new
turning point: add a value to `GameEvent`, emit it from the game, and add a row
to the map here. Keep files small — they're bundled into the app.
