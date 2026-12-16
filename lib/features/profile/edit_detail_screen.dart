import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/backend.dart';
import '../../core/deadline.dart';
import '../../core/motion.dart';
import '../../core/phone.dart';
import '../../data/api_client.dart';
import '../../data/app_config.dart';
import '../../data/onboarding_service.dart';
import '../../data/phone_service.dart';
import '../../data/profile_service.dart';
import '../../data/reference_data.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/banner.dart';
import '../../ui/button.dart';
import '../../ui/chip.dart';
import '../../ui/field.dart';
import '../../ui/option_row.dart';
import '../../ui/phone_field.dart';
import '../more/more_widgets.dart';
import '../onboarding/onboarding_draft.dart';
import '../onboarding/onboarding_flow.dart';
import '../onboarding/gender_screen.dart' show genderHelp;
import '../onboarding/onboarding_sheets.dart';
import '../onboarding/role_picker_field.dart';
import '../onboarding/what_you_like_screen.dart';
import '../onboarding/your_work_screen.dart';
import 'profile_sheets.dart';
import 'profile_state.dart';
import 'your_details_screen.dart';

/// The B7 Edit pages (429:18775 phone, 429:18828 date of birth, 429:18881
/// state, 484:22641 university, 429:18966 interests, 484:22898 occupation,
/// 484:22728 city, 484:22815 education, 1599:33111 gender): one value, Save in the action bar
/// (designer answer 40). Back leaves without saving. A save the account
/// refuses keeps the page and says so on the error banner.
///
/// Figma over its own frames: Edit · City selects Lekki and Edit · Interests
/// Technology and Business while Your details reads Ikeja and Marketing &
/// advertising · Finance & fintech; the pages open on the account's values.
class EditDetailScreen extends StatelessWidget {
  const EditDetailScreen({super.key, required this.field});

  final DetailField field;

  @override
  Widget build(BuildContext context) => switch (field) {
    DetailField.displayName => const _NameEdit(),
    DetailField.phone => const _PhoneEdit(),
    DetailField.dateOfBirth => const _DateOfBirthEdit(),
    DetailField.interests => const _InterestsEdit(),
    DetailField.occupation => const _OccupationEdit(),
    DetailField.gender => const _GenderEdit(),
    DetailField.state ||
    DetailField.stateOfOrigin ||
    DetailField.university ||
    DetailField.city ||
    DetailField.education => _OptionEdit(field: field),
  };
}

/// The Edit page frame: [body] over the Save bar. [onSave] runs with Save
/// loading; when it throws, the error banner shows and the page stays. A
/// live launch that pauses the profile refuses the save without trying, so
/// the banner keeps its first sentence only (no frame for it).
class _EditPage extends StatefulWidget {
  const _EditPage({
    required this.title,
    required this.body,
    required this.onSave,
    this.canSave = true,
  });

  final String title;
  final Widget body;
  final Future<bool> Function() onSave;
  final bool canSave;

  static const failedText = 'Not saved. Check your connection.';
  static const pausedText = 'Not saved.';

  @override
  State<_EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<_EditPage> {
  bool _saving = false;
  bool _failed = false;
  bool _paused = false;

  Future<void> _save() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _failed = false;
    });
    bool done;
    try {
      done = await widget.onSave();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
        _paused = error is FeaturePaused;
      });
      errorHaptic();
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (done) goBack(context);
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: widget.title,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: IqSpace.s4),
            child: IqBanner(
              kind: IqBannerKind.error,
              title: _paused ? _EditPage.pausedText : _EditPage.failedText,
              showAction: false,
              visible: _failed,
              margin: const EdgeInsets.only(bottom: IqSpace.s3),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: IqSpace.s4),
              child: widget.body,
            ),
          ),
        ],
      ),
      actions: [
        IqButton(
          label: 'Save',
          showIcon: false,
          width: double.infinity,
          disabled: !widget.canSave,
          loading: _saving,
          onTap: _save,
        ),
      ],
    );
  }
}

