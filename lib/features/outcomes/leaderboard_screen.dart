import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/navigation.dart';
import '../../core/responsive.dart';
import '../../core/system_ui.dart';
import '../../core/transitions.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/avatar.dart';
import '../../ui/top_bar.dart';
import '../submissions/brief_art.dart';
import '../submissions/submissions_routes.dart';
import 'leaderboard_states.dart';
import 'outcomes_state.dart';
import 'ranking.dart';
import 'result_screen.dart';

/// B13 · Leaderboard (193:9779) and Leaderboard · not selected (225:10747):
/// the brief, "48 submissions, ranked", the podium, then every rank from
/// fourth down in one scrolling list with your row highlighted in place;
/// amounts only on paid ranks (designer doc rev 57). A live board has no
/// entry titles but your own (the API keeps them private), so the other
/// rows drop the entry line. The rows arrive 40 apart and the
/// contributor's orange rank disc pops at its row's arrival + 120
/// (MOTION-SPEC §5.33). Open the brief goes to Brief detail.
///
/// Figma over the component: the frames ink every rank disc orange; the
/// kit keeps the orange disc for your row, which is what marks it.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(resultProvider(id));
    final data = result.value;
    final board = data == null ? null : Leaderboard.of(data);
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
                      : context.go(resultPath(id), extra: NavDirection.back),
                ),
                Expanded(
                  child: board != null
                      ? _Board(board: board)
                      : result.hasError
                      ? LeaderboardEmpty(
                          onRetry: () => ref.invalidate(resultProvider(id)),
                        )
                      : result.hasValue
                      ? const LeaderboardEmpty()
                      : const LeaderboardLoading(),
                ),
                if (board != null)
                  ResultActions(
                    children: [
                      IqButton(
                        label: 'Open the brief',
                        kind: IqButtonKind.ghost,
                        showIcon: false,
                        width: double.infinity,
                        onTap: () => context.open(Routes.brief(board.brief.id)),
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

class _Board extends StatelessWidget {
  const _Board({required this.board});

  final Leaderboard board;

  @override
  Widget build(BuildContext context) {
    final podium = board.podium;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(IqSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            board.eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: IqText.smallStrong.copyWith(color: IqColors.fg2),
          ),
          const SizedBox(height: IqSpace.s3),
          Text(board.title, style: IqText.title.copyWith(color: IqColors.fg)),
          const SizedBox(height: IqSpace.s3),
          Ranking(
            spots: [
              for (final row in [...podium, ...board.rows])
                RankedSpot(
                  rank: row.entry.rank,
                  name: row.entry.name,
                  amount: switch (row.entry.amountKobo) {
                    final kobo? => naira(kobo),
                    null => '',
                  },
                  podiumAmount: switch (row.entry.amountKobo) {
                    final kobo? => nairaShort(kobo),
                    null => '',
                  },
                  detail: row.entry.entry,
                  you: row.you,
                  avatar: row.entry.avatar,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

const _people = {
  'Chinedu A.': IqAvatarPresets.person2,
  'Tunde F.': IqAvatarPresets.person3,
  'Ngozi E.': IqAvatarPresets.person4,
};

/// The sample people's avatars by name on the podium (B13, 548:25018);
/// anyone else, Anonymous too, is a tint disc (193:9779). The B13 frames
/// copy a person onto Anonymous; an anonymous entry shows no one's face.
Widget leaderboardAvatar(String name, double size, {IqAvatarSpec? spec}) {
  if (spec != null) return IqAvatar(spec, size: size);
  final look = _people[name];
  if (look != null) return IqAvatar(IqPersonAvatar(look), size: size);
  return Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      color: IqColors.tint,
      shape: BoxShape.circle,
    ),
  );
}
