// F18: 2 players on opposite corners, everyone in their own colour, and each
// device's own player in the bottom-left yard.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/core/player_colors.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_view.dart';
import 'package:ludo_snake_ladder/screens/lobby_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _red = AppColors.playerRed;
const _green = AppColors.playerGreen;
const _amber = AppColors.playerAmber;
const _blue = AppColors.playerBlue;

List<Player> _players(List<Color> colors, {Set<int> bots = const {}}) => [
      for (var i = 0; i < colors.length; i++)
        Player(
            id: 'p$i',
            name: 'P${i + 1}',
            color: colors[i],
            isBot: bots.contains(i)),
    ];

Finder _card(LudoColor seat) => find.byKey(ValueKey('ludo-card-${seat.name}'));

void _phone(WidgetTester tester, [Size size = const Size(393, 851)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('seats', () {
    test('2 players take opposite corners; 3 and 4 fill in order', () {
      expect(LudoGame.seatsFor(2), [LudoColor.red, LudoColor.yellow]);
      expect(LudoGame.seatsFor(3),
          [LudoColor.red, LudoColor.green, LudoColor.yellow]);
      expect(LudoGame.seatsFor(4), LudoColor.values);

      final game = LudoGame(_players([_red, _green]));
      expect(game.playerColors, {'p0': LudoColor.red, 'p1': LudoColor.yellow});
      expect(game.tokens['p1']!.every((t) => t.color == LudoColor.yellow),
          isTrue);
      game.dispose();
    });
  });

  group('resolvePlayerColors', () {
    test('distinct picks are kept', () {
      expect(resolvePlayerColors([_blue, _red, _green], me: 1),
          [_blue, _red, _green]);
    });

    test('my pick wins a clash; the other gets the first free colour', () {
      // Both picked red. Seat 1's own phone keeps seat 1 red.
      expect(resolvePlayerColors([_red, _red], me: 1), [_green, _red]);
      // Seat 0's phone keeps seat 0 red.
      expect(resolvePlayerColors([_red, _red], me: 0), [_red, _green]);
    });

    test("a clash never takes a colour somebody else picked", () {
      // Seats 0 and 1 picked red, seat 2 green, seat 3 amber: the loser of
      // the clash gets blue, the only colour nobody picked.
      expect(resolvePlayerColors([_red, _red, _green, _amber], me: 0),
          [_red, _blue, _green, _amber]);
    });

    test('between two others, the earlier seat keeps the colour', () {
      expect(resolvePlayerColors([_blue, _red, _red], me: 0),
          [_blue, _red, _green]);
    });

    test('a colour from outside the palette gets a free one', () {
      final seen = resolvePlayerColors([Colors.pink, _red], me: 0);
      expect(seen, [_green, _red]);
    });
  });

  group('LudoView', () {
    test('my seat is bottom-left, whichever seat it is', () {
      final players = _players([_red, _green, _amber, _blue]);
      final seats = {
        for (var i = 0; i < 4; i++) 'p$i': LudoColor.values[i],
      };
      for (var i = 0; i < 4; i++) {
        final view = LudoView.forMatch(players, seats, me: 'p$i');
        expect(view.cornerOf(LudoColor.values[i]), Alignment.bottomLeft);
        expect(view.seatAt(Alignment.bottomLeft), LudoColor.values[i]);
        // The seats still go round clockwise.
        expect(view.cornerOf(LudoColor.values[(i + 1) % 4]), Alignment.topLeft);
        expect(
            view.cornerOf(LudoColor.values[(i + 2) % 4]), Alignment.topRight);
      }
    });

    test('2 players: me bottom-left, the other top-right', () {
      final players = _players([_red, _green]);
      final seats = {'p0': LudoColor.red, 'p1': LudoColor.yellow};
      final mine = LudoView.forMatch(players, seats, me: 'p0');
      expect(mine.cornerOf(LudoColor.red), Alignment.bottomLeft);
      expect(mine.cornerOf(LudoColor.yellow), Alignment.topRight);
      final theirs = LudoView.forMatch(players, seats, me: 'p1');
      expect(theirs.cornerOf(LudoColor.yellow), Alignment.bottomLeft);
      expect(theirs.cornerOf(LudoColor.red), Alignment.topRight);
    });

    test('a shared phone: the first human is bottom-left', () {
      final seats = {'p0': LudoColor.red, 'p1': LudoColor.yellow};
      final humans = LudoView.forMatch(_players([_red, _green]), seats);
      expect(humans.cornerOf(LudoColor.red), Alignment.bottomLeft);
      final botFirst =
          LudoView.forMatch(_players([_red, _green], bots: {0}), seats);
      expect(botFirst.cornerOf(LudoColor.yellow), Alignment.bottomLeft);
    });

    test('a seat is painted in its player\'s pick; all four stay distinct',
        () {
      // Player 1 (red seat) picked blue, player 2 (yellow seat) picked red.
      final view = LudoView.forMatch(_players([_blue, _red]),
          const {'p0': LudoColor.red, 'p1': LudoColor.yellow});
      expect(view.paintOf(LudoColor.red), LudoColor.blue);
      expect(view.paintOf(LudoColor.yellow), LudoColor.red);
      expect({for (final s in LudoColor.values) view.paintOf(s)}.length, 4);
    });

    test('turning moves a point with the board', () {
      const quarter = LudoView(quarterTurns: 1); // clockwise
      expect(quarter.turn(const Offset(3, 3)), const Offset(12, 3));
      expect(quarter.turnDir(const Offset(1, 0)), const Offset(0, 1));
      expect(LudoView.standard.turn(const Offset(3, 3)), const Offset(3, 3));
      const half = LudoView(quarterTurns: 2);
      expect(half.turn(const Offset(2, 11)), const Offset(13, 4));
    });
  });

  group('board', () {
    testWidgets('a turned board shows each token in its turned yard',
        (tester) async {
      final game = LudoGame(_players([_blue, _red]));
      final view = LudoView.forMatch(game.players, game.playerColors);
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 450,
            child: LudoBoard(game: game, onTokenTap: (_) {}, view: view),
          ),
        ),
      ));
      final centre = tester.getCenter(find.byType(LudoBoard));
      for (var i = 0; i < 4; i++) {
        final mine = tester.getCenter(find.byKey(ValueKey('red-$i')));
        expect(mine.dx, lessThan(centre.dx), reason: 'left');
        expect(mine.dy, greaterThan(centre.dy), reason: 'bottom');
        final theirs = tester.getCenter(find.byKey(ValueKey('yellow-$i')));
        expect(theirs.dx, greaterThan(centre.dx), reason: 'right');
        expect(theirs.dy, lessThan(centre.dy), reason: 'top');
      }
      expect(tester.takeException(), isNull);
      await _close(tester);
      game.dispose();
    });
  });

  group('screen', () {
    testWidgets('2 players: my card under the board on the left, in my '
        'colour; the other above on the right', (tester) async {
      _phone(tester);
      final players = _players([_blue, _red]);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: LudoScreen(players: players),
      ));
      await tester.pump();

      final board = tester.getRect(find.byType(LudoBoard));
      final mine = tester.getRect(_card(LudoColor.red));
      final theirs = tester.getRect(_card(LudoColor.yellow));
      expect(mine.top, greaterThan(board.bottom));
      expect(mine.left, closeTo(board.left, 0.01));
      expect(theirs.bottom, lessThan(board.top));
      expect(theirs.right, closeTo(board.right, 0.01));
      // One card a row, each with the larger (3:2) share.
      expect(mine.width, closeTo(theirs.width, 0.01));
      expect(mine.width, closeTo((board.width - 10) * 3 / 5, 0.01));

      // Colours are the players' picks, not the seats'.
      LudoPlayerCard card(LudoColor seat) =>
          tester.widget<LudoPlayerCard>(_card(seat));
      expect(card(LudoColor.red).color, LudoColor.blue.color);
      expect(card(LudoColor.yellow).color, LudoColor.red.color);
      expect(card(LudoColor.red).dieOnRight, isTrue);
      expect(card(LudoColor.yellow).dieOnRight, isFalse);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('4 players: player 1 bottom-left, the rest clockwise',
        (tester) async {
      _phone(tester);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: LudoScreen(players: _players([_red, _green, _amber, _blue])),
      ));
      await tester.pump();
      final board = tester.getRect(find.byType(LudoBoard));
      Offset at(LudoColor seat) => tester.getCenter(_card(seat));
      expect(at(LudoColor.red).dy, greaterThan(board.bottom));
      expect(at(LudoColor.red).dx, lessThan(board.center.dx));
      expect(at(LudoColor.green).dy, lessThan(board.top));
      expect(at(LudoColor.green).dx, lessThan(board.center.dx));
      expect(at(LudoColor.yellow).dy, lessThan(board.top));
      expect(at(LudoColor.yellow).dx, greaterThan(board.center.dx));
      expect(at(LudoColor.blue).dy, greaterThan(board.bottom));
      expect(at(LudoColor.blue).dx, greaterThan(board.center.dx));
      await _close(tester);
    });
  });

  group('online', () {
    late MemoryOnlineBackend backend;
    late Room room;

    Future<void> open({bool start = false}) async {
      backend = MemoryOnlineBackend(random: Random(5));
      backend.debugSignInAs('host');
      room = await backend.createRoom(
          gameType: GameStorage.ludo, hostName: 'Hana');
      backend.debugSignInAs('guest');
      room = await backend.joinRoom(code: room.code, name: 'Gus');
      if (start) {
        // The guest picks the host's colour, then the host starts.
        room = await backend.setSeatColor(
            room.code, 1, room.seats[0].colorValue);
        backend.debugSignInAs('host');
        room = await backend.startMatch(room.code);
      }
    }

    tearDown(() => backend.dispose());

    testWidgets('your seat has a colour row; picking a taken colour is fine',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(open);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: RoomLobbyScreen(backend: backend, code: room.code),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // One row, on the guest's own seat only.
      expect(find.text('Your colour'), findsOneWidget);
      final hostPick = room.seats[0].colorValue;
      final at = Room.palette.indexOf(hostPick);
      await tester.tap(find.byKey(ValueKey('seat-colour-$at')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final now = (await tester.runAsync(
          () => backend.watchRoom(room.code).first))!;
      expect(now.seats[1].colorValue, hostPick);
      expect(now.seats[0].colorValue, hostPick, reason: 'the host keeps it');
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('each phone: own player bottom-left in their pick, the '
        'clashing player in a free colour', (tester) async {
      _phone(tester);
      await tester.runAsync(() => open(start: true));
      final pick = AppColors.players.indexOf(Color(room.seats[0].colorValue));

      for (final (uid, seat, other) in [
        ('host', LudoColor.red, LudoColor.yellow),
        ('guest', LudoColor.yellow, LudoColor.red),
      ]) {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: LudoScreen(
            key: ValueKey(uid),
            players: room.playersAsSeenBy(uid),
            online: OnlineMatch(backend: backend, room: room, uid: uid),
          ),
        ));
        await tester.pump();
        final board = tester.getRect(find.byType(LudoBoard));
        final mine = tester.getRect(_card(seat));
        expect(mine.top, greaterThan(board.bottom), reason: '$uid: below');
        expect(mine.left, closeTo(board.left, 0.01), reason: '$uid: left');
        expect(tester.getRect(_card(other)).bottom, lessThan(board.top));
        expect(tester.widget<LudoPlayerCard>(_card(seat)).color,
            LudoColor.values[pick].color,
            reason: '$uid sees their own pick');
        expect(tester.widget<LudoPlayerCard>(_card(other)).color,
            isNot(LudoColor.values[pick].color));
        await _close(tester);
      }
    });
  });
}
