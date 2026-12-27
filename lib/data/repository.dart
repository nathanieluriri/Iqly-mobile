import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend.dart';
import '../core/flags.dart';
import '../core/session.dart';
import 'challenge_boards.dart';
import 'demo_data.dart';
import 'drafts_data.dart';
import 'live/live_repository.dart';
import 'models.dart';
import 'notifications_service.dart';
import 'points_data.dart';

/// Why briefs are being loaded. The Discover feed loads cold, pull to
/// refresh skips any cache and [nextPage] is the page the feed asks for as
/// it scrolls; [any] (joins such as My submissions) may come from cache.
enum BriefsLoad { any, feed, refresh, nextPage }

/// Everything a screen reads goes through this interface so the sample
/// dataset and the live API are interchangeable.
abstract class IqlyRepository {
  Future<User> user();
  Future<List<Brief>> briefs({BriefsLoad load = BriefsLoad.any});
  Future<Brief?> brief(String id);
  Future<List<Submission>> submissions();
  Future<List<LedgerEntry>> ledger();
  Future<List<Withdrawal>> withdrawals();
  Future<List<Bank>> banks();
  Future<SavedBank?> savedBank();

  /// Every saved payout account, the default first.
  Future<List<SavedBank>> savedBanks();
  Future<int> unreadNotifications();

  /// The contributor's iQL points, shown on the pass. Illustrative until the
  /// API has an endpoint for them.
  Future<int> points();

  /// The general iQL points leaderboard for the current month.
  Future<PointsBoard> pointsLeaderboard();

  /// The same board since everyone joined; null while the API has only the
  /// month.
  Future<PointsBoard?> allTimeLeaderboard();

  /// The challenges decided last, newest first.
  Future<List<ChallengeBoard>> challengeBoards();

  /// Every winner of one challenge, highest award first; empty until the
  /// business has chosen.
  Future<List<RankedWinner>> challengeRanking(String id);

  /// Behind Flags.activations.
  Future<ActivationsSummary> activationsSummary();

  /// Behind Flags.savedBriefs. The device keeps its own copy for offline use.
  Future<List<String>> savedBriefIds();
  Future<void> setBriefSaved(String id, bool saved);

  /// Behind Flags.closeReminders: a reminder an hour before close.
  Future<List<String>> closeReminderIds();
  Future<void> setCloseReminder(String id, bool on);

  /// Responses not sent yet. They live on this phone only, newest edit
  /// first; the live app keeps them in device storage, not the API.
  Future<List<Draft>> drafts();
  Future<void> saveDraft(Draft draft);
  Future<void> discardDrafts(Iterable<String> briefIds);
}

/// How long the demo takes to answer. The app uses the Figma prototype
/// timings so its loading states show; tests use [none].
class DemoLatency {
  const DemoLatency({
    this.feed = Duration.zero,
    this.refresh = Duration.zero,
    this.nextPage = Duration.zero,
    this.submissions = Duration.zero,
  });

  static const none = DemoLatency();

  /// Discover loading 1.2 s, refreshing 1 s, loading more 2 s; My
  /// submissions loading 1.2 s.
  static const prototype = DemoLatency(
    feed: Duration(milliseconds: 1200),
    refresh: Duration(seconds: 1),
    nextPage: Duration(seconds: 2),
    submissions: Duration(milliseconds: 1200),
  );

  final Duration feed;
  final Duration refresh;
  final Duration nextPage;
  final Duration submissions;

  Duration forBriefs(BriefsLoad load) => switch (load) {
    BriefsLoad.any => Duration.zero,
    BriefsLoad.feed => feed,
    BriefsLoad.refresh => refresh,
    BriefsLoad.nextPage => nextPage,
  };
}

class DemoRepository implements IqlyRepository {
  DemoRepository(this.data, {this.latency = DemoLatency.none});

  final DemoData data;
  final DemoLatency latency;

  final _saved = {...DemoData.savedBriefIds};
  final _reminders = {...DemoData.closeReminderIds};

  Future<void> _wait(Duration duration) => duration == Duration.zero
      ? Future.value()
      : Future<void>.delayed(duration);

  @override
  Future<User> user() async => DemoData.user;

  @override
  Future<List<Brief>> briefs({BriefsLoad load = BriefsLoad.any}) async {
    await _wait(latency.forBriefs(load));
    return data.briefs;
  }

