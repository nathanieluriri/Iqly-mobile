import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/onboarding_service.dart';
import 'package:iqly_mobile/data/reference_data.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_draft.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_flow.dart';
import 'package:iqly_mobile/features/profile/your_details_screen.dart';

void main() {
  test('neither flow asks for a state of origin', () {
    const profile = OnboardingProfile(occupations: ['student']);
    for (final flow in [OnboardingFlow.byOccupation, OnboardingFlow.classic]) {
      final steps = flow.path(profile);
      expect(steps, isNot(contains(OnboardingStep.stateOfOrigin)));
      expect(
        steps[steps.indexOf(OnboardingStep.country) + 1],
        OnboardingStep.whereYouLive,
      );
      expect(
        flow.previous(OnboardingStep.whereYouLive, profile),
        OnboardingStep.country,
      );
    }
    expect(
      missingProfileQuestions(const OnboardingProfile())
          .map((question) => question.key),
      isNot(contains('stateOfOrigin')),
    );
    expect(
      detailShown(DetailField.stateOfOrigin, const OnboardingProfile()),
      isFalse,
    );
  });

  test('every student is asked for a tertiary institution', () {
    for (final education in [
      'no_formal',
      'primary',
      'jss_bsce',
      'ssce',
      'nd_nce',
      'hnd_bsc',
      'postgraduate',
      'other',
    ]) {
      final profile = OnboardingProfile(
        occupations: ['student'],
        education: education,
      );
      expect(Reference.namesUniversity(profile.occupation, education), isTrue);
      expect(
        OnboardingFlow.byOccupation.next(OnboardingStep.education, profile),
        OnboardingStep.whereYouStudied,
      );
      expect(
        OnboardingFlow.classic.next(OnboardingStep.city, profile),
        OnboardingStep.whereYouStudied,
      );
    }
  });

  test('education offers the same levels as the web', () {
    expect(
      Reference.education.map((option) => option.value),
      containsAll([
        'no_formal',
        'primary',
        'jss_bsce',
        'ssce',
        'nd_nce',
        'hnd_bsc',
        'postgraduate',
        'other',
      ]),
    );
    expect(educationLabel('no_formal'), 'No formal education');
    expect(educationLabel('primary'), 'Primary education');
    expect(educationLabel('jss_bsce'), 'JSS / BSCE');
  });

  test('profile always offers education and every student university', () {
    expect(
      detailShown(DetailField.education, const OnboardingProfile()),
      isTrue,
    );
    expect(
      detailShown(
        DetailField.university,
        const OnboardingProfile(occupations: ['student'], education: 'ssce'),
      ),
      isTrue,
    );
    expect(
      detailShown(
        DetailField.university,
        const OnboardingProfile(occupations: ['employed'], education: 'ssce'),
      ),
      isFalse,
    );
  });

  test('interests allow one or many but require at least one', () {
    expect(
      OnboardingDraft.interestsComplete(const OnboardingProfile()),
      isFalse,
    );
    expect(
      OnboardingDraft.interestsComplete(
        const OnboardingProfile(interests: ['education']),
      ),
      isTrue,
    );
    expect(
      OnboardingDraft.interestsComplete(
        const OnboardingProfile(
          interests: [
            'education',
            'tech_gadgets',
            'health_wellness',
            'finance_fintech',
            'business_entrepreneurship',
          ],
        ),
      ),
      isTrue,
    );
    expect(
      OnboardingDraft.interestsComplete(
        const OnboardingProfile(interests: ['other'], otherInterest: '  '),
      ),
      isFalse,
    );
  });
}
