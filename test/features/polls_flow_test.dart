import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/polls_data.dart';
import 'package:iqly_mobile/features/discover/home_screen.dart';
import 'package:iqly_mobile/features/polls/poll_locks.dart';
import 'package:iqly_mobile/features/polls/poll_sheet.dart';
import 'package:iqly_mobile/features/polls/polls_routes.dart';
import 'package:iqly_mobile/features/polls/polls_screen.dart';
import 'package:iqly_mobile/features/polls/polls_state.dart';
import 'package:iqly_mobile/router.dart';
import 'package:iqly_mobile/ui/poll_card.dart';
import 'package:iqly_mobile/ui/poll_option.dart';
import 'package:iqly_mobile/ui/poll_tile.dart';
import 'package:iqly_mobile/ui/pressable.dart';
import 'package:iqly_mobile/ui/sparkle_unlock.dart';

import '../golden/screens/app_harness.dart';
import '../golden/screens/discover_harness.dart';
import '../golden/screens/polls_notifications_help_harness.dart';
import 'entry_harness.dart' show recordHaptics;

const _light = 'HapticFeedbackType.lightImpact';
const _select = 'HapticFeedbackType.lightImpact';
const _error = 'HapticFeedbackType.heavyImpact';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _labelled(String label) =>
    find.byWidgetPredicate((w) => w is IqPressable && w.semanticLabel == label);

IqPollTile _tile(WidgetTester tester, String question) =>
    tester.widget<IqPollTile>(
      find.byWidgetPredicate((w) => w is IqPollTile && w.question == question),
    );

IqPollCard _card(WidgetTester tester, String question) =>
    tester.widget<IqPollCard>(
      find.byWidgetPredicate((w) => w is IqPollCard && w.question == question),
    );

const _flavour = 'Which flavour should we launch first?';
const _size = 'Which can size should the first run use?';
const _books = 'Where do you buy your course books?';
const _kiosk = 'When should a kiosk open in the morning?';

Poll _poll(ProviderContainer container, [String business = 'orchid-foods']) =>
    container
        .read(pollsProvider)
        .value!
        .firstWhere((b) => b.id == business)
        .polls
        .first;

