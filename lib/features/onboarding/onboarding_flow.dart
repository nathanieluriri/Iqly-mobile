import '../../core/flags.dart';
import '../../data/onboarding_service.dart';
import '../../ui/step_mark.dart';
import 'onboarding_draft.dart';

typedef _Next = OnboardingStep? Function(OnboardingProfile answers);

class OnboardingFlow {
  const OnboardingFlow._(this._next);

  static final byOccupation = OnboardingFlow._({
    OnboardingStep.gender: (_) => OnboardingStep.aboutYou,
    OnboardingStep.aboutYou: (_) => OnboardingStep.personalDetails,
    OnboardingStep.personalDetails: (_) => OnboardingStep.education,
    OnboardingStep.education: _afterEducation,
    OnboardingStep.whereYouStudied: (a) =>
        _hasIndustry(a) ? OnboardingStep.yourWork : _afterUnemployed(a),
    OnboardingStep.yourWork: _afterFirstIndustry,
    OnboardingStep.workIndustry: _afterIndustries,
    OnboardingStep.companyLevel: (_) => OnboardingStep.roleInCompany,
    OnboardingStep.roleInCompany: (_) => OnboardingStep.incomeBand,
    OnboardingStep.incomeBand: (a) => a.occupations.contains('unemployed')
        ? OnboardingStep.jobHistory
        : OnboardingStep.country,
    OnboardingStep.jobHistory: (a) => a.hadJobBefore == true
        ? OnboardingStep.pastWork
        : OnboardingStep.lookingForWork,
    OnboardingStep.pastWork: (_) => OnboardingStep.lookingForWork,
    OnboardingStep.lookingForWork: (_) => OnboardingStep.country,
    OnboardingStep.country: (_) => OnboardingStep.stateOfOrigin,
    OnboardingStep.stateOfOrigin: (_) => OnboardingStep.whereYouLive,
    OnboardingStep.whereYouLive: (_) => OnboardingStep.city,
    OnboardingStep.city: (_) => OnboardingStep.whatYouLike,
    OnboardingStep.whatYouLike: (_) => OnboardingStep.heardAbout,
    OnboardingStep.heardAbout: (_) => OnboardingStep.declaration,
    OnboardingStep.declaration: (_) => null,
  });

  static final classic = OnboardingFlow._({
    OnboardingStep.gender: (_) => OnboardingStep.aboutYou,
    OnboardingStep.aboutYou: (_) => OnboardingStep.personalDetails,
    OnboardingStep.personalDetails: (_) => OnboardingStep.education,
    OnboardingStep.education: (_) => OnboardingStep.country,
    OnboardingStep.country: (_) => OnboardingStep.stateOfOrigin,
    OnboardingStep.stateOfOrigin: (_) => OnboardingStep.whereYouLive,
    OnboardingStep.whereYouLive: (_) => OnboardingStep.city,
    OnboardingStep.city: _afterClassicLocation,
    OnboardingStep.whereYouStudied: (a) => _hasIndustry(a)
        ? OnboardingStep.yourWork
        : a.occupations.contains('unemployed')
        ? OnboardingStep.jobHistory
        : OnboardingStep.whatYouLike,
    OnboardingStep.yourWork: (a) => _needsSecondIndustry(a)
        ? OnboardingStep.workIndustry
        : _afterClassicIndustries(a),
    OnboardingStep.workIndustry: _afterClassicIndustries,
    OnboardingStep.companyLevel: (_) => OnboardingStep.roleInCompany,
    OnboardingStep.roleInCompany: (_) => OnboardingStep.incomeBand,
    OnboardingStep.incomeBand: (a) => a.occupations.contains('unemployed')
        ? OnboardingStep.jobHistory
        : OnboardingStep.whatYouLike,
    OnboardingStep.jobHistory: (a) => a.hadJobBefore == true
        ? OnboardingStep.pastWork
        : OnboardingStep.lookingForWork,
    OnboardingStep.pastWork: (_) => OnboardingStep.lookingForWork,
    OnboardingStep.lookingForWork: (_) => OnboardingStep.whatYouLike,
    OnboardingStep.whatYouLike: (_) => OnboardingStep.heardAbout,
    OnboardingStep.heardAbout: (_) => OnboardingStep.declaration,
    OnboardingStep.declaration: (_) => null,
  });

  static bool askGender = true;

  static OnboardingFlow get current =>
      Flags.onboardingByOccupation ? byOccupation : classic;

  final Map<OnboardingStep, _Next> _next;

  OnboardingStep? next(OnboardingStep from, OnboardingProfile answers) =>
      _next[from]?.call(answers);

  List<OnboardingStep> path(OnboardingProfile answers) => [
    for (
      OnboardingStep? step = askGender
          ? OnboardingStep.gender
          : OnboardingStep.aboutYou;
      step != null;
      step = next(step, answers)
    )
      step,
  ];

  static const progressParts = 6;

  OnboardingStep validStep(OnboardingStep? step, OnboardingProfile answers) {
    final steps = path(answers);
    if (step != null && steps.contains(step)) return step;
    return firstUnanswered(answers) ?? steps.last;
  }

  IqStepMarkStep progressFor(OnboardingStep step, OnboardingProfile answers) {
    final steps = path(answers);
    final index = steps.indexOf(validStep(step, answers));
    final span = steps.length > 1 ? steps.length - 1 : 1;
    final current = (index * (progressParts - 1)) ~/ span;
    return IqStepMarkStep.at(current, progressParts);
  }

  OnboardingStep? previous(OnboardingStep step, OnboardingProfile answers) {
    final steps = path(answers);
    final at = steps.indexOf(step);
    return at > 0 ? steps[at - 1] : null;
  }

