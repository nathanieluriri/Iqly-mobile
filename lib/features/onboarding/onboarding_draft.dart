import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backend.dart';
import '../../core/session.dart';
import '../../data/auth.dart';
import '../../data/live/live_account.dart';
import '../../data/live/live_profile_service.dart';
import '../../data/models.dart';
import '../../data/onboarding_service.dart';
import '../../data/reference_data.dart';
import '../../data/repository.dart';
import '../../router.dart';
import '../../ui/step_mark.dart';
import 'onboarding_flow.dart';

/// [city] as it is spelled in [state]'s list, or null when the list does not
/// have it (a custom city). Spacing, hyphens, apostrophes and the listed
/// alternate spellings (Shaki for Saki) do not count as a difference.
String? listedCity(String? state, String city) {
  final name = placeKey(city);
  if (state == null || name.isEmpty) return null;
  return Reference.cities[state]
      ?.where((c) => placeSpellings(c).any((s) => s == name))
      .firstOrNull;
}

/// [name] reduced to lower-case letters and digits, so "Ado Ekiti" and
/// "Ado-Ekiti" compare equal.
String placeKey(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// The keys of [city] and of its alternate spellings.
Iterable<String> placeSpellings(String city) =>
    [city, ...?Reference.cityAlternates[city]].map(placeKey);

/// The unanswered PDF questions in stable order, without account name and email.
List<({String key, String label})> missingProfileQuestions(
  OnboardingProfile profile,
) {
  final missing = <({String key, String label})>[];
  void ask(String key, String label, bool answered) {
    if (!answered) missing.add((key: key, label: label));
  }

  ask('phone', 'Phone number', profile.phone.trim().length >= 7);
  ask('dateOfBirth', 'Date of birth', isAdult(profile.dateOfBirth));
  ask('country', 'Country', profile.country.trim().isNotEmpty);
  ask('stateOfOrigin', 'State of origin', profile.stateOfOrigin != null);
  ask('stateOfResidence', 'State of residence', profile.state != null);
  ask('city', 'City', profile.city.trim().isNotEmpty);
  ask('education', 'Education level', profile.education != null);
  ask('occupations', 'Occupation', profile.occupations.isNotEmpty);
  if (profile.occupations.contains('student')) {
    ask(
      'university',
      'Tertiary institution',
      profile.university?.trim().isNotEmpty ?? false,
    );
  }
  if (profile.occupations.contains('entrepreneur')) {
    ask('businessSector', 'Business industry', profile.businessSector != null);
  }
  if (profile.occupations.contains('employed') ||
      profile.occupations.contains('self_employed')) {
    ask('workSector', 'Industry of work', profile.workSector != null);
  }
  if (profile.occupations.contains('employed')) {
    ask('companyLevel', 'Level in company', profile.companyLevel != null);
    ask(
      'roleInCompany',
      'Role in company',
      profile.roleInCompany?.trim().isNotEmpty ?? false,
    );
  }
  if (profile.occupations.contains('entrepreneur') ||
      profile.occupations.contains('employed') ||
      profile.occupations.contains('self_employed')) {
    ask(
      'monthlyIncomeBand',
      'Monthly income band',
      profile.monthlyIncomeBand != null,
    );
  }
  if (profile.occupations.contains('unemployed')) {
    ask(
      'hadJobBefore',
      'Have you had a job before?',
      profile.hadJobBefore != null,
    );
    if (profile.hadJobBefore == true) {
      ask(
        'pastWorkSector',
        'Past industry of work',
        profile.pastWorkSector != null,
      );
    }
    ask(
      'lookingForWork',
      'Are you looking for work?',
      profile.lookingForWork != null,
    );
  }
  ask(
    'interests',
    'Select areas you are proficient in',
    OnboardingDraft.interestsComplete(profile),
  );
  ask('heardAbout', 'How did you hear about iQLY?', profile.heardAbout != null);
  ask('declaration', 'Declaration and terms', profile.termsAccepted);
  return missing;
}

/// The screens of first run; OnboardingFlow says their order. [label] is
/// what Resume shows after "Next:", [mark] the step mark's part.
enum OnboardingStep {
  gender('Your gender', Routes.onboardingGender, IqStepMarkStep.oneOfThree),
  aboutYou('About you', Routes.onboardingAboutYou, IqStepMarkStep.oneOfThree),
  whereYouStudied(
    'Where you study',
    Routes.onboardingWhereYouStudied,
    IqStepMarkStep.twoOfThree,
  ),
  yourWork('Your work', Routes.onboardingYourWork, IqStepMarkStep.twoOfThree),
  whereYouLive(
    'Where you live',
    Routes.onboardingWhereYouLive,
    IqStepMarkStep.twoOfThree,
  ),
  whatYouLike(
    'Skills & interests',
    Routes.onboardingWhatYouLike,
    IqStepMarkStep.threeOfThree,
  ),
  declaration(
    'Declaration',
    Routes.onboardingDeclaration,
    IqStepMarkStep.threeOfThree,
  );

  const OnboardingStep(this.label, this.route, this.mark);

  final String label;
  final String route;
  final IqStepMarkStep mark;
}

class OnboardingDraft {
  const OnboardingDraft({
    this.profile = const OnboardingProfile(),
    this.lastStep,
    this.deferred = false,
    this.underAge = false,
  });

  final OnboardingProfile profile;

  /// The step the contributor last opened; null until they press Start.
  final OnboardingStep? lastStep;

  /// Set by "Skip for now": the app opens on Discover with the setup nudge
  /// instead of Resume.
  final bool deferred;

  /// The account refused the date of birth as under 18; About you says so
  /// until another date is picked.
  final bool underAge;

  bool get started => lastStep != null;

  /// The step mark's parts with something left to answer.
  int get stepsLeft => OnboardingFlow.current.partsLeft(profile);

  OnboardingStep? get firstIncomplete =>
      OnboardingFlow.current.firstUnanswered(profile);

  static const minInterests = 1;

  /// The interest whose words the contributor types.
  static const otherInterest = 'other';

  /// At least one interest, and the words for Other when Other is picked.
  static bool interestsComplete(OnboardingProfile profile) {
    final picked = profile.interests.length;
    if (picked < minInterests) return false;
    return !profile.interests.contains(otherInterest) ||
        profile.otherInterest.trim().isNotEmpty;
  }

  OnboardingDraft copyWith({
    OnboardingProfile? profile,
    OnboardingStep? lastStep,
    bool? deferred,
    bool? underAge,
  }) => OnboardingDraft(
    profile: profile ?? this.profile,
    lastStep: lastStep ?? this.lastStep,
    deferred: deferred ?? this.deferred,
    underAge: underAge ?? this.underAge,
  );

  Map<String, Object?> toJson() => {
    'occupations': profile.occupations,
    'country': profile.country,
    'stateOfOrigin': profile.stateOfOrigin,
    'state': profile.state,
    'city': profile.city,
    'education': profile.education,
    'university': profile.university,
    'interests': profile.interests,
    'otherInterest': profile.otherInterest,
    'dateOfBirth': profile.dateOfBirth?.toIso8601String(),
    'phone': profile.phone,
    'sector': profile.sector,
    'otherSector': profile.otherSector,
    'businessSector': profile.businessSector,
    'workSector': profile.workSector,
    'pastWorkSector': profile.pastWorkSector,
    'companyLevel': profile.companyLevel,
    'roleInCompany': profile.roleInCompany,
    'monthlyIncomeBand': profile.monthlyIncomeBand,
    'hadJobBefore': profile.hadJobBefore,
    'lookingForWork': profile.lookingForWork,
    'heardAbout': profile.heardAbout,
    'termsAccepted': profile.termsAccepted,
    'gender': profile.gender,
    'lastStep': lastStep?.name,
    'deferred': deferred,
    'underAge': underAge,
  };

  static OnboardingDraft fromJson(Map<String, Object?> json) => OnboardingDraft(
    profile: OnboardingProfile(
      occupations: json['occupations'] is List
          ? [...(json['occupations'] as List<Object?>)].cast<String>()
          : [if (json['occupation'] case final String occupation) occupation],
      country: json['country'] as String? ?? 'NG',
      stateOfOrigin: json['stateOfOrigin'] as String?,
      state: json['state'] as String?,
      city: json['city'] as String? ?? '',
      education: json['education'] as String?,
      university: json['university'] as String?,
      interests: [
        ...(json['interests'] as List<Object?>? ?? const []),
      ].cast<String>(),
      otherInterest: json['otherInterest'] as String? ?? '',
      dateOfBirth: DateTime.tryParse(json['dateOfBirth'] as String? ?? ''),
      phone: json['phone'] as String? ?? '',
      sector: json['sector'] as String?,
      otherSector: json['otherSector'] as String? ?? '',
      businessSector: json['businessSector'] as String?,
      workSector: json['workSector'] as String?,
      pastWorkSector: json['pastWorkSector'] as String?,
      companyLevel: json['companyLevel'] as String?,
      roleInCompany: json['roleInCompany'] as String?,
      monthlyIncomeBand: json['monthlyIncomeBand'] as String?,
      hadJobBefore: json['hadJobBefore'] as bool?,
      lookingForWork: json['lookingForWork'] as bool?,
      heardAbout: json['heardAbout'] as String?,
      termsAccepted: json['termsAccepted'] as bool? ?? false,
      gender: json['gender'] as String?,
    ),
    lastStep: OnboardingStep.values
        .where((s) => s.name == json['lastStep'])
        .firstOrNull,
    deferred: json['deferred'] as bool? ?? false,
    underAge: json['underAge'] as bool? ?? false,
  );
}

/// The freshest effective answers: local draft, then non-empty server values,
/// then queued writes (which are newer than the server snapshot). Missing
/// server fields never erase an answer the user is still editing locally.
OnboardingProfile mergeOnboardingProfile(
  OnboardingProfile local,
  ContributorProfile? server,
  List<Map<String, dynamic>> pendingWrites,
) {
  var occupations = local.occupations;
  var country = local.country;
  var stateOfOrigin = local.stateOfOrigin;
  var state = local.state;
  var city = local.city;
  var education = local.education;
  var university = local.university;
  var interests = local.interests;
  var otherInterest = local.otherInterest;
  var dateOfBirth = local.dateOfBirth;
  var phone = local.phone;
  var sector = local.sector;
  var otherSector = local.otherSector;
  var businessSector = local.businessSector;
  var workSector = local.workSector;
  var pastWorkSector = local.pastWorkSector;
  var companyLevel = local.companyLevel;
  var roleInCompany = local.roleInCompany;
  var monthlyIncomeBand = local.monthlyIncomeBand;
  var hadJobBefore = local.hadJobBefore;
  var lookingForWork = local.lookingForWork;
  var heardAbout = local.heardAbout;
  var termsAccepted = local.termsAccepted;
  var gender = local.gender;

  if (server != null) {
    if (server.occupations.isNotEmpty) occupations = server.occupations;
    country = server.country ?? country;
    stateOfOrigin = server.stateOfOrigin ?? stateOfOrigin;
    if (server.stateOfResidence != null) state = server.stateOfResidence;
    if (server.city != null && server.city!.trim().isNotEmpty) {
      city = server.city!;
    }
    if (server.education != null) education = server.education;
    if (server.university != null) university = server.university;
    if (server.interests.isNotEmpty) interests = server.interests;
    if (server.interestOther != null) otherInterest = server.interestOther!;
    if (server.dateOfBirth != null) dateOfBirth = server.dateOfBirth;
    if (server.phone != null) phone = server.phone!;
    sector = server.sector ?? sector;
    otherSector = server.sectorOther ?? otherSector;
    businessSector = server.businessSector ?? businessSector;
    workSector = server.workSector ?? workSector;
    pastWorkSector = server.pastWorkSector ?? pastWorkSector;
    companyLevel = server.companyLevel ?? companyLevel;
    roleInCompany = server.roleInCompany ?? roleInCompany;
    monthlyIncomeBand = server.monthlyIncomeBand ?? monthlyIncomeBand;
    hadJobBefore = server.hadJobBefore ?? hadJobBefore;
    lookingForWork = server.lookingForWork ?? lookingForWork;
    heardAbout = server.heardAbout ?? heardAbout;
    termsAccepted = server.termsAcceptedAt != null;
    gender = server.gender ?? gender;
  }

  for (final write in pendingWrites) {
    if (write.containsKey('occupations')) {
      final values = write['occupations'];
      occupations = values is List
          ? values.whereType<String>().toList(growable: false)
          : const [];
    }
    if (write.containsKey('country'))
      country = apiText(write['country']) ?? 'NG';
    if (write.containsKey('stateOfOrigin')) {
      stateOfOrigin = apiText(write['stateOfOrigin']);
    }
    if (write.containsKey('stateOfResidence')) {
      state = apiText(write['stateOfResidence']);
    }
    if (write.containsKey('city')) city = apiText(write['city']) ?? '';
    if (write.containsKey('education')) {
      education = apiText(write['education']);
    }
    if (write.containsKey('university')) {
      university = apiText(write['university']);
    }
    if (write.containsKey('interests')) {
      final values = write['interests'];
      interests = values is List
          ? values.whereType<String>().toList(growable: false)
          : const [];
    }
    if (write.containsKey('interestOther')) {
      otherInterest = apiText(write['interestOther']) ?? '';
    }
    if (write.containsKey('dateOfBirth')) {
      dateOfBirth = apiDate(write['dateOfBirth']);
    }
    if (write.containsKey('phone')) phone = apiText(write['phone']) ?? '';
    if (write.containsKey('sector')) sector = apiText(write['sector']);
    if (write.containsKey('sectorOther')) {
      otherSector = apiText(write['sectorOther']) ?? '';
    }
    if (write.containsKey('businessSector')) {
      businessSector = apiText(write['businessSector']);
    }
    if (write.containsKey('workSector'))
      workSector = apiText(write['workSector']);
    if (write.containsKey('pastWorkSector')) {
      pastWorkSector = apiText(write['pastWorkSector']);
    }
    if (write.containsKey('companyLevel')) {
      companyLevel = apiText(write['companyLevel']);
    }
    if (write.containsKey('roleInCompany')) {
      roleInCompany = apiText(write['roleInCompany']);
    }
    if (write.containsKey('monthlyIncomeBand')) {
      monthlyIncomeBand = apiText(write['monthlyIncomeBand']);
    }
    if (write.containsKey('hadJobBefore')) {
      hadJobBefore = write['hadJobBefore'] as bool?;
    }
    if (write.containsKey('lookingForWork')) {
      lookingForWork = write['lookingForWork'] as bool?;
    }
    if (write.containsKey('heardAbout'))
      heardAbout = apiText(write['heardAbout']);
    if (write['termsAccepted'] == true) termsAccepted = true;
    if (write.containsKey('gender')) gender = apiText(write['gender']);
  }

  return OnboardingFlow.current.tidy(
    OnboardingProfile(
      occupations: occupations,
      country: country,
      stateOfOrigin: stateOfOrigin,
      state: state,
      city: city,
      education: education,
      university: university,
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
    ),
  );
}

/// Autosaves every answer to the device as it changes, so reopening the app
/// mid-flow can resume.
class OnboardingDraftNotifier extends Notifier<OnboardingDraft> {
  static const _key = 'onboarding.draft';

  @override
  OnboardingDraft build() {
    ref.watch(accountProvider);
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const OnboardingDraft();
    try {
      return OnboardingDraft.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on FormatException {
      return const OnboardingDraft();
    }
  }

  OnboardingProfile get _p => state.profile;

  /// Drops the answers the new path never asks: a student's sector, or
  /// anyone else's education and university.
  void setOccupation(String value) => _save(
    state.copyWith(
      profile: OnboardingFlow.current.tidy(_p.withOccupation(value)),
    ),
  );

  void setGender(String value) => _save(_profile(gender: value));

  void setSector(String value) => _save(_profile(sector: value));

  void setOtherSector(String value) => _save(_profile(otherSector: value));

  /// A new state keeps the city only if that state's list has it.
  void setState(String value) {
    if (value == _p.state) return;
    final city = listedCity(value, _p.city);
    _save(_profile(state: value, city: city ?? ''));
  }

  void setCity(String value) => _save(_profile(city: value));

  /// SSCE / WAEC drops any university picked before.
  void setEducation(String value) =>
      _save(state.copyWith(profile: _p.withEducation(value)));

  void setUniversity(String value) => _save(_profile(university: value));

  void setDateOfBirth(DateTime value) =>
      _save(_profile(dateOfBirth: value).copyWith(underAge: false));

  /// The account refused the date of birth as under 18: it goes, and first
  /// run picks up again at About you, which says why.
  void refuseDateOfBirth() => _save(
    state.copyWith(
      profile: _p.withoutDateOfBirth(),
      lastStep: OnboardingStep.aboutYou,
      underAge: true,
    ),
  );

  void setPhone(String value) => _save(_profile(phone: value));

  bool toggleInterest(String value) {
    final next = [..._p.interests];
    if (next.contains(value)) {
      next.remove(value);
    } else {
      next.add(value);
    }
    _save(_profile(interests: next));
    return true;
  }

  void setOccupations(List<String> value) =>
      _save(state.copyWith(profile: _p.withOccupations(value)));

  void toggleOccupation(String value) {
    final next = [..._p.occupations];
    if (next.contains(value)) {
      next.remove(value);
    } else {
      next.add(value);
    }
    setOccupations(next);
  }

  void setCountry(String value) {
    if (value == _p.country) return;
    _save(_profile(country: value, state: '', city: ''));
  }

  void setStateOfOrigin(String value) => _save(_profile(stateOfOrigin: value));

  void setBusinessSector(String value) =>
      _save(_profile(businessSector: value));

  void setWorkSector(String value) => _save(_profile(workSector: value));

  void setPastWorkSector(String value) =>
      _save(_profile(pastWorkSector: value));

  void setCompanyLevel(String value) => _save(_profile(companyLevel: value));

  void setRoleInCompany(String value) => _save(_profile(roleInCompany: value));

  void setMonthlyIncomeBand(String value) =>
      _save(_profile(monthlyIncomeBand: value));

  void setHadJobBefore(bool value) => _save(_profile(hadJobBefore: value));

  void setLookingForWork(bool value) => _save(_profile(lookingForWork: value));

  void setHeardAbout(String value) => _save(_profile(heardAbout: value));

  void setTermsAccepted(bool value) => _save(_profile(termsAccepted: value));

  void setOtherInterest(String value) => _save(_profile(otherInterest: value));

  /// Your details edits the same answers.
  void setProfile(OnboardingProfile profile) =>
      _save(state.copyWith(profile: profile));

  /// Reconciles answers completed on web with the local draft. Pending outbox
  /// writes win because they are newer than the server snapshot.
  void reconcileServer(
    ContributorProfile server,
    List<Map<String, dynamic>> pendingWrites,
  ) {
    final next = mergeOnboardingProfile(state.profile, server, pendingWrites);
    final current = state.profile;
    if (listEquals(current.occupations, next.occupations) &&
        current.country == next.country &&
        current.stateOfOrigin == next.stateOfOrigin &&
        current.state == next.state &&
        current.city == next.city &&
        current.education == next.education &&
        current.university == next.university &&
        listEquals(current.interests, next.interests) &&
        current.otherInterest == next.otherInterest &&
        current.dateOfBirth == next.dateOfBirth &&
        current.phone == next.phone &&
        current.sector == next.sector &&
        current.otherSector == next.otherSector &&
        current.businessSector == next.businessSector &&
        current.workSector == next.workSector &&
        current.pastWorkSector == next.pastWorkSector &&
        current.companyLevel == next.companyLevel &&
        current.roleInCompany == next.roleInCompany &&
        current.monthlyIncomeBand == next.monthlyIncomeBand &&
        current.hadJobBefore == next.hadJobBefore &&
        current.lookingForWork == next.lookingForWork &&
        current.heardAbout == next.heardAbout &&
        current.termsAccepted == next.termsAccepted &&
        current.gender == next.gender) {
      return;
    }
    _save(state.copyWith(profile: next));
  }

  /// Sign out and account deletion leave nothing of the answers on the device.
  void clear() {
    state = const OnboardingDraft();
    ref.read(sharedPreferencesProvider).remove(_key);
  }

  void visit(OnboardingStep step) {
    if (state.lastStep == step && !state.deferred) return;
    _save(state.copyWith(lastStep: step, deferred: false));
  }

  void defer() => _save(state.copyWith(deferred: true));

  void startOver() =>
      _save(const OnboardingDraft(lastStep: OnboardingStep.gender));

  OnboardingDraft _profile({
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
  }) => this.state.copyWith(
    profile: _p.copyWith(
      occupations: occupations,
      country: country,
      stateOfOrigin: stateOfOrigin,
      state: state,
      city: city,
      education: education,
      university: university,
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
    ),
  );

  void _save(OnboardingDraft next) {
    state = next;
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(next.toJson()));
  }
}

final onboardingDraftProvider =
    NotifierProvider<OnboardingDraftNotifier, OnboardingDraft>(
      OnboardingDraftNotifier.new,
    );

/// Where a signed-in contributor should land on launch: Resume mid-flow,
/// Welcome if first run never started, null (Discover) once done or deferred.
String? onboardingLaunchRoute(SessionState session, OnboardingDraft draft) {
  if (session.onboardingDone || draft.deferred) return null;
  return draft.started ? Routes.onboardingResume : Routes.onboarding;
}

/// The account's name, email and profile answers: from `GET /me` while the
/// profile runs live (the session's name alone when the API cannot say),
/// else the repository's.
final onboardingUserProvider = FutureProvider<User>((ref) {
  if (ref.watch(liveLinkProvider(LiveFeature.profile)) == null) {
    return ref.watch(repositoryProvider).user();
  }
  return _liveUser(ref);
});

Future<User> _liveUser(Ref ref) async {
  try {
    final me = await ref.watch(meProvider.future);
    if (me != null) return me.toUser();
  } on Exception {
    // Offline with nothing kept: the name the session holds.
  }
  final name = ref.read(sessionProvider).name ?? '';
  return Me(id: '', name: name, email: '').toUser();
}

/// The signed-in account's name: kept on this device since sign-in, else
/// asked of the API once (an account signed in before names were kept).
final accountNameProvider = Provider<String?>((ref) {
  final kept = ref.watch(sessionProvider.select((s) => s.name));
  if (kept != null) return kept;
  if (!ref.watch(sessionProvider.select((s) => s.signedIn))) return null;
  return ref.watch(_askedNameProvider).value;
});

final _askedNameProvider = FutureProvider<String?>((ref) async {
  final scope = ref.watch(accountScopeProvider);
  final name = await scope.guard(ref.read(authServiceProvider).accountName());
  if (name != null) await ref.read(sessionProvider.notifier).setName(name);
  return name;
});

/// The first name Welcome, Resume and Done greet (owner, 16 Oct: never the
/// sample account's): the account's own, or no name at all.
final greetingNameProvider = Provider<String?>(
  (ref) =>
      ref.watch(sessionProvider.select((s) => s.firstName)) ??
      ref.watch(accountNameProvider)?.split(' ').first,
);