/// Edit · Name (40:141's first row): the name given at sign-up, which the
/// person may correct until KYC succeeds. From there it is the verified
/// identity's name, the account refuses the write, and the row no longer
/// opens; a lock that lands while this page is open is said on the field.
class _NameEdit extends ConsumerStatefulWidget {
  const _NameEdit();

  @override
  ConsumerState<_NameEdit> createState() => _NameEditState();
}

class _NameEditState extends ConsumerState<_NameEdit> {
  final _name = TextEditingController();
  String _saved = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _saved = ref.read(accountNameProvider) ?? '';
    _name.text = _saved;
    _name.addListener(() {
      if (_error != null) _error = null;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Two characters, as the account's own identity fields ask for a name.
  bool get _complete => _name.text.trim().length >= 2;

  Future<bool> _save() async {
    final typed = _name.text.trim();
    if (typed == _saved) return true;
    try {
      await saveAccountName(ref, typed);
    } on ApiRefused catch (refused) {
      // The race the account won: verification finished while this page was
      // open, so the name is the identity's now. Any other refusal goes to
      // the page's banner with the rest.
      if (refused.code != 'CONTRIBUTOR_NAME_LOCKED') rethrow;
      if (!mounted) return false;
      setState(() => _error = 'Locked after verification.');
      errorHaptic();
      return false;
    }
    if (!mounted) return false;
    _saved = typed;
    return true;
  }

  @override
  Widget build(BuildContext context) => _EditPage(
    title: DetailField.displayName.label,
    canSave: _complete,
    onSave: _save,
    body: ListView(
      children: [
        IqField(
          label: 'Name',
          controller: _name,
          state: _error != null ? IqFieldState.error : null,
          help: _error ?? '',
          showNote: false,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.name],
        ),
        const SizedBox(height: IqSpace.s2),
        Text(
          'Brands see this on your entries. It becomes your verified name '
          'once identity checks pass, and cannot be changed afterwards.',
          style: IqText.small.copyWith(color: IqColors.fg2),
        ),
      ],
    ),
  );
}

class _PhoneEdit extends ConsumerStatefulWidget {
  const _PhoneEdit();

