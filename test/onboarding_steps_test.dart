import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/onboarding_service.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_draft.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_flow.dart';

const _gender = OnboardingStep.gender;
const _aboutYou = OnboardingStep.aboutYou;
const _study = OnboardingStep.whereYouStudied;
const _work = OnboardingStep.yourWork;
const _country = OnboardingStep.country;
const _origin = OnboardingStep.stateOfOrigin;
const _live = OnboardingStep.whereYouLive;
const _like = OnboardingStep.whatYouLike;

final _adult = DateTime(2000, 5, 1);

OnboardingProfile _as(String? occupation) => OnboardingProfile(
  occupations: occupation == null ? const [] : [occupation],
  education: 'hnd_bsc',
  dateOfBirth: _adult,
  phone: '+2348030000000',
  gender: 'female',
);

void main() {
  group('by occupation', () {
    final flow = OnboardingFlow.byOccupation;

    test('gender comes first and must be answered', () {
      const none = OnboardingProfile();
      expect(flow.firstUnanswered(none), _gender);
      expect(OnboardingFlow.answered(_gender, none), isFalse);
      expect(
        OnboardingFlow.answered(
          _gender,
          none.copyWith(gender: 'prefer_not_to_say'),
        ),
        isTrue,
      );
    });

    test('a student is asked where they study before where they live', () {
      expect(flow.path(_as('student')), [
        _gender,
        _aboutYou,
        OnboardingStep.personalDetails,
        OnboardingStep.education,
        _study,
        _country,
        _origin,
        _live,
        OnboardingStep.city,
        _like,
        OnboardingStep.heardAbout,
        OnboardingStep.declaration,
      ]);
    });

    test('anyone else is asked about their work instead', () {
      final cases = <String, List<OnboardingStep>>{
        'entrepreneur': [_work, OnboardingStep.incomeBand],
        'employed': [
          _work,
          OnboardingStep.companyLevel,
          OnboardingStep.roleInCompany,
          OnboardingStep.incomeBand,
        ],
        'self_employed': [_work, OnboardingStep.incomeBand],
        'unemployed': [
          OnboardingStep.jobHistory,
          OnboardingStep.lookingForWork,
        ],
        'other': [],
      };
      for (final entry in cases.entries) {
        expect(flow.path(_as(entry.key)), [
          _gender,
          _aboutYou,
          OnboardingStep.personalDetails,
          OnboardingStep.education,
          ...entry.value,
          _country,
          _origin,
          _live,
          OnboardingStep.city,
          _like,
          OnboardingStep.heardAbout,
          OnboardingStep.declaration,
        ]);
      }
    });

    test('with no occupation yet, neither is asked', () {
      expect(flow.path(_as(null)), [
        _gender,
        _aboutYou,
        OnboardingStep.personalDetails,
        OnboardingStep.education,
        _country,
        _origin,
        _live,
        OnboardingStep.city,
        _like,
        OnboardingStep.heardAbout,
        OnboardingStep.declaration,
      ]);
    });

    test('Back walks the same path', () {
      expect(flow.previous(_live, _as('student')), _origin);
      expect(flow.previous(_origin, _as('student')), _country);
      expect(flow.previous(_aboutYou, _as('student')), _gender);
      expect(flow.previous(_gender, _as('student')), isNull);
    });

    test('a change of mind drops university and work answers the new path never asks', () {
      final student = _as('student').copyWith(
        education: 'hnd_bsc',
        university: 'University of Lagos',
        sector: 'tech',
        workSector: 'tech',
      );
      final tidied = flow.tidy(student);
      expect(tidied.education, 'hnd_bsc');
      expect(tidied.university, 'University of Lagos');
      expect(tidied.sector, isNull);
      expect(tidied.workSector, isNull);

      final employed = flow.tidy(
        student.withOccupation('employed').copyWith(workSector: 'finance'),
      );
      expect(employed.education, 'hnd_bsc');
      expect(employed.university, isNull);
      expect(employed.sector, 'tech');
      expect(employed.workSector, 'finance');
    });

    test('employed work needs industry, income, level and role', () {
      final employed = _as('employed');
      expect(OnboardingFlow.answered(_work, employed), isFalse);
      expect(
        OnboardingFlow.answered(
          _work,
          employed.copyWith(
            workSector: 'finance',
            monthlyIncomeBand: '50_100k',
            companyLevel: 'entry',
            roleInCompany: 'Analyst',
          ),
        ),
        isTrue,
      );
    });

    test('Resume and the steps left follow the path', () {
      final employed = _as('employed');
      expect(flow.firstUnanswered(employed), _work);
      expect(flow.partsLeft(employed), 2);
      final placed = employed.copyWith(
        workSector: 'tech',
        monthlyIncomeBand: '50_100k',
        companyLevel: 'entry',
        roleInCompany: 'Engineer',
        country: 'NG',
        stateOfOrigin: 'Lagos',
        state: 'Lagos',
        city: 'Ikeja',
      );
      expect(flow.firstUnanswered(placed), _like);
      expect(flow.partsLeft(placed), 1);
    });
  });

  test('the classic order puts origin before residence, asks every student '
      'where they studied after where they live, and keeps no sector', () {
    final flow = OnboardingFlow.classic;
    expect(flow.path(_as('student')), [
      _gender,
      _aboutYou,
      OnboardingStep.personalDetails,
      OnboardingStep.education,
      _country,
      _origin,
      _live,
      OnboardingStep.city,
      _study,
      _like,
      OnboardingStep.heardAbout,
      OnboardingStep.declaration,
    ]);
    expect(flow.path(_as('employed')), [
      _gender,
      _aboutYou,
      OnboardingStep.personalDetails,
      OnboardingStep.education,
      _country,
      _origin,
      _live,
      OnboardingStep.city,
      _work,
      OnboardingStep.companyLevel,
      OnboardingStep.roleInCompany,
      OnboardingStep.incomeBand,
      _like,
      OnboardingStep.heardAbout,
      OnboardingStep.declaration,
    ]);
    expect(flow.path(_as(null)), [
      _gender,
      _aboutYou,
      OnboardingStep.personalDetails,
      OnboardingStep.education,
      _country,
      _origin,
      _live,
      OnboardingStep.city,
      _like,
      OnboardingStep.heardAbout,
      OnboardingStep.declaration,
    ]);
    final kept = flow.tidy(
      _as('other').copyWith(education: 'msc', sector: 'tech'),
    );
    expect(kept.education, 'msc');
    expect(kept.sector, isNull);
  });
}
