import 'dart:convert';
import 'dart:math';

import 'word_catalog.dart';

/// Session-only draw source, shared by rounds, never by separate sessions.
/// Drawing randomly from the remaining pairs is equivalent to shuffling a deck.
final class WordDeck {
  WordDeck(this.catalog);

  final WordCatalog catalog;
  final List<WordPair> _remaining = [];
  WordPair? _previous;

  Map<String, Object?> snapshot() => {
    'languageCode': catalog.languageCode,
    'pairs': catalog.pairs
        .map(
          (p) => {
            'id': p.id,
            'word': p.word,
            'hint': p.hint,
            'additionalHints': p.hints.skip(1).toList(),
          },
        )
        .toList(),
    'remaining': _remaining.map((p) => p.id).toList(),
    'previous': _previous?.id,
  };

  factory WordDeck.restore(Map<String, dynamic> data) {
    final deck = WordDeck(WordCatalog.fromJson(jsonEncode(data)));
    WordPair pair(String id) =>
        deck.catalog.pairs.singleWhere((p) => p.id == id);
    final remaining = (data['remaining'] as List).cast<String>();
    if (remaining.toSet().length != remaining.length ||
        remaining.contains(data['previous'])) {
      throw const FormatException('Invalid word history');
    }
    deck._remaining.addAll(remaining.map(pair));
    final previous = data['previous'] as String?;
    if (previous != null) deck._previous = pair(previous);
    return deck;
  }

  WordPair get lastDraw => _previous ?? (throw StateError('No previous draw'));

  /// Reloading identical assets must not reset the session's word history.
  bool matches(WordCatalog other) {
    if (catalog.languageCode != other.languageCode ||
        catalog.pairs.length != other.pairs.length) {
      return false;
    }
    for (var index = 0; index < catalog.pairs.length; index++) {
      final first = catalog.pairs[index];
      final second = other.pairs[index];
      if (first.id != second.id ||
          first.word != second.word ||
          first.hints.length != second.hints.length) {
        return false;
      }
      for (var hint = 0; hint < first.hints.length; hint++) {
        if (first.hints[hint] != second.hints[hint]) return false;
      }
    }
    return true;
  }

  WordPair draw(Random random) {
    final refilling = _remaining.isEmpty;
    if (refilling) _remaining.addAll(catalog.pairs);

    // At a cycle boundary, choose uniformly among all but the previous word.
    // A one-word catalog necessarily repeats, but must still remain playable.
    final avoidPrevious =
        refilling && _previous != null && _remaining.length > 1;
    var index = random.nextInt(_remaining.length - (avoidPrevious ? 1 : 0));
    if (avoidPrevious && index >= _remaining.indexOf(_previous!)) index++;
    final pair = _remaining.removeAt(index);
    _previous = pair;
    return pair;
  }
}
