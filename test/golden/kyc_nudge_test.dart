import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/kyc_service.dart';
import 'package:iqly_mobile/features/kyc/kyc_nudge.dart';

import 'golden.dart';

const _unverified = KycStatus(
  requiredTier: 1,
  nextCheck: KycCheckKind.identity,
);

const _inReview = KycStatus(
  requiredTier: 1,
  nextCheck: KycCheckKind.none,
  checks: {KycCheckKind.identity: KycCheckState.review},
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('unverified KYC warning banner', (tester) async {
    await expectComponentGolden(
      tester,
      'kyc_nudge_warning',
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [KycNudge(status: _unverified)],
      ),
      size: const Size(358, 60),
    );
  });

  testWidgets('in-review KYC information banner', (tester) async {
    await expectComponentGolden(
      tester,
      'kyc_nudge_info',
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [KycNudge(status: _inReview)],
      ),
      size: const Size(358, 60),
    );
  });

  testWidgets('unavailable KYC neutral banner', (tester) async {
    await expectComponentGolden(
      tester,
      'kyc_nudge_neutral',
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KycNudge(
            status: null,
            error: KycRefused(KycProblem.unavailable),
          ),
        ],
      ),
      size: const Size(358, 60),
    );
  });
}