  @override
  Future<Brief?> brief(String id) async =>
      data.briefs.where((b) => b.id == id).firstOrNull;

  @override
  Future<List<Submission>> submissions() async {
    await _wait(latency.submissions);
    return data.submissions;
  }

  @override
  Future<List<LedgerEntry>> ledger() async => data.ledger;

  @override
  Future<List<Withdrawal>> withdrawals() async => data.withdrawals;

  @override
  Future<List<Bank>> banks() async => DemoData.banks;

  @override
  Future<SavedBank?> savedBank() async => DemoData.savedBank;

  @override
  Future<List<SavedBank>> savedBanks() async => DemoData.savedBanks;

  @override
  Future<int> unreadNotifications() async => DemoData.unreadNotifications;

  @override
  Future<int> points() async => DemoData.points;

  @override
  Future<PointsBoard> pointsLeaderboard() async => data.pointsBoard;

  @override
  Future<PointsBoard?> allTimeLeaderboard() async =>
      PointsDemo.allTime(await pointsLeaderboard());

  @override
  Future<List<ChallengeBoard>> challengeBoards() async => data.challengeBoards;

  @override
  Future<List<RankedWinner>> challengeRanking(String id) async =>
      data.challengeRanking(id);

  @override
  Future<ActivationsSummary> activationsSummary() async => DemoData.activations;

  @override
  Future<List<String>> savedBriefIds() async => [..._saved];

  @override
  Future<void> setBriefSaved(String id, bool saved) async =>
      saved ? _saved.add(id) : _saved.remove(id);

  @override
  Future<List<String>> closeReminderIds() async => [..._reminders];

  @override
  Future<void> setCloseReminder(String id, bool on) async =>
      on ? _reminders.add(id) : _reminders.remove(id);

  @override
  Future<List<Draft>> drafts() async =>
      [...data.drafts]..sort((a, b) => b.editedAt.compareTo(a.editedAt));

  @override
  Future<void> saveDraft(Draft draft) async {
    data.drafts.removeWhere((d) => d.briefId == draft.briefId);
    if (!draft.isEmpty) data.drafts.add(draft);
  }

  @override
  Future<void> discardDrafts(Iterable<String> briefIds) async {
    final gone = briefIds.toSet();
    data.drafts.removeWhere((d) => gone.contains(d.briefId));
  }
}

/// The sample dataset at prototype pace: the app's repository in preview,
/// and what the live repository answers for the features not live.
final demoRepositoryProvider = Provider<DemoRepository>((ref) {
  ref.watch(accountProvider);
  return DemoRepository(DemoData(), latency: DemoLatency.prototype);
});

/// The app runs on the sample dataset at prototype pace; tests override it
/// with a [DemoLatency.none] repository. A launch that runs anything live
/// reads the API instead, feature by feature.
final repositoryProvider = Provider<IqlyRepository>(
  (ref) =>
      ref.watch(liveRepositoryProvider) ?? ref.watch(demoRepositoryProvider),
);

/// iQL points and the points board: the preview's samples, or the API's
/// while the leaderboard runs live. A live launch without it leaves them
/// out rather than show the preview's as the person's own: their rows go
/// and the rest closes up.
final leaderboardShownProvider = Provider<bool>((ref) {
  final mode = ref.watch(liveModeProvider);
  return mode.isPreview || mode.isLive(LiveFeature.leaderboard);
});

/// Quick polls and activations, behind their flags: the preview's samples,
/// or the API's while it runs them (contract 11). A live launch without
/// them hides every way in, never showing the preview's samples.
final pollsShownProvider = Provider<bool>((ref) {
  final mode = ref.watch(liveModeProvider);
  return Flags.polls && (mode.isPreview || mode.isLive(LiveFeature.polls));
});

final activationsShownProvider = Provider<bool>((ref) {
  final mode = ref.watch(liveModeProvider);
  return Flags.activations &&
      (mode.isPreview || mode.isLive(LiveFeature.activations));
});

/// The bell's unread count, shared by every tab's top bar. It clears once
/// the feed has been seen. A push, a resume or a pull reads it again;
/// otherwise it stays at what the last read said.
final unreadNotificationsProvider = FutureProvider<int>(
  (ref) => ref.watch(notificationsServiceProvider).unseen(),
);