  @override
  ConsumerState<_PhoneEdit> createState() => _PhoneEditState();
}

class _PhoneEditState extends ConsumerState<_PhoneEdit> {
  final _phone = TextEditingController();
  String _saved = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _phone.addListener(() {
      if (_error != null) _error = null;
      setState(() {});
    });
    ref.listenManual(accountDetailsProvider, (previous, next) {
      final phone = next.value?.phone;
      if (previous?.value == null && phone != null) {
        _saved = ngE164(phone) ?? phone;
        _phone.text = ngFieldText(phone);
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  bool get _complete => ngE164(_phone.text) != null;

  /// A new number is confirmed with the code first; the same number saves
  /// nothing. While the API sends the codes (contract 13.2) it checks the
  /// code and saves the number itself, and a number not yet confirmed can
  /// be confirmed from here; an API without SMS saves it as typed.
  Future<bool> _save() async {
    final typed = ngE164(_phone.text) ?? _phone.text.trim();
    final phones = ref.read(phoneServiceProvider);
    final verified =
        ref.read(accountDetailsProvider).value?.phoneVerified ?? false;
    if (typed == _saved && (phones == null || verified)) return true;
    if (phones == null) {
      final confirmed = await context.push<bool>(
        Routes.phoneCode,
        extra: typed,
      );
      if (confirmed != true) return false;
      await saveProfile(ref, details: (d) => d.copyWith(phone: typed));
      return true;
    }
    final same = typed == _saved;
    final PhoneCodeSent sent;
    try {
      sent = await phones.sendCode(same ? null : typed);
    } on PhoneRefused catch (refused) {
      if (!mounted) return false;
      switch (refused.problem) {
        case PhoneProblem.notConfigured:
          if (!same) {
            await saveProfile(ref, details: (d) => d.copyWith(phone: typed));
          }
          return true;
        case PhoneProblem.alreadyVerified:
          _confirmed(_saved);
          return true;
        case PhoneProblem.offline:
          rethrow;
        case _:
          setState(() => _error = phoneSendError(refused));
          errorHaptic();
          return false;
      }
    }
    if (!mounted) return false;
    return _code(sent.to, sent.resendAt);
  }

  Future<bool> _code(String to, DateTime? resendAt) async {
    final status = await context.push<PhoneStatus>(
      Routes.phoneCode,
      extra: PhoneCodeArgs(to, resendAt),
    );
    if (status == null) return false;
    _confirmed(status.phone ?? to);
    return true;
  }

  void _confirmed(String phone) {
    final details = ref.read(accountDetailsProvider).value;
    if (details == null) return;
    _saved = ngE164(phone) ?? phone;
    ref
        .read(accountDetailsProvider.notifier)
        .edit(details.copyWith(phone: phone, phoneVerified: true));
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return _EditPage(
      title: 'Phone number',
      canSave: _complete,
      onSave: _save,
      body: ListView(
        children: [
          IqPhoneField(
            label: 'Phone number',
            controller: _phone,
            state: error != null
                ? IqFieldState.error
                : _complete
                ? IqFieldState.valid
                : null,
            help: error ?? '',
            note: 'We send a code to confirm a new number.',
            autofillHints: const [AutofillHints.telephoneNumber],
          ),
          const SizedBox(height: IqSpace.s2),
          Text(
            'Banks and businesses never see this. It is only for sign-in codes '
            'and payout alerts.',
            style: IqText.small.copyWith(color: IqColors.fg2),
          ),
        ],
      ),
    );
  }
}

/// Why a code did not go to the number.
String phoneSendError(PhoneRefused refused) => switch (refused.problem) {
  PhoneProblem.invalid => 'Enter a Nigerian mobile number.',
  PhoneProblem.missing => 'Enter your phone number.',
  PhoneProblem.rateLimited =>
    'Too many codes. Try again in ${_waitText(refused.retryAfter)}.',
  PhoneProblem.sendFailed => 'Couldn’t send the code. Try again.',
  PhoneProblem.offline => 'No connection. Try again.',
  _ => 'Couldn’t send the code. Try again.',
};

String _waitText(Duration? wait) {
  final seconds = (wait ?? ProfileService.codeResendAfter).inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// The code page in a launch where the API sends the codes: the number the
/// code went to and when another may go.
class PhoneCodeArgs {
  const PhoneCodeArgs(this.to, this.resendAt);

  final String to;
  final DateTime? resendAt;
}

/// B7 · Edit · Phone number · code (484:22583), "Confirm your number": the
/// 6-digit code sent by SMS to [phone]. Confirm pops true. While the API
/// sends the codes it checks the code, pops the number's status, counts
/// the resend down from the API's answer and says what each refusal means.
class PhoneCodeScreen extends ConsumerStatefulWidget {
  const PhoneCodeScreen({super.key, required this.phone, this.resendAt});

  final String phone;
  final DateTime? resendAt;

  static const resendAfter = ProfileService.codeResendAfter;

  @override
  ConsumerState<PhoneCodeScreen> createState() => _PhoneCodeScreenState();
}

class _PhoneCodeScreenState extends ConsumerState<PhoneCodeScreen> {
  final _code = TextEditingController();
  Timer? _tick;
  Duration _left = PhoneCodeScreen.resendAfter;
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(() {
      if (_error != null) _error = null;
      setState(() {});
    });
    _start(widget.resendAt?.difference(ref.read(clockProvider)()));
  }

  void _start([Duration? wait]) {
    _tick?.cancel();
    final left = wait ?? _resendAfter;
    setState(() => _left = left.isNegative ? Duration.zero : left);
    if (_left <= Duration.zero) return;
    _tick = Timer.periodic(ProfileService.countdownStep, (timer) {
      if (!mounted) return;
      setState(() => _left -= ProfileService.countdownStep);
      if (_left <= Duration.zero) timer.cancel();
    });
  }

  Duration get _resendAfter => ref.read(phoneServiceProvider) == null
      ? PhoneCodeScreen.resendAfter
      : ref.read(appConfigProvider).phoneResendAfter;

  Future<void> _resend() async {
    final phones = ref.read(phoneServiceProvider);
    if (phones == null) return _start();
    try {
      final sent = await phones.sendCode(widget.phone);
      if (!mounted) return;
      final at = sent.resendAt;
      _start(at?.difference(ref.read(clockProvider)()));
    } on PhoneRefused catch (refused) {
      if (!mounted) return;
      if (refused.problem == PhoneProblem.rateLimited) {
        _start(refused.retryAfter);
      } else {
        setState(() => _error = phoneSendError(refused));
        errorHaptic();
      }
    }
  }

  Future<void> _confirm() async {
    final phones = ref.read(phoneServiceProvider);
    if (phones == null) return context.pop(true);
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final status = await phones.verify(_code.text.replaceAll(' ', ''));
      if (mounted) context.pop(status);
    } on PhoneRefused catch (refused) {
      if (!mounted) return;
      final left = refused.attemptsLeft;
      setState(() {
        _checking = false;
        _error = switch (refused.problem) {
          PhoneProblem.codeInvalid =>
            left == null
                ? 'That code isn’t right.'
                : 'That code isn’t right. $left '
                      '${left == 1 ? 'try' : 'tries'} left.',
          PhoneProblem.codeExpired =>
            'That code has expired. Resend a new one.',
          PhoneProblem.rateLimited =>
            'Too many tries. Try again in ${_waitText(refused.retryAfter)}.',
          PhoneProblem.offline => 'No connection. Try again.',
          _ => 'Couldn’t confirm the number. Try again.',
        };
      });
      errorHaptic();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  int get _digits => _code.text.replaceAll(' ', '').length;

  @override
  Widget build(BuildContext context) {
    final seconds = _left.inSeconds;
    final wait =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final waiting = _left > Duration.zero;
    final error = _error;
    return SubPage(
      title: 'Confirm your number',
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: IqSpace.s4),
        children: [
          IqField(
            label: '6-digit code',
            value: '',
            controller: _code,
            autofocus: true,
            state: error == null ? null : IqFieldState.error,
            help: error ?? '',
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
              const _CodeGroups(),
            ],
          ),
          const SizedBox(height: IqSpace.s2),
          GestureDetector(
            onTap: waiting ? null : _resend,
            child: Text(
              waiting
                  ? 'Didn’t get it? Resend in $wait, or go back and check '
                        'the number.'
                  : 'Didn’t get it? Resend the code, or go back and check the '
                        'number.',
              style: IqText.small.copyWith(color: IqColors.fg2),
            ),
          ),
        ],
      ),
      actions: [
        IqButton(
          label: 'Confirm',
          showIcon: false,
          width: double.infinity,
          disabled: _digits < 6,
          loading: _checking,
          onTap: _confirm,
        ),
      ],
    );
  }
}

/// "482 152": the code in two groups of three.
class _CodeGroups extends TextInputFormatter {
  const _CodeGroups();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(' ', '');
    final text = digits.length > 3
        ? '${digits.substring(0, 3)} ${digits.substring(3)}'
        : digits;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _DateOfBirthEdit extends ConsumerStatefulWidget {
  const _DateOfBirthEdit();

  @override
  ConsumerState<_DateOfBirthEdit> createState() => _DateOfBirthEditState();
}

class _DateOfBirthEditState extends ConsumerState<_DateOfBirthEdit> {
  DateTime? _picked;

