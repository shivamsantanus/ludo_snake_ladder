import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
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

  testWidgets('starting the match moves the room out of the lobby',
      (tester) async {
    await _createRoom(tester);
    await tester.tap(find.text('Add a bot'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start match'));
    await tester.pumpAndSettle();

    expect(find.text('Everyone is in'), findsOneWidget);
    expect(find.text('Start match'), findsNothing);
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
