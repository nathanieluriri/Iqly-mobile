import '../onboarding_service.dart';
import 'live_account.dart';

/// The `POST /me/onboarding` body for [answers] (contract 3.1). What the API
/// would refuse goes as unanswered, so the other answers still land: a date
/// of birth under 18 on [today] (the About you step it leaves unanswered)
/// and a phone number of the wrong length. Typed words are cut to the
/// API's limits.
Map<String, Object?> onboardingBody(
  OnboardingProfile answers, {
  required DateTime today,
  bool skipped = false,
  bool askGender = false,
}) {
  final born = answers.dateOfBirth;
  final phone = answers.phone.trim();
  return {
    'skipped': skipped,
    'ageBand': adultAgeBand(born, today),
    'occupations': answers.occupations,
    'country': answers.country,
    'stateOfOrigin': apiText(_cut(answers.stateOfOrigin ?? '', 80)),
    'sector': answers.sector,
    'sectorOther': _cut(answers.otherSector, 80),
    'stateOfResidence': apiText(_cut(answers.state ?? '', 80)),
    'city': _cut(answers.city, 80),
    'education': answers.education,
    'university': apiText(_cut(answers.university ?? '', 160)),
    'businessSector': answers.businessSector,
    'workSector': answers.workSector,
    'pastWorkSector': answers.pastWorkSector,
    'companyLevel': answers.companyLevel,
    'roleInCompany': apiText(_cut(answers.roleInCompany ?? '', 160)),
    'monthlyIncomeBand': answers.monthlyIncomeBand,
    'hadJobBefore': answers.hadJobBefore,
    'lookingForWork': answers.lookingForWork,
    'heardAbout': answers.heardAbout,
    if (!skipped && answers.termsAccepted) 'termsAccepted': true,
    'interests': answers.interests,
    'interestOther': _cut(answers.otherInterest, 80),
    'dateOfBirth': born != null && isAdult(born, today) ? apiDay(born) : null,
    'phone': phone.length >= 7 && phone.length <= 40 ? phone : null,
    if (askGender) 'gender': answers.gender,
  };
}

String? adultAgeBand(DateTime? born, DateTime today) {
  if (born == null) return null;
  var age = today.year - born.year;
  final beforeBirthday =
      today.month < born.month ||
      (today.month == born.month && today.day < born.day);
  if (beforeBirthday) age--;
  if (age < 18) return null;
  if (age <= 24) return '18-24';
  if (age <= 34) return '25-34';
  if (age <= 44) return '35-44';
  return '45+';
}

String _cut(String text, int limit) {
  final trimmed = text.trim();
  return trimmed.length > limit ? trimmed.substring(0, limit) : trimmed;
}

/// [OnboardingService] on the API: the answers queue in the outbox as one
/// `POST /me/onboarding`, and newer answers replace any still waiting.
class LiveOnboardingService implements OnboardingService {
  LiveOnboardingService(
    this.link, {
    DateTime Function()? clock,
    this.askGender = false,
  }) : _clock = clock ?? DateTime.now;

  final AccountLink link;

  /// Health's `genderRequired`: first run sends the gender it asked.
  final bool askGender;
  final DateTime Function() _clock;

  @override
  Future<void> saveProfile(OnboardingProfile profile, {bool skipped = false}) =>
      link.queue(
        AccountWrite.onboarding,
        onboardingBody(
          profile,
          today: _clock(),
          skipped: skipped,
          askGender: askGender,
        ),
      );
}
