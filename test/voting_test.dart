import 'dart:async';
import 'dart:ui'
    show CheckedState, SemanticsAction, SemanticsActionEvent, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_word_society/main.dart';
import 'package:secret_word_society/platform/round_signal.dart';
import 'package:secret_word_society/ui/player_avatar.dart';
import 'package:secret_word_society/ui/imposter_symbol.dart';

import 'support/handoff.dart';
import 'widget_test.dart'
    show
        pumpPreparation,
        leaveRound,
        addName,
        readyGroup,
        showStart,
        tapVisible,
        expectConcealed,
        semanticsTree,
        testCatalog,
        multiHintCatalog;

const _names = ['Anna', 'Ben', 'Cem'];
final _soundCalls = <MethodCall>[];
Iterable<MethodCall> get _reveals =>
    _soundCalls.where((call) => call.method == 'reveal');

final class _Clock {
  DateTime value = DateTime.utc(2026, 10, 24, 12);
  DateTime now() => value;
}

Future<String> _distribute(WidgetTester tester, List<String> names) async {
  String? imposter;
  for (var index = 0; index < names.length; index++) {
    final name = handoffName(tester, names);
    await tapVisible(tester, 'Geheimnis kurz ansehen');
    if (find.text('IMPOSTER').evaluate().isNotEmpty) {
      imposter = name;
    }
    await tapVisible(tester, 'Verdecken und weitergeben');
  }
  return imposter!;
}

