import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/navigation.dart';
import '../../data/kyc_service.dart';
import '../../router.dart';
import '../../ui/banner.dart';

enum KycNudgeSurface { discover, submission, withdrawal }

typedef KycNudgeCopy = ({String title, String body});

KycNudgeCopy? kycNudgeCopy({
  KycStatus? status,
  KycRefused? error,
  KycNudgeSurface surface = KycNudgeSurface.discover,
}) {
  if (status?.canSubmit == true && status?.canWithdraw == true) return null;
  if (error != null) {
    final body = kycError(error);
    return switch (error.problem) {
      KycProblem.duplicate => (title: 'Identity already linked', body: body),
      KycProblem.mismatch ||
      KycProblem.failed => (title: 'Couldn’t verify identity', body: body),
      KycProblem.unavailable => (
        title: 'KYC status unavailable',
        body: 'We couldn’t refresh your verification status. Tap to check.',
      ),
      _ => (title: 'Verification needs attention', body: body),
    };
  }
  if (status == null) return null;
  if (status.inReview) {
    return (
      title: 'KYC in review',
      body: 'Your details are being reviewed. Check back soon.',
    );
  }
  if (surface == KycNudgeSurface.submission) {
    if (status.canSubmit) return null;
    return (
      title: 'Verify to submit',
      body: status.ninOnly
          ? 'Confirm your NIN to unlock challenge submissions.'
          : 'Complete identity verification to unlock challenge submissions.',
    );
  }
  if (surface == KycNudgeSurface.withdrawal) {
    if (status.canWithdraw) return null;
    return (
      title: 'Verify to withdraw',
      body: 'Complete Tier ${status.requiredTier} to withdraw.',
    );
  }
  if (status.canSubmit && status.canWithdraw) return null;
  if (!status.canSubmit && !status.canWithdraw) {
    return (
      title: 'Complete KYC',
      body: status.ninOnly
          ? 'Confirm your NIN to unlock challenge submissions and withdrawals.'
          : 'Complete identity verification to submit and withdraw.',
    );
  }
  if (!status.canSubmit) {
    return (
      title: 'Complete KYC',
      body: status.ninOnly
          ? 'Confirm your NIN to unlock challenge submissions.'
          : 'Complete identity verification to unlock challenge submissions.',
    );
  }
  return (
    title: 'Complete KYC',
    body: 'Complete Tier ${status.requiredTier} to withdraw.',
  );
}

class KycNudge extends StatelessWidget {
  const KycNudge({
    super.key,
    required this.status,
    this.error,
    this.surface = KycNudgeSurface.discover,
    this.gap = 0,
    this.showNow = true,
  });

  final KycStatus? status;
  final KycRefused? error;
  final KycNudgeSurface surface;
  final double gap;

  /// False hides the "Now" action and makes the whole banner open KYC;
  /// true restores the original action link.
  final bool showNow;

  @override
  Widget build(BuildContext context) {
    final copy = kycNudgeCopy(status: status, error: error, surface: surface);
    final kind = error != null
        ? IqBannerKind.neutral
        : status?.inReview == true
        ? IqBannerKind.info
        : IqBannerKind.warning;
    return Collapse(
      open: copy != null,
      child: Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: IqBanner(
          kind: kind,
          title: copy?.title ?? 'Complete KYC',
          action: 'Now',
          showAction: showNow,
          onAction: showNow ? () => context.open(Routes.kyc) : null,
          onTap: showNow ? null : () => context.open(Routes.kyc),
        ),
      ),
    );
  }
}
