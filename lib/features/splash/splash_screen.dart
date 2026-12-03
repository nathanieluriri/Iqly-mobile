import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/backend.dart';
import '../../core/motion.dart';
import '../../core/session.dart';
import '../../core/system_ui.dart';
import '../../core/transitions.dart';
import '../../core/updates.dart';
import '../../data/app_config.dart';
import '../../router.dart';
import '../../theme/theme.dart';
import '../../ui/brand_logo.dart';
import '../entry/landing_screen.dart';
import '../onboarding/onboarding_draft.dart';

/// Boot splash: the iQLY wordmark on brand dark, standing where the native
/// launch screen drew it, holding while the version and health checks answer.
/// There is no build-up and no second logo; the wordmark Flutter paints is the
/// wordmark the platform already painted.
///
/// Motion (MOTION-SPEC 6.1, 3.9), one controller, ease in and out: the
/// wordmark holds 600, then the hand-off, 400. Signed out, it travels onto the
/// landing logo while the paper comes up and the cream file gives way to the
/// ink one, and the landing takes over with no transition; signed in or mid
/// onboarding (and under reduced motion), the next screen dissolves in. Either
/// way the status bar turns dark 200 into the hand-off.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// Written by the launches that had the light-up and seeded by the tests
  /// that skip past it. Nothing reads it now, so it is only inert state.
  static const litKey = 'splash.lit';

  /// Where the wordmark stands on a [size] screen, for a screen that takes it
  /// over.
  static Rect wordmarkRect(Size size) => Rect.fromCenter(
    center: Offset(
      size.width / 2,
      size.height * _Frame.wordmarkCentreY / _Frame.frame,
    ),
    width: _Frame.wordmarkWidth,
    height: _Frame.wordmarkHeight,
  );

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late _Timeline _timeline;
  bool _started = false;
  bool _handedOff = false;
  bool _holding = false;
  bool _landed = false;
  OverlayEntry? _statusHold;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _timeline = _Timeline(
      lockup:
          !MediaQuery.disableAnimationsOf(context) &&
          !ref.read(sessionProvider).signedIn,
    );
    _clock
      ..duration = _timeline.total
      ..addListener(_onTick)
      ..forward();
    unawaited(ref.read(updatesProvider.notifier).check());
    final config = ref.read(appConfigProvider.notifier);
    unawaited(
      ref.read(backendProvider.notifier).check().whenComplete(config.refresh),
    );
  }

  Duration get _now => _timeline.total * _clock.value;

  void _onTick() {
    final now = _now;
    if (!_handedOff && now >= _timeline.handoff) _handOff();
    if (_statusHold != null &&
        now >= _timeline.handoff + IqSplashTiming.statusBarAt) {
      _releaseStatusBar();
    }
    if (_timeline.lockup && !_holding && !_landed && _clock.isCompleted) {
      _landed = true;
      context.go(Routes.landing, extra: Arrival.lockup);
    }
  }

  void _handOff() {
    _handedOff = true;
    final updates = ref.read(updatesProvider.notifier);
    final backend = ref.read(backendProvider.notifier);
    if (!updates.checking && !backend.checking) {
      _leave();
      return;
    }
    // The wordmark holds up to 2 s past its own run for the version and
    // health checks, from the hand-off itself whatever frame crossed it;
    // no answer by then opens the app as usual.
    _holding = true;
    _clock
      ..stop()
      ..value =
          _timeline.handoff.inMicroseconds / _timeline.total.inMicroseconds;
    Future.wait([
      updates.settled(UpdatesNotifier.splashWait),
      backend.settled(UpdatesNotifier.splashWait),
    ]).then((_) {
      if (!mounted) return;
      _holding = false;
      _leave();
      if (!_landed) _clock.forward();
    });
  }

  void _leave() {
    unawaited(ref.read(backendProvider.notifier).lock());
    if (ref.read(updatesProvider.notifier).required) {
      _clock.stop();
      _landed = true;
      context.go(
        Routes.update,
        extra: MediaQuery.disableAnimationsOf(context) ? null : Arrival.lockup,
      );
      return;
    }
    if (_timeline.lockup) return;
    final session = ref.read(sessionProvider);
    final String next;
    if (!session.signedIn) {
      next = Routes.landing;
    } else {
      final draft = ref.read(onboardingDraftProvider);
      next = onboardingLaunchRoute(session, draft) ?? Routes.home;
    }
    _holdStatusBar();
    context.go(next, extra: Arrival.splash);
  }

  /// The next screen dissolves in over the splash; this strip keeps the
  /// splash's light status bar above it until 200 in.
  void _holdStatusBar() {
    final top = MediaQuery.paddingOf(context).top;
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: top + 1,
        child: const IgnorePointer(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: IqSystemUi.ink,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    _statusHold = entry;
  }

  void _releaseStatusBar() {
    final entry = _statusHold;
    _statusHold = null;
    entry
      ?..remove()
      ..dispose();
  }

  @override
  void dispose() {
    final entry = _statusHold;
    _statusHold = null;
    if (entry != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        entry
          ..remove()
          ..dispose();
      });
    }
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, _) {
        final frame = _timeline.frameAt(_now, media.size, media.padding.top);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: frame.darkStatusBar ? IqSystemUi.paper : IqSystemUi.ink,
          child: Scaffold(
            backgroundColor: Color.lerp(
              IqColors.brandDark,
              IqColors.bg,
              frame.paper,
            ),
            body: Stack(
              children: [
                Positioned(
                  left: frame.wordmarkCentre.dx - _Frame.wordmarkWidth / 2,
                  top: frame.wordmarkCentre.dy - _Frame.wordmarkHeight / 2,
                  width: _Frame.wordmarkWidth,
                  height: _Frame.wordmarkHeight,
                  child: Transform.scale(
                    scale: frame.wordmarkScale,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Opacity(
                          opacity: 1 - frame.inkLogo,
                          child: const IqBrandLogo(tone: IqBrandTone.onDark),
                        ),
                        if (frame.inkLogo > 0)
                          Opacity(
                            opacity: frame.inkLogo,
                            child: const IqBrandLogo(),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// When things happen on this launch's splash.
class _Timeline {
  _Timeline({required this.lockup});

  /// The wordmark travels onto the landing logo rather than a dissolve.
  final bool lockup;

  Duration get handoff => IqSplashTiming.wordmarkHold;

  Duration get total => handoff + IqDurations.handoff;

  static double _progress(Duration now, Duration from, Duration to) =>
      IqCurves.easeInOut.transform(
        ((now - from).inMicroseconds / (to - from).inMicroseconds).clamp(
          0.0,
          1.0,
        ),
      );

  _Frame frameAt(Duration now, Size size, double safeTop) {
    final frame = _Frame.of(size);
    if (!lockup || now < handoff) return frame;
    final at = now - handoff;
    final travel = _progress(at, Duration.zero, IqDurations.handoff);
    final logoHeight =
        LandingScreen.logoWidth * _Frame.wordmarkHeight / _Frame.wordmarkWidth;
    final landing = Offset(
      size.width / 2,
      safeTop + LandingScreen.logoTop + logoHeight / 2,
    );
    return frame.copyWith(
      paper: IqCurves.easeOut.transform(
        (at.inMicroseconds / IqDurations.handoff.inMicroseconds).clamp(0, 1),
      ),
      wordmarkCentre: Offset.lerp(frame.wordmarkCentre, landing, travel),
      wordmarkScale: lerpDouble(
        1,
        LandingScreen.logoWidth / _Frame.wordmarkWidth,
        travel,
      ),
      inkLogo: _progress(
        at,
        IqSplashTiming.logoSwapFrom,
        IqSplashTiming.logoSwapTo,
      ),
      darkStatusBar: at >= IqSplashTiming.statusBarAt,
    );
  }
}

/// Everything the splash draws at one moment, against the real screen;
/// positions come from the 390 x 844 Figma frame. The wordmark stands where
/// the native splash draws it, a little above the middle of the screen, so the
/// boot has no jump.
class _Frame {
  const _Frame({
    required this.wordmarkCentre,
    this.wordmarkScale = 1,
    this.inkLogo = 0,
    this.paper = 0,
    this.darkStatusBar = false,
  });

  static const double frame = 844;
  static const double wordmarkCentreY = 400;
  static const double wordmarkWidth = 210;
  static const double wordmarkHeight = 52;

  final Offset wordmarkCentre;
  final double wordmarkScale;

  /// How far the wordmark has gone from the cream file to the ink one.
  final double inkLogo;

  /// How far the background has gone from brand-dark to paper.
  final double paper;
  final bool darkStatusBar;

  static _Frame of(Size size) => _Frame(
    wordmarkCentre: Offset(
      size.width / 2,
      size.height * wordmarkCentreY / frame,
    ),
  );

  _Frame copyWith({
    Offset? wordmarkCentre,
    double? wordmarkScale,
    double? inkLogo,
    double? paper,
    bool? darkStatusBar,
  }) => _Frame(
    wordmarkCentre: wordmarkCentre ?? this.wordmarkCentre,
    wordmarkScale: wordmarkScale ?? this.wordmarkScale,
    inkLogo: inkLogo ?? this.inkLogo,
    paper: paper ?? this.paper,
    darkStatusBar: darkStatusBar ?? this.darkStatusBar,
  );
}
