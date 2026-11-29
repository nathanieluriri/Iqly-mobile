import '../../core/flags.dart';
import '../../data/onboarding_service.dart';
import 'onboarding_draft.dart';

typedef _Next = OnboardingStep? Function(OnboardingProfile answers);

/// First run as a state machine (owner, 16 Oct). Each step names the one
/// after it from the answers so far, and the rest (the path, Back, Resume,
/// the steps left, which answers are kept) follows from that one table, so
/// changing the order is a change to a table.
///
/// [byOccupation] forks after About you: a student says where they study,
/// anyone else what their work is, and someone who has not said what they
/// do is asked neither; then everyone says where they live. Every path opens
/// on the gender step. [classic] is the
/// order before the fork, where everyone gives an education. The app walks
/// [current], which Flags.onboardingByOccupation picks.
class OnboardingFlow {
  const OnboardingFlow._(this._next);

  static final byOccupation = OnboardingFlow._({
    OnboardingStep.gender: (_) => OnboardingStep.aboutYou,
    OnboardingStep.aboutYou: (a) {
      if (a.occupations.contains('student'))
        return OnboardingStep.whereYouStudied;
      if (_needsWork(a)) return OnboardingStep.yourWork;
      return OnboardingStep.whereYouLive;
    },
    OnboardingStep.whereYouStudied: (a) =>
        _needsWork(a) ? OnboardingStep.yourWork : OnboardingStep.whereYouLive,
    OnboardingStep.yourWork: (_) => OnboardingStep.whereYouLive,
    OnboardingStep.whereYouLive: (_) => OnboardingStep.whatYouLike,
    OnboardingStep.whatYouLike: (_) => OnboardingStep.declaration,
    OnboardingStep.declaration: (_) => null,
  });

  static final classic = OnboardingFlow._({
    OnboardingStep.gender: (_) => OnboardingStep.aboutYou,
    OnboardingStep.aboutYou: (_) => OnboardingStep.whereYouLive,
    OnboardingStep.whereYouLive: (_) => OnboardingStep.whereYouStudied,
    OnboardingStep.whereYouStudied: (a) =>
        _needsWork(a) ? OnboardingStep.yourWork : OnboardingStep.whatYouLike,
    OnboardingStep.yourWork: (_) => OnboardingStep.whatYouLike,
    OnboardingStep.whatYouLike: (_) => OnboardingStep.declaration,
    OnboardingStep.declaration: (_) => null,
  });

  /// Whether first run asks for a gender (health's `genderRequired`, and
  /// the preview). The app keeps it in step with [genderAskedProvider].
  static bool askGender = true;

  static OnboardingFlow get current =>
      Flags.onboardingByOccupation ? byOccupation : classic;

  final Map<OnboardingStep, _Next> _next;

  /// The step after [from], or null when [from] is the last.
  OnboardingStep? next(OnboardingStep from, OnboardingProfile answers) =>
      _next[from]?.call(answers);

  /// The steps these answers walk, first to last.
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

  /// The step before [step] on the path, or null for the first.
  OnboardingStep? previous(OnboardingStep step, OnboardingProfile answers) {
    final steps = path(answers);
    final at = steps.indexOf(step);
    return at > 0 ? steps[at - 1] : null;
  }

  OnboardingStep? firstUnanswered(OnboardingProfile answers) =>
      path(answers).where((s) => !answered(s, answers)).firstOrNull;

  /// The step mark's parts that still have a step to answer.
  int partsLeft(OnboardingProfile answers) => {
    for (final step in path(answers))
      if (!answered(step, answers)) step.mark,
  }.length;

  /// The same answers without those this path never asks, so nothing is
  /// kept or sent that was not asked.
  OnboardingProfile tidy(OnboardingProfile answers) {
    final steps = path(answers);
    return answers.keeping(
      keepStudy: steps.contains(OnboardingStep.whereYouStudied),
      keepWork: steps.contains(OnboardingStep.yourWork),
    );
  }

  static bool answered(OnboardingStep step, OnboardingProfile a) =>
      switch (step) {
        OnboardingStep.gender => !askGender || a.gender != null,
        OnboardingStep.aboutYou =>
          a.occupations.isNotEmpty &&
              isAdult(a.dateOfBirth) &&
              a.phone.trim().length >= 7 &&
              a.stateOfOrigin != null &&
              a.education != null,
        OnboardingStep.whereYouStudied =>
          a.education != null &&
              (!a.occupations.contains('student') ||
                  (a.university?.trim().isNotEmpty ?? false)),
        OnboardingStep.yourWork => workAnswered(a),
        OnboardingStep.whereYouLive =>
          a.state != null && a.city.trim().isNotEmpty,
        OnboardingStep.whatYouLike =>
          OnboardingDraft.interestsComplete(a) && a.heardAbout != null,
        OnboardingStep.declaration => a.termsAccepted,
      };

  static const otherSector = 'other';

  static bool _needsWork(OnboardingProfile a) => a.occupations.any(
    (occupation) => const {
      'entrepreneur',
      'employed',
      'self_employed',
      'unemployed',
    }.contains(occupation),
  );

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
