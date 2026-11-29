import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend.dart';
import '../core/deadline.dart';
import 'live/live_account.dart';
import 'live/live_onboarding_service.dart';
import 'live/live_repository.dart';
import 'reference_data.dart';

/// Contributors must be 18 or older (answer 10).
const minimumAge = 18;

/// Whether someone born on [born] is [minimumAge] or older on [today].
bool isAdult(DateTime? born, [DateTime? today]) {
  if (born == null) return false;
  final now = today ?? DateTime.now();
  final birthday = DateTime(born.year + minimumAge, born.month, born.day);
  return !birthday.isAfter(DateTime(now.year, now.month, now.day));
}

/// What first run collects. Option fields hold the API values from
/// [Reference]; state and university are stored by name, as the web profile
/// does.
class OnboardingProfile {
  const OnboardingProfile({
    List<String>? occupations,
    this.country = 'NG',
    this.stateOfOrigin,
    this.state,
    this.city = '',
    this.education,
    this.university,
    this.interests = const [],
    this.otherInterest = '',
    this.dateOfBirth,
    this.phone = '',
    this.sector,
    this.otherSector = '',
    this.businessSector,
    this.workSector,
    this.pastWorkSector,
    this.companyLevel,
    this.roleInCompany,
    this.monthlyIncomeBand,
    this.hadJobBefore,
    this.lookingForWork,
    this.heardAbout,
    this.termsAccepted = false,
    this.gender,
  }) : occupations = occupations ?? const <String>[];

  final List<String> occupations;

  String? get occupation => occupations.firstOrNull;

  final String country;
  final String? stateOfOrigin;
  final String? state;
  final String city;
  final String? education;
  final String? university;
  final List<String> interests;
  final String otherInterest;
  final DateTime? dateOfBirth;
  final String phone;
  final String? sector;
  final String otherSector;
  final String? businessSector;
  final String? workSector;
  final String? pastWorkSector;
  final String? companyLevel;
  final String? roleInCompany;
  final String? monthlyIncomeBand;
  final bool? hadJobBefore;
  final bool? lookingForWork;
  final String? heardAbout;
  final bool termsAccepted;
  final String? gender;

  bool get isEmpty =>
      occupations.isEmpty &&
      stateOfOrigin == null &&
      state == null &&
      city.trim().isEmpty &&
      education == null &&
      university == null &&
      interests.isEmpty &&
      otherInterest.trim().isEmpty &&
      dateOfBirth == null &&
      phone.trim().isEmpty &&
      sector == null &&
      otherSector.trim().isEmpty &&
      businessSector == null &&
      workSector == null &&
      pastWorkSector == null &&
      companyLevel == null &&
      roleInCompany == null &&
      monthlyIncomeBand == null &&
      hadJobBefore == null &&
      lookingForWork == null &&
      heardAbout == null &&
      !termsAccepted &&
      gender == null;

  OnboardingProfile withoutDateOfBirth() => OnboardingProfile(
    occupations: occupations,
    country: country,
    stateOfOrigin: stateOfOrigin,
    state: state,
    city: city,
    education: education,
    university: university,
    interests: interests,
    otherInterest: otherInterest,
    phone: phone,
    sector: sector,
    otherSector: otherSector,
    businessSector: businessSector,
    workSector: workSector,
    pastWorkSector: pastWorkSector,
    companyLevel: companyLevel,
    roleInCompany: roleInCompany,
    monthlyIncomeBand: monthlyIncomeBand,
    hadJobBefore: hadJobBefore,
    lookingForWork: lookingForWork,
    heardAbout: heardAbout,
    termsAccepted: termsAccepted,
    gender: gender,
  );

  OnboardingProfile copyWith({
    String? occupation,
    List<String>? occupations,
    String? country,
    String? stateOfOrigin,
    String? state,
    String? city,
    String? education,
    String? university,
    List<String>? interests,
    String? otherInterest,
    DateTime? dateOfBirth,
    String? phone,
    String? sector,
    String? otherSector,
    String? businessSector,
    String? workSector,
    String? pastWorkSector,
    String? companyLevel,
    String? roleInCompany,
    String? monthlyIncomeBand,
    bool? hadJobBefore,
    bool? lookingForWork,
    String? heardAbout,
    bool? termsAccepted,
    String? gender,
  }) => OnboardingProfile(
    occupations:
        occupations ??
        (occupation == null ? this.occupations : <String>[occupation]),
    country: country ?? this.country,
    stateOfOrigin: stateOfOrigin ?? this.stateOfOrigin,
    state: state ?? this.state,
    city: city ?? this.city,
    education: education ?? this.education,
    university: university ?? this.university,
    interests: interests ?? this.interests,
    otherInterest: otherInterest ?? this.otherInterest,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    phone: phone ?? this.phone,
    sector: sector ?? this.sector,
    otherSector: otherSector ?? this.otherSector,
    businessSector: businessSector ?? this.businessSector,
    workSector: workSector ?? this.workSector,
    pastWorkSector: pastWorkSector ?? this.pastWorkSector,
    companyLevel: companyLevel ?? this.companyLevel,
    roleInCompany: roleInCompany ?? this.roleInCompany,
    monthlyIncomeBand: monthlyIncomeBand ?? this.monthlyIncomeBand,
    hadJobBefore: hadJobBefore ?? this.hadJobBefore,
    lookingForWork: lookingForWork ?? this.lookingForWork,
    heardAbout: heardAbout ?? this.heardAbout,
    termsAccepted: termsAccepted ?? this.termsAccepted,
    gender: gender ?? this.gender,
  );

