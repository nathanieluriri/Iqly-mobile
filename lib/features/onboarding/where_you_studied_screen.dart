import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/motion.dart';
import '../../core/navigation.dart';
import '../../data/reference_data.dart';
import '../../router.dart';
import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

/// B11 · Step 2 · Where you study (223:10826): education (the option
/// sheet, 480:20164), then the university search (188:8340), whose "Add my
/// university" opens Add your university (480:20477). Only students name a
/// university, and SSCE / WAEC has none, so for anyone else the field folds
/// away (1284:90545). On the occupation path only students come here, so it
/// asks in the present tense (owner, 16 Oct).
///
/// "Use this" in the university search moves on to the next step, as Figma
/// wires it (188:8380 to 188:8390), but only once the sheet has dropped and
/// the university has landed on this step (spec 6.15). Reduced motion: the
/// value lands and the step moves on at once.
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
    final profile = ref.watch(onboardingDraftProvider).profile;
    final university = profile.university;

    return OnboardingStepScaffold(
      step: OnboardingStep.whereYouStudied.mark,
      title: 'Tertiary institution',
      onBack: () =>
          leaveToPrevious(context, ref, OnboardingStep.whereYouStudied),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: _next,
      nextEnabled: OnboardingFlow.answered(
        OnboardingStep.whereYouStudied,
        profile,
      ),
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