void main() {
  testWidgets('B2: See all, Orchid Foods, three questions one at a time, '
      'done, back to Discover', (tester) async {
    final haptics = recordHaptics(tester);
    final container = await pumpApp(
      tester,
      Routes.home,
      overrides: pollsLane(),
    );
    expect(find.text('Quick polls'), findsOneWidget);
    expect(_tile(tester, _flavour).meta, '2 questions');
    expect(_tile(tester, _flavour).state, IqPollTileState.open);
    expect(_tile(tester, _books).meta, '1 question');
    expect(_tile(tester, _kiosk).state, IqPollTileState.answered);

    await _tap(tester, _labelled('See all').first);
    expect(find.byType(PollsScreen), findsOneWidget);
    expect(find.byType(PollSheet), findsNothing);
    expect(find.text('Available'), findsOneWidget);
    expect(find.textContaining('Sort:'), findsOneWidget);
    expect(find.text('Filters'), findsNothing);

    await _tap(tester, find.text(_flavour));
    expect(find.byType(PollSheet), findsOneWidget);
    expect(
      find.text('Your answers are valuable. Please answer honestly.'),
      findsOneWidget,
    );
    expect(find.text('QUESTION 1 OF 2'), findsOneWidget);
    expect(find.text('Pick one'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(find.text(_size), findsNothing);
    expect(_card(tester, _flavour).state, IqPollCardState.open);

    expect(find.text('Next'), findsNothing);
    expect(find.text('Done'), findsNothing);

    // A pick can move until Next saves it, and nothing says another
    // question is hiding.
    await _tap(tester, find.text('Tiger nut'));
    await _tap(tester, find.text('Zobo and ginger'));
    expect(haptics, [_light, _light, _select, _select]);
    expect(_card(tester, _flavour).selected, 0);
    expect(find.text('QUESTION 1 OF 2'), findsOneWidget);
    expect(_poll(container).chosen, isNull);

    await _tap(tester, find.text('Next'));
    expect(_poll(container).chosen, 0);
    expect(find.text('QUESTION 2 OF 3'), findsOneWidget);
    expect(find.text('Because you picked Zobo and ginger'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is IqPollCard && w.question == _flavour),
      findsNothing,
    );
    expect(find.text('Back'), findsNothing);
    expect(find.text('Next'), findsNothing);

    await _tap(tester, find.text('A little'));
    await _tap(tester, find.text('Next'));
    expect(find.text('QUESTION 3 OF 3'), findsOneWidget);

    await _tap(tester, find.text('1 litre bottle'));
    expect(find.text('Next'), findsNothing);
    expect(_poll(container).voted, isFalse);
    await _tap(tester, find.text('Done'));
    expect(find.text('Done'), findsNothing);
    expect(find.text('214 votes'), findsOneWidget);
    expect(find.text('45%'), findsOneWidget);
    expect(find.text('96 votes'), findsOneWidget);
    final chosen = tester.widget<IqPollOption>(
      find.byWidgetPredicate(
        (w) => w is IqPollOption && w.label == 'Zobo and ginger',
      ),
    );
    expect(chosen.state, IqPollOptionState.chosen);
    expect(find.text('You’re done'), findsOneWidget);
    expect(find.text('45% chose the same as you.'), findsOneWidget);
    expect(find.text('Pick one'), findsNothing);
    expect(_poll(container).voted, isTrue);
    expect(container.read(pollLocksProvider), isEmpty);

    await _tap(tester, _labelled('Close'));
    expect(find.byType(PollSheet), findsNothing);
    expect(find.byType(PollsScreen), findsOneWidget);
    expect(find.text(_flavour), findsNothing);
    await _tap(tester, find.text('Completed'));
    expect(_tile(tester, _flavour).state, IqPollTileState.answered);

    await _tap(tester, _labelled('Back'));
    expect(find.byType(PollsScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_tile(tester, _flavour).state, IqPollTileState.answered);
    expect(_tile(tester, _books).state, IqPollTileState.open);
  });

  testWidgets('B2: Tiger nut leaves the ginger branch hidden', (tester) async {
    await pumpApp(tester, pollsOf('orchid-foods'), overrides: pollsLane());
    await _tap(tester, find.text('Tiger nut'));
    expect(find.text('QUESTION 1 OF 2'), findsOneWidget);
    await _tap(tester, find.text('Next'));
    expect(find.text('QUESTION 2 OF 2'), findsOneWidget);
    expect(find.text('How much ginger should it have?'), findsNothing);
    expect(find.text(_size), findsOneWidget);
    await _tap(tester, find.text('50cl can'));
    await _tap(tester, find.text('Done'));
    expect(find.text('34% chose the same as you.'), findsOneWidget);
    await _tap(tester, _labelled('Close'));
  });

  testWidgets('B2: saving the Zobo pick shows the Sparkle Unlock overlay', (
    tester,
  ) async {
    await pumpApp(
      tester,
      pollsOf('orchid-foods'),
      overrides: pollsLane(),
      reducedMotion: false,
    );
    await tester.ensureVisible(find.text('Zobo and ginger'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zobo and ginger'));
    await tester.pumpAndSettle();
    expect(find.byKey(IqSparkleUnlock.overlayKey), findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(IqSparkleUnlock.overlayKey), findsOneWidget);
    // The walk is held mid-celebration: the revealed follow-up is not on
    // screen yet even though the burst overlay covers the current card.
    expect(find.text('Because you picked Zobo and ginger'), findsNothing);

    await tester.pump(IqSparkleUnlock.duration);
    await tester.pumpAndSettle();
    expect(find.byKey(IqSparkleUnlock.overlayKey), findsNothing);
    expect(find.text('Because you picked Zobo and ginger'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
  });

  testWidgets('B2: a Discover tile raises its business over Discover', (
    tester,
  ) async {
    await pumpApp(tester, Routes.home, overrides: pollsLane());
    await _tap(tester, find.text(_books));
    expect(find.byType(PollsScreen), findsNothing);
    expect(find.byType(PollSheet), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      find.text('Your answers are valuable. Please answer honestly.'),
      findsOneWidget,
    );

    await _tap(tester, _labelled('Close'));
    expect(find.byType(PollSheet), findsNothing);
    expect(find.byType(PollsScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('B2: dragging the sheet up opens the polls as a page', (
    tester,
  ) async {
    await pumpApp(tester, pollsOf('orchid-foods'), overrides: pollsLane());
    await tester.fling(
      find.text('Quick polls').last,
      const Offset(0, -300),
      2000,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PollSheet), findsNothing);
    expect(find.byType(PollPage), findsOneWidget);
    await _tap(tester, find.text('Zobo and ginger'));
    await _tap(tester, find.text('Next'));
    expect(find.text('Because you picked Zobo and ginger'), findsOneWidget);
  });

  group('B2: the sheet dragged up', () {
    /// The product of every fade above [finder].
    double shown(WidgetTester tester, Finder finder) {
      var opacity = 1.0;
      for (final widget in tester.widgetList(
        find.ancestor(
          of: finder,
          matching: find.byWidgetPredicate(
            (w) => w is FadeTransition || w is Opacity,
          ),
        ),
      )) {
        opacity *= switch (widget) {
          FadeTransition(:final opacity) => opacity.value,
          _ => (widget as Opacity).opacity,
        };
      }
      return opacity;
    }

    /// The copies of [text] on the sheet and the page that show at all.
    int copies(WidgetTester tester, String text) {
      final finder = find.descendant(
        of: find.byWidgetPredicate((w) => w is PollSheet || w is PollPage),
        matching: find.text(text),
      );
      var count = 0;
      for (var i = 0; i < finder.evaluate().length; i++) {
        if (shown(tester, finder.at(i)) > 0.01) count++;
      }
      return count;
    }

    testWidgets('follows the finger, and short of half way settles back', (
      tester,
    ) async {
      await pumpApp(
        tester,
        pollsOf('orchid-foods'),
        overrides: pollsLane(),
        reducedMotion: false,
      );
      final title = find.text('Quick polls').last;
      final top = tester.getTopLeft(title).dy;
      final gesture = await tester.startGesture(tester.getCenter(title));
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 100));
      final before = tester.getTopLeft(title).dy;
      expect(before, lessThan(top));
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(title).dy, moreOrLessEquals(before + 8));
      expect(tester.getTopLeft(title).dy, lessThan(top));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(PollSheet), findsOneWidget);
      expect(find.byType(PollPage), findsNothing);
      expect(tester.getTopLeft(title).dy, top);
    });

    testWidgets('hands over to the page with one copy on screen', (
      tester,
    ) async {
      await pumpApp(
        tester,
        pollsOf('orchid-foods'),
        overrides: pollsLane(),
        reducedMotion: false,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Quick polls').last),
      );
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(0, -15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          copies(tester, _flavour),
          lessThanOrEqualTo(1),
          reason: '$frame',
        );
        expect(copies(tester, 'Orchid Foods'), lessThanOrEqualTo(1));
      }
      await tester.pumpAndSettle();
      expect(find.byType(PollSheet), findsNothing);
      expect(find.byType(PollPage), findsOneWidget);
      expect(copies(tester, _flavour), 1);
    });
  });

  testWidgets('B2: Sunline is already answered and cannot be voted again', (
    tester,
  ) async {
    await pumpApp(tester, Routes.polls, overrides: pollsLane());
    await _tap(tester, find.text('Completed'));
    await _tap(tester, find.text(_kiosk));
    expect(find.text('You’re done'), findsOneWidget);
    expect(find.text('176 votes'), findsOneWidget);
    expect(find.text('1 day left'), findsOneWidget);
    await _tap(tester, find.text('6 am'));
    expect(find.text('176 votes'), findsOneWidget);
  });

  testWidgets('B2: a closed answered poll remains available in history', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Routes.polls,
      overrides: pollsLane(),
      clock: () => figmaNow.add(const Duration(days: 1, minutes: 1)),
    );
    expect(_tile(tester, _flavour).onTap, isNotNull);
    expect(find.text(_kiosk), findsNothing);
    await _tap(tester, find.text('Completed'));
    expect(_tile(tester, _kiosk).onTap, isNotNull);
    await _tap(tester, find.text(_kiosk));
    expect(find.text('176 votes'), findsOneWidget);
    expect(find.textContaining(' left'), findsNothing);
  });

  testWidgets('B2: an answer that does not save keeps the pick', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    await pumpApp(
      tester,
      Routes.polls,
      overrides: pollsLane(polls: FailingPollsService()),
    );
    await _tap(tester, find.text(_books));
    expect(find.textContaining('QUESTION'), findsNothing);
    await _tap(tester, find.text('WhatsApp sellers'));
    expect(find.text('Couldn’t send. Check your connection.'), findsNothing);
    await _tap(tester, find.text('Done'));
    expect(haptics.last, _error);
    expect(find.text('Couldn’t send. Check your connection.'), findsOneWidget);
    expect(_card(tester, _books).state, IqPollCardState.open);
    expect(_card(tester, _books).selected, 1);
    expect(_card(tester, _books).onVote, isNotNull);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('B2: the pick holds while the answer goes in, then is final', (
    tester,
  ) async {
    final polls = HeldPollsService();
    final container = await pumpApp(
      tester,
      Routes.polls,
      overrides: pollsLane(polls: polls),
    );
    await _tap(tester, find.text(_books));
    await _tap(tester, find.text('Online'));
    expect(_card(tester, _books).onVote, isNotNull);
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_card(tester, _books).selected, 2);
    expect(_card(tester, _books).onVote, isNull);

    polls.release();
    await tester.pumpAndSettle();
    expect(_card(tester, _books).state, IqPollCardState.voted);
    expect(find.text('98 votes'), findsOneWidget);
    expect(find.text('You’re done'), findsOneWidget);
    expect(find.text('Done'), findsNothing);

    await _tap(tester, find.text('Campus bookshop'));
    expect(_poll(container, 'unibooks').chosen, 2);
    expect(find.text('98 votes'), findsOneWidget);
  });

  testWidgets('B2: reopened part way, the poll picks up at the next question '
      'with the answers before it locked', (tester) async {
    final container = await pumpApp(
      tester,
      Routes.polls,
      overrides: pollsLane(),
    );
    await _tap(tester, find.text(_flavour));
    await _tap(tester, find.text('Zobo and ginger'));
    await _tap(tester, find.text('Next'));
    await _tap(tester, find.text('Medium'));
    await _tap(tester, find.text('Next'));
    await _tap(tester, _labelled('Close'));
    expect(container.read(pollLocksProvider), {
      'p1': {1: 1},
    });
    container.invalidate(pollLocksProvider);

    await _tap(tester, find.text(_flavour));
    expect(find.text('QUESTION 3 OF 3'), findsOneWidget);
    await _tap(tester, find.text('50cl can'));
    await _tap(tester, find.text('Done'));
    expect([for (final q in _poll(container).questions) q.chosen], [0, 1, 1]);
  });
}
