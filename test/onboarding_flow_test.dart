import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/app.dart';
import 'package:iqly_mobile/core/motion.dart';
import 'package:iqly_mobile/core/session.dart';
import 'package:iqly_mobile/data/demo_data.dart';
import 'package:iqly_mobile/data/models.dart';
import 'package:iqly_mobile/data/onboarding_service.dart';
import 'package:iqly_mobile/data/repository.dart';
import 'package:iqly_mobile/features/discover/home_screen.dart';
import 'package:iqly_mobile/features/entry/notifications_ask_screen.dart';
import 'package:iqly_mobile/features/onboarding/about_you_screen.dart';
import 'package:iqly_mobile/features/onboarding/add_university_screen.dart';
import 'package:iqly_mobile/features/onboarding/city_screen.dart';
import 'package:iqly_mobile/features/onboarding/declaration_screen.dart';
import 'package:iqly_mobile/features/onboarding/done_screen.dart';
import 'package:iqly_mobile/features/onboarding/gender_screen.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_sheets.dart';
import 'package:iqly_mobile/features/onboarding/personal_details_screen.dart';
import 'package:iqly_mobile/features/onboarding/resume_screen.dart';
import 'package:iqly_mobile/features/onboarding/welcome_screen.dart';
import 'package:iqly_mobile/features/onboarding/what_you_like_screen.dart';
import 'package:iqly_mobile/features/onboarding/where_you_live_screen.dart';
import 'package:iqly_mobile/features/onboarding/where_you_studied_screen.dart';
import 'package:iqly_mobile/features/onboarding/your_work_screen.dart';
import 'package:iqly_mobile/ui/button.dart';
import 'package:iqly_mobile/ui/option_row.dart';

import 'package:shared_preferences/shared_preferences.dart';

class _RecordingService implements OnboardingService {
  OnboardingProfile? saved;

  @override
  Future<void> saveProfile(
    OnboardingProfile profile, {
    bool skipped = false,
  }) async => saved = profile;
}

/// No brief is open to everyone.
class _NothingOpen extends DemoRepository {
  _NothingOpen() : super(DemoData());

  @override
  Future<List<Brief>> briefs({BriefsLoad load = BriefsLoad.any}) async =>
      const [];
}

