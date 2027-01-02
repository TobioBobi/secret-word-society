import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:flutter_test/flutter_test.dart'
    as flutter_test
    show testWidgets;
import 'package:integration_test/integration_test.dart';
import 'package:secret_word_society/data/word_catalog_loader.dart';
import 'package:secret_word_society/game/player_avatar.dart';
import 'package:secret_word_society/game/word_catalog.dart';
import 'package:secret_word_society/main.dart' as app;
import 'package:secret_word_society/ui/imposter_symbol.dart';
import 'package:secret_word_society/ui/player_avatar.dart';
import 'package:secret_word_society/ui/secret_curtain.dart';

import 'support/game_test_selection.dart';

import '../test/support/curtain_geometry.dart';
import '../test/support/handoff.dart';
import '../test/support/tap_when_stable.dart';

const _players = ['Anna', 'Ben', 'Cem'];

Finder get _pageScroll => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 15),
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tapWhenStable(tester, target, scrollable: _pageScroll);
  await _settle(tester);
}

TestGesture? _peekGesture;
int _peekStart = 0;

Future<void> _releasePeek(WidgetTester tester) async {
  final opening = find.byKey(const ValueKey('secret-curtain-opening'));
  final content = find
      .descendant(of: opening, matching: find.byType(Text))
      .last;
  final position = tester.getRect(content);
  final reducedMotion = MediaQuery.disableAnimationsOf(tester.element(opening));
  await _peekGesture!.up();
  _peekGesture = null;
  await tester.pump();
  if (reducedMotion) {
    // CI disables Android animations, so there is intentionally no return frame.
    expect(opening, findsNothing);
  } else {
    expect(opening, findsOneWidget);
    expect(tester.getRect(content), position);
  }
  await _settle(tester);
  expect(opening, findsNothing);
}

Future<void> _passCard(WidgetTester tester) async {
  if (_peekGesture == null) await _tapText(tester, 'Geheimnis kurz ansehen');
  await _releasePeek(tester);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  if (_peekGesture != null) {
    await _releasePeek(tester);
  }
  if (text == 'Geheimnis kurz ansehen') {
    final recipient = tester
        .widget<SecretCurtain>(find.byType(SecretCurtain))
        .name;
    final target = find.byKey(const ValueKey('secret-curtain-gesture'));
    await tester.ensureVisible(target);
    await _settle(tester);
    final area = _peekStart++ % 3;
    final originTarget = switch (area) {
      0 => find.byKey(const ValueKey('curtain-avatar')),
      1 => target,
      _ => find.byKey(const ValueKey('secret-curtain-panel')),
    };
    // The full-height cover can scroll on small viewports. Bring the actual
    // origin into view, not just the lower grip, before starting the pointer.
    await tester.ensureVisible(originTarget);
    await _settle(tester);
    final origin = area == 2
        ? tester.getRect(originTarget).topLeft + const Offset(12, 24)
        : tester.getCenter(originTarget);
    var gripStart = tester.getCenter(target);
    _peekGesture = await tester.startGesture(origin);
    final panel = tester.getRect(
      find.byKey(const ValueKey('secret-curtain-panel')),
    );
    // Preview without reaching the text-based handoff threshold (#82).
    await _peekGesture!.moveBy(const Offset(0, -24));
    await tester.pump();
    final preview = find.byKey(const ValueKey('secret-curtain-opening'));
    expect(preview, findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.byType(Text)),
      findsWidgets,
    );
    final clip = openingBounds(tester);
    expect(clip.top, greaterThan(0));
    expect(clip.height, greaterThan(0));
    if (area != 1) {
      // Starting near the top can demonstrate a partial opening, but cannot
      // reach the stop without leaving the physical screen. Release and
      // re-grab the lower grip rather than injecting off-screen pointers.
      await _releasePeek(tester);
      expect(preview, findsNothing);
      expect(
        find.text(recipient),
        findsOneWidget,
        reason: 'The preview must stay below the text-based handoff threshold',
      );
      await tester.ensureVisible(target);
      await _settle(tester);
      gripStart = tester.getCenter(target);
      _peekGesture = await tester.startGesture(gripStart);
      await _peekGesture!.moveBy(const Offset(0, -30));
      await tester.pump();
    }
    await _peekGesture!.moveTo(
      Offset(panel.center.dx, panel.top.clamp(0.0, double.infinity) + 32),
    );
    await _settle(tester);
    expect(
      gripStart.dy - tester.getCenter(target).dy,
      lessThan(panel.height * .6),
    );
    return;
  }
  await _tap(tester, find.text(text));
}

