import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reference_data.dart';
import '../../data/role_suggestions.dart';
import '../../theme/theme.dart';
import '../../ui/field.dart';
import 'onboarding_sheets.dart';

class RolePickerField extends ConsumerWidget {
  const RolePickerField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Role in company',
  });

  final String? value;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(roleSuggestionsProvider(value));
    final options =
        suggestions.asData?.value ??
        roleOptions(
          mergeRoleSuggestions([
            if (value != null && value!.trim().isNotEmpty) value!,
          ]),
        );
    return IqField(
      kind: IqFieldKind.picker,
      state: value == null || value!.trim().isEmpty
          ? IqFieldState.empty
          : IqFieldState.valid,
      pickerLabel: label,
      pickerValue: value ?? '',
      pickerPlaceholder: 'Select…',
      onTap: () async {
        final picked = await showOnboardingSheet<String>(
          context,
          (context) => OptionSheet(
            title: label,
            options: options,
            selected: value,
            search: 'Search roles',
            onSelected: (picked) => Navigator.of(context).pop(picked),
          ),
        );
        if (picked != null && context.mounted) onChanged(picked);
      },
    );
  }
}
