import 'package:flutter/material.dart';

import '../core/phone.dart';
import '../theme/theme.dart';
import 'field.dart';

/// The "+234" a phone field carries. Nigeria is the only country iQLY sends
/// sign-in codes to, so the dial code is part of the field rather than a
/// choice, and the value holds only the ten national digits.
class IqDialCodeChip extends StatelessWidget {
  const IqDialCodeChip({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: IqColors.card,
        border: Border.all(color: IqColors.line),
        borderRadius: BorderRadius.circular(IqRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: IqSpace.s1p5,
          vertical: IqSpace.s0p5,
        ),
        child: Text('+234', style: IqText.label.copyWith(color: IqColors.fg)),
      ),
    );
  }
}

/// Exp/Field for a Nigerian mobile number: the +234 dial code, the ten
/// national digits spaced 801 234 5678 as they are typed, and the trunk zero
/// dropped. [onChanged] and the controller hold the grouped text; pass it to
/// [ngE164] for what to store, or [ngNationalDigits] for the bare digits.
class IqPhoneField extends StatelessWidget {
  const IqPhoneField({
    super.key,
    required this.label,
    this.controller,
    this.placeholder = '801 234 5678',
    this.help = '',
    this.note = '',
    this.state,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.autofocus = false,
    this.showStatus = true,
    this.showNote = true,
    this.autofillHints = const [AutofillHints.telephoneNumberNational],
  });

  final String label;
  final TextEditingController? controller;
  final String placeholder;
  final String help;
  final String note;
  final IqFieldState? state;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final bool showStatus;
  final bool showNote;
  final Iterable<String> autofillHints;

  @override
  Widget build(BuildContext context) {
    return IqField(
      label: label,
      value: placeholder,
      controller: controller,
      state: state,
      help: help,
      note: note,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
      inputFormatters: const [NgPhoneFormatter()],
      autofocus: autofocus,
      showStatus: showStatus,
      showNote: showNote,
      autofillHints: autofillHints,
      prefix: const IqDialCodeChip(),
    );
  }
}
