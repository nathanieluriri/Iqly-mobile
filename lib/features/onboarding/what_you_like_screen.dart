import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/motion.dart';
import '../../data/reference_data.dart';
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

/// B11 · Step 3 · What you like (188:8390, with the 2 or 3 rule frames
/// 1284:68479 to 1284:90430): interests order the feed. Finish stays off
/// until 2 or 3 are picked, and while Other is picked without its words;
/// Finish and Skip for now end first run. Start here's briefs load while the
/// interests are picked, so the hand-off rarely waits for them.
class WhatYouLikeScreen extends ConsumerWidget {
  const WhatYouLikeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(startHereBriefsProvider, (_, _) {});
    final profile = ref.watch(onboardingDraftProvider.select((d) => d.profile));
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: OnboardingStep.whatYouLike.mark,
      title: 'Skills & interests',
      caption: 'Select areas you are proficient in. Choose as many as apply.',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.whatYouLike),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.whatYouLike),
      nextEnabled:
          OnboardingDraft.interestsComplete(profile) &&
          profile.heardAbout != null,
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
          const SizedBox(height: IqSpace.s6),
          Text(
            'How did you hear about iQLY?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: IqSpace.s3),
          Wrap(
            spacing: IqSpace.s2,
            runSpacing: IqSpace.s2,
            children: [
              for (final option in Reference.heardAbout)
                IqChip(
                  label: option.label,
                  state: profile.heardAbout == option.value
                      ? IqChipState.selected
                      : IqChipState.standard,
                  onChanged: (_) => draft.setHeardAbout(option.value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

const interestsCaption =
    'Select areas you are proficient in. Choose as many as apply.';

class InterestChips extends StatelessWidget {
  const InterestChips({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  final List<String> selected;
  final void Function(String value) onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: IqSpace.s2,
    runSpacing: IqSpace.s2,
    children: [
      for (final option in Reference.interests)
        IqChip(
          label: interestChipLabels[option.value] ?? option.label,
          state: selected.contains(option.value)
              ? IqChipState.selected
              : IqChipState.standard,
          onChanged: (_) => onToggle(option.value),
        ),
    ],
  );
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
