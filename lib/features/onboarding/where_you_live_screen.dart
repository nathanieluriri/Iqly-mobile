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

class WhereYouLiveScreen extends ConsumerStatefulWidget {
  const WhereYouLiveScreen({super.key});

  @override
  ConsumerState<WhereYouLiveScreen> createState() => _WhereYouLiveScreenState();
}

class _WhereYouLiveScreenState extends ConsumerState<WhereYouLiveScreen> {
  late final TextEditingController _state;

  @override
  void initState() {
    super.initState();
    _state = TextEditingController(
      text: ref.read(onboardingDraftProvider).profile.state ?? '',
    );
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  static List<RefOption> _options(OnboardingProfile profile) => [
    for (final region
        in Reference.regions[profile.country]?.values ?? const <String>[])
      RefOption(region, stateLabel(region)),
  ];

  static String? _selected(OnboardingProfile profile) =>
      profile.state?.trim().isNotEmpty == true ? profile.state : null;

  static void _picked(OnboardingDraftNotifier draft, String value) {
    draft.setState(value);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    if (profile.country == 'NG') {
      return OnboardingOptionScreen(
        step: OnboardingStep.whereYouLive,
        title: 'Where do you live?',
        label: 'State of residence',
        sheetTitle: 'State',
        searchLabel: 'Search states',
        options: _options,
        selected: _selected,
        onPicked: _picked,
      );
    }
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.whereYouLive,
      title: 'Where do you live?',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.whereYouLive),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.whereYouLive),
      nextEnabled: _state.text.trim().isNotEmpty,
      child: IqField(
        label: 'State or region',
        value: 'e.g. Lagos',
        controller: _state,
        textInputAction: TextInputAction.done,
        onChanged: (value) {
          setState(() {});
          draft.setState(value);
        },
      ),
    );
  }
}
