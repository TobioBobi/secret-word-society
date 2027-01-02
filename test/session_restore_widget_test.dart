import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_word_society/main.dart';
import 'package:secret_word_society/game/game_session.dart';
import 'package:secret_word_society/ui/time_up_card.dart';

import 'widget_test.dart' show addName, pumpPreparation, testCatalog;

void main() {
  testWidgets('restores the group screen and name draft after app recreation', (
    tester,
  ) async {
    String? saved;
    await pumpPreparation(tester, MyApp(saveSession: (value) => saved = value));
    await addName(tester, 'Anna');
    await tester.enterText(find.byType(TextField), 'Ben');
    await tester.pumpAndSettle();
    expect(jsonDecode(saved!)['name'], 'Ben');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MyApp(savedSession: saved));
    await tester.pumpAndSettle();
    expect(find.text('Wer ist dabei?'), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Ben'), findsOneWidget);
    await addName(tester, 'Ben');
    expect(find.text('Ben'), findsOneWidget);
  });

  testWidgets('corrupt saved session starts with a clear recovery message', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp(savedSession: '{broken'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('konnte nicht wiederhergestellt werden'),
      findsOneWidget,
    );
    await tester.tap(find.text('Spielen'));
    await tester.pumpAndSettle();
    expect(find.text('Noch keine Personen'), findsOneWidget);
  });

  testWidgets('a restored expired discussion goes straight to static voting', (
    tester,
  ) async {
    final session = GameSession()
      ..addPlayer('Anna')
      ..addPlayer('Ben')
      ..addPlayer('Cem')
      ..startRound(testCatalog);
    for (var index = 0; index < 3; index++) {
      session.revealSecret();
      session.hideAndAdvance();
    }
    final started = DateTime.utc(2027);
    session.startDiscussion(started);
    await tester.pumpWidget(
      MyApp(
        savedSession: jsonEncode({
          'session': session.snapshot(),
          'name': '',
          'inGame': true,
        }),
        now: () => started.add(const Duration(minutes: 2)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Zeit ist um!'), findsOneWidget);
    expect(tester.widget<TimeUpCard>(find.byType(TimeUpCard)).animate, isFalse);
    expect(find.text('Anna'), findsOneWidget);
  });
}