Future<Map<String, PlayerAvatar>> _launchAndCreateGroup(
  WidgetTester tester, {
  List<String> players = _players,
  DateTime Function()? now,
  Future<void> Function()? beforeStart,
}) async {
  // Remove the previous app's State even when tests run in one process.
  await tester.pumpWidget(const SizedBox.shrink());
  if (now == null) {
    await app.main();
  } else {
    await tester.pumpWidget(app.MyApp(now: now));
  }
  await _settle(tester);
  await _tap(tester, find.text('Spielen'));
  expect(find.text('Noch keine Personen'), findsOneWidget);

  for (final name in players) {
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), name);
    await _tap(tester, find.byTooltip('Name hinzufügen'));
  }
  // Native keyboard metrics can arrive after pumpAndSettle has returned.
  // Wait for the viewport to expand before scrolling to the start button.
  FocusManager.instance.primaryFocus?.unfocus();
  await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  final keyboardWait = Stopwatch()..start();
  while (tester.view.viewInsets.bottom > 0 &&
      keyboardWait.elapsed < const Duration(seconds: 15)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(
    tester.view.viewInsets.bottom,
    0,
    reason: 'Android keyboard is hidden',
  );
  await _settle(tester);
  final reroll = find.byKey(const ValueKey('reroll-player-0'));
  await tester.scrollUntilVisible(reroll, -180, scrollable: _pageScroll);
  await _settle(tester);
  final original = tester
      .widget<PlayerAvatarView>(find.byType(PlayerAvatarView).first)
      .avatar;
  await _tap(tester, reroll);
  final changed = tester
      .widget<PlayerAvatarView>(find.byType(PlayerAvatarView).first)
      .avatar;
  expect(changed.seed, isNot(original.seed));
  await _tap(tester, reroll);
  final selected = tester
      .widget<PlayerAvatarView>(find.byType(PlayerAvatarView).first)
      .avatar;
  expect(selected.seed, isNot(changed.seed));
  final avatars = await groupAvatars(tester, players);
  await beforeStart?.call();
  await _tapText(tester, 'Runde starten');
  final first = handoffName(tester, players);
  expect(
    tester.widget<PlayerAvatarView>(find.byType(PlayerAvatarView)).avatar,
    same(avatars[first]),
  );
  expect(avatars[players.first], same(selected));
  expect(find.text('Person 1 von ${players.length}'), findsOneWidget);
  return avatars;
}

Future<void> _leaveRound(WidgetTester tester) async {
  expect(find.text('Gruppe bearbeiten'), findsNothing);
  await tester.binding.handlePopRoute();
  await _settle(tester);
  await _peekGesture?.up();
  _peekGesture = null;
  await _settle(tester);
}

void _expectConcealed(WordCatalog catalog) {
  for (final pair in catalog.pairs) {
    expect(find.text(pair.word), findsNothing);
    for (final hint in pair.hints) {
      expect(find.text(hint), findsNothing);
    }
  }
  expect(find.text('IMPOSTER'), findsNothing);
}

String _visibleSecret(WordCatalog catalog) {
  final secrets = {
    for (final pair in catalog.pairs) ...[pair.word, ...pair.hints],
  };
  final cards = find.byWidgetPredicate(
    (widget) => widget is Text && secrets.contains(widget.data),
  );
  expect(cards, findsOneWidget);
  return (cards.evaluate().single.widget as Text).data!;
}

