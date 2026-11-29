import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';
import 'role_picker_field.dart';

class RoleInCompanyScreen extends ConsumerWidget {
  const RoleInCompanyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final draft = ref.read(onboardingDraftProvider.notifier);
    final value = profile.roleInCompany;
    return OnboardingStepScaffold(
      step: OnboardingStep.roleInCompany,
      title: 'Role in company',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.roleInCompany),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.roleInCompany),
      nextEnabled: value?.trim().isNotEmpty ?? false,
      child: RolePickerField(
        value: value,
        onChanged: draft.setRoleInCompany,
      ),
    );
  }
}
