# Play Console answers: v1.0.0 (online play hidden)

Copy each value into the matching Play Console field. Google's rules checked
2026-12-23. If online play is switched on, redo "Data safety" and
"Content rating" first (see the end).

## Create app

| Field | Value |
|---|---|
| App name | Ludo & Snakes and Ladders |
| Package | `com.tristech.boardgames` |
| Default language | English |
| App or game | Game |
| Free or paid | Free (can't be changed to paid later) |

## Store listing

**Short description** (max 80)

```
Play Ludo and Snakes & Ladders offline with friends on one phone or against bots
```

**Full description** (max 4,000)

```
Two classic board games in one app. Pass one phone around with family and friends, or play against bots. No account needed, and you can play without an internet connection.

LUDO
Race all four of your tokens around the board and safely home. Roll a 6 to leave the yard, capture other tokens to send them back, and shelter on the starred safe cells. A 6, a capture or a token reaching home earns another roll.

SNAKES & LADDERS
Travel from square 1 to square 100. Ride the ladders up, avoid the snakes, and land exactly on 100 to win.

FEATURES
• 2 to 4 players on one device
• Bots with selectable difficulty
• Resume an unfinished game later
• Board themes including Classic, Wood, Neon, Candy and Ocean, each with its own look
• Backgrounds to unlock for the game table
• Coins from playing and a daily bonus, used to unlock themes and backgrounds
• Light and dark mode
• Portrait and landscape play
• How to Play guides for both games

Coins are an in-game reward only. They can't be bought and have no cash value.

The app contains ads. Some optional rewards are offered for watching a video.
```

| Field | Value |
|---|---|
| Category | Board |
| Contact email | shivam.tristech@outlook.com |
| Website | https://shivamsantanus.github.io |
| Privacy policy | https://shivamsantanus.github.io/privacy-policy/ |

**Graphics**

- App icon: `store/play_icon_512.png` (ready)
- Feature graphic: `store/graphics/feature_graphic.png` (1024 x 500)
- Phone screenshots: `store/graphics/01_ludo.png` to `06_ocean_snakes.png`, in
  that order (1080 x 1920)
- To redraw them: `flutter test tool/screenshots/store_graphics_test.dart`, then
  `python tool/screenshots/flatten_store_graphics.py`

## App content

| Form | Answer |
|---|---|
| Ads | Yes, contains ads |
| App access | All functionality available without special access |
| Target audience | 13-15, 16-17, 18 and over. No age group under 13 |
| Advertising ID | Yes, used. Purposes: advertising, analytics, fraud prevention |
| Government app / financial features / health features / news app | No to each |

### Content rating

Category: Game. Expected answers: No to violence, fear, sexual content,
language, drugs, and gambling. The dice only move tokens: nothing is staked,
and coins can't be bought or cashed out. No digital purchases, no user
interaction or shared content, and no location sharing between users.
Answer each question as worded on screen.

### Data safety

- Collects or shares user data: **Yes** (through the Google Mobile Ads SDK)
- Encrypted in transit: **Yes**
- Account creation: **None**

Mark each type below as **collected and shared**, for **advertising or
marketing**, **analytics**, and **fraud prevention, security and compliance**.

| Category | Data type | Source in the ads SDK |
|---|---|---|
| Location | Approximate location | Estimated from the IP address |
| App activity | App interactions | App launches, taps, video views |
| App info and performance | Crash logs | Diagnostics |
| App info and performance | Diagnostics | Launch time, hang rate, energy use |
| Device or other IDs | Device or other IDs | Advertising ID, app set ID |

Collection is not optional for these. Settings, coins and saved games stay on
the device, so they are not declared.

Source: https://developers.google.com/admob/android/privacy/play-data-disclosure

## Release order

1. Internal testing: upload the `.aab` and install it from Play on your own phone.
2. Closed testing: at least 12 testers opted in for 14 days in a row. Invite
   more than 12, because someone who leaves stops counting. Internal testers
   don't count unless they also join the closed test.
3. Dashboard > Apply for production. Google asks how testers were recruited,
   what they used, what feedback they gave and what changed, so keep notes.
   Review usually takes seven days or less.
4. Once live: link the app to its Play listing in AdMob.

**Release notes, 1.0.0**

```
First release: Ludo and Snakes & Ladders for 2 to 4 players on one phone, or against bots.
```

## When online play is switched on

Add Firebase to Data safety (anonymous user ID, display names, room contents),
answer Yes to user interaction in Content rating, and update the descriptions.
