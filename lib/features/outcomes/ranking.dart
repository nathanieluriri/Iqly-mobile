import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../data/challenge_boards.dart';
import '../../core/money.dart';
import '../../theme/theme.dart';
import '../../ui/avatar.dart';
import '../../ui/leaderboard_row.dart';
import '../../ui/podium.dart';
import '../submissions/brief_art.dart';
import 'leaderboard_screen.dart';
import 'leaderboard_states.dart';

/// "6 winners", "1 winner".
String winnersLabel(int count) =>
    '${wholeNumber(count)} ${count == 1 ? 'winner' : 'winners'}';

class RankedSpot {
  const RankedSpot({
    required this.rank,
    required this.name,
    required this.amount,
    this.podiumAmount,
    this.detail = '',
    this.you = false,
    this.avatar,
  });

  final int rank;
  final String name;
  final String amount;

  /// A shorter amount for the podium's narrow columns.
  final String? podiumAmount;
  final String detail;
  final bool you;
  final IqAvatarSpec? avatar;
}

/// The first three on the podium and every other rank below, or the tall
/// pedestals when no one ranks below them.
class Ranking extends StatelessWidget {
  const Ranking({super.key, required this.spots});

  final List<RankedSpot> spots;

  @override
  Widget build(BuildContext context) {
    final podium = spots.take(3).toList();
    final rows = spots.skip(3).toList();
    if (rows.isEmpty) {
      return LeaderboardFew(
        spots: [
          for (final s in podium)
            LeaderboardSpot(
              name: s.name,
              amount: s.podiumAmount ?? s.amount,
              detail: s.detail,
              you: s.you,
              avatar: s.avatar,
            ),
        ],
      );
    }
    String amount(int i) => podium[i].podiumAmount ?? podium[i].amount;
    Widget face(int i, double size) =>
        leaderboardAvatar(podium[i].name, size, spec: podium[i].avatar);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: IqPodium(
            name1: podium[0].name,
            amount1: amount(0),
            avatar1: face(0, 64),
            name2: podium[1].name,
            amount2: amount(1),
            avatar2: face(1, 52),
            name3: podium[2].name,
            amount3: amount(2),
            avatar3: face(2, 52),
          ),
        ),
        const SizedBox(height: IqSpace.s3 * 3),
        Stagger(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const SizedBox(height: IqLeaderboardRow.gap),
                StaggerItem(
                  index: i,
                  child: MergeSemantics(
                    child: IqLeaderboardRow(
                      rank: '${row.rank}',
                      name: row.name,
                      entry: row.detail,
                      showEntry: row.detail.isNotEmpty,
                      amount: row.amount,
                      showAmount: row.amount.isNotEmpty,
                      state: row.you
                          ? IqLeaderboardRowState.you
                          : IqLeaderboardRowState.standard,
                      rankDelay: row.you && i < Stagger.moving
                          ? IqDurations.stagger * i + IqDurations.chain
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A challenge's winners, the person's own row marked.
class WinnersRanking extends StatelessWidget {
  const WinnersRanking({super.key, required this.winners, this.yourRank});

  final List<RankedWinner> winners;
  final int? yourRank;

  @override
  Widget build(BuildContext context) => Ranking(
    spots: [
      for (final w in winners)
        RankedSpot(
          rank: w.rank,
          name: w.rank == yourRank ? 'You' : w.name,
          amount: rewardPool(w.amountKobo),
          podiumAmount: nairaShort(w.amountKobo),
          you: w.rank == yourRank,
          avatar: w.avatar,
        ),
    ],
  );
}
