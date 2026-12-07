import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding_service.dart';
import '../../data/reference_data.dart';
import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';
import 'onboarding_questions.dart';
import 'onboarding_sheets.dart';

class StateOfOriginScreen extends ConsumerStatefulWidget {
  const StateOfOriginScreen({super.key});

  @override
  ConsumerState<StateOfOriginScreen> createState() =>
      _StateOfOriginScreenState();
}

class _StateOfOriginScreenState extends ConsumerState<StateOfOriginScreen> {
  late final TextEditingController _origin;

  @override
  void initState() {
    super.initState();
    _origin = TextEditingController(
      text: ref.read(onboardingDraftProvider).profile.stateOfOrigin ?? '',
    );
  }

  static List<RefOption> _options(OnboardingProfile profile) => [
    for (final region
        in Reference.regions[profile.country]?.values ?? const <String>[])
      RefOption(region, stateLabel(region)),
  ];

  @override
  void dispose() {
    _origin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final options = _options(profile);
    if (options.isNotEmpty) {
      return OnboardingOptionScreen(
        step: OnboardingStep.stateOfOrigin,
        title: 'State of origin',
        label: 'State of origin',
        sheetTitle: 'State of origin',
        searchLabel: 'Search states',
        options: _options,
        selected: (profile) => profile.stateOfOrigin?.trim().isNotEmpty == true
            ? profile.stateOfOrigin
            : null,
        onPicked: (draft, value) => draft.setStateOfOrigin(value),
      );
    }
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.stateOfOrigin,
      title: 'State of origin',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.stateOfOrigin),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.stateOfOrigin),
      nextEnabled: _origin.text.trim().isNotEmpty,
      child: IqField(
        label: 'State or region of origin',
        value: 'e.g. Lagos',
        controller: _origin,
        textInputAction: TextInputAction.done,
        onChanged: (value) {
          setState(() {});
          draft.setStateOfOrigin(value);
        },
      ),
    );
  }
}