Future<(SharedPreferences, _RecordingService)> _launch(
  WidgetTester tester, {
  Map<String, Object?>? draft,
  IqlyRepository? repository,
}) async {
  SharedPreferences.setMockInitialValues({
    'session.signedIn': true,
    if (draft != null) 'onboarding.draft': jsonEncode(draft),
  });
  final prefs = await SharedPreferences.getInstance();
  final service = _RecordingService();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        onboardingServiceProvider.overrideWithValue(service),
        repositoryProvider.overrideWithValue(
          repository ?? DemoRepository(DemoData()),
        ),
      ],
      child: const IqlyApp(),
    ),
  );
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  return (prefs, service);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps and lets the next page land without waiting for stillness: Done's
/// confetti keeps falling.
Future<void> _land(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Whether the step's primary button (Continue, Finish) is on.
bool _nextOn(WidgetTester tester) => !tester
    .widget<IqButton>(
      find.byWidgetPredicate(
        (w) => w is IqButton && w.kind == IqButtonKind.primary,
      ),
    )
    .disabled;

const _aboutYou = {
  'occupation': 'student',
  'dateOfBirth': '2004-03-12T00:00:00.000',
};

const _details = {..._aboutYou, 'gender': 'female', 'phone': '+2348030000000'};

/// Picks a state of residence: the pick closes the sheet.
Future<void> _pickState(WidgetTester tester, String state) async {
  await tester.enterText(find.byType(TextField).last, state);
  await tester.pumpAndSettle();
  await _tap(
    tester,
    find.descendant(
      of: find.byType(IqOptionRow),
      matching: find.text(state, findRichText: true),
    ),
  );
}

/// Welcome's Start, then the gender step, which has no Skip for now.
Future<void> _start(WidgetTester tester) async {
  await _tap(tester, find.text('Start'));
  await _tap(tester, find.text('Female'));
  await _tap(tester, find.text('Continue'));
}

bool _buttonOn(WidgetTester tester, String label) =>
    !tester.widget<IqButton>(find.widgetWithText(IqButton, label)).disabled;

void main() {
  setUp(() => EditableText.debugDeterministicCursor = true);
  tearDown(() => EditableText.debugDeterministicCursor = false);

  testWidgets('first run walks Welcome to Done and the notifications ask', (
    tester,
  ) async {
    final (prefs, service) = await _launch(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);

    await _tap(tester, find.text('Start'));
    expect(find.byType(GenderScreen), findsOneWidget);
    expect(find.text('Skip for now'), findsNothing);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Prefer not to say'));
    await _tap(tester, find.text('Continue'));
    expect(find.byType(AboutYouScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Student'));
    expect(_nextOn(tester), isTrue);
    await _tap(tester, find.text('Continue'));

    expect(find.byType(PersonalDetailsScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await tester.enterText(find.byType(TextField), '+234 803 000 0000');
    await tester.pumpAndSettle();
    expect(find.text('803 000 0000'), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Select…'));
    await _tap(tester, find.text('Use this'));
    expect(_nextOn(tester), isTrue);
    await _tap(tester, find.text('Continue'));

    await _tap(tester, find.text('Select…'));
    await _tap(tester, find.text('HND / BSc'));
    await _tap(tester, find.text('Continue'));

    expect(find.byType(WhereYouStudiedScreen), findsOneWidget);
    expect(find.text('Where do you study?'), findsOneWidget);
    await _tap(tester, find.text('Search institutions'));
    expect(find.byType(UniversitySheet), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Lag');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('University of Lagos'));
    await _tap(tester, find.text('Use this'));

    expect(find.text('Nigeria'), findsOneWidget);
    await _tap(tester, find.text('Continue'));
    expect(find.byType(WhereYouLiveScreen), findsOneWidget);
    await _tap(tester, find.text('Select…'));
    await _pickState(tester, 'Lagos');
    await _tap(tester, find.text('Continue'));
    expect(find.byType(CityScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Select city'));
    expect(find.byType(CitySheet), findsOneWidget);
    await _tap(tester, find.text('Ikeja'));
    await _tap(tester, find.text('Use this'));
    expect(find.byType(CitySheet), findsNothing);
    expect(find.text('Ikeja'), findsOneWidget);
    await _tap(tester, find.text('Continue'));

    expect(find.byType(WhatYouLikeScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Marketing & advertising'));
    expect(_nextOn(tester), isTrue);
    await _tap(tester, find.text('Finance & fintech'));
    await _tap(tester, find.text('Continue'));

    await _tap(tester, find.text('YouTube'));
    await _tap(tester, find.text('Continue'));

    expect(find.byType(DeclarationScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.byType(Checkbox));
    expect(_nextOn(tester), isTrue);
    await _land(tester, find.text('Continue'));

    expect(find.byType(DoneScreen), findsOneWidget);
    expect(find.text('Nice one, Adaeze'), findsOneWidget);
    expect(prefs.getBool('session.onboardingDone'), isTrue);
    expect(service.saved?.gender, 'prefer_not_to_say');
    expect(service.saved?.occupation, 'student');
    expect(service.saved?.dateOfBirth, isNotNull);
    expect(service.saved?.state, 'Lagos');
    expect(service.saved?.city, 'Ikeja');
    expect(service.saved?.phone, '803 000 0000');
    expect(service.saved?.heardAbout, 'youtube');
    expect(service.saved?.termsAccepted, isTrue);
    expect(service.saved?.education, 'hnd_bsc');
    expect(service.saved?.university, 'University of Lagos');
    expect(service.saved?.sector, isNull);
    expect(service.saved?.interests, [
      'marketing_advertising',
      'finance_fintech',
    ]);

    await _land(tester, find.text('Go to Discover'));
    expect(find.byType(NotificationsAskScreen), findsOneWidget);
  });

  testWidgets('with no brief open to everyone, finishing skips Done for '
      'the notifications ask', (tester) async {
    final (prefs, _) = await _launch(tester, repository: _NothingOpen());
    await _start(tester);
    await _tap(tester, find.text('Skip for now'));

    expect(find.byType(DoneScreen), findsNothing);
    expect(find.byType(NotificationsAskScreen), findsOneWidget);
    expect(prefs.getBool('session.onboardingDone'), isTrue);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a student says where they study next; anyone else what '
      'their work is, and a change of mind drops the other answer', (
    tester,
  ) async {
    final (prefs, service) = await _launch(
      tester,
      draft: {
        ..._details,
        'occupation': 'employed',
        'education': 'hnd_bsc',
        'lastStep': 'aboutYou',
      },
    );
    Map<String, Object?> saved() =>
        jsonDecode(prefs.getString('onboarding.draft')!)
            as Map<String, Object?>;
    Future<void> onward() async {
      for (var i = 0; i < 3; i++) {
        await _tap(tester, find.text('Continue'));
      }
    }

    Future<void> back(int steps) async {
      for (var i = 0; i < steps; i++) {
        await _tap(tester, find.bySemanticsLabel('Back'));
      }
      expect(find.byType(AboutYouScreen), findsOneWidget);
    }

    await _tap(tester, find.text('Continue'));
    expect(find.byType(AboutYouScreen), findsOneWidget);
    await onward();
    expect(find.byType(YourWorkScreen), findsOneWidget);
    expect(find.text('Which sector do you work in?'), findsOneWidget);
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Banking & finance'));
    expect(_nextOn(tester), isTrue);
    expect(saved()['workSector'], 'finance');
    await back(3);

    await _tap(tester, find.text('Employed'));
    expect(_nextOn(tester), isFalse);
    await _tap(tester, find.text('Student'));
    expect(saved()['workSector'], isNull);
    await onward();
    expect(find.byType(WhereYouStudiedScreen), findsOneWidget);
    expect(find.text('Search institutions'), findsOneWidget);
    await back(3);

    await _tap(tester, find.text('Student'));
    await _tap(tester, find.text('Entrepreneur'));
    await onward();
    expect(find.text('What does your business do?'), findsOneWidget);
    await _tap(tester, find.text('Other'));
    expect(_nextOn(tester), isTrue);
    await _land(tester, find.text('Skip for now'));
    expect(service.saved?.occupation, 'entrepreneur');
    expect(service.saved?.businessSector, 'other');
    expect(service.saved?.workSector, isNull);
    expect(service.saved?.education, 'hnd_bsc');
    expect(service.saved?.university, isNull);
  });

  testWidgets('a tap on the step puts the phone keypad away, so Continue '
      'can be reached', (tester) async {
    await _launch(tester, draft: {..._details, 'lastStep': 'personalDetails'});
    await _tap(tester, find.text('Continue'));
    expect(find.byType(PersonalDetailsScreen), findsOneWidget);
    await tester.showKeyboard(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Personal details'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('under 18 is blocked on Personal details (480:20079)', (
    tester,
  ) async {
    await _launch(
      tester,
      draft: {
        ..._details,
        'dateOfBirth': '2012-01-01T00:00:00.000',
        'lastStep': 'personalDetails',
      },
    );
    await _tap(tester, find.text('Continue'));
    expect(find.byType(PersonalDetailsScreen), findsOneWidget);
    expect(find.text(AboutYouScreen.underAge), findsOneWidget);
    expect(_nextOn(tester), isFalse);
  });

  testWidgets('Add my university opens the one-field page and the typed name '
      'comes back as the university (480:20477)', (tester) async {
    await _launch(
      tester,
      draft: {
        ..._aboutYou,
        'state': 'Lagos',
        'city': 'Ikeja',
        'education': 'hnd_bsc',
        'lastStep': 'whereYouStudied',
      },
    );
    await _tap(tester, find.text('Continue'));
    expect(find.byType(WhereYouStudiedScreen), findsOneWidget);
    await _tap(tester, find.text('Search institutions'));
    await tester.enterText(find.byType(TextField), 'Caleb University');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Add my university'));
    expect(find.byType(AddUniversityScreen), findsOneWidget);
    expect(find.text('Caleb University'), findsOneWidget);
    await _tap(tester, find.text('Add it'));
    expect(find.byType(WhereYouStudiedScreen), findsOneWidget);
    expect(find.text('Caleb University'), findsOneWidget);
  });

  testWidgets('reopening mid-flow lands on Resume', (tester) async {
    await _launch(
      tester,
      draft: {'occupation': 'student', 'lastStep': 'whereYouLive'},
    );
    expect(find.byType(ResumeScreen), findsOneWidget);
    expect(find.text('Next: Where you live'), findsOneWidget);
    await _tap(tester, find.text('Continue'));
    expect(find.byType(WhereYouLiveScreen), findsOneWidget);
  });

  testWidgets('Start over clears the answers', (tester) async {
    await _launch(tester, draft: {..._aboutYou, 'lastStep': 'whereYouLive'});
    await _tap(tester, find.text('Start over'));
    expect(find.byType(GenderScreen), findsOneWidget);
    expect(_nextOn(tester), isFalse);
  });

  testWidgets('Skip for now lands on Discover with the setup nudge', (
    tester,
  ) async {
    await _launch(tester);
    await _tap(tester, find.text('Skip for now'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Finish setting up'), findsOneWidget);
    await _tap(tester, find.text('Finish setting up'));
    expect(find.byType(GenderScreen), findsOneWidget);
  });

  testWidgets('Skip for now on a step ends first run with what was answered', (
    tester,
  ) async {
    final (prefs, service) = await _launch(tester);
    await _start(tester);
    await _tap(tester, find.text('Student'));
    await _tap(tester, find.text('Continue'));
    expect(find.byType(PersonalDetailsScreen), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.byType(AboutYouScreen), findsOneWidget);
    await _tap(tester, find.text('Continue'));
    await _land(tester, find.text('Skip for now'));
    expect(find.byType(DoneScreen), findsOneWidget);
    expect(prefs.getBool('session.onboardingDone'), isTrue);
    expect(service.saved?.gender, 'female');
    expect(service.saved?.occupation, 'student');
  });

  group('city', () {
    Future<SharedPreferences> openCity(
      WidgetTester tester,
      Map<String, Object?> draft,
    ) async {
      final (prefs, _) = await _launch(
        tester,
        draft: {..._aboutYou, 'lastStep': 'city', ...draft},
      );
      await _tap(tester, find.text('Continue'));
      expect(find.byType(CityScreen), findsOneWidget);
      return prefs;
    }

    Map<String, Object?> saved(SharedPreferences prefs) =>
        jsonDecode(prefs.getString('onboarding.draft')!)
            as Map<String, Object?>;

    Finder sheetList(Type sheet) => find.descendant(
      of: find.descendant(
        of: find.byType(sheet),
        matching: find.byType(ListView),
      ),
      matching: find.byType(Scrollable),
    );

    testWidgets('with no state, CITY asks for the state, then the city', (
      tester,
    ) async {
      final prefs = await openCity(tester, {});
      await _tap(tester, find.text('Select city'));
      expect(find.byType(OptionSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(OptionSheet),
          matching: find.text('State'),
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Lagos'),
        200,
        scrollable: sheetList(OptionSheet),
      );
      await _tap(tester, find.text('Lagos'));
      expect(saved(prefs)['state'], 'Lagos');

      expect(find.byType(OptionSheet), findsNothing);
      expect(find.byType(CitySheet), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Yaba'),
        200,
        scrollable: sheetList(CitySheet),
      );
      await _tap(tester, find.text('Yaba'));
      await _tap(tester, find.text('Use this'));
      expect(find.text('Yaba'), findsOneWidget);
      expect(saved(prefs)['city'], 'Yaba');
      expect(_nextOn(tester), isTrue);
    });

    testWidgets('a city the list does not have is added as typed', (
      tester,
    ) async {
      final prefs = await openCity(tester, {'state': 'Lagos'});
      await _tap(tester, find.text('Select city'));

      expect(_buttonOn(tester, 'Add my city'), isFalse);
      await tester.enterText(find.byType(TextField).last, 'ikeja');
      await tester.pumpAndSettle();
      expect(find.text('Ikeja'), findsOneWidget);
      expect(_buttonOn(tester, 'Add my city'), isFalse);

      await tester.enterText(find.byType(TextField).last, ' Ilupeju ');
      await tester.pumpAndSettle();
      expect(find.text('No city found.'), findsOneWidget);
      expect(_buttonOn(tester, 'Add my city'), isTrue);
      await _tap(tester, find.text('Add my city'));

      expect(find.byType(CitySheet), findsNothing);
      expect(find.text('Ilupeju'), findsOneWidget);
      expect(saved(prefs)['city'], 'Ilupeju');
    });

    testWidgets('a saved free-text city stays until the state changes', (
      tester,
    ) async {
      final (prefs, _) = await _launch(
        tester,
        draft: {
          ..._aboutYou,
          'state': 'Lagos',
          'city': 'Ilupeju',
          'lastStep': 'whereYouLive',
        },
      );
      await _tap(tester, find.text('Continue'));
      expect(find.byType(WhereYouLiveScreen), findsOneWidget);

      await _tap(tester, find.text('Lagos'));
      await _pickState(tester, 'Lagos');
      expect(find.byType(OptionSheet), findsNothing);
      expect(saved(prefs)['city'], 'Ilupeju');

      await _tap(tester, find.text('Lagos'));
      await _pickState(tester, 'Ogun');
      expect(saved(prefs)['state'], 'Ogun');
      expect(saved(prefs)['city'], '');
      await _tap(tester, find.text('Continue'));
      expect(find.text('Select city'), findsOneWidget);
      expect(_nextOn(tester), isFalse);
    });

    testWidgets('reduced motion: the sheet and the values arrive in place', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await openCity(tester, {'state': 'Lagos'});
      await tester.tap(find.text('Select city'));
      // The sheet route's first frame lays out offstage for heroes.
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(find.byType(CitySheet)).dy, 120);

      await tester.tap(find.text('Ikeja'));
      await tester.pump();
      await tester.tap(find.text('Use this'));
      await tester.pump();
      await tester.pump(IqDurations.crossfade);
      expect(find.byType(CitySheet), findsNothing);
      expect(find.text('Select city'), findsNothing);
      expect(find.text('Ikeja'), findsOneWidget);
    });
  });
}
