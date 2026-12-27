import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../core/navigation.dart';
import '../../core/responsive.dart';
import '../../core/system_ui.dart';
import '../../core/transitions.dart';
import '../../data/points_data.dart';
import '../../data/repository.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/segmented.dart';
import '../../ui/top_bar.dart';
import 'challenge_boards.dart';
import 'leaderboard_states.dart';
import 'outcomes_state.dart';
import 'ranking.dart';
import 'result_screen.dart';

final pointsBoardProvider = FutureProvider.autoDispose<PointsBoard>(
  (ref) => ref.watch(repositoryProvider).pointsLeaderboard(),
);

/// Null while the API has only the month's board.
final allTimeBoardProvider = FutureProvider.autoDispose<PointsBoard?>(
  (ref) => ref.watch(repositoryProvider).allTimeLeaderboard(),
);

String pointsLabel(int points) => '${wholeNumber(points)} pts';

/// "2 wins · 5 submissions", "1 win · 22 submissions".
String winsAndSubmissions(int wins, int submissions) => [
  wins == 1 ? '1 win' : '$wins wins',
  submissions == 1 ? '1 submission' : '$submissions submissions',
].join(' · ');

enum _Tab {
  allTime('All time'),
  month('This month'),
  challenges('Challenges');

  const _Tab(this.label);

  final String label;
}

/// B13 · Leaderboard (548:25018), a sub page: all contributors for all time
/// or this month, "You are 7th of 2,130", the podium in points, then every
/// other rank from fourth down with wins and submissions, the contributor
/// highlighted in place, and the winners of each decided challenge. How
/// points work opens the Help centre.
///
/// The frame draws the month alone. All time leads, since a month starts
/// empty, and it is left out while the API has no such board.
class PointsLeaderboardScreen extends ConsumerStatefulWidget {
  const PointsLeaderboardScreen({super.key});

  @override
  ConsumerState<PointsLeaderboardScreen> createState() =>
      _PointsLeaderboardScreenState();
}

class _PointsLeaderboardScreenState
    extends ConsumerState<PointsLeaderboardScreen> {
  _Tab _picked = _Tab.allTime;

  @override
  Widget build(BuildContext context) {
    final allTime = ref.watch(allTimeBoardProvider);
    final monthOnly = allTime.hasValue && allTime.value == null;
    final tabs = [if (!monthOnly) _Tab.allTime, _Tab.month, _Tab.challenges];
    final tab = tabs.contains(_picked) ? _picked : tabs.first;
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
                      : context.go(Routes.more, extra: NavDirection.back),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    IqSpace.s4,
                    IqSpace.s2,
                    IqSpace.s4,
                    0,
                  ),
                  child: IqSegmented(
                    option1: tabs[0].label,
                    option2: tabs[1].label,
                    option3: tabs.length > 2 ? tabs[2].label : null,
                    selected: IqSegmentedSelected.values[tabs.indexOf(tab)],
                    onChanged: (option) =>
                        setState(() => _picked = tabs[option.index]),
                  ),
                ),
                Expanded(
                  child: switch (tab) {
                    _Tab.allTime => _Points(
                      key: const ValueKey(_Tab.allTime),
                      board: allTime,
                      onRetry: () => ref.invalidate(allTimeBoardProvider),
                    ),
                    _Tab.month => _Points(
                      key: const ValueKey(_Tab.month),
                      board: ref.watch(pointsBoardProvider),
                      onRetry: () => ref.invalidate(pointsBoardProvider),
                    ),
                    _Tab.challenges => const ChallengeBoardsList(),
                  },
                ),
                ResultActions(
                  children: [
                    IqButton(
                      label: 'How points work',
                      kind: IqButtonKind.ghost,
                      showIcon: false,
                      width: double.infinity,
                      onTap: () => context.open(Routes.helpCentre),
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

class _Points extends StatelessWidget {
  const _Points({super.key, required this.board, required this.onRetry});

  final AsyncValue<PointsBoard?> board;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => switch (board) {
    AsyncValue(value: final board?) when board.entries.isNotEmpty => _Board(
      board: board,
    ),
    AsyncValue(hasValue: true) => const LeaderboardEmpty(),
    AsyncError() => LeaderboardEmpty(onRetry: onRetry),
    _ => const LeaderboardLoading(),
  };
}

class _Board extends StatelessWidget {
  const _Board({required this.board});

  final PointsBoard board;

  @override
  Widget build(BuildContext context) {
    final you = board.you;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(IqSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'All contributors · '
            '${board.allTime ? 'All time' : DateFormat('MMMM').format(board.month)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: IqText.smallStrong.copyWith(color: IqColors.fg2),
          ),
          const SizedBox(height: IqSpace.s3),
          if (you != null)
            Text(
              'You are ${ordinal(you.rank)} of '
              '${wholeNumber(board.contributors)}',
              style: IqText.title.copyWith(color: IqColors.fg),
            ),
          const SizedBox(height: IqSpace.s3),
          Ranking(
            spots: [
              for (final e in board.entries)
                RankedSpot(
                  rank: e.rank,
                  name: e.name,
                  amount: pointsLabel(e.points),
                  detail: winsAndSubmissions(e.wins, e.submissions),
                  you: e.you,
                  avatar: e.avatar,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
