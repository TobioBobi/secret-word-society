import 'dart:convert';
import 'dart:math';

import 'package:image/image.dart' as img;

import 'package:flutter_test/flutter_test.dart';
import 'package:secret_word_society/game/game_round.dart';
import 'package:secret_word_society/game/game_session.dart';
import 'package:secret_word_society/game/word_catalog.dart';
import 'package:secret_word_society/game/player_photo.dart';
import 'package:secret_word_society/game/round_rules.dart';

void main() {
  test('restores group and conceals the same secret without redrawing', () {
    final session = GameSession();
    for (final name in ['Anna', 'Ben', 'Cem', 'Dora', 'Eva', 'Finn']) {
      session.addPlayer(name);
    }
    session.startRound(
      WordCatalog(
        languageCode: 'de',
        pairs: [
          WordPair(id: '1', word: 'Pizza', hint: 'Teig'),
          WordPair(id: '2', word: 'Kino', hint: 'Dunkel'),
        ],
      ),
      random: Random(4),
    );
    session.revealSecret();
    final person = session.round!.currentPlayer!;
    final secret = session.round!.currentSecret!;
    final restored = GameSession.restore(
      jsonDecode(jsonEncode(session.snapshot())),
    );
    expect(restored.players.map((p) => p.name), [
      'Anna',
      'Ben',
      'Cem',
      'Dora',
      'Eva',
      'Finn',
    ]);
    expect(restored.round!.phase, GamePhase.handoff);
    expect(restored.round!.currentPlayer!.id, person.id);
    expect(restored.round!.canAdvanceCard, isFalse);
    restored.revealSecret();
    expect(restored.round!.currentSecret!.text, secret.text);
    expect(restored.round!.currentSecret!.role, secret.role);
    restored.returnToGroup();
    restored.addPlayer('Gina');
    expect(restored.players.map((p) => p.id).toSet().length, 7);
  });

  test('restores settings, photo source, timer, selection, result and word history', () {
    final session = GameSession();
    for (final name in ['Anna', 'Ben', 'Cem', 'Dora', 'Eva', 'Finn']) {
      session.addPlayer(name);
    }
    session.setImposterChoice(ImposterChoice(2, 2));
    session.setDiscussionDuration(const Duration(seconds: 60));
    final sourceBytes = img.encodeJpg(img.Image(width: 16, height: 16));
    final renderedBytes = img.encodeJpg(img.Image(width: 8, height: 8));
    session.setPhoto(
      session.players.first.id,
      PlayerPhoto(
        PhotoSource(
          sourceBytes,
          [0, 0, 10, 10],
          [4, 5],
          [
            [2, 3],
            [6, 3],
          ],
          mouth: [4, 8],
        ),
        renderedBytes,
        PhotoEffect.alien,
        variation: const PhotoVariation(strength: 1.1, mirrorRight: true),
      ),
    );
    final avatar = session.players.first.avatar.seed;
    final catalog = WordCatalog(
      languageCode: 'de',
      pairs: [
        WordPair(id: '1', word: 'Pizza', hint: 'Teig'),
        WordPair(id: '2', word: 'Kino', hint: 'Dunkel'),
      ],
    );
    GameSession restore(GameSession value, {DateTime? now}) =>
        GameSession.restore(jsonDecode(jsonEncode(value.snapshot(now: now))));
    var current = restore(session);
    expect(current.players.first.avatar.seed, avatar);
    expect(current.players.first.photo!.source.bytes, sourceBytes);
    expect(current.players.first.photo!.source.mouth, [4, 8]);
    expect(current.players.first.photo!.bytes, renderedBytes);
    expect(current.players.first.photo!.variation.strength, 1.1);
    expect(current.players.first.photo!.variation.mirrorRight, isTrue);
    expect(current.imposterChoice.minimum, 2);
    expect(current.discussionDuration, const Duration(seconds: 60));
    current.startRound(catalog, random: Random(5));
    while (current.round!.phase == GamePhase.handoff) {
      current.revealSecret();
      current.hideAndAdvance();
    }
    current = restore(current);
    expect(current.round!.phase, GamePhase.ready);
    final now = DateTime.utc(2027);
    current.startDiscussion(now);
    current = restore(current);
    expect(
      current.round!.remainingDiscussionTime(
        now.add(const Duration(seconds: 10)),
      ),
      const Duration(seconds: 50),
    );
    current.advanceTime(now.add(const Duration(minutes: 2)));
    current.selectSuspect(current.players.first.id);
    current = restore(current);
    expect(current.round!.phase, GamePhase.voting);
    expect(current.round!.suspects.single.id, current.players.first.id);
    current.confirmSuspect(now);
    current = restore(current, now: now.add(const Duration(seconds: 1)));
    expect(current.round!.phase, GamePhase.reveal);
    expect(current.round!.revealEndsAt, isNull);
    expect(
      current.round!.remainingRevealTime(now.add(const Duration(days: 1))),
      const Duration(seconds: 2),
    );
    current.resumeReveal(now);
    current.advanceTime(now.add(const Duration(seconds: 2)));
    final result = current.round!.result!;
    current = restore(current);
    expect(current.round!.result!.word, result.word);
    expect(
      current.round!.result!.imposters.map((p) => p.id),
      result.imposters.map((p) => p.id),
    );
    expect(current.round!.result!.winner, result.winner);
    current.newRound();
    while (current.round!.phase == GamePhase.handoff) {
      current.revealSecret();
      if (current.round!.currentSecret!.role == PlayerRole.group) {
        expect(current.round!.currentSecret!.text, isNot(result.word));
      }
      current.hideAndAdvance();
    }
    current = restore(current);
    expect(current.round!.phase, GamePhase.ready);
  });

  test('well-formed JSON with impossible settings is rejected', () {
    final session = GameSession()
      ..addPlayer('Anna')
      ..addPlayer('Ben')
      ..addPlayer('Cem');
    final corrupt =
        jsonDecode(jsonEncode(session.snapshot())) as Map<String, dynamic>;
    corrupt['imposterChoice'] = 100;
    expect(() => GameSession.restore(corrupt), throwsFormatException);
  });
}