void main() {
  final selection = GameTestSelection(
    const String.fromEnvironment('GAME_TEST_GROUP', defaultValue: 'all'),
    gameTestGroups,
  );
  void testWidgets(String name, WidgetTesterCallback callback) {
    if (selection.includes(name)) flutter_test.testWidgets(name, callback);
  }

  setUp(() {
    _peekGesture = null;
    _peekStart = 0;
  });
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  for (final fixed in [false, true]) {
    testWidgets(
      'manual imposters: range or fixed=$fixed, hints and reduced group',
      (tester) async {
        var now = DateTime.now();
        final names = List.generate(6, (i) => 'Gast ${i + 1}');
        await _launchAndCreateGroup(
          tester,
          players: names,
          now: () => now,
          beforeStart: () async {
            // Six people default to 1–2 (step 1).
            for (var i = 1; i < (fixed ? 8 : 7); i++) {
              await _tap(tester, find.byTooltip('Mehr Imposter'));
            }
            expect(
              tester
                  .widget<Text>(find.byKey(const ValueKey('imposter-count')))
                  .data,
              fixed ? '5' : '4–5',
            );
          },
        );
        final catalog = await loadWordCatalog();
        final imposters = <String>[];
        final hints = <String, int>{};
        for (var index = 0; index < names.length; index++) {
          final name = handoffName(tester, names);
          await _tapText(tester, 'Geheimnis kurz ansehen');
          if (find.text('IMPOSTER').evaluate().isNotEmpty) {
            imposters.add(name);
            hints.update(
              _visibleSecret(catalog),
              (n) => n + 1,
              ifAbsent: () => 1,
            );
          }
          await _passCard(tester);
          _expectConcealed(catalog);
        }
        expect(imposters.length, fixed ? 5 : inInclusiveRange(4, 5));
        expect(hints, hasLength(3));
        expect(hints.values.toSet().difference({1, 2}), isEmpty);
        expect(
          find.text('Imposter-Anzahl: ${fixed ? '5' : '4–5'}'),
          findsOneWidget,
        );
        await _tapText(tester, '01:30 starten');
        now = now.add(const Duration(minutes: 3));
        await tester.pump(const Duration(milliseconds: 300));
        await _settle(tester);
        Future<void> top() async {
          tester
              .widget<CustomScrollView>(find.byType(CustomScrollView))
              .controller!
              .jumpTo(0);
          await _settle(tester);
        }

        for (final name in imposters) {
          await top();
          await _tapText(tester, name);
        }
        await _tapText(tester, '${imposters.length} Personen verdächtigen');
        _expectConcealed(catalog);
        now = now.add(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 300));
        await _settle(tester);
        expect(find.text('Die Gruppe gewinnt.'), findsOneWidget);
        await _tapText(tester, 'Noch eine Runde');
        for (var i = 0; i < 6; i++) {
          await _passCard(tester);
        }
        expect(
          find.text('Imposter-Anzahl: ${fixed ? '5' : '4–5'}'),
          findsOneWidget,
        );
        await _leaveRound(tester);
        await _tapText(tester, 'Runde verlassen');
        for (final name in names.skip(3)) {
          await top();
          await _tap(tester, find.byTooltip('$name entfernen'));
        }
        await _tap(tester, find.byTooltip('Weniger Imposter'));
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('imposter-count')))
              .data,
          '1–2',
        );
        await _tap(tester, find.byTooltip('Mehr Imposter'));
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('imposter-count')))
              .data,
          '2',
        );
        await _tapText(tester, 'Runde starten');
        for (var i = 0; i < 3; i++) {
          await _passCard(tester);
        }
        expect(find.text('Imposter-Anzahl: 2'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('skip timer: confirmation, expiry and normal resolution', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 11, 5, 12);
    final catalog = await loadWordCatalog();
    await _launchAndCreateGroup(tester, now: () => now);
    for (var i = 0; i < 3; i++) {
      await _passCard(tester);
    }
    expect(find.text('Timer überspringen'), findsNothing);
    await _tapText(tester, '00:45 starten');
    await _leaveRound(tester);
    expect(find.text('Timer überspringen?'), findsOneWidget);
    now = now.add(const Duration(seconds: 10));
    await _tapText(tester, 'Weiterspielen');
    expect(find.text('00:35'), findsOneWidget);
    await _tapText(tester, 'Timer überspringen');
    await _tap(
      tester,
      find.widgetWithText(TextButton, 'Timer überspringen').last,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Wem vertraut ihr nicht?'), findsOneWidget);
    _expectConcealed(catalog);
    await _tapText(tester, 'Anna');
    await _tapText(tester, 'Anna verdächtigen');
    now = now.add(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(find.text('Die Auflösung'), findsOneWidget);
    await _tapText(tester, 'Noch eine Runde');
    for (var i = 0; i < 3; i++) {
      await _passCard(tester);
    }
    await _tapText(tester, '00:45 starten');
    await _tapText(tester, 'Timer überspringen');
    now = now.add(const Duration(seconds: 45));
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Wem vertraut ihr nicht?'), findsOneWidget);
    _expectConcealed(catalog);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual timer: real 30-second expiry and retained follow-up', (
    tester,
  ) async {
    await _launchAndCreateGroup(
      tester,
      beforeStart: () async {
        expect(find.byTooltip('15 Sekunden länger'), findsNothing);
        expect(find.byTooltip('15 Sekunden kürzer'), findsNothing);
        expect(find.textContaining('Minuten'), findsNothing);
      },
    );
    for (var i = 0; i < 3; i++) {
      await _passCard(tester);
    }
    await _tap(tester, find.byTooltip('15 Sekunden länger'));
    expect(find.text('01:00'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await _tap(tester, find.byTooltip('15 Sekunden kürzer'));
    }
    expect(find.text('00:30'), findsOneWidget);
    await _tapText(tester, '00:30 starten');
    expect(find.byTooltip('15 Sekunden länger'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:30'), findsNothing);
    await tester.pump(const Duration(seconds: 29));
    await _settle(tester);
    expect(find.text('Zeit ist um!'), findsOneWidget);
    await _tapText(tester, 'Anna');
    await _tapText(tester, 'Anna verdächtigen');
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
    await _tapText(tester, 'Noch eine Runde');
    for (var i = 0; i < 3; i++) {
      await _passCard(tester);
    }
    await _tap(tester, find.byTooltip('15 Sekunden länger'));
    expect(find.text('00:45'), findsOneWidget);
    expect(find.text('Automatisch'), findsNothing);
    await _tapText(tester, '00:45 starten');
    // The production clock may tick while the native tap helper settles.
    final countdown = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^\d{2}:\d{2}$').hasMatch(widget.data ?? ''),
      ),
    );
    final digits = countdown.data!.split(':').map(int.parse).toList();
    expect(digits[0] * 60 + digits[1], inInclusiveRange(40, 45));
    expect(tester.takeException(), isNull);
  });

  for (final correct in [true, false]) {
    testWidgets(
      'real assets: complete round, correct=$correct, then start next round',
      (tester) async {
        final avatars = await _launchAndCreateGroup(tester);
        final firstAvatar = avatars['Anna']!;
        final firstStart = handoffName(tester);
        final catalog = await loadWordCatalog();
        final words = <String>[];
        final hints = <String>[];
        String? imposter;

        final seen = <String>{};
        for (var index = 0; index < _players.length; index++) {
          final name = handoffName(tester);
          expect(seen.add(name), isTrue);
          expect(find.text(name), findsOneWidget);
          expect(find.text('Person ${index + 1} von 3'), findsOneWidget);
          _expectConcealed(catalog);
          await _tapText(tester, 'Geheimnis kurz ansehen');
          expect(find.text(name), findsOneWidget);
          final secret = _visibleSecret(catalog);
          if (find.text('IMPOSTER').evaluate().isNotEmpty) {
            expect(find.text('Dein Hinweis'), findsOneWidget);
            expect(find.text('Dein geheimes Wort'), findsNothing);
            hints.add(secret);
            imposter = name;
          } else {
            expect(find.text('Dein geheimes Wort'), findsOneWidget);
            expect(find.text('Dein Hinweis'), findsNothing);
            words.add(secret);
          }
          await _passCard(tester);
          _expectConcealed(catalog);
          expect(find.text(name), findsNothing);
        }

        expect(words, hasLength(2));
        expect(words.toSet(), hasLength(1));
        expect(hints, hasLength(1));
        final pair = catalog.pairs.singleWhere(
          (pair) => pair.word == words.first,
        );
        expect(pair.hints, contains(hints.single));
        expect(find.text('Alle eingeweiht?'), findsOneWidget);
        expect(find.text('Alle Geheimnisse sind verteilt.'), findsOneWidget);
        expect(find.text('Geheimnis kurz ansehen'), findsNothing);

        await _tapText(tester, '00:45 starten');
        expect(find.text('Jetzt wird geblufft.'), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
        _expectConcealed(catalog);
        // Use the real production clock on Android, with the configured round duration.
        // pump(Duration) waits real time with the integration-test binding.
        await tester.pump(const Duration(seconds: 2));
        final countdown = tester.widget<Text>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                RegExp(r'^\d{2}:\d{2}$').hasMatch(widget.data ?? ''),
          ),
        );
        final digits = countdown.data!.split(':').map(int.parse).toList();
        expect(digits[0] * 60 + digits[1], inInclusiveRange(40, 43));
        await tester.pump(const Duration(seconds: 44));
        await _settle(tester);
        expect(
          find.text('Wem vertraut ihr nicht?'),
          findsOneWidget,
          reason:
              'Lifecycle: ${tester.binding.lifecycleState}, '
              'device time: ${DateTime.now()}',
        );
        expect(
          find.text('Die Zeit ist um. Einigt euch auf eine Person.'),
          findsOneWidget,
        );
        expect(find.text('Zeit ist um!'), findsOneWidget);
        expect(find.text('Jetzt wird geblufft.'), findsNothing);
        _expectConcealed(catalog);
        final confirmButton = find.byType(FilledButton);
        await tester.scrollUntilVisible(
          confirmButton,
          160,
          scrollable: _pageScroll,
        );
        expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);
        final suspect = correct
            ? imposter!
            : _players.firstWhere((name) => name != imposter);
        await _tapText(tester, suspect);
        _expectConcealed(catalog);
        await _tapText(tester, '$suspect verdächtigen');
        expect(find.text('Wer hat geblufft?'), findsOneWidget);
        _expectConcealed(catalog);
        expect(find.text('Die Auflösung'), findsNothing);
        await tester.pump(const Duration(seconds: 1));
        _expectConcealed(catalog);
        expect(find.text('Die Auflösung'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await _settle(tester);
        expect(
          find.text(correct ? 'Erwischt!' : 'Gut geblufft!'),
          findsOneWidget,
        );
        expect(
          find.text(correct ? 'Die Gruppe gewinnt.' : 'Der Imposter gewinnt.'),
          findsOneWidget,
        );
        expect(find.text(words.first), findsOneWidget);
        expect(
          find.text(imposter!),
          correct ? findsNWidgets(2) : findsOneWidget,
        );
        expect(find.text(suspect), correct ? findsNWidgets(2) : findsOneWidget);
        expect(find.text('Euer Verdacht'), findsOneWidget);
        expect(find.text('Der Imposter war'), findsOneWidget);
        expect(find.byType(ImposterSymbol), findsOneWidget);
        expect(
          find.byIcon(correct ? Icons.check : Icons.close),
          findsOneWidget,
        );
        expect(find.text('Das geheime Wort'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Gruppe bearbeiten'),
          180,
          scrollable: _pageScroll,
        );
        await tester.ensureVisible(find.text('Gruppe bearbeiten'));
        await _settle(tester);
        expect(find.text('Gruppe bearbeiten').hitTestable(), findsOneWidget);
        if (correct) {
          await _tapText(tester, 'Gruppe bearbeiten');
          expect(find.text('3 Personen'), findsOneWidget);
          await _tapText(tester, 'Ben');
          await tester.enterText(find.byType(TextField).last, 'Benny');
          await _tapText(tester, 'Übernehmen');
          await _tap(tester, find.byTooltip('Cem entfernen'));
          await tester.scrollUntilVisible(
            find.byType(TextField),
            -180,
            scrollable: _pageScroll,
          );
          await tester.ensureVisible(find.byType(TextField));
          await tester.enterText(find.byType(TextField), 'Dora');
          await _tap(tester, find.byTooltip('Name hinzufügen'));
          FocusManager.instance.primaryFocus?.unfocus();
          await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
          final keyboardWait = Stopwatch()..start();
          while (tester.view.viewInsets.bottom > 0 &&
              keyboardWait.elapsed < const Duration(seconds: 15)) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.view.viewInsets.bottom, 0);
          await _tapText(tester, 'Runde starten');
        } else {
          await _tapText(tester, 'Noch eine Runde');
        }
        final nextNames = correct ? ['Anna', 'Benny', 'Dora'] : _players;
        expect(handoffName(tester, nextNames), isNot(firstStart));
        expect(find.text('Person 1 von 3'), findsOneWidget);
        _expectConcealed(catalog);
        final nextWords = <String>{};
        final nextHints = <String>[];
        for (var index = 0; index < _players.length; index++) {
          final name = handoffName(tester, nextNames);
          if (name == 'Anna') {
            expect(
              tester
                  .widget<PlayerAvatarView>(find.byType(PlayerAvatarView))
                  .avatar,
              same(firstAvatar),
            );
          }
          await _tapText(tester, 'Geheimnis kurz ansehen');
          final secret = _visibleSecret(catalog);
          if (find.text('IMPOSTER').evaluate().isNotEmpty) {
            nextHints.add(secret);
          } else {
            nextWords.add(secret);
          }
          await _passCard(tester);
        }
        expect(nextWords, hasLength(1));
        expect(nextWords.single, isNot(words.first));
        expect(nextHints, hasLength(1));
        expect(
          catalog.pairs
              .singleWhere((pair) => pair.word == nextWords.single)
              .hints,
          contains(nextHints.single),
        );
        expect(find.text('Alle eingeweiht?'), findsOneWidget);
        _expectConcealed(catalog);
        await _tapText(tester, '00:45 starten');
        expect(find.text('00:45'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'unseen and partial cards stay with their person until fully viewed',
    (tester) async {
      await _launchAndCreateGroup(tester);
      final catalog = await loadWordCatalog();
      for (var index = 0; index < _players.length; index++) {
        final name = handoffName(tester);
        expect(find.text(name), findsOneWidget);
        expect(find.text('Gruppe bearbeiten'), findsNothing);
        _expectConcealed(catalog);
        expect(find.text('Weiter'), findsNothing);
        final grip = find.byKey(const ValueKey('secret-curtain-gesture'));
        final partial = await tester.startGesture(tester.getCenter(grip));
        await partial.moveBy(const Offset(0, -30));
        await tester.pump();
        await partial.up();
        await _settle(tester);
        expect(handoffName(tester), name);
        await _passCard(tester);
        _expectConcealed(catalog);
      }
      expect(find.text('Alle eingeweiht?'), findsOneWidget);
      expect(find.text('Gruppe bearbeiten'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('leave dialog conceals cards, retains group and allows restart', (
    tester,
  ) async {
    await _launchAndCreateGroup(tester);
    final catalog = await loadWordCatalog();
    await _tapText(tester, 'Geheimnis kurz ansehen');
    final firstSecret = _visibleSecret(catalog);
    final firstName = handoffName(tester);

    await _leaveRound(tester);
    expect(find.text('Runde verlassen?'), findsOneWidget);
    _expectConcealed(catalog);
    await _tapText(tester, 'Weiterspielen');
    expect(handoffName(tester), firstName);
    _expectConcealed(catalog);
    await _tapText(tester, 'Geheimnis kurz ansehen');
    expect(_visibleSecret(catalog), firstSecret);

    await _passCard(tester);
    expect(handoffName(tester), isNot(firstName));
    await _tapText(tester, 'Geheimnis kurz ansehen');
    final secondSecret = _visibleSecret(catalog);
    // At least one of the first two people belongs to the group.
    final previousWord = catalog.pairs
        .singleWhere(
          (pair) => pair.word == firstSecret || pair.word == secondSecret,
        )
        .word;
    await _leaveRound(tester);
    expect(find.text('Runde verlassen?'), findsOneWidget);
    _expectConcealed(catalog);
    await _tapText(tester, 'Runde verlassen');
    expect(find.text('Wer ist dabei?'), findsOneWidget);
    expect(find.text('3 Personen'), findsOneWidget);
    _expectConcealed(catalog);
    for (final name in _players) {
      await tester.scrollUntilVisible(
        find.text(name),
        160,
        scrollable: _pageScroll,
      );
      expect(find.text(name), findsOneWidget);
    }

    await _tapText(tester, 'Runde starten');
    expect(handoffName(tester), isNot(firstName));
    expect(find.text('Person 1 von 3'), findsOneWidget);
    _expectConcealed(catalog);
    await _tapText(tester, 'Geheimnis kurz ansehen');
    final restartedWords = <String>{};
    for (var index = 0; index < _players.length; index++) {
      if (index > 0) await _tapText(tester, 'Geheimnis kurz ansehen');
      final secret = _visibleSecret(catalog);
      if (find.text('IMPOSTER').evaluate().isEmpty) {
        restartedWords.add(secret);
      }
      await _passCard(tester);
    }
    expect(restartedWords, hasLength(1));
    expect(restartedWords.single, isNot(previousWord));
    expect(tester.takeException(), isNull);
  });
  for (final size in [6, 14]) {
    testWidgets(
      '$size players: distinct offline hints, capped multi-vote and edited group',
      (tester) async {
        var now = DateTime.now();
        final names = List.generate(size, (i) => 'Gast ${i + 1}');
        await _launchAndCreateGroup(tester, players: names, now: () => now);
        final catalog = await loadWordCatalog();
        final imposters = <String>[];
        final hints = <String>{};
        final words = <String>{};
        for (var index = 0; index < names.length; index++) {
          final name = handoffName(tester, names);
          await _tapText(tester, 'Geheimnis kurz ansehen');
          final secret = _visibleSecret(catalog);
          if (find.text('IMPOSTER').evaluate().isNotEmpty) {
            imposters.add(name);
            expect(hints.add(secret), isTrue);
          } else {
            words.add(secret);
          }
          await _passCard(tester);
          _expectConcealed(catalog);
        }
        expect(
          imposters.length,
          size == 6 ? inInclusiveRange(1, 2) : inInclusiveRange(2, 3),
        );
        expect(words, hasLength(1));
        final pair = catalog.pairs.singleWhere(
          (pair) => pair.word == words.single,
        );
        expect(pair.hints, containsAll(hints));
        final time = size == 6 ? '01:30' : '03:30';
        await _tapText(tester, '$time starten');
        expect(find.text(time), findsOneWidget);
        // Real-clock 45-second expiry is covered by both three-person flows above.
        // Advance the injected clock here to exercise larger native groups without
        // making every CI run wait another 90 seconds or three and a half minutes.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        now = now.add(Duration(seconds: size * 15));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await _settle(tester);
        expect(find.text('Wem vertraut ihr nicht?'), findsOneWidget);
        Future<void> top() async {
          tester
              .widget<CustomScrollView>(find.byType(CustomScrollView))
              .controller!
              .jumpTo(0);
          await _settle(tester);
        }

        final maximum = size == 6 ? 2 : 3;
        for (final name in names.take(maximum)) {
          await top();
          await _tapText(tester, name);
        }
        expect(
          tester
              .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, names[maximum - 1]),
              )
              .onChanged,
          isNotNull,
        );
        await top();
        await _tapText(tester, names[maximum]);
        expect(
          tester
              .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, names[maximum]),
              )
              .onChanged,
          isNull,
        );
        await top();
        await _tapText(tester, names.first);
        await tester.scrollUntilVisible(
          find.widgetWithText(CheckboxListTile, names[maximum]),
          160,
          scrollable: _pageScroll,
        );
        expect(
          tester
              .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, names[maximum]),
              )
              .onChanged,
          isNotNull,
        );
        for (final name in names.skip(1).take(maximum - 1)) {
          await top();
          await _tapText(tester, name);
        }
        final innocent = names.firstWhere((name) => !imposters.contains(name));
        for (final name in [innocent, innocent, ...imposters]) {
          await top();
          await _tapText(tester, name);
        }
        await _tapText(
          tester,
          imposters.length == 1
              ? '${imposters.single} verdächtigen'
              : '${imposters.length} Personen verdächtigen',
        );
        _expectConcealed(catalog);
        expect(find.text('Die Imposter waren'), findsNothing);
        now = now.add(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 300));
        await _settle(tester);
        expect(find.text('Die Gruppe gewinnt.'), findsOneWidget);
        await _tapText(tester, 'Gruppe bearbeiten');
        for (final name in names.skip(5)) {
          await top();
          await _tap(tester, find.byTooltip('$name entfernen'));
        }
        await _tapText(tester, 'Runde starten');
        for (var i = 0; i < 5; i++) {
          await _passCard(tester);
        }
        await _tapText(tester, '01:15 starten');
        expect(find.text('01:15'), findsOneWidget);
        _expectConcealed(catalog);
        expect(tester.takeException(), isNull);
      },
    );
  }
  selection.validate();
}
