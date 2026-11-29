import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding_service.dart';
import '../../data/reference_data.dart';
import '../../theme/theme.dart';
import '../../ui/chip.dart';
import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

class OnboardingOptionScreen extends ConsumerWidget {
  const OnboardingOptionScreen({
    super.key,
    required this.step,
    required this.title,
    required this.label,
    required this.options,
    required this.selected,
    required this.onPicked,
    this.sheetTitle,
    this.searchLabel,
  });

  final OnboardingStep step;
  final String title;
  final String label;
  final String? sheetTitle;
  final String? searchLabel;
  final List<RefOption> Function(OnboardingProfile profile) options;
  final String? Function(OnboardingProfile profile) selected;
  final void Function(OnboardingDraftNotifier draft, String value) onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final value = selected(profile);
    final available = options(profile);
    final shown =
        available.where((option) => option.value == value).firstOrNull?.label ??
        value ??
        '';
    return OnboardingStepScaffold(
      step: step.mark,
      title: title,
      onBack: () => leaveToPrevious(context, ref, step),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, step),
      nextEnabled: value != null,
      child: IqField(
        kind: IqFieldKind.picker,
        state: shown.isEmpty ? IqFieldState.empty : IqFieldState.valid,
        pickerLabel: label,
        pickerValue: shown,
        pickerPlaceholder: 'Select…',
        onTap: () async {
          final picked = await showOnboardingSheet<String>(
            context,
            (context) => OptionSheet(
              title: sheetTitle ?? title,
              options: available,
              selected: value,
              search: searchLabel,
            ),
          );
          if (picked != null && context.mounted) {
            onPicked(ref.read(onboardingDraftProvider.notifier), picked);
          }
        },
      ),
    );
  }
}

class OnboardingChoiceScreen extends ConsumerWidget {
  const OnboardingChoiceScreen({
    super.key,
    required this.step,
    required this.title,
    required this.options,
    required this.selected,
    required this.onPicked,
    this.caption,
  });

  final OnboardingStep step;
  final String title;
  final String? caption;
  final List<RefOption> options;
  final String? Function(OnboardingProfile profile) selected;
  final void Function(OnboardingDraftNotifier draft, String value) onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final value = selected(profile);
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: step.mark,
      title: title,
      caption: caption,
      onBack: () => leaveToPrevious(context, ref, step),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, step),
      nextEnabled: value != null,
      child: Wrap(
        spacing: IqSpace.s2,
        runSpacing: IqSpace.s2,
        children: [
          for (final option in options)
            IqChip(
              label: option.label,
              state: option.value == value
                  ? IqChipState.selected
                  : IqChipState.standard,
              onChanged: (_) => onPicked(draft, option.value),
            ),
        ],
      ),
    );
  }
}

class OnboardingTextScreen extends ConsumerStatefulWidget {
  const OnboardingTextScreen({
    super.key,
    required this.step,
    required this.title,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final OnboardingStep step;
  final String title;
  final String label;
  final String Function(OnboardingProfile profile) value;
  final void Function(OnboardingDraftNotifier draft, String value) onChanged;

  @override
  ConsumerState<OnboardingTextScreen> createState() =>
      _OnboardingTextScreenState();
}

class _OnboardingTextScreenState extends ConsumerState<OnboardingTextScreen> {
  late final _controller = TextEditingController(
    text: widget.value(ref.read(onboardingDraftProvider).profile),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.read(onboardingDraftProvider.notifier);
    return OnboardingStepScaffold(
      step: widget.step.mark,
      title: widget.title,
      onBack: () => leaveToPrevious(context, ref, widget.step),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, widget.step),
      nextEnabled: _controller.text.trim().isNotEmpty,
      child: IqField(
        label: widget.label,
        controller: _controller,
        textInputAction: TextInputAction.done,
        onChanged: (value) {
          setState(() {});
          widget.onChanged(draft, value);
        },
      ),
    );
  }
}

const yesNoOptions = [RefOption('yes', 'Yes'), RefOption('no', 'No')];
