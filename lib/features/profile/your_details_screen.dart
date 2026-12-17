import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/navigation.dart';
import '../../core/phone.dart';
import '../../core/responsive.dart';
import '../../data/live/live_account.dart';
import '../../data/onboarding_service.dart';
import '../../data/phone_service.dart';
import '../../data/profile_service.dart';
import '../../data/reference_data.dart';
import '../../theme/theme.dart';
import '../../ui/icon.dart';
import '../../ui/list_row.dart';
import '../kyc/kyc_controller.dart';
import '../more/more_widgets.dart';
import '../onboarding/onboarding_draft.dart';
import '../settings/tablet_your_details.dart';
import 'profile_routes.dart';
import '../onboarding/onboarding_flow.dart';
import 'profile_state.dart';

/// One row of Your details and the Edit page it opens. The name is the
/// sign-up one, editable until KYC succeeds, so it is listed with the rest.
enum DetailField {
  displayName('name', 'Name', IqIcons.profile),
  phone('phone', 'Phone number', IqIcons.phone),
  dateOfBirth('date-of-birth', 'Date of birth', IqIcons.cake),
  gender('gender', 'Gender', IqIcons.profile),
  state('state', 'State of residence', IqIcons.pin),
  stateOfOrigin('state-of-origin', 'State of origin', IqIcons.pin),
  university('university', 'University', IqIcons.graduation),
  interests('interests', 'Interests', IqIcons.heart),
  occupation('occupation', 'Occupation', IqIcons.briefcase),
  city('city', 'City', IqIcons.building),
  education('education', 'Education', IqIcons.book);

  const DetailField(this.slug, this.label, this.icon);

  final String slug;
  final String label;
  final IqIcons icon;

  static DetailField? of(String slug) =>
      values.where((f) => f.slug == slug).firstOrNull;
}

/// The Figma wording of the occupation values (484:22898): "Looking for
/// work" where the shipped list says Unemployed.
const occupationLabels = {
  'student': 'Student',
  'entrepreneur': 'Entrepreneur',
  'employed': 'Employed',
  'self_employed': 'Self-employed',
  'unemployed': 'Looking for work',
  'other': 'Other',
};

/// The full education list used by onboarding and the web profile.
const educationOptions = Reference.education;

String? educationLabel(String? value) => optionLabel(educationOptions, value);

/// What each row reads, from the account and the first-run answers. [name]
/// is the account's own, which the details endpoint does not carry.
String detailValue(
  DetailField field,
  AccountDetails? details,
  OnboardingProfile answers, {
  String? name,
}) => switch (field) {
  DetailField.displayName => name ?? '',
  DetailField.phone => formatNgPhone(details?.phone),
  DetailField.dateOfBirth =>
    details?.dateOfBirth == null ? '' : birthDate(details!.dateOfBirth!),
  DetailField.gender =>
    optionLabel(Reference.genders, profileGender(details, answers)) ??
        optionLabel(Reference.genders, 'prefer_not_to_say')!,
  DetailField.state => answers.state ?? '',
  DetailField.stateOfOrigin =>
    details?.stateOfOrigin ?? answers.stateOfOrigin ?? '',
  DetailField.university => answers.university ?? '',
  DetailField.interests => interestsLine(answers.interests),
  DetailField.occupation => occupationLine(answers),
  DetailField.city => [
    ?answers.state,
    if (answers.city.isNotEmpty) answers.city,
  ].join(' · '),
  DetailField.education => educationLabel(answers.education) ?? '',
};

/// The gender the account holds, else the one given at first run. No
/// answer at all counts as Prefer not to say (owner, 20 Oct).
String? profileGender(AccountDetails? details, OnboardingProfile answers) =>
    details?.gender ?? answers.gender;

/// "Employed · Banking & finance": the occupation, then the sector when the
/// occupation path asks for one and it has been given.
String occupationLine(OnboardingProfile answers) {
  final occupations = [
    for (final value in answers.occupations)
      if (occupationLabels[value] case final label?) label,
  ];
  if (occupations.isEmpty) return '';
  final sector =
      answers.businessSector ?? answers.workSector ?? answers.pastWorkSector;
  final industry = optionLabel(Reference.sectors, sector) ?? '';
  return [...occupations, if (industry.isNotEmpty) industry].join(' · ');
}

/// Education is always editable, and University is shown for every student.
bool detailShown(DetailField field, OnboardingProfile answers) =>
    switch (field) {
      DetailField.education => true,
      DetailField.university => Reference.namesUniversity(
        answers.occupation,
        answers.education,
      ),
      DetailField.gender => OnboardingFlow.askGender,
      DetailField.stateOfOrigin => false,
      _ => true,
    };

/// B7 · Your details (40:141, Gender row 1599:33173): the sign-in email over
/// the detail rows, each with its own filled icon (designer answer, 5 Oct)
/// and the value under the label. A row opens its Edit page; edits come back
/// here on Save. While the API sends SMS codes a number its code confirmed
/// reads "· Verified" (no frame draws it).
/// Not drawing the chevron is how a row says it cannot be changed: the email
/// never can, and the name cannot once KYC has made it the verified one.
class YourDetailsScreen extends ConsumerWidget {
  const YourDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (Layout.isTablet(context)) return const TabletYourDetails();
    final details = ref.watch(accountDetailsProvider).value;
    final answers = ref.watch(profileAnswersProvider);
    final name = ref.watch(accountNameProvider) ?? '';
    final email = ref.watch(meProvider).value?.email ?? '';
    final nameLocked =
        ref.watch(kycControllerProvider).status?.verified ?? false;
    final phoneVerified =
        ref.watch(phoneServiceProvider) != null &&
        (details?.phoneVerified ?? false);
    Widget row(DetailField field) {
      final locked = field == DetailField.displayName && nameLocked;
      final value = detailValue(field, details, answers, name: name);
      return IqListRow(
        label: field.label,
        description: field == DetailField.phone && phoneVerified
            ? '$value · Verified'
            : value,
        icon: field.icon,
        showChevron: !locked,
        onTap: locked ? null : () => context.open(editDetailPath(field)),
      );
    }

    return SubPage(
      title: 'Your details',
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: IqSpace.s4),
        children: [
          // First because it is the one thing here that never changes: it is
          // how the account signs in, so it gets no chevron and no Edit page.
          if (email.isNotEmpty)
            IqListRow(
              label: 'Email',
              description: email,
              icon: IqIcons.mail,
              showChevron: false,
            ),
          for (final field in DetailField.values)
            if (detailShown(field, answers)) row(field),
          const SizedBox(height: IqSpace.s2),
          Text(
            'Tap a row to change it.',
            style: IqText.small.copyWith(color: IqColors.fg3),
          ),
        ],
      ),
    );
  }
}
