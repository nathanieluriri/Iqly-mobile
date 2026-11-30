import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/kyc_service.dart';
import 'package:iqly_mobile/features/kyc/kyc_nudge.dart';
import 'package:iqly_mobile/theme/theme.dart';
import 'package:iqly_mobile/ui/banner.dart';
import 'package:iqly_mobile/ui/icon.dart';
import 'package:iqly_mobile/ui/illustration.dart';

const _unverified = KycStatus(
  requiredTier: 1,
  nextCheck: KycCheckKind.identity,
);

const _inReview = KycStatus(
  requiredTier: 1,
  nextCheck: KycCheckKind.none,
  checks: {KycCheckKind.identity: KycCheckState.review},
);

const _complete = KycStatus(
  verified: true,
  tier: 1,
  requiredTier: 1,
  nextCheck: KycCheckKind.none,
  checks: {
    KycCheckKind.identity: KycCheckState.passed,
    KycCheckKind.bankMatch: KycCheckState.passed,
    KycCheckKind.amlIndividual: KycCheckState.passed,
  },
);

Future<void> _pumpNudge(
  WidgetTester tester, {
  KycStatus? status,
  KycRefused? error,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [KycNudge(status: status, error: error)],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Color? _bannerFill(WidgetTester tester) => tester
    .widgetList<Container>(
      find.descendant(
        of: find.byType(IqBanner),
        matching: find.byType(Container),
      ),
    )
    .map((container) => container.decoration)
    .whereType<BoxDecoration>()
    .map((decoration) => decoration.color)
    .firstWhere((color) => color != null);

void main() {
  testWidgets('unverified KYC is a compact yellow information banner', (
    tester,
  ) async {
    await _pumpNudge(tester, status: _unverified);

    expect(find.text('Complete KYC'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(_bannerFill(tester), IqColors.warnSoft);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is IqIcon && widget.icon == IqIcons.info,
      ),
      findsOneWidget,
    );
    expect(find.byType(IqFigure), findsNothing);
    expect(tester.getSize(find.byType(IqBanner)).height, lessThanOrEqualTo(60));
  });

  testWidgets('in-review KYC uses a blue information banner', (tester) async {
    await _pumpNudge(tester, status: _inReview);

    expect(find.text('KYC in review'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(_bannerFill(tester), IqColors.infoSoft);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is IqIcon && widget.icon == IqIcons.info,
      ),
      findsOneWidget,
    );
    expect(find.byType(IqFigure), findsNothing);
  });

  testWidgets('unavailable KYC uses a grey information banner', (tester) async {
    await _pumpNudge(tester, error: const KycRefused(KycProblem.unavailable));

    expect(find.text('KYC status unavailable'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(_bannerFill(tester), IqColors.panel);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is IqIcon && widget.icon == IqIcons.info,
      ),
      findsOneWidget,
    );
    expect(find.byType(IqFigure), findsNothing);
  });

  testWidgets('completed KYC keeps the nudge collapsed', (tester) async {
    await _pumpNudge(tester, status: _complete);

    expect(tester.getSize(find.byType(KycNudge)).height, 0);
  });
}
