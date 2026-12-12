import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// F17 — the game screens' slim header (back · title · How to play · gear)
// and the gear's popover (Sound · Music · Vibration).

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

final _gear = find.byKey(const ValueKey('game-header-settings'));
final _help = find.byKey(const ValueKey('game-header-help'));
final _popover = find.byKey(const ValueKey('game-settings-popover'));

/// Long enough for a toggle's icon swap (both icons exist during it).
const _swap = Duration(milliseconds: 300);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// The game [screen] pushed over a home route, under a [SettingsScope]
/// when [settings] is given (as the real app has).
Future<void> _open(WidgetTester tester, Widget screen,
    {SettingsController? settings}) async {
  Widget app = MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  if (settings != null) app = SettingsScope(settings: settings, child: app);
  await tester.pumpWidget(app);
  await tester.tap(find.text('Open'));
  await _settle(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

DiceWidget _die(WidgetTester tester) => tester
    .widget<DiceWidget>(find.byType(DiceWidget, skipOffstage: false));

Icon _icon(WidgetTester tester, String key) => tester.widget<Icon>(
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Icon)));

void main() {
  testWidgets('Ludo: slim header with back, title, help and the gear',
      (tester) async {
    await _open(tester, LudoScreen(players: _players, existingGame: LudoGame(_players)),
        settings: SettingsController());
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Ludo'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(_help, findsOneWidget);
    expect(_gear, findsOneWidget);
    await _close(tester);
  });

  testWidgets('no settings scope (a bare test app): no gear', (tester) async {
    await _open(tester, LudoScreen(players: _players, existingGame: LudoGame(_players)));
    expect(_help, findsOneWidget);
    expect(_gear, findsNothing);
    await _close(tester);
  });

  testWidgets('the header back still asks "Leave the game?"', (tester) async {
    await _open(tester, LudoScreen(players: _players, existingGame: LudoGame(_players)),
        settings: SettingsController());
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.text('Leave the game?'), findsOneWidget);
    await tester.tap(find.text('Keep playing'));
    await _settle(tester);
    await _close(tester);
  });

  testWidgets('the gear opens the popover; each toggle mutes and saves',
      (tester) async {
    final settings = SettingsController();
    await _open(tester, LudoScreen(players: _players, existingGame: LudoGame(_players)),
        settings: settings);

    await tester.tap(_gear);
    await _settle(tester);
    expect(_popover, findsOneWidget);
    expect(find.text('Sound'), findsOneWidget);
    expect(find.text('Music'), findsOneWidget);
    expect(find.text('Vibration'), findsOneWidget);
    // It hangs under the gear, inside the screen.
    final gearBox = tester.getRect(_gear);
    final card = tester.getRect(_popover);
    expect(card.top, greaterThanOrEqualTo(gearBox.bottom));
    expect(card.right, lessThan(gearBox.right));

    expect(_icon(tester, 'game-settings-sound').icon, Icons.volume_up_outlined);
    await tester.tap(find.byKey(const ValueKey('game-settings-sound')));
    await tester.pump();
    await tester.pump(_swap);
    expect(settings.soundEnabled, isFalse);
    expect(_icon(tester, 'game-settings-sound').icon, Icons.volume_off_outlined);

    await tester.tap(find.byKey(const ValueKey('game-settings-music')));
    await tester.pump();
    await tester.pump(_swap);
    expect(settings.musicEnabled, isFalse);
    expect(_icon(tester, 'game-settings-music').icon, Icons.music_off_outlined);

    await tester.tap(find.byKey(const ValueKey('game-settings-vibration')));
    await tester.pump();
    await tester.pump(_swap);
    expect(settings.hapticsEnabled, isFalse);
    expect(_icon(tester, 'game-settings-vibration').icon,
        Icons.mobile_off_outlined);

    // Tap again: back on.
    await tester.tap(find.byKey(const ValueKey('game-settings-sound')));
    await tester.pump();
    await tester.pump(_swap);
    expect(settings.soundEnabled, isTrue);

    // A tap outside closes it, and the game is still there.
    await tester.tapAt(const Offset(20, 580));
    await _settle(tester);
    expect(_popover, findsNothing);
    expect(find.text('Ludo'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('How to play holds a local match until it closes',
      (tester) async {
    final game = LudoGame(_players);
    await _open(tester, LudoScreen(players: _players, existingGame: game),
        settings: SettingsController());
    expect(_die(tester).autoRollAfter, const Duration(seconds: 10));

    await tester.tap(_help);
    await _settle(tester);
    expect(find.text('How to play'), findsOneWidget);
    expect(_die(tester).autoRollAfter, isNull,
        reason: 'no auto-roll behind the rules');
    expect(game.autoMovePaused, isTrue);

    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.text('How to play'), findsNothing);
    expect(_die(tester).autoRollAfter, const Duration(seconds: 10));
    expect(game.autoMovePaused, isFalse);
    await _close(tester);
  });

  testWidgets('Snakes & Ladders has the same header, gear and help hold',
      (tester) async {
    await _open(tester, const SnakeLadderScreen(players: _players),
        settings: SettingsController());
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Snakes & Ladders'), findsOneWidget);
    expect(_gear, findsOneWidget);

    await tester.tap(_gear);
    await _settle(tester);
    expect(_popover, findsOneWidget);
    await tester.tapAt(const Offset(20, 580));
    await _settle(tester);
    expect(_popover, findsNothing);

    await tester.tap(_help);
    await _settle(tester);
    expect(find.text('How to play'), findsOneWidget);
    expect(_die(tester).autoRollAfter, isNull);
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(_die(tester).autoRollAfter, const Duration(seconds: 5));
    await _close(tester);
  });
}
