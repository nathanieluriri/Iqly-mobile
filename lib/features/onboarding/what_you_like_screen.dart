import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reference_data.dart';
import '../../core/motion.dart';
import '../../theme/theme.dart';
import '../../ui/chip.dart';
import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_layout.dart';

/// Figma chip labels are shorter than the shipped option labels; the stored
/// values are the shipped ones.
const interestChipLabels = {
  'tech_gadgets': 'Technology',
  'business_entrepreneurship': 'Business',
  'marketing_advertising': 'Marketing & advertising',
  'product_design_innovation': 'Product design',
  'finance_fintech': 'Finance & fintech',
  'agriculture_food': 'Agriculture & food',
  'education': 'Education',
  'health_wellness': 'Health',
  'energy_environment': 'Energy',
  'fashion_lifestyle': 'Fashion',
  'entertainment_social_media': 'Entertainment',
  'government_public_services': 'Government',
  'other': 'Other',
};

/// Interests order the feed. Continue stays off until at least one is picked,
/// and while Other is picked without its words.
class WhatYouLikeScreen extends ConsumerWidget {
  const WhatYouLikeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(startHereBriefsProvider, (_, _) {});
    final profile = ref.watch(onboardingDraftProvider.select((d) => d.profile));
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.whatYouLike,
      title: 'Select the areas you are proficient in',
      caption: interestsCaption,
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.whatYouLike),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.whatYouLike),
      nextEnabled: OnboardingDraft.interestsComplete(profile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InterestChips(
            selected: profile.interests,
            onToggle: draft.toggleInterest,
          ),
          OtherInterestField(
            shown: profile.interests.contains(OnboardingDraft.otherInterest),
            value: profile.otherInterest,
            onChanged: draft.setOtherInterest,
          ),
        ],
      ),
    );
  }
}

const interestsCaption = 'Choose as many as apply.';

/// The interest chips, shared with Profile's interests sheet.
class InterestChips extends StatelessWidget {
  const InterestChips({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  final List<String> selected;
  final void Function(String value) onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: IqSpace.s2,
      runSpacing: IqSpace.s2,
      children: [
        for (final option in Reference.interests)
          IqChip(
            label: interestChipLabels[option.value] ?? option.label,
            state: selected.contains(option.value)
                ? IqChipState.selected
                : IqChipState.standard,
            haptic: IqHaptics.select,
            onChanged: (_) => onToggle(option.value),
          ),
      ],
    );
  }
}

/// The Other interest's words (Exp/Field, frame 1284:90430): it opens under
/// the chips while Other is picked, taking the keyboard when the pick is
/// new, so a field that opens below the fold scrolls into view.
class OtherInterestField extends StatefulWidget {
  const OtherInterestField({
    super.key,
    required this.shown,
    required this.value,
    required this.onChanged,
    this.label = 'Other interest',
  });

  final bool shown;
  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  State<OtherInterestField> createState() => _OtherInterestFieldState();
}

class _OtherInterestFieldState extends State<OtherInterestField> {
  late final _words = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(OtherInterestField old) {
    super.didUpdateWidget(old);
    if (widget.shown == old.shown) return;
    widget.shown ? _focus.requestFocus() : _focus.unfocus();
  }

  @override
  void dispose() {
    _words.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RevealSlot(
      shown: widget.shown,
      child: Padding(
        padding: const EdgeInsets.only(top: IqSpace.s3),
        child: IqField(
          label: widget.label,
          value: '',
          state: _words.text.trim().isEmpty ? null : IqFieldState.valid,
          showNote: false,
          controller: _words,
          focusNode: _focus,
          textInputAction: TextInputAction.done,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          onChanged: (text) {
            setState(() {});
            widget.onChanged(text);
          },
        ),
      ),
    );
  }
}
