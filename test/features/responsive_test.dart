import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/router.dart';

import '../golden/golden.dart';
import '../golden/screens/app_harness.dart';

/// No page overflows at any window the app runs in: the narrowest phones up
/// to a full-size tablet, both ways round.
void main() {
  setUpAll(loadAppFonts);

  const sizes = [
    Size(320, 568),
    Size(360, 640),
    Size(430, 932),
    Size(600, 960),
    Size(744, 1133),
    Size(1024, 768),
    Size(1366, 1024),
  ];
  const routes = [
    Routes.home,
    '/briefs/c1',
    '/briefs/c3',
    Routes.submissions,
    '/submissions/s1',
    '/submissions/s2/result',
    '/submissions/s2/result/leaderboard',
    '/submissions/s5/result',
    Routes.polls,
    Routes.activations,
    '/activations/a2',
    '/activations/a2/proof',
    Routes.wallet,
    '/wallet/withdrawals/w1',
    Routes.notifications,
    Routes.notificationPreferences,
    Routes.more,
    Routes.yourDetails,
    Routes.avatarEditor,
    Routes.referrals,
    Routes.referralHistory,
    Routes.pointsLeaderboard,
    '/leaderboard/c3',
    Routes.helpCentre,
    Routes.support,
    '/help/withdrawal',
    Routes.deleteAccount,
    Routes.landing,
    Routes.signIn,
    Routes.yourName,
    Routes.onboardingAboutYou,
  ];

  for (final route in routes) {
    testWidgets('$route fits every window', (tester) async {
      final faults = <String>{};
      final report = FlutterError.onError;
      await pumpApp(tester, route, settle: false, tabletFrame: true);
      for (final size in sizes) {
        FlutterError.onError = (details) => faults.add(
          '${size.width.toInt()}: ${details.exceptionAsString().split('\n').first}',
        );
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
      }
      FlutterError.onError = report;
      expect(faults, isEmpty);
    });
  }
}
