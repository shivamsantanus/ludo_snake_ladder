import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/screens/lobby_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

late MemoryOnlineBackend backend;

/// The default 800x600 test surface clips these scrolling screens, and a
/// ListView never builds its off-screen children — so a button below the fold
/// isn't merely untappable, it doesn't exist to `find` at all. Give the tests
/// a phone-shaped surface tall enough to hold the whole form.
void _useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _openLobby(WidgetTester tester) async {
  _useTallScreen(tester);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: OnlineLobbyScreen(backend: backend),
  ));
  await tester.pumpAndSettle();
}

/// Create a room through the UI and land in the room lobby.
Future<void> _createRoom(WidgetTester tester) async {
  await _openLobby(tester);
  await tester.tap(find.text('Create a room'));
  await tester.pumpAndSettle();
}

/// Bounded pump for the guest view: "Waiting for <host> to start…" spins a
/// CircularProgressIndicator indefinitely, so `pumpAndSettle` would never
/// return. 600ms comfortably covers the route transition. (Same reasoning as
/// `_settle` in exit_confirmation_test.dart.)
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Starting a match opens the board in three hops — the room update rebuilds
/// the lobby, a post-frame callback pushes the board, then the route animates
/// in — so give it a few frames before the bounded [_settle].
Future<void> _settleLaunch(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump();
  }
  await _settle(tester);
}

/// The 5-character code shown on the room screen.
String _visibleCode(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data)
      .whereType<String>();
  return texts.firstWhere(RoomCode.isValid);
}