  static const adultAge = 18;

  bool _adult(DateTime born, DateTime today) {
    final eighteenth = DateTime(born.year + adultAge, born.month, born.day);
    return !eighteenth.isAfter(today);
  }

  Future<void> _pick(DateTime? current) async {
    final today = ref.read(clockProvider)();
    final picked = await showOnboardingSheet<DateTime>(
      context,
      (context) => DateOfBirthSheet(initial: current, today: today),
    );
    if (picked != null && mounted) setState(() => _picked = picked);
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(accountDetailsProvider).value?.dateOfBirth;
    final date = _picked ?? saved;
    final today = ref.watch(clockProvider)();
    final adult = date == null || _adult(date, today);
    return _EditPage(
      title: 'Date of birth',
      canSave: date != null && adult,
      onSave: () async {
        final picked = _picked;
        if (picked != null) {
          await saveProfile(
            ref,
            details: (d) => d.copyWith(dateOfBirth: picked),
          );
        }
        return true;
      },
      body: ListView(
        children: [
          IqField(
            kind: IqFieldKind.picker,
            state: date == null
                ? IqFieldState.empty
                : adult
                ? IqFieldState.valid
                : IqFieldState.error,
            pickerLabel: 'Date of birth',
            pickerValue: date == null ? '' : birthDate(date),
            pickerPlaceholder: 'Pick a date',
            help: 'You must be 18 or older to join iQLY.',
            onTap: () => _pick(date),
          ),
        ],
      ),
    );
  }
}

class _InterestsEdit extends ConsumerStatefulWidget {
  const _InterestsEdit();

