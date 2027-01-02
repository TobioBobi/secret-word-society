import 'package:flutter/material.dart';

import '../game/game_round.dart';
import '../game/player.dart';
import '../l10n/app_localizations.dart';
import 'cutout.dart';
import 'imposter_symbol.dart';
import 'party_theme.dart';
import 'player_avatar.dart';

class RoundResultView extends StatelessWidget {
  const RoundResultView({super.key, required this.result});

  final RoundResult result;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CutoutSurface(
          color: PartyColors.coral,
          foregroundColor: PartyColors.background,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  strings.resultImposter(result.imposters.length),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 12.0;
                  final multiple = result.imposters.length > 1;
                  final width = multiple
                      ? ((constraints.maxWidth - gap) / 2).clamp(0.0, 210.0)
                      : constraints.maxWidth.clamp(0.0, 240.0);
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final player in result.imposters)
                        SizedBox(
                          width: width,
                          child: _ImposterPortrait(
                            player: player,
                            width: width,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CutoutSurface(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text(strings.resultSuspect)),
              const SizedBox(height: 6),
              for (final suspect in result.suspects)
                _SuspectRow(
                  player: suspect,
                  correct: result.imposters.any(
                    (player) => player.id == suspect.id,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CutoutSurface(
          padding: const EdgeInsets.all(12),
          child: Semantics(
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.resultWord,
                  style: const TextStyle(color: PartyColors.muted),
                ),
                Text(
                  result.word,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ImposterPortrait extends StatelessWidget {
  const _ImposterPortrait({required this.player, required this.width});

  final Player player;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).resultImposterPlayer(player.name),
    excludeSemantics: true,
    child: Column(
      children: [
        Stack(
          children: [
            Padding(
              // Reserve the corner for the badge, outside the circular image.
              padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
              child: PlayerAvatarView(
                avatar: player.avatar,
                photo: player.photo,
                size: width - 24,
                featured: true,
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: DecoratedBox(
                decoration: const ShapeDecoration(
                  color: PartyColors.coral,
                  shape: PaperBorder(
                    side: BorderSide(color: PartyColors.background, width: 3),
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: SizedBox.square(
                    dimension: 28,
                    child: ImposterSymbol(),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          player.name,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
      ],
    ),
  );
}

class _SuspectRow extends StatelessWidget {
  const _SuspectRow({required this.player, required this.correct});

  final Player player;
  final bool correct;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Semantics(
      label: correct
          ? strings.resultCorrectSuspect(player.name)
          : strings.resultIncorrectSuspect(player.name),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            shape: PaperBorder(side: BorderSide(color: PartyColors.outline)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                PlayerAvatarView(
                  avatar: player.avatar,
                  photo: player.photo,
                  size: 40,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    player.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  correct ? Icons.check : Icons.close,
                  color: correct ? PartyColors.lime : PartyColors.coral,
                  size: 30,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
