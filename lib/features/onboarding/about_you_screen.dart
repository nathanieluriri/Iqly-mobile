import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reference_data.dart';
import '../../theme/theme.dart';
import '../../ui/chip.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';

const occupationChipLabels = {'unemployed': 'Looking for work'};

class AboutYouScreen extends ConsumerWidget {
  const AboutYouScreen({super.key});

  static const underAge =
      'You need to be 18 or older to join iQLY. Check your date of birth.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.aboutYou.mark,
      title: 'Occupation',
      caption: 'Select all that apply.',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.aboutYou),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.aboutYou),
      nextEnabled: profile.occupations.isNotEmpty,
      child: Wrap(
        spacing: IqSpace.s2,
        runSpacing: IqSpace.s2,
        children: [
          for (final option in Reference.occupations)
            IqChip(
              label: occupationChipLabels[option.value] ?? option.label,
              state: profile.occupations.contains(option.value)
                  ? IqChipState.selected
                  : IqChipState.standard,
              onChanged: (_) => draft.toggleOccupation(option.value),
            ),
        ],
      ),
    );
  }
}
