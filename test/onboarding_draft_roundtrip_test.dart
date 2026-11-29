import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:iqly_mobile/data/onboarding_service.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_draft.dart';

void main() {
  test('draft round-trips every conditional work answer', () {
    const profile = OnboardingProfile(
      occupations: ['student', 'employed'],
      country: 'NG',
      stateOfOrigin: 'Anambra',
      education: 'hnd_bsc',
      university: 'University of Lagos',
      workSector: 'finance',
      companyLevel: 'management',
      roleInCompany: 'Product lead',
      monthlyIncomeBand: '200_500k',
      hadJobBefore: true,
      lookingForWork: true,
      termsAccepted: true,
    );
    final restored = OnboardingDraft.fromJson(
      jsonDecode(jsonEncode(OnboardingDraft(profile: profile).toJson()))
          as Map<String, Object?>,
    );
    expect(restored.profile.occupations, ['student', 'employed']);
    expect(restored.profile.workSector, 'finance');
    expect(restored.profile.companyLevel, 'management');
    expect(restored.profile.termsAccepted, isTrue);
  });
}
