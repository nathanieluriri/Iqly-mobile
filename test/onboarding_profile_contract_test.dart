import 'package:flutter_test/flutter_test.dart';

import 'package:iqly_mobile/data/live/live_onboarding_service.dart';
import 'package:iqly_mobile/data/onboarding_service.dart';

void main() {
  test('skipped onboarding sends no consent', () {
    final body = onboardingBody(
      const OnboardingProfile(),
      today: DateTime(2026, 11, 28),
      skipped: true,
    );
    expect(body['termsAccepted'], isNot(true));
    expect(body['skipped'], isTrue);
  });

  test('declaration sends explicit consent and all work answers', () {
    const profile = OnboardingProfile(
      occupations: ['employed'],
      dateOfBirth: DateTime(2000, 1, 1),
      country: 'NG',
      stateOfOrigin: 'Anambra',
      education: 'hnd_bsc',
      workSector: 'finance',
      companyLevel: 'management',
      roleInCompany: 'Product lead',
      monthlyIncomeBand: '200_500k',
      interests: ['education'],
      heardAbout: 'friend',
      termsAccepted: true,
    );
    final body = onboardingBody(profile, today: DateTime(2026, 11, 28));
    expect(body['termsAccepted'], isTrue);
    expect(body['occupations'], ['employed']);
    expect(body['ageBand'], '25-34');
    expect(body['workSector'], 'finance');
    expect(body['companyLevel'], 'management');
  });
}