  OnboardingProfile keeping({
    required bool keepStudy,
    required bool keepWork,
  }) => OnboardingProfile(
    occupations: occupations,
    country: country,
    stateOfOrigin: stateOfOrigin,
    state: state,
    city: city,
    education: keepStudy ? education : null,
    university: keepStudy ? university : null,
    interests: interests,
    otherInterest: otherInterest,
    dateOfBirth: dateOfBirth,
    phone: phone,
    sector: keepWork ? sector : null,
    otherSector: keepWork ? otherSector : '',
    businessSector: keepWork ? businessSector : null,
    workSector: keepWork ? workSector : null,
    pastWorkSector: keepWork ? pastWorkSector : null,
    companyLevel: keepWork ? companyLevel : null,
    roleInCompany: keepWork ? roleInCompany : null,
    monthlyIncomeBand: keepWork ? monthlyIncomeBand : null,
    hadJobBefore: keepWork ? hadJobBefore : null,
    lookingForWork: keepWork ? lookingForWork : null,
    heardAbout: heardAbout,
    termsAccepted: termsAccepted,
    gender: gender,
  );

  OnboardingProfile withEducation(String education) =>
      _named(occupations, education);

  OnboardingProfile withOccupation(String occupation) =>
      _named(<String>[occupation], education);

  OnboardingProfile withOccupations(List<String> occupations) =>
      _named(occupations, education);

  OnboardingProfile _named(List<String> occupations, String? education) =>
      OnboardingProfile(
        occupations: occupations,
        country: country,
        stateOfOrigin: stateOfOrigin,
        state: state,
        city: city,
        education: education,
        university: Reference.namesUniversity(occupation, education)
            ? university
            : null,
        interests: interests,
        otherInterest: otherInterest,
        dateOfBirth: dateOfBirth,
        phone: phone,
        sector: sector,
        otherSector: otherSector,
        businessSector: businessSector,
        workSector: workSector,
        pastWorkSector: pastWorkSector,
        companyLevel: companyLevel,
        roleInCompany: roleInCompany,
        monthlyIncomeBand: monthlyIncomeBand,
        hadJobBefore: hadJobBefore,
        lookingForWork: lookingForWork,
        heardAbout: heardAbout,
        termsAccepted: termsAccepted,
        gender: gender,
      );
}

/// Sends the first-run answers to the contributor's profile.
abstract class OnboardingService {
  /// How long finishing first run waits for Start here's briefs before it
  /// goes on without them.
  static const briefsWait = Duration(seconds: 2);

  /// [skipped] when first run ended on Skip for now.
  Future<void> saveProfile(OnboardingProfile profile, {bool skipped = false});
}

class DemoOnboardingService implements OnboardingService {
  const DemoOnboardingService({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;

  @override
  Future<void> saveProfile(OnboardingProfile profile, {bool skipped = false}) =>
      Future<void>.delayed(delay);
}

/// First run in a live launch that pauses the profile: the answers stay on
/// the phone, in the draft, and nothing pretends they reached the account.
class PausedOnboardingService implements OnboardingService {
  const PausedOnboardingService();

  @override
  Future<void> saveProfile(OnboardingProfile profile, {bool skipped = false}) =>
      Future.error(const FeaturePaused(LiveFeature.profile));
}

/// The demo in a preview launch; in a live one the API's outbox, or a
/// refusal while the profile is paused.
final onboardingServiceProvider = Provider<OnboardingService>((ref) {
  if (ref.watch(liveModeProvider).isPreview) {
    return const DemoOnboardingService();
  }
  final link = ref.watch(liveLinkProvider(LiveFeature.profile));
  if (link == null) return const PausedOnboardingService();
  return LiveOnboardingService(
    link,
    clock: ref.watch(clockProvider),
    askGender: ref.watch(liveModeProvider).isLive(LiveFeature.genderRequired),
  );
});

/// Whether first run asks for a gender and Your details shows it: in the
/// preview, and on an API whose health says `genderRequired` (contract
/// 14.2). Without it the app behaves as before.
final genderAskedProvider = Provider<bool>((ref) {
  final mode = ref.watch(liveModeProvider);
  return mode.isPreview || mode.isLive(LiveFeature.genderRequired);
});
