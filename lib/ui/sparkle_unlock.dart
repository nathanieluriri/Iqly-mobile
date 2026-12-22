import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../theme/theme.dart';
import 'icon.dart';

/// The inline burst shown the moment an answer reveals a follow-up that
/// lived behind a branch. Two sparkles scale up over the choices for
/// [duration] and then the walk moves on. No modal, no route, no way to
/// skip or close it; the caller just waits out [duration].
///
/// Under reduced motion the pop collapses to a straight fade so the walk
/// still feels the beat without spatial movement; the caller is encouraged
/// to also shorten the wait rather than leave a blank pause.
class IqSparkleUnlock extends StatefulWidget {
  const IqSparkleUnlock({super.key});

  /// Matches SPARKLE_UNLOCK_MS on web: a beat, not a scene.
  static const Duration duration = Duration(milliseconds: 800);

  /// Stable key so a widget test can find the overlay without depending on
  /// its label text.
  static const Key overlayKey = ValueKey<String>('iq-sparkle-unlock');

  @override
  State<IqSparkleUnlock> createState() => _IqSparkleUnlockState();
}

class _IqSparkleUnlockState extends State<IqSparkleUnlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: IqSparkleUnlock.duration,
    animationBehavior: AnimationBehavior.preserve,
  )..forward();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    const chip = _Burst();
    return IgnorePointer(
      child: Semantics(
        label: 'A new question unlocked',
        liveRegion: true,
        child: KeyedSubtree(
          key: IqSparkleUnlock.overlayKey,
          child: Container(
            color: const Color(0x00000000),
            alignment: Alignment.center,
            child: reduced
                ? chip
                : AnimatedBuilder(
                    animation: _clock,
                    builder: (context, child) {
                      final t = _clock.value;
                      // 0 -> .35 pop up (0.6 -> 1.08), .35 -> .75 settle
                      // (1.08 -> 1.0), .75 -> 1 fade out at full scale.
                      final double scale;
                      final double opacity;
                      if (t < 0.35) {
                        final p = IqCurves.stamp.transform(t / 0.35);
                        scale = 0.6 + 0.48 * p;
                        opacity = p;
                      } else if (t < 0.75) {
                        final p = IqCurves.easeOut.transform((t - 0.35) / 0.4);
                        scale = 1.08 - 0.08 * p;
                        opacity = 1;
                      } else {
                        final p = IqCurves.easeOut.transform((t - 0.75) / 0.25);
                        scale = 1.0;
                        opacity = 1 - p;
                      }
                      return Opacity(
                        opacity: opacity.clamp(0.0, 1.0),
                        child: Transform.scale(scale: scale, child: child),
                      );
                    },
                    child: chip,
                  ),
          ),
        ),
      ),
    );
  }
}

/// The pill the burst draws: two sparkles and a short line of copy.
class _Burst extends StatelessWidget {
  const _Burst();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: IqColors.tint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: IqSpace.s3,
          vertical: IqSpace.s1 + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IqIcon(
              IqIcons.sparkles,
              size: 16,
              color: IqColors.brand,
            ),
            const SizedBox(width: 4),
            const IqIcon(
              IqIcons.sparkles,
              size: 11,
              color: IqColors.brand,
            ),
            const SizedBox(width: IqSpace.s2),
            Text(
              'Another question, just for you',
              style: IqText.smallStrong.copyWith(color: IqColors.brand),
            ),
          ],
        ),
      ),
    );
  }
}
