import 'package:flutter/foundation.dart' show listEquals;

import '../../core/backend.dart';
import '../api_client.dart';
import '../onboarding_service.dart';
import '../profile_service.dart';
import '../reference_data.dart';
import 'live_account.dart';

class ContributorProfile {
  const ContributorProfile({
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.stateOfOrigin,
    this.stateOfResidence,
    this.city,
    this.occupations = const [],
    this.education,
    this.university,
    this.country,
    this.businessSector,
    this.workSector,
    this.pastWorkSector,
    this.companyLevel,
    this.roleInCompany,
    this.monthlyIncomeBand,
    this.hadJobBefore,
    this.lookingForWork,
    this.heardAbout,
    this.termsAcceptedAt,
    this.sector,
    this.sectorOther,
    this.interests = const [],
    this.interestOther,
    this.onboardingCompletedAt,
    this.phoneVerified = false,
  });

  factory ContributorProfile.fromJson(Map<String, dynamic> json) =>
      ContributorProfile(
        phone: apiText(json['phone']),
        dateOfBirth: apiDate(json['dateOfBirth']),
        gender: knownValue(json['gender'], Reference.genders),
        stateOfOrigin: apiText(json['stateOfOrigin']),
        stateOfResidence: apiText(json['stateOfResidence']),
        city: apiText(json['city']),
        occupations: knownValues(json['occupations'], Reference.occupations),
        education: knownValue(json['education'], Reference.education),
        university: apiText(json['university']),
        country: apiText(json['country']),
        businessSector: apiText(json['businessSector']),
        workSector: apiText(json['workSector']),
        pastWorkSector: apiText(json['pastWorkSector']),
        companyLevel: apiText(json['companyLevel']),
        roleInCompany: apiText(json['roleInCompany']),
        monthlyIncomeBand: apiText(json['monthlyIncomeBand']),
        hadJobBefore: json['hadJobBefore'] as bool?,
        lookingForWork: json['lookingForWork'] as bool?,
        heardAbout: apiText(json['heardAbout']),
        termsAcceptedAt: apiTime(json['termsAcceptedAt']),
        sector: knownValue(json['sector'], Reference.sectors),
        sectorOther: apiText(json['sectorOther']),
        interests: knownValues(json['interests'], Reference.interests),
        interestOther: apiText(json['interestOther']),
        onboardingCompletedAt: apiTime(json['onboardingCompletedAt']),
        phoneVerified: json['phoneVerified'] == true,
      );

  final String? phone;
  final DateTime? dateOfBirth;
  final String? gender;
  final String? stateOfOrigin;
  final String? stateOfResidence;
  final String? city;
  final List<String> occupations;
  final String? education;
  final String? university;
  final String? country;
  final String? businessSector;
  final String? workSector;
  final String? pastWorkSector;
  final String? companyLevel;
  final String? roleInCompany;
  final String? monthlyIncomeBand;
  final bool? hadJobBefore;
  final bool? lookingForWork;
  final String? heardAbout;
  final DateTime? termsAcceptedAt;
  final String? sector;
  final String? sectorOther;
  final List<String> interests;
  final String? interestOther;
  final DateTime? onboardingCompletedAt;
  final bool phoneVerified;

  AccountDetails get details => AccountDetails(
    phone: phone ?? '',
    dateOfBirth: dateOfBirth,
    gender: gender,
    stateOfOrigin: stateOfOrigin,
    phoneVerified: phoneVerified,
  );
}

Map<String, Object?> profileFields(
  AccountDetails details,
  OnboardingProfile answers,
) => {
  'phone': apiText(details.phone),
  'dateOfBirth': switch (details.dateOfBirth) {
    final born? => apiDay(born),
    null => null,
  },
  'gender': details.gender,
  'stateOfResidence': apiText(answers.state),
  'city': apiText(answers.city),
  'occupations': answers.occupations,
  'country': answers.country,
  'stateOfOrigin': apiText(answers.stateOfOrigin),
  'education': answers.education,
  'university': apiText(answers.university),
  'businessSector': answers.businessSector,
  'workSector': answers.workSector,
  'pastWorkSector': answers.pastWorkSector,
  'companyLevel': answers.companyLevel,
  'roleInCompany': apiText(answers.roleInCompany),
  'monthlyIncomeBand': answers.monthlyIncomeBand,
  'hadJobBefore': answers.hadJobBefore,
  'lookingForWork': answers.lookingForWork,
  'heardAbout': answers.heardAbout,
  'sector': answers.sector,
  'sectorOther': apiText(answers.otherSector),
  'interests': answers.interests,
  'interestOther': apiText(answers.otherInterest),
};

