import 'dart:math';

import 'game_round.dart';
import 'player.dart';
import 'player_photo.dart';
import 'round_rules.dart';
import 'player_avatar.dart';
import 'word_catalog.dart';
import 'word_deck.dart';

enum NameProblem { empty, duplicate, groupFull }

/// Group and current round, with a private session snapshot.
final class GameSession {
  final List<Player> _players = [];
  int _nextPlayerId = 0;
  GameRound? _round;
  WordDeck? _deck;
  Duration? _manualDuration;
  ImposterChoice? _manualImposterChoice;
  String? _previousStartPlayerId;

  GameSession();

  Map<String, Object?> snapshot({DateTime? now}) => {
    'version': 1,
    'players': _players
        .map(
          (p) => {
            'id': p.id,
            'name': p.name,
            'avatar': p.avatar.seed,
            'photo': p.photo?.snapshot(),
          },
        )
        .toList(),
    'nextPlayerId': _nextPlayerId,
    'duration': _manualDuration?.inMicroseconds,
    'imposterChoice': _manualImposterChoice?.step,
    'previousStart': _previousStartPlayerId,
    'deck': _deck?.snapshot(),
    'round': _round?.snapshot(now: now),
  };

  factory GameSession.restore(Map<String, dynamic> data) {
    if (data['version'] != 1) {
      throw const FormatException('Unknown session version');
    }
    final session = GameSession();
    for (final p in (data['players'] as List).cast<Map<String, dynamic>>()) {
      final photo = p['photo'] as Map<String, dynamic>?;
      final name = p['name'] as String;
      final avatar = p['avatar'] as String;
      if (name.isEmpty || name.trim() != name || avatar.isEmpty) {
        throw const FormatException('Invalid player appearance');
      }
      session._players.add(
        Player(
          id: p['id'] as String,
          name: name,
          avatar: PlayerAvatar(seed: avatar),
          photo: photo == null ? null : PlayerPhoto.restore(photo),
        ),
      );
    }
    final players = session._players;
    session._nextPlayerId = data['nextPlayerId'] as int;
    if (players.length > RoundRules.maximumPlayers ||
        players.map((p) => p.name.toLowerCase()).toSet().length !=
            players.length ||
        players.map((p) => p.id).toSet().length != players.length ||
        session._nextPlayerId < 0 ||
        players.any(
          (p) =>
              !RegExp(r'^player-[0-9]+$').hasMatch(p.id) ||
              int.parse(p.id.substring(7)) >= session._nextPlayerId,
        )) {
      throw const FormatException('Invalid player group');
    }
    final duration = data['duration'] as int?;
    if (duration != null) {
      session._manualDuration = Duration(microseconds: duration);
      RoundRules.validateDuration(session._manualDuration!);
    }
    final choice = data['imposterChoice'] as int?;
    if (choice != null) {
      final restoredChoice = ImposterChoice.fromStep(choice);
      if (players.isEmpty ||
          restoredChoice.maximum > max(1, players.length - 1)) {
        throw const FormatException('Invalid imposter choice');
      }
      session._manualImposterChoice = restoredChoice;
    }
    session._previousStartPlayerId = data['previousStart'] as String?;
    final deck = data['deck'] as Map<String, dynamic>?;
    if (deck != null) session._deck = WordDeck.restore(deck);
    final round = data['round'] as Map<String, dynamic>?;
    if (round != null) {
      session._round = GameRound.restore(round, players, session._deck!);
    }
    return session;
  }

  ImposterChoice get imposterChoice =>
      _round?.imposterChoice ??
      _manualImposterChoice ??
      ImposterChoice.automatic(_players.length);

  void setImposterChoice(ImposterChoice choice) {
    _requireSetup();
    choice.validateFor(_players.length);
    _manualImposterChoice = choice;
  }

  bool get hasManualDuration => _manualDuration != null;
  Duration get discussionDuration =>
      _round?.discussionDuration ??
      _manualDuration ??
      RoundRules.discussionDuration(_players.length);

  /// A manual choice lasts for this session, including group edits.
  /// Null restores the automatic group-size duration.
  void setDiscussionDuration(Duration? duration) {
    if (_round != null && _round!.phase != GamePhase.ready) {
      throw StateError('Duration can only change before the timer starts.');
    }
    if (duration != null) RoundRules.validateDuration(duration);
    final selected = duration ?? RoundRules.discussionDuration(_players.length);
    final updatedRound = _round?.withDiscussionDuration(selected);
    _manualDuration = duration;
    _round = updatedRound;
  }