Future<void> _reachVoting(
  WidgetTester tester,
  _Clock clock, {
  int seconds = 45,
}) async {
  final time =
      "${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}";
  await tapVisible(tester, '$time starten');
  expect(find.text(time), findsOneWidget);
  clock.value = clock.value.add(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
  expect(find.text('Wem vertraut ihr nicht?'), findsOneWidget);
  expectConcealed(tester);
}

Future<String> _voting(
  WidgetTester tester,
  _Clock clock, {
  Future<void> Function()? showRoundInterstitial,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await pumpPreparation(
    tester,
    MyApp(
      catalogLoader: () async => testCatalog,
      now: clock.now,
      showRoundInterstitial: showRoundInterstitial,
    ),
  );
  await readyGroup(tester);
  await showStart(tester);
  await tapVisible(tester, 'Runde starten');
  final imposter = await _distribute(tester, _names);
  await _reachVoting(tester, clock);
  return imposter;
}

Future<FilledButton> _action(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(FilledButton),
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.byType(FilledButton));
  await tester.pumpAndSettle();
  return tester.widget<FilledButton>(find.byType(FilledButton));
}

Future<void> _finishReveal(WidgetTester tester, _Clock clock) async {
  final previousReveals = _reveals.length;
  expect(find.text('Wer hat geblufft?'), findsOneWidget);
  expect(find.text('3'), findsOneWidget);
  expectConcealed(tester);
  expect(find.text('Erwischt!'), findsNothing);
  expect(find.text('Gut geblufft!'), findsNothing);
  for (final label in [
    'Der Imposter war',
    'Das geheime Wort',
    'Die Gruppe gewinnt.',
    'Der Imposter gewinnt.',
  ]) {
    expect(semanticsTree(tester), isNot(contains(label)));
  }
  for (final seconds in [2, 1]) {
    clock.value = clock.value.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('$seconds'), findsOneWidget);
    expectConcealed(tester);
    expect(find.text('Die Auflösung'), findsNothing);
    expect(_reveals, hasLength(previousReveals));
  }
  clock.value = clock.value.add(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _soundCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(RoundSignal.channel, (call) async {
          _soundCalls.add(call);
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(RoundSignal.channel, null);
  });
  testWidgets('follow-up waits for one fullscreen ad to close', (tester) async {
    final closed = Completer<void>();
    var attempts = 0;
    final clock = _Clock();
    final imposter = await _voting(
      tester,
      clock,
      showRoundInterstitial: () {
        attempts++;
        return closed.future;
      },
    );
    await tapVisible(tester, imposter);
    await tapVisible(tester, '$imposter verdächtigen');
    await _finishReveal(tester, clock);
    expect(attempts, 0);

    final action = find.text('Noch eine Runde');
    await tester.scrollUntilVisible(action, 180);
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(find.text('Person 1 von 3'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    closed.complete();
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Person 1 von 3'), findsOneWidget);
    await _distribute(tester, _names);
    await _reachVoting(tester, clock);
    expect(attempts, 1);
  });

  testWidgets('follow-up starts directly when no fullscreen ad is ready', (
    tester,
  ) async {
    final clock = _Clock();
    var attempts = 0;
    final imposter = await _voting(
      tester,
      clock,
      showRoundInterstitial: () async {
        attempts++;
      },
    );
    await tapVisible(tester, imposter);
    await tapVisible(tester, '$imposter verdächtigen');
    await _finishReveal(tester, clock);
    expect(attempts, 0);
    await tapVisible(tester, 'Noch eine Runde');
    expect(find.text('Person 1 von 3'), findsOneWidget);
    expect(attempts, 1);
  });

  testWidgets('keyboard voting and next round at 320px with 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final clock = _Clock();
    await _voting(tester, clock);
    await tester.scrollUntilVisible(
      find.text('Anna'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Anna'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Anna'))
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Ben'))
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await _finishReveal(tester, clock);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Person 1 von 3'), findsOneWidget);
    expectConcealed(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });

  for (final largeText in [false, true]) {
    testWidgets(
      'single suspicion uses radio interaction: largeText=$largeText',
      (tester) async {
        if (largeText) {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        final semantics = tester.ensureSemantics();
        final clock = _Clock();
        await _voting(tester, clock);
        expect((await _action(tester)).onPressed, isNull);

        Future<void> expectRadio(String name, bool selected) async {
          final tile = find.widgetWithText(RadioListTile<String>, name);
          tester
              .widget<CustomScrollView>(find.byType(CustomScrollView))
              .controller!
              .jumpTo(0);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            tile,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(tile);
          await tester.pumpAndSettle();
          expect(
            tester.widget<RadioListTile<String>>(tile).toggleable,
            isFalse,
          );
          final flags = tester
              .getSemantics(find.bySemanticsLabel(name))
              .getSemanticsData()
              .flagsCollection;
          expect(flags.isInMutuallyExclusiveGroup, isTrue);
          expect(flags.isEnabled, Tristate.isTrue);
          expect(
            flags.isChecked,
            selected ? CheckedState.isTrue : CheckedState.isFalse,
          );
        }

        for (final name in _names) {
          await expectRadio(name, false);
        }
        tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tapVisible(tester, 'Anna');
        await expectRadio('Ben', false);
        // Exercise the same semantic tap action exposed to a screenreader.
        final node = tester.getSemantics(find.bySemanticsLabel('Ben'));
        tester.binding.performSemanticsAction(
          SemanticsActionEvent(
            nodeId: node.id,
            viewId: tester.view.viewId,
            type: SemanticsAction.tap,
          ),
        );
        await tester.pumpAndSettle();
        await expectRadio('Anna', false);
        await expectRadio('Ben', true);
        await tapVisible(tester, 'Ben');
        await expectRadio('Ben', true);
        expectConcealed(tester);
        expect(find.text('Wer hat geblufft?'), findsNothing);
        expect(find.text('Die Auflösung'), findsNothing);
        await tapVisible(tester, 'Ben verdächtigen');
        await _finishReveal(tester, clock);
        semantics.dispose();
      },
    );
  }
  testWidgets(
    'countdown freezes across background and leave dialog without restarting',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final clock = _Clock();
      await _voting(tester, clock);
      await tapVisible(tester, 'Anna');
      await tapVisible(tester, 'Anna verdächtigen');
      clock.value = clock.value.add(const Duration(milliseconds: 1250));
      await tester.pump(const Duration(milliseconds: 1250));
      expect(find.text('2'), findsOneWidget);
      expect(find.bySemanticsLabel('Enthüllung in 2 Sekunden'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock.value = clock.value.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));
      expectConcealed(tester);
      expect(find.text('2'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      clock.value = clock.value.add(const Duration(minutes: 5));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(minutes: 5));
      expectConcealed(tester);
      await tapVisible(tester, 'Weiterspielen');
      expect(find.text('2'), findsOneWidget);
      clock.value = clock.value.add(const Duration(milliseconds: 750));
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.text('1'), findsOneWidget);
      expectConcealed(tester);
      clock.value = clock.value.add(const Duration(milliseconds: 999));
      await tester.pump(const Duration(milliseconds: 999));
      expectConcealed(tester);
      clock.value = clock.value.add(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 251));
      await tester.pumpAndSettle();
      expect(find.text('Die Auflösung'), findsOneWidget);
      expect(_reveals, hasLength(1));
      expect(_reveals.single.arguments['audible'], isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
    },
  );

  testWidgets('abandoning or disposing a countdown cannot reveal later', (
    tester,
  ) async {
    final clock = _Clock();
    await _voting(tester, clock);
    await tapVisible(tester, 'Ben');
    final confirm = (await _action(tester)).onPressed!;
    confirm();
    await tester.pumpAndSettle();
    await leaveRound(tester);
    await tapVisible(tester, 'Runde verlassen');
    clock.value = clock.value.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    confirm();
    await showStart(tester);
    await tapVisible(tester, 'Runde starten');
    await _distribute(tester, _names);
    await _reachVoting(tester, clock);
    await tapVisible(tester, 'Cem');
    await tapVisible(tester, 'Cem verdächtigen');
    expect(find.text('3'), findsOneWidget);
    expectConcealed(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    clock.value = clock.value.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(tester.takeException(), isNull);
    expect(_reveals, isEmpty);
  });

  testWidgets('late reveal consumes the sound without replay on return', (
    tester,
  ) async {
    final clock = _Clock();
    await _voting(tester, clock);
    await tapVisible(tester, 'Anna');
    await tapVisible(tester, 'Anna verdächtigen');
    expect(_reveals, isEmpty);
    clock.value = clock.value.add(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('Die Auflösung'), findsOneWidget);
    expect(_reveals.single.arguments['audible'], isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_reveals, hasLength(1));
  });

  testWidgets('interruption before reveal frame completes consumes sound', (
    tester,
  ) async {
    final clock = _Clock();
    await _voting(tester, clock);
    await tapVisible(tester, 'Anna');
    await tapVisible(tester, 'Anna verdächtigen');
    var interrupted = false;
    tester.binding.addPersistentFrameCallback((_) {
      if (interrupted || find.text('Die Auflösung').evaluate().isEmpty) return;
      interrupted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    clock.value = clock.value.add(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(interrupted, isTrue);
    expect(_reveals.single.arguments['audible'], isFalse);
    await tester.pump(const Duration(seconds: 90));
    expect(_reveals, hasLength(1));
  });

  for (final correct in [true, false]) {
    testWidgets('edit result group and restart at 200%: correct=$correct', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final clock = _Clock();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpPreparation(
        tester,
        MyApp(catalogLoader: () async => testCatalog, now: clock.now),
      );
      await readyGroup(tester);
      await showStart(tester);
      final avatar = (await groupAvatars(tester, _names))['Anna']!;
      await showStart(tester);
      await tapVisible(tester, 'Runde starten');
      final imposter = await _distribute(tester, _names);
      await _reachVoting(tester, clock);
      final suspect = correct
          ? imposter
          : _names.firstWhere((name) => name != imposter);
      await tapVisible(tester, suspect);
      await tapVisible(tester, '$suspect verdächtigen');
      await _finishReveal(tester, clock);
      await tester.scrollUntilVisible(
        find.text('Gruppe bearbeiten'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Gruppe bearbeiten'));
      await tester.pumpAndSettle();
      final edit = tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Gruppe bearbeiten'),
          )
          .onPressed!;
      final bounds = tester.getRect(find.text('Gruppe bearbeiten'));
      expect(bounds.top, greaterThanOrEqualTo(0));
      expect(bounds.bottom, lessThanOrEqualTo(568));
      await tapVisible(tester, 'Gruppe bearbeiten');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Wer ist dabei?'), findsOneWidget);
      expectConcealed(tester);
      await tapVisible(tester, 'Anna');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Anni');
      await tester.pumpAndSettle();
      await tapVisible(tester, 'Übernehmen');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      final annaRow = find.byKey(const ValueKey('player-0'));
      expect(
        tester
            .widget<PlayerAvatarView>(
              find.descendant(
                of: annaRow,
                matching: find.byType(PlayerAvatarView),
              ),
            )
            .avatar,
        same(avatar),
      );
      final remove = find.byTooltip('Cem entfernen');
      await tester.scrollUntilVisible(
        remove,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await showStart(tester);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Runde starten'),
            )
            .onPressed,
        isNull,
      );
      await tester.scrollUntilVisible(
        find.byType(TextField),
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await addName(tester, 'Dora');
      await showStart(tester);
      await tapVisible(tester, 'Runde starten');
      edit(); // A callback from the old result cannot discard the new round.
      await tester.pumpAndSettle();
      expect(handoffName(tester, ['Anni', 'Ben', 'Dora']), isNotEmpty);
      expect(find.text('Person 1 von 3'), findsOneWidget);
      expectConcealed(tester);
      await _distribute(tester, ['Anni', 'Ben', 'Dora']);
      await _reachVoting(tester, clock);
      expect(find.text('Cem'), findsNothing);
      for (final name in ['Anni', 'Ben', 'Dora']) {
        await tester.scrollUntilVisible(
          find.text(name),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.widgetWithText(RadioListTile<String>, name),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('vote, reveal and fresh complete round: correct=$correct', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final clock = _Clock();
      final imposter = await _voting(tester, clock);
      final suspect = correct
          ? imposter
          : _names.firstWhere((name) => name != imposter);
      expect((await _action(tester)).onPressed, isNull);
      await tapVisible(tester, suspect);
      await _action(tester);
      expect(find.text('$suspect verdächtigen'), findsOneWidget);
      expectConcealed(tester);
      final selectedTile = find.widgetWithText(RadioListTile<String>, suspect);
      await tester.ensureVisible(selectedTile);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(suspect))
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      final confirm = (await _action(tester)).onPressed!;
      confirm();
      confirm(); // The same frame must not confirm twice.
      await tester.pumpAndSettle();
      await _finishReveal(tester, clock);
      final sound = _reveals.single;
      expect(sound.arguments['winner'], correct ? 'group' : 'imposter');
      expect(sound.arguments['audible'], isTrue);
      expect(
        sound.arguments['token'],
        _soundCalls
            .singleWhere((c) => c.method == 'prepareReveal')
            .arguments['token'],
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 90));
      expect(_reveals, hasLength(1));
      expect(
        find.text(correct ? 'Erwischt!' : 'Gut geblufft!'),
        findsOneWidget,
      );
      expect(
        find.text(correct ? 'Die Gruppe gewinnt.' : 'Der Imposter gewinnt.'),
        findsOneWidget,
      );
      expect(find.text('Popcorn'), findsOneWidget);
      expect(find.text('Kino'), findsNothing);
      expect(find.text(imposter), correct ? findsNWidgets(2) : findsOneWidget);
      expect(find.text('Euer Verdacht'), findsOneWidget);
      expect(find.byType(ImposterSymbol), findsOneWidget);
      final avatars = tester
          .widgetList<PlayerAvatarView>(find.byType(PlayerAvatarView))
          .toList();
      expect(avatars.first.size, greaterThan(avatars.last.size * 2));
      expect(find.byIcon(correct ? Icons.check : Icons.close), findsOneWidget);
      expect(semanticsTree(tester), contains('$imposter, Imposter'));
      expect(
        semanticsTree(tester),
        contains('$suspect, ${correct ? 'richtig' : 'falsch'} verdächtigt'),
      );
      expect(find.text('Der Imposter war'), findsOneWidget);
      expect(find.text('Das geheime Wort'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsNothing);
      expect(
        tester
            .widget<Focus>(find.byKey(const ValueKey('GamePhase.result-null')))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      final next = (await _action(tester)).onPressed!;
      next();
      next();
      confirm(); // Previous-round callbacks must not reveal the new round.
      await tester.pumpAndSettle();
      expect(handoffName(tester), isNotEmpty);
      expect(find.text('Person 1 von 3'), findsOneWidget);
      expectConcealed(tester);
      expect(find.text('Euer Verdacht'), findsNothing);
      clock.value = clock.value.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));
      expect(handoffName(tester), isNotEmpty);
      final secondImposter = await _distribute(tester, _names);
      await _reachVoting(tester, clock);
      expect((await _action(tester)).onPressed, isNull);
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        isNull,
      );
      await tapVisible(tester, secondImposter);
      await tapVisible(tester, '$secondImposter verdächtigen');
      await _finishReveal(tester, clock);
      expect(find.text('Erwischt!'), findsOneWidget);
      expect(_reveals, hasLength(2));
      expect(_reveals.last.arguments['winner'], 'group');
      expect(_reveals.last.arguments['token'], isNot(sound.arguments['token']));
      await leaveRound(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('3 Personen'), findsOneWidget);
      expectConcealed(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpPreparation(tester, const MyApp());
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Personen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets(
    'selection changes, survives cancellation and guards stale actions',
    (tester) async {
      final clock = _Clock();
      await _voting(tester, clock);
      await tapVisible(tester, 'Anna');
      final oldConfirm = (await _action(tester)).onPressed!;
      await tapVisible(tester, 'Anna'); // Free the single selection slot.
      await tapVisible(tester, 'Ben');
      oldConfirm();
      await tester.pumpAndSettle();
      await _action(tester);
      expect(find.text('Ben verdächtigen'), findsOneWidget);
      expectConcealed(tester);
      final confirm = (await _action(tester)).onPressed!;
      final select = tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .onChanged;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      confirm();
      select('player-2');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Ben verdächtigen'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      confirm();
      select('player-2');
      await tapVisible(tester, 'Weiterspielen');
      await _action(tester);
      expect(find.text('Ben verdächtigen'), findsOneWidget);
      expectConcealed(tester);
      await tapVisible(tester, 'Ben verdächtigen');
      await _finishReveal(tester, clock);
      expect(find.text('Die Auflösung'), findsOneWidget);
      final next = (await _action(tester)).onPressed!;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      next();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Die Auflösung'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Wer ist dabei?'), findsOneWidget);
      expect(find.text('3 Personen'), findsOneWidget);
      next();
      confirm();
      select('player-2');
      await tester.pumpAndSettle();
      expect(find.text('Wer ist dabei?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('voting can be abandoned without revealing the result', (
    tester,
  ) async {
    final clock = _Clock();
    await _voting(tester, clock);
    await tapVisible(tester, 'Cem');
    await leaveRound(tester);
    await tapVisible(tester, 'Runde verlassen');
    expect(find.text('3 Personen'), findsOneWidget);
    expectConcealed(tester);
    await showStart(tester);
    await tapVisible(tester, 'Runde starten');
    expect(handoffName(tester), isNotEmpty);
    expectConcealed(tester);
  });

  testWidgets('large group, long names and result fit 320px at 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final clock = _Clock();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpPreparation(
      tester,
      MyApp(catalogLoader: () async => multiHintCatalog, now: clock.now),
    );
    const longName = 'AlexandramitbesonderslangemNamen';
    final names = [for (var i = 1; i < 12; i++) 'Person $i', longName];
    for (final name in names) {
      await addName(tester, name);
    }
    await showStart(tester);
    await tapVisible(tester, 'Runde starten');
    await _distribute(tester, names);
    await _reachVoting(tester, clock, seconds: 180);
    await tapVisible(tester, longName);
    await tapVisible(tester, '$longName verdächtigen');
    await _finishReveal(tester, clock);
    await tapVisible(tester, 'Noch eine Runde');
    expect(handoffName(tester, names), isNotEmpty);
    expect(find.text('Person 1 von 12'), findsOneWidget);
    expectConcealed(tester);
    expect(tester.takeException(), isNull);
  });
}
