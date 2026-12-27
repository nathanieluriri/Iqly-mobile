import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/navigation.dart';
import '../../core/responsive.dart';
import '../../core/system_ui.dart';
import '../../core/transitions.dart';
import '../../data/challenge_boards.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/icon.dart';
import '../../ui/pressable.dart';
import '../../ui/top_bar.dart';
import '../discover/business_art.dart';
import 'leaderboard_states.dart';
import 'outcomes_state.dart';
import 'ranking.dart';
import 'result_screen.dart';

final challengeBoardsProvider =
    FutureProvider.autoDispose<List<ChallengeBoard>>(
      (ref) => ref.watch(repositoryProvider).challengeBoards(),
    );

final challengeRankingProvider = FutureProvider.autoDispose
    .family<List<RankedWinner>, String>(
      (ref, id) => ref.watch(repositoryProvider).challengeRanking(id),
    );

String challengeRankingPath(String id) =>
    '${Routes.pointsLeaderboard}/${Uri.encodeComponent(id)}';

/// The challenges decided last on the Leaderboard's Challenges tab. No frame
/// draws it: the rows follow the web app's.
class ChallengeBoardsList extends ConsumerWidget {
  const ChallengeBoardsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(challengeBoardsProvider)) {
      AsyncValue(value: final boards?) when boards.isNotEmpty =>
        ListView.separated(
          padding: const EdgeInsets.all(IqSpace.s4),
          itemCount: boards.length,
          separatorBuilder: (_, _) => const SizedBox(height: IqSpace.s3),
          itemBuilder: (context, i) => _BoardCard(board: boards[i]),
        ),
      AsyncValue(hasValue: true) => const LeaderboardEmpty(),
      AsyncError() => LeaderboardEmpty(
        onRetry: () => ref.invalidate(challengeBoardsProvider),
      ),
      _ => const LeaderboardLoading(),
    };
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.board});

  final ChallengeBoard board;

  String get _line {
    final rank = board.yourRank;
    final amount = board.yourAmountKobo;
    if (rank != null && amount != null) {
      return 'You came ${ordinal(rank)} · ${rewardPool(amount)}';
    }
    final first = board.top.firstOrNull?.name ?? 'Anonymous';
    return '$first came 1st · ${winnersLabel(board.winners)}';
  }

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: IqPressable(
        tactile: false,
        onTap: () => context.open(challengeRankingPath(board.id), extra: board),
        builder: (context, pressed) => Container(
          padding: const EdgeInsets.all(IqSpace.s4),
          decoration: BoxDecoration(
            color: pressed ? IqColors.panel : IqColors.card,
            borderRadius: BorderRadius.circular(IqRadius.xl),
            border: Border.all(color: IqColors.line),
          ),
          child: Row(
            children: [
              ClipOval(
                child: businessMark(
                  logo: board.logo,
                  name: board.businessName,
                  size: 40,
                ),
              ),
              const SizedBox(width: IqSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      board.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: IqText.bodyStrong.copyWith(color: IqColors.fg),
                    ),
                    const SizedBox(height: IqSpace.s0p5),
                    Text(
                      _line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: IqText.small.copyWith(color: IqColors.fg2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: IqSpace.s3),
              const IqIcon(IqIcons.forward, size: 18, color: IqColors.fg2),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every winner of one challenge, opened from the Challenges tab.
class ChallengeRankingScreen extends ConsumerWidget {
  const ChallengeRankingScreen({super.key, required this.id, this.board});

  final String id;
  final ChallengeBoard? board;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranking = ref.watch(challengeRankingProvider(id));
    final board =
        this.board ??
        ref
            .watch(challengeBoardsProvider)
            .value
            ?.where((b) => b.id == id)
            .firstOrNull;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: IqSystemUi.paper,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: IqColors.bg,
        body: SafeArea(
          maintainBottomViewPadding: true,
          child: CenteredContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IqTopBar(
                  variant: IqTopBarVariant.page,
                  title: 'Leaderboard',
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.go(
                          Routes.pointsLeaderboard,
                          extra: NavDirection.back,
                        ),
                ),
                Expanded(
                  child: switch (ranking) {
                    AsyncValue(value: final winners?) when winners.isNotEmpty =>
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(IqSpace.s4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (board != null) ...[
                              Text(
                                board.title,
                                style: IqText.title.copyWith(
                                  color: IqColors.fg,
                                ),
                              ),
                              const SizedBox(height: IqSpace.s2),
                            ],
                            Text(
                              winnersLabel(winners.length),
                              style: IqText.smallStrong.copyWith(
                                color: IqColors.fg2,
                              ),
                            ),
                            const SizedBox(height: IqSpace.s3),
                            WinnersRanking(
                              winners: winners,
                              yourRank: board?.yourRank,
                            ),
                          ],
                        ),
                      ),
                    AsyncValue(hasValue: true) => const LeaderboardEmpty(),
                    AsyncError() => LeaderboardEmpty(
                      onRetry: () =>
                          ref.invalidate(challengeRankingProvider(id)),
                    ),
                    _ => const LeaderboardLoading(),
                  },
                ),
                ResultActions(
                  children: [
                    IqButton(
                      label: 'Open the brief',
                      kind: IqButtonKind.ghost,
                      showIcon: false,
                      width: double.infinity,
                      onTap: () => context.open(Routes.brief(id)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Winners on a decided brief, for everyone who opens it; nothing until the
/// business has chosen.
class BriefWinners extends ConsumerWidget {
  const BriefWinners({super.key, required this.id});

  final String id;

  static bool shown(WidgetRef ref, Brief brief) =>
      brief.status == BriefStatus.closed &&
      (ref.watch(challengeRankingProvider(brief.id)).value?.isNotEmpty ??
          false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final winners = ref.watch(challengeRankingProvider(id)).value ?? const [];
    if (winners.isEmpty) return const SizedBox.shrink();
    final yourRank = ref.watch(leaderboardShownProvider)
        ? ref
              .watch(challengeBoardsProvider)
              .value
              ?.where((b) => b.id == id)
              .firstOrNull
              ?.yourRank
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Winners', style: IqText.title.copyWith(color: IqColors.fg)),
        const SizedBox(height: IqSpace.s4),
        WinnersRanking(winners: winners, yourRank: yourRank),
      ],
    );
  }
}