  @override
  ConsumerState<_InterestsEdit> createState() => _InterestsEditState();
}

class _InterestsEditState extends ConsumerState<_InterestsEdit> {
  List<String>? _choice;
  String? _other;

  void _toggle(List<String> picked, String value) => setState(
    () => _choice = picked.contains(value)
        ? [...picked.where((v) => v != value)]
        : [...picked, value],
  );

  @override
  Widget build(BuildContext context) {
    final answers = ref.watch(profileAnswersProvider);
    final picked = _choice ?? answers.interests;
    final other = _other ?? answers.otherInterest;
    final next = answers.copyWith(interests: picked, otherInterest: other);
    return _EditPage(
      title: 'Interests',
      canSave: OnboardingDraft.interestsComplete(next),
      onSave: () async {
        await saveProfile(
          ref,
          answers: (a) => a.copyWith(interests: picked, otherInterest: other),
        );
        return true;
      },
      body: ListView(
        children: [
          Text(
            '$interestsCaption. They order your Discover feed.',
            style: IqText.body.copyWith(color: IqColors.fg2),
          ),
          const SizedBox(height: IqSpace.s2),
          InterestChips(
            selected: picked,
            onToggle: (value) => _toggle(picked, value),
          ),
          OtherInterestField(
            shown: picked.contains(OnboardingDraft.otherInterest),
            value: other,
            onChanged: (text) => setState(() => _other = text),
          ),
        ],
      ),
    );
  }
}

class _OccupationEdit extends ConsumerStatefulWidget {
  const _OccupationEdit();

  @override
  ConsumerState<_OccupationEdit> createState() => _OccupationEditState();
}

class _OccupationEditState extends ConsumerState<_OccupationEdit> {
  OnboardingProfile? _edited;

  Future<void> _pick(
    String title,
    List<RefOption> options,
    String? selected,
    ValueChanged<String> picked,
  ) async {
    final value = await showOnboardingSheet<String>(
      context,
      (context) => OptionSheet(
        title: title,
        options: options,
        selected: selected,
        search: options.length > 12 ? 'Search options' : null,
      ),
    );
    if (value != null && mounted) picked(value);
  }

  String _optionLabel(List<RefOption> options, String? value) =>
      options.where((option) => option.value == value).firstOrNull?.label ?? '';

  void _edit(OnboardingProfile next) => setState(() => _edited = next);

  void _toggleOccupation(OnboardingProfile profile, String value) {
    final occupations = profile.occupations.contains(value)
        ? profile.occupations
              .where((occupation) => occupation != value)
              .toList()
        : [...profile.occupations, value];
    _edit(profile.withOccupations(occupations));
  }

