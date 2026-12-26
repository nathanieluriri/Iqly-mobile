import 'package:flutter/services.dart';

final _nonDigits = RegExp(r'\D');

/// Anything that is not a digit, a space or one of the separators people use.
final _phoneJunk = RegExp(r'[\s().\-/]');

/// A Nigerian mobile in the shapes people type: +234 803 123 4567,
/// +234 (0) 803 123 4567, 00234 803 123 4567, 2348031234567, 0803-123-4567,
/// 0803.123.4567 or 8031234567. The operator prefix is 7, 8 or 9 followed by
/// 0 or 1, so landlines and foreign numbers are not mistaken for one.
final _ngE164 = RegExp(r'^(?:(?:\+|00)?2340?|0)?([789][01]\d{8})$');

/// [input] as E.164 (+234 and ten digits), or null when it is not a Nigerian
/// mobile number. The leading zero goes, the country code comes.
String? ngE164(String? input) {
  if (input == null || input.isEmpty) return null;
  final match = _ngE164.firstMatch(input.replaceAll(_phoneJunk, ''));
  return match == null ? null : '+234${match.group(1)}';
}

/// "+234 801 234 5678" from "+2348012345678" or "08012345678"; as typed
/// otherwise, so an odd stored number still reads.
String formatNgPhone(String? value) {
  final e164 = ngE164(value);
  if (e164 == null) return value ?? '';
  return '+234 ${e164.substring(4, 7)} ${e164.substring(7, 10)}'
      ' ${e164.substring(10)}';
}

/// The ten national digits, country code and leading zero gone; empty when
/// the number is not a Nigerian mobile.
String ngNationalDigits(String? value) {
  final e164 = ngE164(value);
  return e164 == null ? '' : e164.substring(4);
}

/// What the field shows for a number already saved, in any shape: the ten
/// national digits grouped, so the "+234" chip is not repeated in the value.
/// A number that is not a Nigerian mobile keeps its digits as they are, so an
/// odd stored value is never blanked.
String ngFieldText(String? value) {
  final national = ngNationalDigits(value);
  if (national.isNotEmpty) return groupNgDigits(national);
  return groupNgDigits((value ?? '').replaceAll(_nonDigits, ''));
}

/// Ten national digits as 801 234 5678.
String groupNgDigits(String digits) {
  final all = digits.replaceAll(_nonDigits, '');
  if (all.length > 10) return all;
  String part(int from, int to) => all.length <= from
      ? ''
      : all.substring(from, all.length < to ? all.length : to);

  return [
    part(0, 3),
    part(3, 6),
    part(6, 10),
  ].where((p) => p.isNotEmpty).join(' ');
}

/// Typed text back to national digits: separators out, a leading zero that
/// only stands for the trunk code out too, ten digits at most. A lone "0"
/// stays so the keystroke is not swallowed. A whole number pasted or filled
/// in with its country code keeps its national digits.
String ngDigitsOf(String text) {
  final national = ngNationalDigits(text);
  if (national.isNotEmpty) return national;
  final all = text.replaceAll(_nonDigits, '');
  final stripped = all.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  return stripped.length > 10 ? stripped.substring(0, 10) : stripped;
}

/// The offset in [grouped] that sits after the [digitsBefore]th digit.
int _offsetAfterDigit(String grouped, int digitsBefore) {
  if (digitsBefore <= 0) return 0;
  var seen = 0;
  for (var i = 0; i < grouped.length; i++) {
    if (_nonDigits.hasMatch(grouped[i])) continue;
    if (++seen == digitsBefore) return i + 1;
  }
  return grouped.length;
}

/// Keeps a phone field to ten Nigerian national digits, spaced as 801 234
/// 5678 while typing, with the caret where the finger left it. Pair it with
/// the "+234" chip; [ngDigitsOf] returns what to store.
class NgPhoneFormatter extends TextInputFormatter {
  const NgPhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue previous,
    TextEditingValue next,
  ) {
    final grouped = groupNgDigits(ngDigitsOf(next.text));
    if (grouped == next.text) return next;
    final caret = next.selection.start.clamp(0, next.text.length);
    final digitsBefore = next.text
        .substring(0, caret)
        .replaceAll(_nonDigits, '')
        .length;
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(
        offset: _offsetAfterDigit(grouped, digitsBefore),
      ),
    );
  }
}
