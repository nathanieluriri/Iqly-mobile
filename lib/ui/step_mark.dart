import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../theme/theme.dart';

class IqStepMarkStep {
  const IqStepMarkStep._(this.current, this.count, this._name);

  static const oneOfThree = IqStepMarkStep._(0, 3, 'oneOfThree');
  static const twoOfThree = IqStepMarkStep._(1, 3, 'twoOfThree');
  static const threeOfThree = IqStepMarkStep._(2, 3, 'threeOfThree');
  static const oneOfTwo = IqStepMarkStep._(0, 2, 'oneOfTwo');
  static const twoOfTwo = IqStepMarkStep._(1, 2, 'twoOfTwo');
  static const single = IqStepMarkStep._(0, 1, 'single');

  static const values = [
    oneOfThree,
    twoOfThree,
    threeOfThree,
    oneOfTwo,
    twoOfTwo,
    single,
  ];

  static IqStepMarkStep at(int current, int count) {
    if (count < 1) return single;
    final index = current.clamp(0, count - 1).toInt();
    for (final step in values) {
      if (step.count == count && step.current == index) return step;
    }
    return IqStepMarkStep._(index, count, '${index + 1}Of$count');
  }

  final int current;
  final int count;
  final String _name;

  String get name => _name;

  @override
  bool operator ==(Object other) =>
      other is IqStepMarkStep &&
      other.current == current &&
      other.count == count;

  @override
  int get hashCode => Object.hash(current, count);
}

/// Exp/StepMark: the step progress, one 6 pt bar per step, 8 apart, filling
/// the width. Done and current bars are accent; the ones to come are line.
///
/// Figma over brief: since the 5 Oct update the mark is a segmented bar,
/// not the 44 pt ring with dots.
///
/// Motion (build extension): a bar that becomes current fills over 300 ms
/// ease-out; reduced motion cuts.
class IqStepMark extends StatelessWidget {
  const IqStepMark({super.key, this.step = IqStepMarkStep.oneOfThree});

  final IqStepMarkStep step;

  static const double height = 6;

  @override
  Widget build(BuildContext context) {
    final fill = motion(context, IqDurations.screen);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          for (var i = 0; i < step.count; i++) ...[
            if (i > 0) const SizedBox(width: IqSpace.s2),
            Expanded(
              child: AnimatedContainer(
                duration: fill,
                curve: IqCurves.easeOut,
                decoration: BoxDecoration(
                  color: i <= step.current ? IqColors.accent : IqColors.line,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