  List<Player> get players => List.unmodifiable(_players);
  GameRound? get round => _round;
  bool get canStart =>
      _round == null &&
      _players.length >= GameRound.minimumPlayers &&
      _players.length <= RoundRules.maximumPlayers;

  NameProblem? addPlayer(String input) {
    _requireSetup();
    final name = input.trim();
    if (name.isEmpty) return NameProblem.empty;
    if (_players.any(
      (player) => player.name.toLowerCase() == name.toLowerCase(),
    )) {
      return NameProblem.duplicate;
    }
    if (_players.length >= RoundRules.maximumPlayers) {
      return NameProblem.groupFull;
    }
    _players.add(Player(id: 'player-${_nextPlayerId++}', name: name));
    return null;
  }

  NameProblem? renamePlayer(String id, String input) {
    _requireSetup();
    final index = _players.indexWhere((player) => player.id == id);
    if (index < 0) throw ArgumentError('Unknown player.');
    final name = input.trim();
    if (name.isEmpty) return NameProblem.empty;
    if (_players.any(
      (player) =>
          player.id != id && player.name.toLowerCase() == name.toLowerCase(),
    )) {
      return NameProblem.duplicate;
    }
    final player = _players[index];
    _players[index] = Player(
      id: id,
      name: name,
      avatar: player.avatar,
      photo: player.photo,
    );
    return null;
  }

  void rerollAvatar(String id) {
    _requireSetup();
    final index = _players.indexWhere((player) => player.id == id);
    if (index < 0) throw ArgumentError('Unknown player.');
    final player = _players[index];
    _players[index] = Player(
      id: id,
      name: player.name,
      avatar: PlayerAvatar.random(),
      photo: player.photo,
    );
  }

  void setPhoto(String id, PlayerPhoto? photo) {
    _requireSetup();
    final index = _players.indexWhere((p) => p.id == id);
    if (index < 0) throw ArgumentError('Unknown player.');
    final player = _players[index];
    _players[index] = Player(
      id: id,
      name: player.name,
      avatar: player.avatar,
      photo: photo,
    );
  }

  void removePlayer(String id) {
    _requireSetup();
    _players.removeWhere((player) => player.id == id);
    if (_manualImposterChoice != null &&
        _players.isNotEmpty &&
        _manualImposterChoice!.maximum >= _players.length) {
      _manualImposterChoice = ImposterChoice(
        max(1, _players.length - 1),
        max(1, _players.length - 1),
      );
    } else if (_players.isEmpty) {
      _manualImposterChoice = null;
    }
  }

  void startRound(WordCatalog catalog, {Random? random}) {
    _requireSetup();
    final deck = _deck?.matches(catalog) == true ? _deck! : WordDeck(catalog);
    _round = GameRound.fromDeck(
      players: _players,
      deck: deck,
      random: random,
      discussionDuration: _manualDuration,
      imposterChoice: imposterChoice,
      previousStartPlayerId: _previousStartPlayerId,
    );
    _previousStartPlayerId = _round!.currentPlayer!.id;
    _deck = deck;
  }

  void revealSecret({bool markAsViewed = true}) =>
      _round = _requireRound().revealSecret(markAsViewed: markAsViewed);

  void markSecretViewed() => _round = _requireRound().markSecretViewed();

  void hideAndAdvance() => _round = _requireRound().hideAndAdvance();

  void concealSecret({bool resetViewed = false}) =>
      _round = _round?.concealSecret(resetViewed: resetViewed);

  void startDiscussion(DateTime now) =>
      _round = _requireRound().startDiscussion(now);

  void advanceTime(DateTime now) => _round = _requireRound().advanceTime(now);

  void skipDiscussion() => _round = _requireRound().skipDiscussion();

  void selectSuspect(String playerId) =>
      _round = _requireRound().selectSuspect(playerId);

  void confirmSuspect(DateTime now) =>
      _round = _requireRound().confirmSuspect(now);

  void pauseReveal(DateTime now) => _round = _round?.pauseReveal(now);

  void resumeReveal(DateTime now) => _round = _round?.resumeReveal(now);

  void newRound() {
    _round = _requireRound().newRound();
    _previousStartPlayerId = _round!.currentPlayer!.id;
  }

  GameRound _requireRound() =>
      _round ?? (throw StateError('Start a round first.'));

  /// Editing the group discards the round, never the names.
  void returnToGroup() => _round = null;

  void _requireSetup() {
    if (_round != null) throw StateError('Return to the group before editing.');
  }
}
