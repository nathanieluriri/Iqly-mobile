import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/polls_data.dart';

/// A two-question poll where picking choice 0 on the first unlocks the
/// second (branch). Same shape as Orchid Foods' flavour + ginger pair.
Poll _flavoured({int? first, int? second, bool? completed}) => Poll(
  completed: completed,
  id: 'flavour',
  question: 'Do you snack at work?',
  choices: const ['Yes', 'No'],
  votes: const [0, 0],
  closesAt: DateTime(2026, 12, 30),
  chosen: first,
  followUps: [
    PollQuestion(
      question: 'What do you snack on?',
      choices: const ['Chin chin', 'Plantain chips', 'Fruit'],
      votes: const [0, 0, 0],
      chosen: second,
      showIf: const PollBranch(question: 0, choices: [0]),
    ),
  ],
);

void main() {
  group('the branch unlock', () {
    test('a hidden follow-up has not unlocked the branch', () {
      expect(_flavoured().hasUnlockedBranch, isFalse);
    });

    test('an answer that reveals the follow-up unlocks the branch', () {
      // withPick does not count the vote, so this mirrors the pre-send view.
      expect(_flavoured().withPick(0).hasUnlockedBranch, isTrue);
    });

    test('an answer that keeps the follow-up hidden is not an unlock', () {
      expect(_flavoured().withPick(1).hasUnlockedBranch, isFalse);
    });

    test('a branch that was already unlocked is not fresh again', () {
      final before = _flavoured(first: 0);
      final after = before.withPick(1, question: 1);
      expect(before.hasUnlockedBranch, isTrue);
      expect(after.hasUnlockedBranch, isTrue);
      expect(before.unlockedBranchIn(after), isFalse);
    });

    test('picking the unlocking answer counts as a fresh unlock', () {
      final before = _flavoured();
      final after = before.withPick(0);
      expect(before.unlockedBranchIn(after), isTrue);
    });

    test('an answer that does not reveal the follow-up is not an unlock', () {
      final before = _flavoured();
      final after = before.withPick(1);
      expect(before.unlockedBranchIn(after), isFalse);
    });
  });

  test('picks finish a poll the API still calls unanswered', () {
    final poll = _flavoured(completed: false);
    expect(poll.withPick(1).voted, isTrue);
    expect(poll.withPick(0).voted, isFalse);
    expect(poll.withPick(0).withPick(2, question: 1).voted, isTrue);
  });

  group('the walk', () {
    test('a hidden follow-up stays out of the walk', () {
      final poll = _flavoured();
      expect(poll.walkQuestions, [0]);
    });

    test('answering the unlocking choice adds the follow-up to the walk', () {
      final poll = _flavoured().withPick(0);
      expect(poll.walkQuestions, [0, 1]);
    });

    test('a follow-up whose branch did not unlock never joins the walk', () {
      final poll = _flavoured().withPick(1);
      expect(poll.walkQuestions, [0]);
    });
  });
}
