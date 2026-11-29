import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/navigation.dart';
import '../../data/kyc_service.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/brand_logo.dart';
import '../../ui/cover_with_logo.dart';
import '../../ui/illustration.dart';
import '../../ui/pressable.dart';

enum KycNudgeSurface { discover, submission, withdrawal }

typedef KycNudgeCopy = ({String title, String body});

KycNudgeCopy? kycNudgeCopy({
  KycStatus? status,
  KycRefused? error,
  KycNudgeSurface surface = KycNudgeSurface.discover,
}) {
  if (error != null) {
    return (
      title: 'Verification status unavailable',
      body: 'We couldn’t refresh your verification status. Tap to check.',
    );
  }
  if (status == null) return null;
  if (status.inReview) {
    return (
      title: 'Verification in review',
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
      title: 'Verify to submit and withdraw',
      body: status.ninOnly
          ? 'Confirm your NIN to unlock challenge submissions and withdrawals.'
          : 'Complete identity verification to submit and withdraw.',
    );
  }
  if (!status.canSubmit) {
    return (
      title: 'Verify to submit',
      body: status.ninOnly
          ? 'Confirm your NIN to unlock challenge submissions.'
          : 'Complete identity verification to unlock challenge submissions.',
    );
  }
  return (
    title: 'Verify to withdraw',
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
  });

  final KycStatus? status;
  final KycRefused? error;
  final KycNudgeSurface surface;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final copy = kycNudgeCopy(status: status, error: error, surface: surface);
    return Collapse(
      open: copy != null,
      child: Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: IqPressable(
          onTap: () => context.open(Routes.kyc),
          semanticLabel: copy?.title ?? 'Verification',
          builder: (context, pressed) => AnimatedScale(
            scale: pressed ? IqScale.cardPress : 1,
            duration: pressMotion(context, pressed),
            curve: IqCurves.easeOut,
            child: LineCard(
              inset: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  IqSpace.s3,
                  IqSpace.s3,
                  IqSpace.s2p5,
                  IqSpace.s3,
                ),
                child: Row(
                  children: [
                    CoverWithLogo(
                      size: const Size.square(72),
                      radius: IqRadius.xl,
                      cover: const ColoredBox(
                        color: IqColors.tintStrong,
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: IqFigure(
                              IqFigures.writer,
                              width: IqFigure.designWidth,
                            ),
                          ),
                        ),
                      ),
                      logo: const IqBrandLogo(
                        mark: IqBrandMark.logomark,
                        width: 24,
                        height: 24,
                      ),
                      logoOffset: const Offset(50, 50),
                      logoSize: 28,
                      logoInset: 2,
                    ),
                    const SizedBox(width: IqSpace.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            copy?.title ?? 'Verification',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: IqText.bodyStrong.copyWith(
                              color: IqColors.fg,
                            ),
                          ),
                          const SizedBox(height: IqSpace.s1),
                          Text(
                            copy?.body ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: IqText.small.copyWith(color: IqColors.fg2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
