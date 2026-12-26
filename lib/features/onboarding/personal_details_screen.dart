import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/deadline.dart';
import '../../core/phone.dart';
import '../../data/onboarding_service.dart';
import '../../ui/field.dart';
import '../../ui/phone_field.dart';
import '../profile/profile_sheets.dart';
import 'about_you_screen.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

class PersonalDetailsScreen extends ConsumerStatefulWidget {
  const PersonalDetailsScreen({super.key});

  @override
  ConsumerState<PersonalDetailsScreen> createState() =>
      _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends ConsumerState<PersonalDetailsScreen> {
  late final _phone = TextEditingController(
    text: ngFieldText(ref.read(onboardingDraftProvider).profile.phone),
  );

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingDraftProvider);
    final profile = onboarding.profile;
    final born = profile.dateOfBirth;
    final today = ref.watch(clockProvider)();
    final tooYoung = born != null && !isAdult(born, today);
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.personalDetails,
      title: 'Personal details',
      banner: tooYoung || onboarding.underAge ? AboutYouScreen.underAge : null,
      onBack: () =>
          leaveToPrevious(context, ref, OnboardingStep.personalDetails),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.personalDetails),
      nextEnabled:
          !tooYoung && isAdult(born, today) && ngE164(profile.phone) != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IqPhoneField(
            label: 'Phone number',
            controller: _phone,
            onChanged: draft.setPhone,
          ),
          IqField(
            kind: IqFieldKind.picker,
            pickerLabel: 'Date of birth',
            pickerValue: born == null ? '' : DateFormat('d MMM y').format(born),
            pickerPlaceholder: 'Select…',
            help: 'You must be 18 or older to join iQLY.',
            state: tooYoung
                ? IqFieldState.error
                : born == null
                ? null
                : IqFieldState.valid,
            onTap: () async {
              final picked = await showOnboardingSheet<DateTime>(
                context,
                (context) => DateOfBirthSheet(initial: born, today: today),
              );
              if (picked != null) draft.setDateOfBirth(picked);
            },
          ),
        ],
      ),
    );
  }
}