  Widget _yesNo(String label, bool? value, ValueChanged<bool> changed) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: IqSpace.s6),
            child: Text(label, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: IqSpace.s3),
          Wrap(
            spacing: IqSpace.s2,
            children: [
              for (final answer in [true, false])
                IqChip(
                  label: answer ? 'Yes' : 'No',
                  state: value == answer
                      ? IqChipState.selected
                      : IqChipState.standard,
                  onChanged: (_) => changed(answer),
                ),
            ],
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final answers = ref.watch(profileAnswersProvider);
    final profile = _edited ?? answers;
    final occupations = profile.occupations;
    final employed = occupations.contains('employed');
    final works = employed || occupations.contains('self_employed');
    final earns = occupations.contains('entrepreneur') || works;
    return _EditPage(
      title: 'Occupation',
      canSave: occupations.isNotEmpty && OnboardingFlow.workAnswered(profile),
      onSave: () async {
        await saveProfile(
          ref,
          answers: (a) => OnboardingFlow.current.tidy(
            a
                .withOccupations(profile.occupations)
                .copyWith(
                  businessSector: profile.businessSector,
                  workSector: profile.workSector,
                  pastWorkSector: profile.pastWorkSector,
                  companyLevel: profile.companyLevel,
                  roleInCompany: profile.roleInCompany,
                  monthlyIncomeBand: profile.monthlyIncomeBand,
                  hadJobBefore: profile.hadJobBefore,
                  lookingForWork: profile.lookingForWork,
                ),
          ),
        );
        return true;
      },
      body: ListView(
        children: [
          Text(
            'Select all that apply. Answer the work questions that appear.',
            style: IqText.body.copyWith(color: IqColors.fg2),
          ),
          const SizedBox(height: IqSpace.s2),
          Wrap(
            spacing: IqSpace.s2,
            runSpacing: IqSpace.s2,
            children: [
              for (final option in Reference.occupations)
                IqChip(
                  label: occupationLabels[option.value] ?? option.label,
                  state: occupations.contains(option.value)
                      ? IqChipState.selected
                      : IqChipState.standard,
                  onChanged: (_) => _toggleOccupation(profile, option.value),
                ),
            ],
          ),
          if (occupations.contains('entrepreneur')) ...[
            const SizedBox(height: IqSpace.s6),
            Text(
              'Business industry',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: IqSpace.s3),
            SectorChips(
              sector: profile.businessSector,
              otherSector: profile.otherSector,
              onSector: (value) =>
                  _edit(profile.copyWith(businessSector: value)),
              onOtherSector: (value) =>
                  _edit(profile.copyWith(otherSector: value)),
            ),
          ],
          if (works) ...[
            const SizedBox(height: IqSpace.s6),
            Text(
              'Industry of work',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: IqSpace.s3),
            SectorChips(
              sector: profile.workSector,
              otherSector: profile.otherSector,
              onSector: (value) => _edit(profile.copyWith(workSector: value)),
              onOtherSector: (value) =>
                  _edit(profile.copyWith(otherSector: value)),
            ),
          ],
          if (employed)
            IqField(
              kind: IqFieldKind.picker,
              pickerLabel: 'Level in company',
              pickerValue: _optionLabel(
                Reference.companyLevels,
                profile.companyLevel,
              ),
              pickerPlaceholder: 'Select…',
              onTap: () => _pick(
                'Level in company',
                Reference.companyLevels,
                profile.companyLevel,
                (value) => _edit(profile.copyWith(companyLevel: value)),
              ),
            ),
          if (employed)
            RolePickerField(
              value: profile.roleInCompany,
              onChanged: (value) =>
                  _edit(profile.copyWith(roleInCompany: value)),
            ),
          if (earns)
            IqField(
              kind: IqFieldKind.picker,
              pickerLabel: 'Monthly income band',
              pickerValue: _optionLabel(
                Reference.monthlyIncomeBands,
                profile.monthlyIncomeBand,
              ),
              pickerPlaceholder: 'Select…',
              onTap: () => _pick(
                'Monthly income band',
                Reference.monthlyIncomeBands,
                profile.monthlyIncomeBand,
                (value) => _edit(profile.copyWith(monthlyIncomeBand: value)),
              ),
            ),
          if (occupations.contains('unemployed')) ...[
            _yesNo(
              'Have you had a job before?',
              profile.hadJobBefore,
              (value) => _edit(profile.copyWith(hadJobBefore: value)),
            ),
            if (profile.hadJobBefore == true) ...[
              const SizedBox(height: IqSpace.s6),
              Text(
                'Past industry of work',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: IqSpace.s3),
              SectorChips(
                sector: profile.pastWorkSector,
                otherSector: profile.otherSector,
                onSector: (value) =>
                    _edit(profile.copyWith(pastWorkSector: value)),
                onOtherSector: (value) =>
                    _edit(profile.copyWith(otherSector: value)),
              ),
            ],
            _yesNo(
              'Are you looking for work?',
              profile.lookingForWork,
              (value) => _edit(profile.copyWith(lookingForWork: value)),
            ),
          ],
        ],
      ),
    );
  }
}

/// The states, universities and cities the Edit pages list before anything
/// is typed, in the frames' order (429:18881, 484:22641, 484:22728); typing
/// searches the full lists.
const popularStates = [
  'FCT - Abuja',
  'Enugu',
  'Kaduna',
  'Kano',
  'Lagos',
  'Oyo',
  'Rivers',
];

/// The frames' "Abuja (FCT)" for the shipped "FCT - Abuja".
String _stateLabel(String state) =>
    state == 'FCT - Abuja' ? 'Abuja (FCT)' : state;

const popularUniversities = [
  'University of Lagos',
  'Lagos State University',
  'Covenant University',
  'University of Ibadan',
  'Obafemi Awolowo University',
  'Ahmadu Bello University',
  'Caleb University',
];

const popularCities = {
  'Lagos': [
    'Ikeja',
    'Lekki',
    'Surulere',
    'Yaba',
    'Victoria Island',
    'Ikorodu',
    'Ajah',
  ],
};

class _OptionEdit extends ConsumerStatefulWidget {
  const _OptionEdit({required this.field});

