import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

class CityScreen extends ConsumerStatefulWidget {
  const CityScreen({super.key});

  @override
  ConsumerState<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends ConsumerState<CityScreen> {
  late final TextEditingController _city;

  @override
  void initState() {
    super.initState();
    _city = TextEditingController(
      text: ref.read(onboardingDraftProvider).profile.city,
    );
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final draft = ref.read(onboardingDraftProvider.notifier);
    final city = profile.city.trim();
    final nigerian = profile.country == 'NG';
    return OnboardingStepScaffold(
      step: OnboardingStep.city,
      title: 'Where do you live?',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.city),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.city),
      nextEnabled: city.isNotEmpty,
      child: nigerian
          ? IqField(
              kind: IqFieldKind.picker,
              state: city.isEmpty ? IqFieldState.empty : IqFieldState.valid,
              pickerLabel: 'City',
              pickerValue: city,
              pickerPlaceholder: 'Select city',
              onTap: () async {
                final picked = await showOnboardingSheet<String>(
                  context,
                  (context) => CityPickerFlow(
                    state: profile.state,
                    city: city,
                    onState: (value) {
                      draft.setState(value);
                    },
                  ),
                );
                if (picked != null) {
                  _city.text = picked;
                  draft.setCity(picked);
                }
              },
            )
          : IqField(label: 'City', controller: _city, onChanged: draft.setCity),
    );
  }
}
