import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reference_data.dart';
import '../../theme/theme.dart';
import '../../ui/chip.dart';
import '../../ui/field.dart';
import 'done_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';
import 'onboarding_sheets.dart';

class SectorChips extends StatelessWidget {
  const SectorChips({super.key, required this.sector, required this.onSector});

  final String? sector;
  final ValueChanged<String> onSector;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: IqSpace.s2,
    runSpacing: IqSpace.s2,
    children: [
      for (final option in Reference.sectors)
        IqChip(
          label: option.label,
          state: option.value == sector
              ? IqChipState.selected
              : IqChipState.standard,
          onChanged: (_) => onSector(option.value),
        ),
    ],
  );
}

class YourWorkScreen extends ConsumerStatefulWidget {
  const YourWorkScreen({super.key});

  @override
  ConsumerState<YourWorkScreen> createState() => _YourWorkScreenState();
}

class _YourWorkScreenState extends ConsumerState<YourWorkScreen> {
  late final _role = TextEditingController(
    text: ref.read(onboardingDraftProvider).profile.roleInCompany ?? '',
  );

  @override
  void dispose() {
    _role.dispose();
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
      (context) =>
          OptionSheet(title: title, options: options, selected: selected),
    );
    if (value != null) picked(value);
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: IqSpace.s6),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _yesNo(
    String label,
    bool? value,
    ValueChanged<bool> changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _label(label),
      const SizedBox(height: IqSpace.s3),
      Wrap(
        spacing: IqSpace.s2,
        children: [
          IqChip(
            label: 'Yes',
            state: value == true ? IqChipState.selected : IqChipState.standard,
            onChanged: (_) => changed(true),
          ),
          IqChip(
            label: 'No',
            state: value == false ? IqChipState.selected : IqChipState.standard,
            onChanged: (_) => changed(false),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(
      onboardingDraftProvider.select((draft) => draft.profile),
    );
    final draft = ref.read(onboardingDraftProvider.notifier);
    final occupations = profile.occupations;
    return OnboardingStepScaffold(
      step: OnboardingStep.yourWork.mark,
      title: 'Work details',
      caption: 'Answer the questions that apply to you.',
      onBack: () => leaveToPrevious(context, ref, OnboardingStep.yourWork),
      onSkip: () => finishOnboarding(context, ref, skipped: true),
      onNext: () => goToNextStep(context, ref, OnboardingStep.yourWork),
      nextEnabled: OnboardingFlow.workAnswered(profile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (occupations.contains('entrepreneur')) ...[
            _label('Business industry'),
            const SizedBox(height: IqSpace.s3),
            SectorChips(
              sector: profile.businessSector,
              onSector: draft.setBusinessSector,
            ),
          ],
          if (occupations.contains('employed') ||
              occupations.contains('self_employed')) ...[
            _label('Industry of work'),
            const SizedBox(height: IqSpace.s3),
            SectorChips(
              sector: profile.workSector,
              onSector: draft.setWorkSector,
            ),
          ],
          if (occupations.contains('employed')) ...[
            IqField(
              kind: IqFieldKind.picker,
              pickerLabel: 'Level in company',
              pickerValue:
                  Reference.companyLevels
                      .where((option) => option.value == profile.companyLevel)
                      .firstOrNull
                      ?.label ??
                  '',
              pickerPlaceholder: 'Select…',
              onTap: () => _pick(
                'Level in company',
                Reference.companyLevels,
                profile.companyLevel,
                draft.setCompanyLevel,
              ),
            ),
            IqField(
              label: 'Role in company',
              controller: _role,
              onChanged: draft.setRoleInCompany,
            ),
          ],
          if (occupations.contains('entrepreneur') ||
              occupations.contains('employed') ||
              occupations.contains('self_employed'))
            IqField(
              kind: IqFieldKind.picker,
              pickerLabel: 'Monthly income band',
              pickerValue:
                  Reference.monthlyIncomeBands
                      .where(
                        (option) => option.value == profile.monthlyIncomeBand,
                      )
                      .firstOrNull
                      ?.label ??
                  '',
              pickerPlaceholder: 'Select…',
              onTap: () => _pick(
                'Monthly income band',
                Reference.monthlyIncomeBands,
                profile.monthlyIncomeBand,
                draft.setMonthlyIncomeBand,
              ),
            ),
          if (occupations.contains('unemployed')) ...[
            _yesNo(
              'Have you had a job before?',
              profile.hadJobBefore,
              draft.setHadJobBefore,
            ),
            if (profile.hadJobBefore == true) ...[
              _label('Past industry of work'),
              const SizedBox(height: IqSpace.s3),
              SectorChips(
                sector: profile.pastWorkSector,
                onSector: draft.setPastWorkSector,
              ),
            ],
            _yesNo(
              'Are you looking for work?',
              profile.lookingForWork,
              draft.setLookingForWork,
            ),
          ],
        ],
      ),
    );
  }
}