  final DetailField field;

  @override
  ConsumerState<_OptionEdit> createState() => _OptionEditState();
}

class _OptionEditState extends ConsumerState<_OptionEdit> {
  final _search = TextEditingController();
  String? _choice;

  /// The person's pick, else the account's value.
  String? get _picked {
    final answers = ref.read(profileAnswersProvider);
    return _choice ??
        switch (widget.field) {
          DetailField.state => answers.state,
          DetailField.stateOfOrigin =>
            ref.read(accountDetailsProvider).value?.stateOfOrigin ??
                answers.stateOfOrigin,
          DetailField.university => answers.university,
          DetailField.city => answers.city.isEmpty ? null : answers.city,
          _ => answers.education,
        };
  }

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// (value, label) rows for what is typed.
  List<RefOption> _options(OnboardingProfile answers) {
    final query = _search.text.trim();
    List<RefOption> named(Iterable<String> names) => [
      for (final name in names)
        RefOption(
          name,
          widget.field == DetailField.state ||
                  widget.field == DetailField.stateOfOrigin
              ? _stateLabel(name)
              : name,
        ),
    ];
    List<String> withPicked(List<String> names) {
      final picked = _picked;
      return picked == null || names.contains(picked)
          ? names
          : [picked, ...names];
    }

    return switch (widget.field) {
      DetailField.education => educationOptions,
      DetailField.state || DetailField.stateOfOrigin => named(
        query.isEmpty
            ? withPicked(popularStates)
            : Reference.states.where(
                (s) =>
                    _stateLabel(s).toLowerCase().contains(query.toLowerCase()),
              ),
      ),
      DetailField.university => named(
        query.isEmpty
            ? withPicked(popularUniversities)
            : searchUniversities(query, state: answers.state),
      ),
      _ => named(
        query.isEmpty
            ? withPicked(
                popularCities[answers.state] ??
                    searchCities(answers.state ?? '', '').take(7).toList(),
              )
            : searchCities(answers.state ?? '', query),
      ),
    };
  }

