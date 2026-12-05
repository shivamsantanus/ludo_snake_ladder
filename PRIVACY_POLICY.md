# Privacy Policy — Board Games (Ludo & Snakes and Ladders)

<!--
  DRAFT for the developer. Before publishing:
  1. Replace every [BRACKETED] placeholder.
  2. Host this text at a public URL (GitHub Pages, Google Sites, your own
     domain). Play Console needs that URL in the store listing and in the
     data-safety form.
  3. Keep it in step with the app: update it (and the Play data-safety form)
     whenever an SDK or a new kind of data is added.
  Delete this comment block from the published copy.
-->

**Effective date:** [DATE, e.g. 1 January 2027]

This policy explains what information the **Board Games** app ("the app",
Android package `com.tristech.boardgames`), published by **[DEVELOPER NAME]**
("we", "us"), collects, why, and the choices you have.

## The short version

- You don't create an account, and we never ask for your name, email, phone
  number, contacts, photos or location.
- Your settings and any saved game stay **on your device**.
- The app shows **ads from Google AdMob**. AdMob collects device information
  to show and measure ads. In the EEA, the UK and Switzerland you are asked
  for consent first, and you can change your choice at any time in
  **Settings → Privacy choices (ads)**.
- **Online play** uses Google Firebase. It gives your device a random,
  anonymous ID and stores the game room you play in.
- We don't sell your information.

## Information stored only on your device

| What | Why |
|---|---|
| Settings (light/dark theme, sound, vibration) | To remember your preferences |
| One saved, unfinished local game | So you can resume it later |
| The last online room code you used | To pre-fill the rejoin box |

This information never leaves your device. Uninstalling the app, or clearing
its data in Android settings, deletes it.

## Advertising (Google AdMob)

The app shows banner ads and an occasional full-screen ad between matches,
served by Google AdMob (Google LLC). To show, cap, measure and (where allowed)
personalise ads, and to prevent fraud, the Google Mobile Ads SDK may collect:

- your device's **advertising ID**, and app-set ID,
- your **IP address**, which can indicate approximate location,
- device and app information (model, OS version, language, app version),
- ad interactions (which ads were shown and tapped), and diagnostic data.

**Consent:** if you are in the European Economic Area, the United Kingdom or
Switzerland, the app shows Google's consent form before any ad is requested.
You can accept, refuse, or choose by purpose, and you can change your choice
later in **Settings → Privacy choices (ads)**. If you refuse, you may still see
non-personalised or limited ads.

**Opting out elsewhere:** you can reset or delete your advertising ID, or opt
out of ad personalisation, in Android **Settings → Google → Ads** (or
**Settings → Privacy → Ads**, depending on your phone).

How Google uses this information:
<https://policies.google.com/technologies/partner-sites>.
Google's privacy policy: <https://policies.google.com/privacy>.

## Online play (Google Firebase)

Online play is optional. When you open the online lobby, the app uses
Google Firebase (Google LLC):

- **Firebase Anonymous Authentication** gives your device a random user ID.
  It is not linked to your name, email or Google account. Firebase may also
  process your IP address and device information to run and secure the
  service.
- **Firebase Realtime Database** stores each game room: the room code, the
  display names typed in for each seat (for example "Player 1", or whatever
  you enter), seat colours, which seats are bots, and the moves of the match.
  Anyone who joins the same room with its code can see this.
  Our servers are in Singapore (`asia-southeast1`).
- When the host closes a room, its data is deleted. Rooms that are abandoned
  without being closed may stay until we clean them up.

Don't type your real full name or other personal information as a display
name. Firebase privacy information: <https://firebase.google.com/support/privacy>.

## What we don't do

- We don't sell or rent your information.
- We don't use analytics or tracking SDKs beyond what AdMob and Firebase need
  to work, as described above.
- We don't request access to your contacts, camera, microphone, photos, files
  or precise location.

## Data retention and deletion

- **On-device data:** deleted when you uninstall the app or clear its data.
- **Anonymous Firebase ID and room data:** you can ask us to delete them by
  emailing **[CONTACT EMAIL]**. Because the ID is anonymous, tell us the room
  codes you used and roughly when, so we can find the data.
- **Advertising data:** held by Google under its own policies (see the links
  above). You can reset your advertising ID at any time.

## Children

[CHOOSE ONE, to match the target audience you declare in Play Console:]

[OPTION A — general audience:] The app is not directed at children under 13
(or the minimum age in your country), and we do not knowingly collect personal
information from them. If you believe a child has used online play and want
that data removed, contact us at the email below.

[OPTION B — includes children:] If you choose a target audience that includes
children, Google Play's Families Policy applies. The app's ad and Firebase
setup must change first (child-directed ad requests, Families-certified ad
SDKs). Rewrite this section after that is done.

## Security

Data sent to Google's services is encrypted in transit (HTTPS/TLS). Room data
is protected by database rules that only let signed-in app users read and
write rooms.

## Changes to this policy

If this policy changes, we'll update the effective date above and post the
new version at this address. Big changes will also be noted in the app's
store listing.

## Contact

[DEVELOPER NAME] — **[CONTACT EMAIL]**