void main() {
  setUp(() {
    backend = MemoryOnlineBackend(random: Random(3));
    backend.debugSignInAs('host');
  });
  tearDown(() => backend.dispose());

  testWidgets('warns that a non-networked backend reaches nobody',
      (tester) async {
    await _openLobby(tester);
    expect(find.textContaining('Preview only'), findsOneWidget);
  });

  testWidgets('a raw backend error is shown, not silently swallowed',
      (tester) async {
    // Regression (first go-live, 2026-12-05): the lobby only caught
    // OnlineException, so any other failure stopped the spinner and showed
    // nothing — "Create a room" just appeared not to work.
    backend = _ThrowingBackend()..debugSignInAs('host');
    await _createRoom(tester);

    expect(find.text('Share this code'), findsNothing);
    expect(find.textContaining('Something went wrong'), findsOneWidget);
  });

  testWidgets('creating a room shows a shareable code and seats the host',
      (tester) async {
    await _createRoom(tester);

    expect(find.text('Room'), findsOneWidget);
    expect(find.text('Share this code'), findsOneWidget);
    expect(RoomCode.isValid(_visibleCode(tester)), isTrue);
    // The host is seated, tagged, and the roster shows 1 of 4.
    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
  });

  testWidgets('a one-player room cannot start yet', (tester) async {
    await _createRoom(tester);

    expect(find.text('Waiting for one more player'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Waiting for one more player'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('adding a bot fills a seat and enables Start', (tester) async {
    await _createRoom(tester);

    await tester.tap(find.text('Add a bot'));
    await tester.pumpAndSettle();

    expect(find.text('Bot 2'), findsOneWidget);
    expect(find.text('Bot'), findsOneWidget);
    expect(find.text('2 / 4'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Start match'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('starting the match opens the online board for the host',
      (tester) async {
    await _createRoom(tester);
    await tester.tap(find.text('Add a bot'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start match'));
    // The board's die "breathes" forever, so pumpAndSettle would never end.
    await _settleLaunch(tester);

    final screen = tester.widget<LudoScreen>(find.byType(LudoScreen));
    expect(screen.online, isNotNull);
    expect(screen.online!.session.isHost, isTrue);
    expect(screen.players.map((p) => p.name), ['Player 1', 'Bot 2']);
  });

  // F5: rematch keeps the room.
  testWidgets('a rematch comes back to the same room, then a new board',
      (tester) async {
    await _createRoom(tester);
    final code = _visibleCode(tester);
    await tester.tap(find.text('Add a bot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start match'));
    await _settleLaunch(tester);
    expect(find.byType(LudoScreen), findsOneWidget);

    // The bot drops out: Player 1 wins on the spot.
    await backend.publishAction(
        code,
        const MatchAction(
            seq: 0, playerId: 'p1', type: MatchActionType.forfeit, value: 0));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('result-rematch')));
    await _settleLaunch(tester);

    // Back in the same room, not left: round 2 banner, seats kept.
    expect(find.byType(LudoScreen), findsNothing);
    expect(find.byType(RoomLobbyScreen), findsOneWidget);
    expect(_visibleCode(tester), code);
    expect(find.text('Round 2'), findsOneWidget);
    expect(
        find.text('Player 1 won round 1. Change colours or bots, then start.'),
        findsOneWidget);
    expect(find.text('Bot 2'), findsOneWidget);

    await tester.tap(find.text('Start match'));
    await _settleLaunch(tester);
    final screen = tester.widget<LudoScreen>(find.byType(LudoScreen));
    expect(screen.online!.room.round, 2);
    expect(screen.online!.room.status, RoomStatus.inProgress);
  });

  testWidgets('a guest is taken to the board when the host starts',
      (tester) async {
    backend.debugSignInAs('host');
    final room =
        await backend.createRoom(gameType: GameStorage.snakeLadder, hostName: 'Alice');
    backend.debugSignInAs('guest');

    await _openLobby(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'ROOM CODE'), room.code);
    await tester.tap(find.text('Join room'));
    await _settle(tester);
    expect(find.textContaining('Waiting for Alice to start'), findsOneWidget);

    backend.debugSignInAs('host');
    await backend.startMatch(room.code);
    backend.debugSignInAs('guest');
    await _settleLaunch(tester);

    final screen =
        tester.widget<SnakeLadderScreen>(find.byType(SnakeLadderScreen));
    expect(screen.online!.session.isHost, isFalse);
    expect(screen.online!.session.localPlayerId, 'p1');
  });

  testWidgets('a remote player joining appears in the seat list live',
      (tester) async {
    await _createRoom(tester);
    final code = _visibleCode(tester);

    // Another device joins the same room while this screen is watching.
    backend.debugSignInAs('guest');
    await backend.joinRoom(code: code, name: 'Bob');
    backend.debugSignInAs('host');
    await tester.pumpAndSettle();

    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('2 / 4'), findsOneWidget);
  });

  testWidgets('a malformed room code is rejected before hitting the backend',
      (tester) async {
    await _openLobby(tester);

    await tester.enterText(find.widgetWithText(TextField, 'ROOM CODE'), 'AB');
    await tester.tap(find.text('Join room'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5 letters and numbers'), findsOneWidget);
    expect(find.text('Room'), findsNothing);
  });

  testWidgets('joining an unknown room surfaces the backend error',
      (tester) async {
    await _openLobby(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'ROOM CODE'), 'ZZZZZ');
    await tester.tap(find.text('Join room'));
    await tester.pumpAndSettle();

    expect(find.textContaining("doesn't exist"), findsOneWidget);
  });

  testWidgets('the guest view waits for the host instead of showing Start',
      (tester) async {
    // Host sets up a room on another device.
    final room = await backend.createRoom(gameType: 'ludo', hostName: 'Alice');
    backend.debugSignInAs('guest');

    await _openLobby(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'ROOM CODE'), room.code);
    await tester.tap(find.text('Join room'));
    await _settle(tester);

    expect(find.textContaining('Waiting for Alice to start'), findsOneWidget);
    expect(find.text('Start match'), findsNothing);
    expect(find.text('Add a bot'), findsNothing);
  });

  testWidgets('the room closing tells whoever is still watching',
      (tester) async {
    final room = await backend.createRoom(gameType: 'ludo', hostName: 'Alice');
    backend.debugSignInAs('guest');
    await _openLobby(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'ROOM CODE'), room.code);
    await tester.tap(find.text('Join room'));
    await _settle(tester);

    // The host closes the room out from under the guest.
    backend.debugSignInAs('host');
    await backend.leaveRoom(room.code);
    backend.debugSignInAs('guest');
    await _settle(tester);

    expect(find.text('This room has closed'), findsOneWidget);
  });
}

/// A backend whose room creation fails with something other than an
/// [OnlineException] — standing in for an untranslated Firebase error.
class _ThrowingBackend extends MemoryOnlineBackend {
  @override
  Future<Room> createRoom({
    required String gameType,
    required String hostName,
  }) =>
      Future.error(StateError('raw platform failure'));
}
