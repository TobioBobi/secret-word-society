import 'dart:math';

import 'player.dart';
import 'round_rules.dart';
import 'word_catalog.dart';
import 'word_deck.dart';

enum GamePhase { handoff, secret, ready, discussion, voting, reveal, result }

enum PlayerRole { group, imposter }

enum Winner { group, imposter }

/// Contains exactly the information the current player may see.
final class PlayerSecret {
  const PlayerSecret({required this.role, required this.text});

  final PlayerRole role;
  final String text;
}

final class RoundResult {
  RoundResult({
    required Iterable<Player> imposters,
    required Iterable<Player> suspects,
    required this.word,
  }) : imposters = List.unmodifiable(imposters),
       suspects = List.unmodifiable(suspects);

  final List<Player> imposters;
  final List<Player> suspects;
  final String word;

  bool isImposter(Player player) =>
      imposters.any((imposter) => imposter.id == player.id);

  Winner get winner =>
      suspects.length == imposters.length && suspects.every(isImposter)
      ? Winner.group
      : Winner.imposter;
}

/// Immutable round state. UI callers replace their snapshot after each action.
///
/// The selected pair and role assignment stay private until their intended
/// phase. Do not retain old, revealed snapshots in navigation or restoration.
final class GameRound {
  GameRound._({
    required this.players,
    required this._deck,
    required this._random,
    required this._pair,
    required this._imposterHints,
    required this._handoffOrder,
    required this.discussionDuration,
    required this.imposterChoice,
    this.phase = GamePhase.handoff,
    this._handoffIndex = 0,
    this.hasViewedSecret = false,
    this.discussionEndsAt,
    this.suspects = const [],
    this.revealEndsAt,
    this.revealRemaining = revealDuration,
  });

  factory GameRound.start({
    required Iterable<Player> players,
    required WordCatalog catalog,
    Random? random,
    Duration? discussionDuration,
    ImposterChoice? imposterChoice,
  }) => GameRound.fromDeck(
    players: players,
    deck: WordDeck(catalog),
    random: random,
    discussionDuration: discussionDuration,
    imposterChoice: imposterChoice,
  );

  /// Reuses a session's draw source; only starting a round consumes a word.
  factory GameRound.fromDeck({
    required Iterable<Player> players,
    required WordDeck deck,
    Random? random,
    Duration? discussionDuration,
    ImposterChoice? imposterChoice,
    String? previousStartPlayerId,
  }) {
    final group = List<Player>.unmodifiable(players);
    RoundRules.validate(group.length);
    final duration =
        discussionDuration ?? RoundRules.discussionDuration(group.length);
    RoundRules.validateDuration(duration);
    if (group.map((player) => player.id).toSet().length != group.length ||
        group.map((player) => player.name.toLowerCase()).toSet().length !=
            group.length) {
      throw ArgumentError('Player IDs and names must be unique.');
    }
    final source = random ?? Random();
    final choice = imposterChoice ?? ImposterChoice.automatic(group.length);
    choice.validateFor(group.length);
    final pair = deck.draw(source);
    final count = choice.draw(source);
    // Partial Fisher–Yates: unique, uniformly selected players without retries.
    final indices = List.generate(group.length, (index) => index);
    final hints = pair.hints.toList()..shuffle(source);
    final assignments = <int, String>{};
    for (var index = 0; index < count; index++) {
      final chosen = index + source.nextInt(group.length - index);
      final value = indices[chosen];
      indices[chosen] = indices[index];
      indices[index] = value;
      assignments[value] = hints[index % hints.length];
    }
    // Choose the start uniformly among eligible identities, then follow
    // the group's seating order, wrapping around at the end of the list.
    final eligible = [
      for (var i = 0; i < group.length; i++)
        if (group[i].id != previousStartPlayerId) i,
    ];
    final first = eligible[source.nextInt(eligible.length)];
    final handoffOrder = [
      for (var offset = 0; offset < group.length; offset++)
        (first + offset) % group.length,
    ];
    return GameRound._(
      players: group,
      deck: deck,
      random: source,
      pair: pair,
      imposterHints: Map.unmodifiable(assignments),
      handoffOrder: List.unmodifiable(handoffOrder),
      discussionDuration: duration,
      imposterChoice: choice,
    );
  }

