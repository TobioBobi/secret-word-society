import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_word_society/main.dart';
import 'package:secret_word_society/ui/imposter_symbol.dart';
import 'package:secret_word_society/ui/player_avatar.dart';

import 'support/handoff.dart';
import 'widget_test.dart'
    show
        pumpPreparation,
        addName,
        readyGroup,
        showStart,
        tapVisible,
        testCatalog,
        semanticsTree;

void main() {
  for (final count in [3, 13]) {
    testWidgets('result layout and mixed suspects with $count imposters', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      var now = DateTime.utc(2027);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpPreparation(
        tester,
        MyApp(catalogLoader: () async => testCatalog, now: () => now),
      );
      final names = [
        'Anna mit einem wirklich langen Namen',
        for (var index = 1; index <= count; index++) 'Person $index',
      ];
      for (final name in names) {
        await addName(tester, name);
      }
      await showStart(tester);
      final plus = find.byTooltip('Mehr Imposter');
      await tester.scrollUntilVisible(plus, -140);
      await tester.ensureVisible(plus);
      await tester.pumpAndSettle();
      final countLabel = find.byKey(const ValueKey('imposter-count'));
      for (
        var step = 0;
        step < 26 && tester.widget<Text>(countLabel).data != '$count';
        step++
      ) {
        await tester.tap(plus);
        await tester.pumpAndSettle();
      }
      expect(tester.widget<Text>(countLabel).data, '$count');
      await tapVisible(tester, 'Runde starten');
      final imposters = <String>[];
      for (final _ in names) {
        final name = handoffName(tester, names);
        await tapVisible(tester, 'Geheimnis kurz ansehen');
        if (find.text('IMPOSTER').evaluate().isNotEmpty) imposters.add(name);
        await tapVisible(tester, 'Verdecken und weitergeben');
      }
      expect(imposters, hasLength(count));
      final duration = Duration(seconds: names.length * 15);
      final time =
          '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
      await tapVisible(tester, '$time starten');
      now = now.add(duration);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final innocent = names.singleWhere((name) => !imposters.contains(name));
      for (final suspect in [imposters.first, innocent]) {
        tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tapVisible(tester, suspect);
      }
      await tapVisible(tester, '2 Personen verdächtigen');
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Die Imposter gewinnen.'), findsOneWidget);
      expect(find.byType(ImposterSymbol), findsNWidgets(count));
      final portraits = find.byType(PlayerAvatarView);
      expect(portraits, findsNWidgets(count + 2));
      final first = tester.getRect(portraits.at(0));
      final second = tester.getRect(portraits.at(1));
      final last = tester.getRect(portraits.at(count - 1));
      expect(find.text('SECRET WORD SOCIETY'), findsNothing);
      expect(first.top, second.top);
      expect(first.overlaps(second), isFalse);
      for (var index = 0; index < count; index++) {
        expect(tester.getSize(portraits.at(index)), first.size);
      }
      expect(
        last.center.dx,
        closeTo((first.center.dx + second.center.dx) / 2, 1),
      );
      expect(last.top, greaterThan(first.bottom));
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      await tester.ensureVisible(find.text(imposters.first).first);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('${imposters.first}, Imposter'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text(imposters.first).last);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('${imposters.first}, richtig verdächtigt'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text(innocent));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('$innocent, falsch verdächtigt'),
        findsOneWidget,
      );
      await tapVisible(tester, 'Gruppe bearbeiten');
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets(
    'manual count on small display, semantics and at least one non-imposter',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();

      var now = DateTime.utc(2026);
      await pumpPreparation(
        tester,
        MyApp(catalogLoader: () async => testCatalog, now: () => now),
      );
      await readyGroup(tester);
      await showStart(tester);
      for (final label in ['1–2', '2']) {
        final plus = find.byTooltip('Mehr Imposter');
        await tester.scrollUntilVisible(plus, -140);
        await tester.ensureVisible(plus);
        await tester.pumpAndSettle();
        await tester.tap(plus);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('imposter-count')))
              .data,
          label,
        );
        expect(semanticsTree(tester), contains('Imposter-Anzahl: $label'));
      }
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.add).first,
            )
            .onPressed,
        isNull,
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(find.text('Automatisch'), findsNothing);
      await tapVisible(tester, 'Runde starten');
      expect(find.byTooltip('Mehr Imposter'), findsNothing);
      final imposters = <String>[];
      for (var person = 0; person < 3; person++) {
        final name = handoffName(tester);
        await tapVisible(tester, 'Geheimnis kurz ansehen');
        if (find.text('IMPOSTER').evaluate().isNotEmpty) {
          imposters.add(name);
        }
        await tapVisible(tester, 'Verdecken und weitergeben');
      }
      expect(imposters, hasLength(2));
      await tapVisible(tester, '00:45 starten');
      now = now.add(const Duration(seconds: 45));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      for (final name in imposters) {
        await tapVisible(tester, name);
      }
      await tapVisible(tester, '2 Personen verdächtigen');
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Die Gruppe gewinnt.'), findsOneWidget);
      expect(find.byType(ImposterSymbol), findsNWidgets(2));
      expect(find.byIcon(Icons.check), findsNWidgets(2));
      expect(find.byIcon(Icons.close), findsNothing);
      final portraits = find.byType(PlayerAvatarView);
      expect(tester.getSize(portraits.at(0)), tester.getSize(portraits.at(1)));
      expect(
        tester.getRect(portraits.at(0)).top,
        tester.getRect(portraits.at(1)).top,
      );
      await tapVisible(tester, 'Gruppe bearbeiten');
      await showStart(tester);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('imposter-count')),
        -140,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('imposter-count'))).data,
        '2',
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