Map<String, Object?> changedFields(
  Map<String, Object?> before,
  Map<String, Object?> after,
) => {
  for (final MapEntry(:key, :value) in after.entries)
    if (!_same(before[key], value)) key: value,
};

bool _same(Object? a, Object? b) =>
    a is List && b is List ? listEquals(a, b) : a == b;

Map<NotificationTopic, bool> preferencesFrom(Map<String, dynamic> json) => {
  for (final topic in NotificationTopic.values)
    topic: switch (json[topic.name]) {
      final bool on => on,
      _ => topic.onByDefault,
    },
};

Map<String, Object?> preferencesJson(Map<NotificationTopic, bool> switches) => {
  for (final topic in NotificationTopic.values)
    topic.name: switches[topic] ?? topic.onByDefault,
};

class LiveProfileService implements ProfileService {
  LiveProfileService(this.link, {this.account});

  final AccountLink link;
  final LiveAccount? account;
  Map<NotificationTopic, bool>? _preferences;

  @override
  Future<AccountDetails> accountDetails() async {
    Map<String, dynamic> stored;
    try {
      stored = await link.fetch(
        '/profiles/contributors/me',
        AccountKeys.profile,
      );
    } on ApiRefused catch (refused) {
      if (refused.status != 404) rethrow;
      stored = const {};
    }
    final edits = await link.waiting(AccountWrite.profile);
    final merged = {...stored, for (final edit in edits) ...edit};
    if (apiText(merged['phone']) != apiText(stored['phone'])) {
      merged['phoneVerified'] = false;
    }
    return ContributorProfile.fromJson(merged).details;
  }

  @override
  Future<void> saveDetails(
    AccountDetails details,
    OnboardingProfile answers, {
    AccountDetails? before,
    OnboardingProfile? answersBefore,
  }) async {
    final after = profileFields(details, answers);
    final changed = before == null && answersBefore == null
        ? after
        : changedFields(
            profileFields(before ?? details, answersBefore ?? answers),
            after,
          );
    if (changed.isEmpty) return;
    await link.queue(
      AccountWrite.profile,
      changed,
      merge: (older, newer) => {...older, ...newer},
    );
  }

  @override
  Future<Map<NotificationTopic, bool>> notificationPreferences() async {
    final stored = await link.fetch(
      '/me/notification-preferences',
      AccountKeys.preferences,
    );
    final waiting = await link.waiting(AccountWrite.preferences);
    return _preferences = preferencesFrom(waiting.lastOrNull ?? stored);
  }

  @override
  Future<void> setNotificationPreference(
    NotificationTopic topic,
    bool on,
  ) async {
    final current = _preferences ?? await notificationPreferences();
    final next = _preferences = {...current, topic: on};
    try {
      await link.queue(AccountWrite.preferences, preferencesJson(next));
    } catch (_) {
      if (identical(_preferences, next)) _preferences = current;
      rethrow;
    }
  }

  /// Straight to the account rather than the outbox: once KYC has succeeded
  /// the name belongs to the verified identity and the API refuses the write
  /// (CONTRIBUTOR_NAME_LOCKED), and that answer has to reach the Edit page.
  @override
  Future<String> saveName(String name) async {
    final res = await link.scope.guard(
      link.api.send('PATCH', '/me/name', body: {'name': name.trim()}),
    );
    if (!res.ok) throw ApiRefused.of(res);
    return apiText(res.data['name']) ?? name.trim();
  }

  @override
  Future<void> deleteAccount() =>
      account?.close() ??
      Future.error(const FeaturePaused(LiveFeature.account));

  @override
  Future<void> restoreAccount() =>
      account?.restore() ??
      Future.error(const FeaturePaused(LiveFeature.account));
}
