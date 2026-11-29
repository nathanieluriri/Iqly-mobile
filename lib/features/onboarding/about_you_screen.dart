import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/deadline.dart';
import '../../data/onboarding_service.dart';
import '../../data/reference_data.dart';
import '../../theme/theme.dart';
import '../../ui/chip.dart';
import '../../ui/field.dart';
import '../profile/profile_sheets.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

const occupationChipLabels = {'unemployed': 'Looking for work'};

String dateOfBirthLabel(DateTime date) => DateFormat('d MMM y').format(date);

class AboutYouScreen extends ConsumerStatefulWidget {
  const AboutYouScreen({super.key});

  static const underAge =
      'You need to be 18 or older to join iQLY. Check your date of birth.';

  @override
  ConsumerState<AboutYouScreen> createState() => _AboutYouScreenState();
}

class _AboutYouScreenState extends ConsumerState<AboutYouScreen> {
  late final _phone = TextEditingController(
    text: ref.read(onboardingDraftProvider).profile.phone,
  );

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pick(
    String title,
    List<RefOption> options,
    String? selected,
    void Function(String) picked,
  ) async {
    final value = await showOnboardingSheet<String>(
      context,
      (context) => OptionSheet(
        title: title,
        options: options,
        selected: selected,
        search: options.length > 12 ? 'Search options' : null,
      ),
    );
    if (value != null) picked(value);
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingDraftProvider);
    final profile = onboarding.profile;
    final born = profile.dateOfBirth;
    final today = ref.watch(clockProvider)();
    final tooYoung = born != null && !isAdult(born, today);
    final draft = ref.read(onboardingDraftProvider.notifier);
    final countries = [
      for (final entry in Reference.countries.entries)
        RefOption(entry.key, entry.value),
    ];

    return OnboardingStepScaffold(
      step: OnboardingStep.aboutYou.mark,
      title: 'About you',
      banner: tooYoung || onboarding.underAge ? AboutYouScreen.underAge : null,
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.aboutYou),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.aboutYou),
      nextEnabled:
          !tooYoung &&
          OnboardingFlow.answered(OnboardingStep.aboutYou, profile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Occupation', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: IqSpace.s3),
          Wrap(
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
          const SizedBox(height: IqSpace.s6),
          IqField(
            label: 'Phone number',
            controller: _phone,
            keyboardType: TextInputType.phone,
            onChanged: draft.setPhone,
          ),
          IqField(
            kind: IqFieldKind.picker,
            pickerLabel: 'Date of birth',
            pickerValue: born == null ? '' : dateOfBirthLabel(born),
            pickerPlaceholder: 'Select…',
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
          IqField(
            kind: IqFieldKind.picker,
            pickerLabel: 'Country',
            pickerValue:
                Reference.countries[profile.country] ?? profile.country,
            pickerPlaceholder: 'Select…',
            onTap: () =>
                _pick('Country', countries, profile.country, draft.setCountry),
          ),
          IqField(
            kind: IqFieldKind.picker,
            pickerLabel: 'State of origin',
            pickerValue: profile.stateOfOrigin ?? '',
            pickerPlaceholder: 'Select…',
            onTap: () => _pick(
              'State of origin',
              stateOptions,
              profile.stateOfOrigin,
              draft.setStateOfOrigin,
            ),
          ),
          IqField(
            kind: IqFieldKind.picker,
            pickerLabel: 'Highest education level',
            pickerValue:
                Reference.education
                    .where((option) => option.value == profile.education)
                    .firstOrNull
                    ?.label ??
                '',
            pickerPlaceholder: 'Select…',
            onTap: () => _pick(
              'Education',
              Reference.education,
              profile.education,
              draft.setEducation,
            ),
          ),
        ],
      ),
    );
  }
}
