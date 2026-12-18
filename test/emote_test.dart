import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/emotes.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/emote_feed.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/emotes.dart';

// F5: quick emotes in online matches.

late MemoryOnlineBackend backend;
late Room room;

Future<void> _startRoom(String gameType) async {
  backend = MemoryOnlineBackend(random: Random(5));
  backend.debugSignInAs('host');
  room = await backend.createRoom(gameType: gameType, hostName: 'Hana');
  backend.debugSignInAs('guest');
  await backend.joinRoom(code: room.code, name: 'Gus');
  backend.debugSignInAs('host');
  room = await backend.startMatch(room.code);
}

void main() {
  group('wire format', () {
    test('an emote round-trips; unknown or malformed ones drop', () {
      const e = MatchEmote(uid: 'u', playerId: 'p1', emote: Emote.goodGame);
      final back = MatchEmote.tryParse(e.toJson())!;
      expect(back.emote, Emote.goodGame);
      expect(back.playerId, 'p1');
      expect(back.uid, 'u');
      expect(e.toJson()['emote'], 'gg');
      expect(
          MatchEmote.tryParse({'uid': 'u', 'playerId': 'p1', 'emote': 'kiss'}),
          isNull);
      expect(MatchEmote.tryParse('nope'), isNull);
    });

    test('the set is six emoji and four phrases, with unique ids', () {
      expect(Emote.values.where((e) => !e.phrase), hasLength(6));
      expect(Emote.values.where((e) => e.phrase), hasLength(4));
      expect(Emote.values.map((e) => e.id).toSet(), hasLength(10));
      for (final e in Emote.values) {
        expect(Emote.byId(e.id), e);
      }
    });
  });

  group('EmoteFeed', () {
    setUp(() => _startRoom(GameStorage.ludo));
    tearDown(() => backend.dispose());

    EmoteFeed feed(String uid) => EmoteFeed(
          backend: backend,
          code: room.code,
          localUid: uid,
          localPlayerId: room.seatOf(uid)?.playerId,
          seatOwners: room.seatOwners,
          showFor: const Duration(milliseconds: 60),
          cooldown: const Duration(milliseconds: 120),
        )..start();

    Future<void> wait([int ms = 0]) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    test("shows on the sender's card on every device, then goes", () async {
      final hana = feed('host');
      final gus = feed('guest');
      addTearDown(hana.dispose);
      addTearDown(gus.dispose);

      gus.send(Emote.laugh);
      await wait();
      for (final f in [hana, gus]) {
        expect(f.shownFor('p1')?.emote, Emote.laugh);
        expect(f.shownFor('p0'), isNull);
      }

      await wait(100);
      expect(hana.shownFor('p1'), isNull);
      expect(gus.shownFor('p1'), isNull);
    });

    test('one emote per cooldown from a device', () async {
      final hana = feed('host');
      addTearDown(hana.dispose);

      hana.send(Emote.thumbsUp);
      await wait();
      expect(hana.canSend, isFalse);
      hana.send(Emote.party); // ignored
      await wait();
      expect(hana.shownFor('p0')?.emote, Emote.thumbsUp);
      final first = hana.shownFor('p0')!.serial;

      await wait(150);
      expect(hana.canSend, isTrue);
      hana.send(Emote.party);
      await wait();
      expect(hana.shownFor('p0')!.emote, Emote.party);
      expect(hana.shownFor('p0')!.serial, greaterThan(first));
    });

    test("an emote claiming someone else's seat is dropped", () async {
      final hana = feed('host');
      addTearDown(hana.dispose);

      await backend.sendEmote(room.code,
          const MatchEmote(uid: 'guest', playerId: 'p0', emote: Emote.angry));
      await wait();
      expect(hana.shownFor('p0'), isNull);
    });

    test('emotes sent before a device listens are not replayed', () async {
      final gus = feed('guest');
      addTearDown(gus.dispose);
      gus.send(Emote.wow);
      await wait();

      final late = feed('host');
      addTearDown(late.dispose);
      await wait();
      expect(late.shownFor('p1'), isNull);
    });

    test('a device without a seat cannot send', () async {
      final stranger = feed('stranger');
      addTearDown(stranger.dispose);
      expect(stranger.canSend, isFalse);
    });
  });

  group('on screen', () {
    tearDown(() => backend.dispose());

    testWidgets('Ludo: the header tray sends; the bubble shows on your card',
        (tester) async {
      await tester.runAsync(() => _startRoom(GameStorage.ludo));
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: LudoScreen(
          players: room.players,
          online: OnlineMatch(
              backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
        ),
      ));
      await tester.pump();

      expect(find.byKey(const ValueKey('emote-bubble')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('game-header-emote')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(EmoteTray), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('emote-nice')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(EmoteTray), findsNothing, reason: 'one tap closes');
      final bubble = find.byKey(const ValueKey('emote-bubble'));
      expect(bubble, findsOneWidget);
      expect(find.text('Nice move!'), findsOneWidget);
      // Above Hana's own card (bottom-left on her phone).
      final card = tester.getRect(find.byKey(const ValueKey('ludo-card-red')));
      final b = tester.getRect(bubble);
      expect(b.bottom, lessThanOrEqualTo(card.top + 8));
      expect((b.left - card.left).abs(), lessThan(20));

      // Cooling down: the button is off for a moment.
      final button = tester.widget<IconButton>(
          find.byKey(const ValueKey('game-header-emote')));
      expect(button.onPressed, isNull);

      await tester.pump(const Duration(seconds: 3));
      expect(find.byKey(const ValueKey('emote-bubble')), findsNothing);
      expect(
          tester
              .widget<IconButton>(
                  find.byKey(const ValueKey('game-header-emote')))
              .onPressed,
          isNotNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets("S&L: another player's emote shows on their card",
        (tester) async {
      await tester.runAsync(() => _startRoom(GameStorage.snakeLadder));
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: SnakeLadderScreen(
          players: room.players,
          online: OnlineMatch(
              backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
        ),
      ));
      await tester.pump();

      await tester.runAsync(() => backend.sendEmote(
          room.code,
          const MatchEmote(
              uid: 'guest', playerId: 'p1', emote: Emote.laugh)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('😂'), findsOneWidget);
      // Gus sits top-right in a 2-player game: the bubble hangs below.
      final card = tester.getRect(find.byKey(const ValueKey('snl-card-p1')));
      final b = tester.getRect(find.byKey(const ValueKey('emote-bubble')));
      expect(b.top, greaterThanOrEqualTo(card.bottom - 8));
      expect((b.right - card.right).abs(), lessThan(20));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a local match has no emote button', (tester) async {
      backend = MemoryOnlineBackend();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const LudoScreen(players: [
          Player(id: 'p0', name: 'A', color: AppColors.playerRed),
          Player(id: 'p1', name: 'B', color: AppColors.playerGreen),
        ]),
      ));
      await tester.pump();
      expect(find.byKey(const ValueKey('game-header-emote')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
