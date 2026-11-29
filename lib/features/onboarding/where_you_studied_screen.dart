import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/flags.dart';
import '../../core/motion.dart';
import '../../core/navigation.dart';
import '../../router.dart';
import '../../ui/field.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

class WhereYouStudiedScreen extends ConsumerStatefulWidget {
  const WhereYouStudiedScreen({super.key});

  @override
  ConsumerState<WhereYouStudiedScreen> createState() =>
      _WhereYouStudiedScreenState();
}

class _WhereYouStudiedScreenState extends ConsumerState<WhereYouStudiedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _landing = AnimationController(
    vsync: this,
    duration: IqDurations.appear + IqDurations.chain,
  );

  @override
  void dispose() {
    _landing.dispose();
    super.dispose();
  }

  void _next() => goToNextStep(context, ref, OnboardingStep.whereYouStudied);

  Future<void> _pickUniversity(String? current, String? state) async {
    String? adding;
    final picked = await showOnboardingSheet<String>(
      context,
      (context) => UniversitySheet(
        selected: current,
        state: state,
        onAdd: (query) => adding = query,
      ),
    );
    if (!mounted) return;
    final typed = adding;
    if (typed != null) {
      context.open(Routes.onboardingAddUniversity, extra: typed);
      return;
    }
    if (picked == null) return;
    ref.read(onboardingDraftProvider.notifier).setUniversity(picked);
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _landing.forward(from: 0).orCancel.catchError((_) {});
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final university = profile.university;
    return OnboardingStepScaffold(
      step: OnboardingStep.whereYouStudied.mark,
      title: Flags.onboardingByOccupation
          ? 'Where do you study?'
          : 'Where did you study?',
      onBack: () =>
          leaveToPrevious(context, ref, OnboardingStep.whereYouStudied),
      onSkip: _next,
      onNext: _next,
      nextEnabled: university?.trim().isNotEmpty ?? false,
      child: IqField(
        kind: IqFieldKind.picker,
        state: university == null ? IqFieldState.empty : IqFieldState.valid,
        pickerLabel: 'University or tertiary institution',
        pickerValue: university ?? '',
        pickerPlaceholder: 'Search institutions',
        onTap: () => _pickUniversity(university, profile.state),
      ),
    );
  }
}
