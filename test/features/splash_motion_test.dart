import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/app.dart';
import 'package:iqly_mobile/core/motion.dart';
import 'package:iqly_mobile/core/session.dart';
import 'package:iqly_mobile/core/system_ui.dart';
import 'package:iqly_mobile/data/demo_data.dart';
import 'package:iqly_mobile/data/repository.dart';
import 'package:iqly_mobile/features/entry/landing_screen.dart';
import 'package:iqly_mobile/features/onboarding/welcome_screen.dart';
import 'package:iqly_mobile/features/splash/splash_screen.dart';
import 'package:iqly_mobile/ui/brand_logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ms = Duration(milliseconds: 1);
const _size = Size(390, 844);
const _top = 54.0;

/// The wordmark's resting centre: 400 of 844, where the native launch screen
/// draws it.
const Offset _start = Offset(195, 400);

double _eio(double t) => IqCurves.easeInOut.transform(t);

Future<void> _launch(
  WidgetTester tester, {
  bool signedIn = false,
  bool reduced = false,
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: _top, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: _top, bottom: 34);
  addTearDown(tester.view.reset);
  if (reduced) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  SharedPreferences.setMockInitialValues({
    if (signedIn) 'session.signedIn': true,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        repositoryProvider.overrideWithValue(DemoRepository(DemoData())),
      ],
      child: const IqlyApp(),
    ),
  );
}

/// The splash's own wordmark, while the splash is on screen.
Finder get _splashLogo => find
    .descendant(
      of: find.byType(SplashScreen),
      matching: find.byType(IqBrandLogo),
    )
    .first;

Rect _wordmark(WidgetTester tester) => tester.getRect(_splashLogo);

/// The splash's cream and ink files, in that order, once the swap has begun.
Finder _files(int at) => find
    .descendant(
      of: find.byType(SplashScreen),
      matching: find.byType(IqBrandLogo),
    )
    .at(at);

double _opacityAbove(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  for (final widget in tester.widgetList(
    find.ancestor(
      of: finder,
      matching: find.byWidgetPredicate(
        (w) => w is FadeTransition || w is Opacity,
      ),
    ),
  )) {
    opacity *= widget is FadeTransition
        ? widget.opacity.value
        : (widget as Opacity).opacity;
  }
  return opacity;
}

/// The status bar style the app asks for: the top annotation under the
/// status bar, as the engine reads it.
SystemUiOverlayStyle? _statusBar(WidgetTester tester) => tester
    .binding
    .renderViews
    .first
    .debugLayer!
    .find<SystemUiOverlayStyle>(const Offset(195, _top));

void main() {
  group('signed out: the wordmark hand-off (spec 6.1)', () {
    testWidgets('the wordmark stands where the native splash drew it', (
      tester,
    ) async {
      await _launch(tester);
      await tester.pump();
      expect(_wordmark(tester).center, _start);
      expect(_wordmark(tester).width, 210);
      expect(_wordmark(tester).height, 52);
      await tester.pump(_ms * 300);
      expect(_wordmark(tester).center, _start);
      await tester.pump(_ms * 300);
      expect(_wordmark(tester).center, _start);
    });

    testWidgets('halfway into the hand-off it has eased halfway onto the '
        'landing logo and halfway to the ink file', (tester) async {
      await _launch(tester);
      await tester.pump();
      await tester.pump(_ms * 800);
      final t = _eio(0.5);
      final logoHeight = LandingScreen.logoWidth * 52 / 210;
      final landing = _top + LandingScreen.logoTop + logoHeight / 2;
      expect(
        _wordmark(tester).center.dy,
        closeTo(400 + (landing - 400) * t, 0.01),
      );
      expect(_wordmark(tester).width, closeTo(210 - 90 * t, 0.01));
      expect(_opacityAbove(tester, _files(0)), closeTo(1 - t, 0.001));
      expect(_opacityAbove(tester, _files(1)), closeTo(t, 0.001));
    });

    testWidgets(
      'the status bar turns dark 200 into the hand-off and the landing takes '
      'over at 400',
      (tester) async {
        await _launch(tester);
        await tester.pump();
        await tester.pump(_ms * 600);
        expect(_statusBar(tester), IqSystemUi.ink);
        await tester.pump(_ms * 150);
        expect(_statusBar(tester), IqSystemUi.ink);
        await tester.pump(_ms * 100);
        expect(_statusBar(tester), IqSystemUi.paper);
        await tester.pump(_ms * 150);
        final logos = find.byType(IqBrandLogo);
        final splashLogo = tester.getRect(logos.last);
        expect(splashLogo.width, closeTo(LandingScreen.logoWidth, 0.5));
        expect(splashLogo.top, closeTo(_top + LandingScreen.logoTop, 0.5));

        await tester.pump(_ms);
        await tester.pump();
        await tester.pump();
        expect(find.byType(LandingScreen), findsOneWidget);
        expect(find.byType(SplashScreen), findsNothing);
        final landingLogo = tester.getRect(find.byType(IqBrandLogo));
        expect(landingLogo.left, closeTo(splashLogo.left, 0.5));
        expect(landingLogo.top, closeTo(splashLogo.top, 0.5));
        expect(landingLogo.width, closeTo(splashLogo.width, 0.5));
        expect(_opacityAbove(tester, find.byType(IqBrandLogo)), 1);
      },
    );
  });

  testWidgets('reduced motion: nothing travels, then a dissolve', (
    tester,
  ) async {
    await _launch(tester, reduced: true);
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(_ms * 200);
      expect(_wordmark(tester).center, _start);
    }
    await tester.pump();
    expect(find.byType(LandingScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets(
    'signed in mid first run: Welcome dissolves in 400 under a light status '
    'bar until 200 in',
    (tester) async {
      await _launch(tester, signedIn: true);
      await tester.pump();
      await tester.pump(_ms * 600);
      await tester.pump();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.pump(_ms * 100);
      expect(_statusBar(tester), IqSystemUi.ink);
      final welcome = _opacityAbove(tester, find.byType(WelcomeScreen));
      expect(welcome, inExclusiveRange(0, 1));
      await tester.pump(_ms * 150);
      expect(_statusBar(tester), IqSystemUi.paper);
      await tester.pump(_ms * 200);
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(_statusBar(tester), IqSystemUi.paper);
    },
  );
}