  OnboardingProfile _apply(OnboardingProfile now, String picked) =>
      switch (widget.field) {
        DetailField.state => _answers(
          now,
          state: picked,
          city: now.state == picked ? now.city : '',
        ),
        DetailField.stateOfOrigin => _answers(now, stateOfOrigin: picked),
        DetailField.university => _answers(now, university: picked),
        DetailField.city => _answers(now, city: picked),
        _ => now.withEducation(picked),
      };

  @override
  Widget build(BuildContext context) {
    final answers = ref.watch(profileAnswersProvider);
    final options = _options(answers);
    final searchLabel = switch (widget.field) {
      DetailField.state || DetailField.stateOfOrigin => 'Search states',
      DetailField.university => 'Search universities',
      DetailField.city => 'Search cities',
      _ => null,
    };
    return _EditPage(
      title: widget.field.label,
      canSave: _picked != null,
      onSave: () async {
        final picked = _picked;
        if (picked != null) {
          await saveProfile(
            ref,
            answers: (a) => _apply(a, picked),
            details: widget.field == DetailField.stateOfOrigin
                ? (d) => d.copyWith(stateOfOrigin: picked)
                : null,
          );
        }
        return true;
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (searchLabel != null) ...[
            IqField(
              label: searchLabel,
              value: '',
              controller: _search,
              textInputAction: TextInputAction.search,
            ),
            const SizedBox(height: IqSpace.s2),
          ],
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: options.length,
              itemBuilder: (context, i) {
                final option = options[i];
                return IqOptionRow(
                  label: option.label,
                  showNote: false,
                  state: option.value == _picked
                      ? IqOptionRowState.selected
                      : IqOptionRowState.standard,
                  onTap: () => setState(() => _choice = option.value),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

OnboardingProfile _answers(
  OnboardingProfile now, {
  String? occupation,
  String? state,
  String? stateOfOrigin,
  String? city,
  String? education,
  String? university,
  List<String>? interests,
}) => now.copyWith(
  occupation: occupation,
  state: state,
  stateOfOrigin: stateOfOrigin,
  city: city,
  education: education,
  university: university,
  interests: interests,
);

/// B7 · Edit · Gender (1599:33111): the three choices as option rows, the
/// one held ticked, and why it is asked under them.
class _GenderEdit extends ConsumerStatefulWidget {
  const _GenderEdit();

  @override
  ConsumerState<_GenderEdit> createState() => _GenderEditState();
}

class _GenderEditState extends ConsumerState<_GenderEdit> {
  String? _choice;

  @override
  Widget build(BuildContext context) {
    final held = profileGender(
      ref.watch(accountDetailsProvider).value,
      ref.watch(profileAnswersProvider),
    );
    final picked = _choice ?? held;
    return _EditPage(
      title: DetailField.gender.label,
      canSave: picked != null,
      onSave: () async {
        final choice = picked;
        if (choice != null) {
          await saveProfile(
            ref,
            details: (d) => d.copyWith(gender: choice),
            answers: (a) => a.copyWith(gender: choice),
          );
        }
        return true;
      },
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          for (final option in Reference.genders)
            IqOptionRow(
              label: option.label,
              showNote: false,
              state: option.value == picked
                  ? IqOptionRowState.selected
                  : IqOptionRowState.standard,
              onTap: () => setState(() => _choice = option.value),
            ),
          const SizedBox(height: IqSpace.s2),
          Text(genderHelp, style: IqText.small.copyWith(color: IqColors.fg3)),
        ],
      ),
    );
  }
}
