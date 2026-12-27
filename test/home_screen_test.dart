// F13 home screen: one card style for all three choices, the once-per-launch
// opening animation (skipped with "reduce motion"), and the floating-pieces
// background.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

Widget _app({bool reduceMotion = false, bool showOnline = true}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: HomeScreen(
          settings: SettingsController(),
          showOnline: showOnline,
        ),
      ),
    ),
  );
}

/// Opacity of the intro wrapper round [text]; 1 when it has none (at rest).
double _opacityOf(WidgetTester tester, String text) {
  final wrappers = find.ancestor(
    of: find.text(text),
    matching: find.byType(Opacity),
  );
  if (wrappers.evaluate().isEmpty) return 1;
  return tester.widget<Opacity>(wrappers.first).opacity;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HomeScreen.debugResetIntro();
  });

  testWidgets('all three choices share the game-card style', (tester) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    await tester.pump();

    for (final title in ['Ludo', 'Snakes & Ladders', 'Play online']) {
      expect(find.text(title), findsOneWidget);
    }
    // Every card has the round play button (no Resume card here).
    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(find.text('Create a room, share the code'), findsOneWidget);

    // PREVIEW sits on the picture tile with the globe, not beside the title.
    final tag = tester.getRect(find.text('PREVIEW'));
    final globe = tester.getRect(find.byIcon(Icons.public_rounded));
    final title = tester.getRect(find.text('Play online'));
    expect(tag.top, greaterThan(globe.center.dy));
    expect(tag.right, lessThan(title.left));
  });

  testWidgets('the v1 release hides online play', (tester) async {
    // The shipped default: no "Play online" card, no online footer text.
    expect(kOnlinePlayEnabled, isFalse);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: HomeScreen(settings: SettingsController()),
      ),
    ));
    await tester.pump();
    expect(find.text('Ludo'), findsOneWidget);
    expect(find.text('Snakes & Ladders'), findsOneWidget);
    expect(find.text('Play online'), findsNothing);
    expect(find.text('PREVIEW'), findsNothing);
    expect(find.textContaining('online'), findsNothing);
  });

  testWidgets('opening animation plays once, then the page is at rest',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    // Early on, the title and the cards have not come in yet.
    expect(_opacityOf(tester, 'Board Games'), lessThan(0.5));
    expect(_opacityOf(tester, 'Play online'), 0);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(_opacityOf(tester, 'Board Games'), greaterThan(0.5));
    expect(_opacityOf(tester, 'Play online'), 0); // starts at 1.45 s

    await tester.pump(const Duration(milliseconds: 1200)); // past 2.2 s
    for (final text in ['Board Games', 'Choose a game', 'Play online']) {
      expect(_opacityOf(tester, text), 1, reason: text);
    }

    // A second home screen in the same launch shows everything at once.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app());
    await tester.pump();
    expect(_opacityOf(tester, 'Board Games'), 1);
    expect(_opacityOf(tester, 'Play online'), 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduce motion: no intro and a still background',
      (tester) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    await tester.pump();
    expect(_opacityOf(tester, 'Board Games'), 1);
    expect(_opacityOf(tester, 'Play online'), 1);
    expect(find.byKey(const ValueKey('home-floating-pieces')), findsOneWidget);
    // Nothing keeps ticking, so the page settles.
    await tester.pumpAndSettle();
  });

  testWidgets('the background keeps floating after the intro',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('home-floating-pieces')), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
