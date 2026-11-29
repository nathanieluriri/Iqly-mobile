import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/transitions.dart';
import '../../data/reference_data.dart';
import '../../router.dart';
import 'about_you_screen.dart';
import 'add_university_screen.dart';
import 'city_screen.dart';
import 'declaration_screen.dart';
import 'done_screen.dart';
import 'gender_screen.dart';
import 'onboarding_draft.dart';
import 'onboarding_questions.dart';
import 'personal_details_screen.dart';
import 'resume_screen.dart';
import 'welcome_screen.dart';
import 'what_you_like_screen.dart';
import 'where_you_live_screen.dart';
import 'where_you_studied_screen.dart';
import 'your_work_screen.dart';

final onboardingRoutes = <RouteBase>[
  _handoff(Routes.onboarding, const WelcomeScreen()),
  _handoff(Routes.onboardingResume, const ResumeScreen()),
  _push(Routes.onboardingGender, const GenderScreen()),
  _push(Routes.onboardingAboutYou, const AboutYouScreen()),
  _push(Routes.onboardingPersonalDetails, const PersonalDetailsScreen()),
  _push(
    Routes.onboardingEducation,
    OnboardingOptionScreen(
      step: OnboardingStep.education,
      title: 'Education',
      label: 'Highest education level',
      options: (_) => Reference.education,
      selected: (profile) => profile.education,
      onPicked: (draft, value) => draft.setEducation(value),
    ),
  ),
  _push(Routes.onboardingWhereYouStudied, const WhereYouStudiedScreen()),
  _push(Routes.onboardingYourWork, const YourWorkScreen()),
  _push(
    Routes.onboardingWorkIndustry,
    OnboardingChoiceScreen(
      step: OnboardingStep.workIndustry,
      title: 'Industry of work',
      caption: 'Pick one',
      options: Reference.sectors,
      selected: (profile) => profile.workSector,
      onPicked: (draft, value) => draft.setWorkSector(value),
    ),
  ),
  _push(
    Routes.onboardingCompanyLevel,
    OnboardingOptionScreen(
      step: OnboardingStep.companyLevel,
      title: 'Level in company',
      label: 'Level in company',
      options: (_) => Reference.companyLevels,
      selected: (profile) => profile.companyLevel,
      onPicked: (draft, value) => draft.setCompanyLevel(value),
    ),
  ),
  _push(
    Routes.onboardingRole,
    OnboardingTextScreen(
      step: OnboardingStep.roleInCompany,
      title: 'Role in company',
      label: 'Role in company',
      value: (profile) => profile.roleInCompany ?? '',
      onChanged: (draft, value) => draft.setRoleInCompany(value),
    ),
  ),
  _push(
    Routes.onboardingIncome,
    OnboardingOptionScreen(
      step: OnboardingStep.incomeBand,
      title: 'Monthly income band',
      label: 'Monthly income band',
      options: (_) => Reference.monthlyIncomeBands,
      selected: (profile) => profile.monthlyIncomeBand,
      onPicked: (draft, value) => draft.setMonthlyIncomeBand(value),
    ),
  ),
  _push(
    Routes.onboardingJobHistory,
    OnboardingChoiceScreen(
      step: OnboardingStep.jobHistory,
      title: 'Have you had a job before?',
      caption: 'Pick one',
      options: yesNoOptions,
      selected: (profile) => switch (profile.hadJobBefore) {
        true => 'yes',
        false => 'no',
        null => null,
      },
      onPicked: (draft, value) => draft.setHadJobBefore(value == 'yes'),
    ),
  ),
  _push(
    Routes.onboardingPastWork,
    OnboardingChoiceScreen(
      step: OnboardingStep.pastWork,
      title: 'Past industry of work',
      caption: 'Pick one',
      options: Reference.sectors,
      selected: (profile) => profile.pastWorkSector,
      onPicked: (draft, value) => draft.setPastWorkSector(value),
    ),
  ),
  _push(
    Routes.onboardingLookingForWork,
    OnboardingChoiceScreen(
      step: OnboardingStep.lookingForWork,
      title: 'Are you looking for work?',
      caption: 'Pick one',
      options: yesNoOptions,
      selected: (profile) => switch (profile.lookingForWork) {
        true => 'yes',
        false => 'no',
        null => null,
      },
      onPicked: (draft, value) => draft.setLookingForWork(value == 'yes'),
    ),
  ),
  _push(
    Routes.onboardingCountry,
    OnboardingOptionScreen(
      step: OnboardingStep.country,
      title: 'Country',
      label: 'Country',
      sheetTitle: 'Country',
      searchLabel: 'Search countries',
      options: (_) => [
        for (final entry in Reference.countries.entries)
          RefOption(entry.key, entry.value),
      ],
      selected: (profile) => profile.country,
      onPicked: (draft, value) => draft.setCountry(value),
    ),
  ),
  _push(Routes.onboardingWhereYouLive, const WhereYouLiveScreen()),
  _push(Routes.onboardingCity, const CityScreen()),
  GoRoute(
    path: Routes.onboardingAddUniversity,
    pageBuilder: (context, state) => pushPage(
      state,
      AddUniversityScreen(initialName: state.extra as String? ?? ''),
    ),
  ),
  _push(Routes.onboardingWhatYouLike, const WhatYouLikeScreen()),
  _push(
    Routes.onboardingHeardAbout,
    OnboardingChoiceScreen(
      step: OnboardingStep.heardAbout,
      title: 'How did you hear about iQLY?',
      caption: 'Pick one',
      options: Reference.heardAbout,
      selected: (profile) => profile.heardAbout,
      onPicked: (draft, value) => draft.setHeardAbout(value),
    ),
  ),
  _push(Routes.onboardingDeclaration, const DeclarationScreen()),
  _handoff(Routes.onboardingDone, const DoneScreen()),
];

GoRoute _push(String path, Widget screen) => GoRoute(
  path: path,
  pageBuilder: (context, state) => pushPage(state, screen),
);

GoRoute _handoff(String path, Widget screen) => GoRoute(
  path: path,
  pageBuilder: (context, state) => handoffPage(state, screen),
);