  Map<String, Object?> snapshot({DateTime? now}) => {
    'phase': phase.name,
    'imposterHints': _imposterHints.map(
      (index, hint) => MapEntry('$index', hint),
    ),
    'handoffOrder': _handoffOrder,
    'handoffIndex': _handoffIndex,
    'duration': discussionDuration.inMicroseconds,
    'choice': imposterChoice.step,
    'discussionEndsAt': discussionEndsAt?.microsecondsSinceEpoch,
    'suspects': suspects.map((p) => p.id).toList(),
    'revealRemaining':
        (now != null && phase == GamePhase.reveal
                ? remainingRevealTime(now)
                : revealRemaining)
            .inMicroseconds,
  };

  factory GameRound.restore(
    Map<String, dynamic> data,
    List<Player> players,
    WordDeck deck,
  ) {
    RoundRules.validate(players.length);
    final pair = deck.lastDraw;
    final choice = ImposterChoice.fromStep(data['choice'] as int)
      ..validateFor(players.length);
    final duration = Duration(microseconds: data['duration'] as int);
    RoundRules.validateDuration(duration);
    final phase = GamePhase.values.byName(data['phase'] as String);
    final order = (data['handoffOrder'] as List).cast<int>();
    final index = data['handoffIndex'] as int;
    final hints = (data['imposterHints'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(int.parse(k), v as String),
    );
    final suspects = (data['suspects'] as List)
        .cast<String>()
        .map((id) => players.singleWhere((p) => p.id == id))
        .toList();
    final remaining = Duration(microseconds: data['revealRemaining'] as int);
    final endsAt = data['discussionEndsAt'] as int?;
    if (order.length != players.length ||
        order.toSet().length != players.length ||
        order.any((i) => i < 0 || i >= players.length) ||
        order.asMap().entries.any(
          (entry) => entry.value != (order.first + entry.key) % players.length,
        ) ||
        index < 0 ||
        index >= players.length ||
        (phase.index >= GamePhase.ready.index && index != players.length - 1) ||
        hints.length < choice.minimum ||
        hints.length > choice.maximum ||
        hints.entries.any(
          (e) =>
              e.key < 0 ||
              e.key >= players.length ||
              !pair.hints.contains(e.value),
        ) ||
        suspects.toSet().length != suspects.length ||
        suspects.length > choice.maximum ||
        (phase.index < GamePhase.voting.index && suspects.isNotEmpty) ||
        (phase.index < GamePhase.discussion.index && endsAt != null) ||
        (phase.index >= GamePhase.reveal.index && suspects.isEmpty) ||
        (phase.index >= GamePhase.discussion.index && endsAt == null) ||
        remaining.isNegative ||
        remaining > revealDuration) {
      throw const FormatException('Invalid round');
    }
    return GameRound._(
      players: List.unmodifiable(players),
      deck: deck,
      random: Random(),
      pair: pair,
      imposterHints: Map.unmodifiable(hints),
      handoffOrder: List.unmodifiable(order),
      discussionDuration: duration,
      imposterChoice: choice,
      phase: phase == GamePhase.secret ? GamePhase.handoff : phase,
      handoffIndex: index,
      discussionEndsAt: endsAt == null
          ? null
          : DateTime.fromMicrosecondsSinceEpoch(endsAt),
      suspects: List.unmodifiable(suspects),
      revealRemaining: remaining,
      // A restored reveal stays paused until the screen is visible again.
    );
  }

  static const minimumPlayers = RoundRules.minimumPlayers;
  final Duration discussionDuration;
  final ImposterChoice imposterChoice;
  bool get allowsMultipleSuspects => imposterChoice.maximum > 1;
  int get maximumSuspects => imposterChoice.maximum;

  /// The public choice never depends on the secret role draw.
  bool canSelectSuspect(String playerId) =>
      !allowsMultipleSuspects ||
      suspects.length < maximumSuspects ||
      suspects.any((player) => player.id == playerId);
  static const revealDuration = Duration(seconds: 3);

  final List<Player> players;
  final GamePhase phase;
  final bool hasViewedSecret;

  bool get canAdvanceCard =>
      hasViewedSecret &&
      (phase == GamePhase.handoff || phase == GamePhase.secret);
  final DateTime? discussionEndsAt;
  final List<Player> suspects;
  final DateTime? revealEndsAt;
  final Duration revealRemaining;
  final WordDeck _deck;
  final Random _random;
  final WordPair _pair;
  final Map<int, String> _imposterHints;
  final int _handoffIndex;
  final List<int> _handoffOrder;

  String get languageCode => _deck.catalog.languageCode;

  Player? get currentPlayer =>
      phase == GamePhase.handoff || phase == GamePhase.secret
      ? players[_handoffOrder[_handoffIndex]]
      : null;

  /// One-based progress while handing out secrets, absent afterwards.
  int? get currentPlayerNumber =>
      currentPlayer == null ? null : _handoffIndex + 1;

  PlayerSecret? get currentSecret {
    if (phase != GamePhase.secret) return null;
    final hint = _imposterHints[_handoffOrder[_handoffIndex]];
    final isImposter = hint != null;
    return PlayerSecret(
      role: isImposter ? PlayerRole.imposter : PlayerRole.group,
      text: hint ?? _pair.word,
    );
  }

  RoundResult? get result => phase == GamePhase.result
      ? RoundResult(
          imposters: [
            for (var i = 0; i < players.length; i++)
              if (_imposterHints.containsKey(i)) players[i],
          ],
          suspects: suspects,
          word: _pair.word,
        )
      : null;

  GameRound revealSecret({bool markAsViewed = true}) {
    _requirePhase(GamePhase.handoff);
    return _copy(
      phase: GamePhase.secret,
      hasViewedSecret: hasViewedSecret || markAsViewed,
    );
  }

  /// Records that enough of the secret was viewed to allow handing off.
  GameRound markSecretViewed() {
    _requirePhase(GamePhase.secret);
    return hasViewedSecret ? this : _copy(phase: phase, hasViewedSecret: true);
  }

  /// Conceals on interruption without advancing to another person.
  GameRound concealSecret({bool resetViewed = false}) =>
      phase == GamePhase.secret || (phase == GamePhase.handoff && resetViewed)
      ? _copy(
          phase: GamePhase.handoff,
          hasViewedSecret: resetViewed ? false : hasViewedSecret,
        )
      : this;

  /// Concealment and advancing happen in a single state change.
  GameRound hideAndAdvance() {
    if (!canAdvanceCard) {
      throw StateError('Cards can only advance during handoff.');
    }
    final isLast = _handoffIndex == players.length - 1;
    return _copy(
      phase: isLast ? GamePhase.ready : GamePhase.handoff,
      handoffIndex: isLast ? _handoffIndex : _handoffIndex + 1,
      hasViewedSecret: false,
    );
  }

  GameRound startDiscussion(DateTime now) {
    _requirePhase(GamePhase.ready);
    return _copy(
      phase: GamePhase.discussion,
      discussionEndsAt: now.add(discussionDuration),
    );
  }

  GameRound withDiscussionDuration(Duration duration) {
    _requirePhase(GamePhase.ready);
    RoundRules.validateDuration(duration);
    return _copy(phase: phase, discussionDuration: duration);
  }

  GameRound skipDiscussion() {
    _requirePhase(GamePhase.discussion);
    return _copy(phase: GamePhase.voting);
  }

  /// Derives remaining time from a deadline, including time spent off screen.
  Duration remainingDiscussionTime(DateTime now) {
    if (phase == GamePhase.voting ||
        phase == GamePhase.reveal ||
        phase == GamePhase.result) {
      return Duration.zero;
    }
    if (discussionEndsAt == null) return discussionDuration;
    final remaining = discussionEndsAt!.difference(now);
    if (remaining.isNegative) return Duration.zero;
    return remaining > discussionDuration ? discussionDuration : remaining;
  }

  /// Called by UI timer ticks and when resuming the app.
  GameRound advanceTime(DateTime now) {
    if (phase == GamePhase.reveal) {
      return revealEndsAt != null && remainingRevealTime(now) == Duration.zero
          ? _copy(phase: GamePhase.result)
          : this;
    }
    _requirePhase(GamePhase.discussion);
    return now.isBefore(discussionEndsAt!)
        ? this
        : _copy(phase: GamePhase.voting);
  }

  GameRound selectSuspect(String playerId) {
    _requirePhase(GamePhase.voting);
    final index = players.indexWhere((player) => player.id == playerId);
    if (index == -1) throw ArgumentError('Suspect must belong to this round.');
    if (!allowsMultipleSuspects) {
      return _copy(phase: phase, suspects: List.unmodifiable([players[index]]));
    }
    if (!canSelectSuspect(playerId)) return this;
    final selected = suspects.any((player) => player.id == playerId)
        ? suspects.where((player) => player.id != playerId).toList()
        : [...suspects, players[index]];
    return _copy(phase: phase, suspects: List.unmodifiable(selected));
  }

  GameRound confirmSuspect(DateTime now) {
    _requirePhase(GamePhase.voting);
    if (suspects.isEmpty) throw StateError('Select a suspect first.');
    return _copy(
      phase: GamePhase.reveal,
      revealEndsAt: now.add(revealDuration),
    );
  }

  Duration remainingRevealTime(DateTime now) {
    if (phase == GamePhase.result) return Duration.zero;
    if (revealEndsAt == null) return revealRemaining;
    final remaining = revealEndsAt!.difference(now);
    if (remaining.isNegative) return Duration.zero;
    return remaining > revealRemaining ? revealRemaining : remaining;
  }

  /// Freeze suspense while the app or a confirmation dialog covers the round.
  GameRound pauseReveal(DateTime now) => phase != GamePhase.reveal
      ? this
      : _copy(
          phase: phase,
          pauseReveal: true,
          revealRemaining: remainingRevealTime(now),
        );

  GameRound resumeReveal(DateTime now) =>
      phase != GamePhase.reveal || revealEndsAt != null
      ? this
      : _copy(phase: phase, revealEndsAt: now.add(revealRemaining));

  /// Retains the group and word deck; the imposter is drawn independently anew.
  GameRound newRound() {
    _requirePhase(GamePhase.result);
    return GameRound.fromDeck(
      players: players,
      deck: _deck,
      random: _random,
      discussionDuration: discussionDuration,
      imposterChoice: imposterChoice,
      previousStartPlayerId: players[_handoffOrder.first].id,
    );
  }

  void _requirePhase(GamePhase expected) {
    if (phase != expected) {
      throw StateError('Action is not available in the current phase.');
    }
  }

  GameRound _copy({
    required GamePhase phase,
    int? handoffIndex,
    bool? hasViewedSecret,
    DateTime? discussionEndsAt,
    List<Player>? suspects,
    DateTime? revealEndsAt,
    Duration? revealRemaining,
    bool pauseReveal = false,
    Duration? discussionDuration,
  }) => GameRound._(
    players: players,
    deck: _deck,
    random: _random,
    pair: _pair,
    imposterHints: _imposterHints,
    handoffOrder: _handoffOrder,
    discussionDuration: discussionDuration ?? this.discussionDuration,
    imposterChoice: imposterChoice,
    phase: phase,
    handoffIndex: handoffIndex ?? _handoffIndex,
    hasViewedSecret: hasViewedSecret ?? this.hasViewedSecret,
    discussionEndsAt: discussionEndsAt ?? this.discussionEndsAt,
    suspects: suspects ?? this.suspects,
    revealEndsAt: pauseReveal ? null : revealEndsAt ?? this.revealEndsAt,
    revealRemaining: revealRemaining ?? this.revealRemaining,
  );
}
