import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/navigation.dart';
import '../../data/kyc_service.dart';
import '../../router.dart';
import '../../ui/banner.dart';

enum KycNudgeSurface { discover, submission, withdrawal }

typedef KycNudgeCopy = ({String title, String body});

/// Decides the single line Discover shows about KYC. Two inputs, both optional:
///
/// * [status] — the last status we successfully read. It is null only before
///   the first fetch, while offline with nothing cached, or when the API is not
///   wired up. Null means "we do not know yet", so it must NOT be read as
///   "nothing to do": it is handled explicitly on line `if (status == null)`.
/// * [error] — hand in the *status-fetch* error (`KycState.statusError`), not
///   the write error. A rejected verification attempt is not an outage, so it
///   never reaches here; only a genuine inability to read the status does.
///
/// State machine, top to bottom, so each requirement folds into one copy:
///  1. fully satisfied (can submit AND withdraw) -> no nudge, even on error.
///  2. status-fetch error -> the matching "couldn't read / unavailable" copy.
///  3. status null -> no nudge (unknown, nothing safe to prompt yet).
///  4. in review -> "in review".
///  5. per surface -> satisfied hides the nudge, otherwise names the next step.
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
