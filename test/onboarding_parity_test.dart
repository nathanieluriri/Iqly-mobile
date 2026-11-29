import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/onboarding_service.dart';
import 'package:iqly_mobile/data/reference_data.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_draft.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_flow.dart';
import 'package:iqly_mobile/features/profile/your_details_screen.dart';

void main() {
  test('state of origin is separate from residence in both flows', () {
    const profile = OnboardingProfile(occupations: ['student']);
    for (final flow in [OnboardingFlow.byOccupation, OnboardingFlow.classic]) {
      final steps = flow.path(profile);
      final country = steps.indexOf(OnboardingStep.country);
      expect(steps[country + 1], OnboardingStep.stateOfOrigin);
      expect(steps[country + 2], OnboardingStep.whereYouLive);
      expect(flow.previous(OnboardingStep.whereYouLive, profile),
          OnboardingStep.stateOfOrigin);
      expect(flow.previous(OnboardingStep.stateOfOrigin, profile),
          OnboardingStep.country);
    }
  });

  test('state of origin must be answered', () {
    expect(
      OnboardingFlow.answered(
        OnboardingStep.stateOfOrigin,
        const OnboardingProfile(),
      ),
      isFalse,
    );
    expect(
      OnboardingFlow.answered(
        OnboardingStep.stateOfOrigin,
        const OnboardingProfile(stateOfOrigin: 'Anambra'),
      ),
      isTrue,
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

  test('profile completion asks for state of origin', () {
    expect(
      missingProfileQuestions(
        const OnboardingProfile(),
      ).map((question) => question.key),
      contains('stateOfOrigin'),
    );
    expect(
      missingProfileQuestions(
        const OnboardingProfile(stateOfOrigin: 'Anambra'),
      ).map((question) => question.key),
      isNot(contains('stateOfOrigin')),
    );
  });

  test('profile details has a distinct state of origin row', () {
    expect(DetailField.of('state-of-origin'), DetailField.stateOfOrigin);
    expect(
      detailValue(
        DetailField.stateOfOrigin,
        null,
        const OnboardingProfile(stateOfOrigin: 'Anambra'),
      ),
      'Anambra',
    );
    expect(
      detailShown(
        DetailField.stateOfOrigin,
        const OnboardingProfile(),
      ),
      isTrue,
    );
  });

  test('profile always offers education and every student university', () {
    expect(
      detailShown(DetailField.education, const OnboardingProfile()),
      isTrue,
    );
    expect(
      detailShown(
        DetailField.university,
        const OnboardingProfile(
          occupations: ['student'],
          education: 'ssce',
        ),
      ),
      isTrue,
    );
    expect(
      detailShown(
        DetailField.university,
        const OnboardingProfile(
          occupations: ['employed'],
          education: 'ssce',
        ),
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
        const OnboardingProfile(interests: [
          'education',
          'tech_gadgets',
          'health_wellness',
          'finance_fintech',
          'business_entrepreneurship',
        ]),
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
