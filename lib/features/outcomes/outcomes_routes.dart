import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/responsive.dart';
import '../../data/challenge_boards.dart';
import '../../core/transitions.dart';
import '../../router.dart';
import '../shell/tablet_sheet.dart';
import '../submissions/submission_viewer.dart';
import '../submissions/submissions_state.dart';
import 'challenge_boards.dart';
import 'leaderboard_screen.dart';
import 'points_leaderboard_screen.dart';
import 'result_screen.dart';
import 'share_sheet.dart';

String sharePath(String id) => '/submissions/$id/result/share';
String leaderboardPath(String id) => '/submissions/$id/result/leaderboard';

/// The result is a push from My submissions, the leaderboard a push from
/// either result and the share sheet rises over the Winner on the brand .35
/// scrim (MOTION-SPEC §7.8, §3.3; Figma wires them Instant).
final outcomeRoutes = <RouteBase>[
  GoRoute(
    path: Routes.pointsLeaderboard,
    pageBuilder: (context, state) =>
        pushPage(state, const PointsLeaderboardScreen()),
    routes: [
      GoRoute(
        path: ':id',
        pageBuilder: (context, state) => pushPage(
          state,
          ChallengeRankingScreen(
            id: state.pathParameters['id']!,
            board: switch (state.extra) {
              final ChallengeBoard board => board,
              _ => null,
            },
          ),
        ),
      ),
    ],
  ),
  GoRoute(
    path: Routes.result,
    pageBuilder: (context, state) =>
        pushPage(state, ResultScreen(id: state.pathParameters['id']!)),
    routes: [
      GoRoute(
        path: 'share',
        pageBuilder: (context, state) => sheetPage(
          state,
          ShareSheet(id: state.pathParameters['id']!),
          scrim: IqScrim.share,
        ),
      ),
      GoRoute(
        path: 'view',
        redirect: (context, state) => state.extra is SubmissionItem
            ? null
            : '/submissions/${state.pathParameters['id']}',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          final item = switch (state.extra) {
            final SubmissionItem item => item,
            _ => null,
          };
          if (item == null) return pushPage(state, const SizedBox.shrink());
          final viewer = SubmissionViewer(item: item);
          return Layout.isTablet(context)
              ? TabletDialogPage(
                  key: state.pageKey,
                  name: state.name ?? state.path,
                  child: viewer,
                )
              : sheetPage(
                  state,
                  viewer,
                  scrim: IqScrim.sheet,
                  expand: (context) => context.pushReplacement(
                    '/submissions/$id',
                    extra: Arrival.sheet,
                  ),
                );
        },
      ),
      GoRoute(
        path: 'leaderboard',
        pageBuilder: (context, state) =>
            pushPage(state, LeaderboardScreen(id: state.pathParameters['id']!)),
      ),
    ],
  ),
];
