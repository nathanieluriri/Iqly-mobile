import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/theme.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';

class DeclarationScreen extends ConsumerWidget {
  const DeclarationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.declaration.mark,
      title: 'Declaration',
      caption: 'Please read and accept before finishing.',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.declaration),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => finishOnboarding(context, ref),
      nextEnabled: profile.termsAccepted,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'I declare that the information I have provided is true and complete. '
            'I agree to iQLY\'s Terms of Service and Privacy Policy.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: IqSpace.s4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('I accept the declaration and terms.'),
            value: profile.termsAccepted,
            onChanged: (value) => draft.setTermsAccepted(value ?? false),
          ),
        ],
      ),
    );
  }
}