  OnboardingStep? firstUnanswered(OnboardingProfile answers) =>
      path(answers).where((s) => !answered(s, answers)).firstOrNull;

  int partsLeft(OnboardingProfile answers) => {
    for (final step in path(answers))
      if (!answered(step, answers)) step.phase,
  }.length;

  OnboardingProfile tidy(OnboardingProfile answers) {
    final steps = path(answers);
    return answers.keeping(
      keepEducation: true,
      keepUniversity: steps.contains(OnboardingStep.whereYouStudied),
      keepWork: steps.any(
        (step) => const {
          OnboardingStep.yourWork,
          OnboardingStep.workIndustry,
          OnboardingStep.companyLevel,
          OnboardingStep.roleInCompany,
          OnboardingStep.incomeBand,
          OnboardingStep.jobHistory,
          OnboardingStep.pastWork,
          OnboardingStep.lookingForWork,
        }.contains(step),
      ),
    );
  }

  static bool answered(
    OnboardingStep step,
    OnboardingProfile a,
  ) => switch (step) {
    OnboardingStep.gender => !askGender || a.gender != null,
    OnboardingStep.aboutYou => a.occupations.isNotEmpty,
    OnboardingStep.personalDetails =>
      isAdult(a.dateOfBirth) && a.phone.trim().length >= 7,
    OnboardingStep.education => a.education != null,
    OnboardingStep.whereYouStudied => a.university?.trim().isNotEmpty ?? false,
    OnboardingStep.yourWork =>
      a.occupations.contains('entrepreneur')
          ? a.businessSector != null
          : a.workSector != null,
    OnboardingStep.workIndustry => a.workSector != null,
    OnboardingStep.companyLevel => a.companyLevel != null,
    OnboardingStep.roleInCompany => a.roleInCompany?.trim().isNotEmpty ?? false,
    OnboardingStep.incomeBand => a.monthlyIncomeBand != null,
    OnboardingStep.jobHistory => a.hadJobBefore != null,
    OnboardingStep.pastWork => a.pastWorkSector != null,
    OnboardingStep.lookingForWork => a.lookingForWork != null,
    OnboardingStep.country => a.country.trim().isNotEmpty,
    OnboardingStep.stateOfOrigin =>
      a.stateOfOrigin?.trim().isNotEmpty ?? false,
    OnboardingStep.whereYouLive =>
      (a.state?.trim().isNotEmpty ?? false) && a.city.trim().isNotEmpty,
    OnboardingStep.city => a.city.trim().isNotEmpty,
    OnboardingStep.whatYouLike => OnboardingDraft.interestsComplete(a),
    OnboardingStep.heardAbout => a.heardAbout != null,
    OnboardingStep.declaration => a.termsAccepted,
  };

  static const otherSector = 'other';

  static bool _hasIndustry(OnboardingProfile a) => a.occupations.any(
    (occupation) => const {
      'entrepreneur',
      'employed',
      'self_employed',
    }.contains(occupation),
  );

  static bool _needsSecondIndustry(OnboardingProfile a) =>
      a.occupations.contains('entrepreneur') &&
      (a.occupations.contains('employed') ||
          a.occupations.contains('self_employed'));

  static OnboardingStep _afterEducation(OnboardingProfile a) {
    if (a.occupations.contains('student')) {
      return OnboardingStep.whereYouStudied;
    }
    if (_hasIndustry(a)) return OnboardingStep.yourWork;
    return _afterUnemployed(a);
  }

  static OnboardingStep _afterUnemployed(OnboardingProfile a) =>
      a.occupations.contains('unemployed')
      ? OnboardingStep.jobHistory
      : OnboardingStep.country;

  static OnboardingStep _afterFirstIndustry(OnboardingProfile a) =>
      _needsSecondIndustry(a)
      ? OnboardingStep.workIndustry
      : _afterIndustries(a);

  static OnboardingStep _afterIndustries(OnboardingProfile a) {
    if (a.occupations.contains('employed')) {
      return OnboardingStep.companyLevel;
    }
    if (_hasIndustry(a)) return OnboardingStep.incomeBand;
    return _afterUnemployed(a);
  }

  static OnboardingStep _afterClassicLocation(OnboardingProfile a) {
    if (a.occupations.contains('student')) {
      return OnboardingStep.whereYouStudied;
    }
    if (_hasIndustry(a)) return OnboardingStep.yourWork;
    return a.occupations.contains('unemployed')
        ? OnboardingStep.jobHistory
        : OnboardingStep.whatYouLike;
  }

  static OnboardingStep _afterClassicIndustries(OnboardingProfile a) {
    if (a.occupations.contains('employed')) {
      return OnboardingStep.companyLevel;
    }
    if (_hasIndustry(a)) return OnboardingStep.incomeBand;
    return a.occupations.contains('unemployed')
        ? OnboardingStep.jobHistory
        : OnboardingStep.whatYouLike;
  }

  static bool workAnswered(OnboardingProfile a) {
    final occupations = a.occupations;
    if (occupations.contains('entrepreneur') &&
        (a.businessSector == null || a.monthlyIncomeBand == null)) {
      return false;
    }
    if ((occupations.contains('employed') ||
            occupations.contains('self_employed')) &&
        (a.workSector == null || a.monthlyIncomeBand == null)) {
      return false;
    }
    if (occupations.contains('employed') &&
        (a.companyLevel == null ||
            (a.roleInCompany?.trim().isNotEmpty ?? false) == false)) {
      return false;
    }
    if (occupations.contains('unemployed') &&
        (a.hadJobBefore == null ||
            a.lookingForWork == null ||
            (a.hadJobBefore == true && a.pastWorkSector == null))) {
      return false;
    }
    return true;
  }
}
