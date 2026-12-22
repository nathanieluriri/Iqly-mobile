import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/deadline.dart';
import '../../core/flags.dart';
import '../../core/motion.dart';
import '../../core/responsive.dart';
import '../../core/session.dart';
import '../../core/system_ui.dart';
import '../../core/transitions.dart';
import '../../data/polls_data.dart';
import '../../theme/theme.dart';

import 'package:flutter/services.dart';

import '../../ui/banner.dart';
import '../../ui/brand_header.dart';
import '../../ui/button.dart';
import '../../ui/poll_card.dart';
import '../../ui/skeleton.dart';
import '../../ui/sparkle_unlock.dart';
import '../../ui/toast.dart';
import '../../ui/step_mark.dart';
import '../../ui/top_bar.dart';
import '../discover/business_art.dart';
import '../discover/discover_routes.dart';
import '../settings/restore_account_screen.dart' show showClosingAccount;
import 'latest_poll_vote.dart';
import 'polls_state.dart';
import '../shell/tablet_sheet.dart' show TabletClose;

/// B2 · Polls · Orchid Foods · open (33:169), voted (33:289) and done
/// (480:22679): one business's polls in a sheet on paper (radius 28) over
/// the Quick polls page, behind Flags.polls, its top 52 under the status
/// bar. Exp/BrandHeader (Centered) says how long the polls take; once every
/// question is answered the title turns to "You’re done" and the header
/// says the answers went in. A pick shows at once while the vote goes in;
/// a vote that does not go in clears the pick, with the error haptic and
/// banner. Dragging the sheet up opens the same polls as a page (345:15957).
class PollSheet extends ConsumerWidget {
  const PollSheet({
    super.key,
    required this.businessId,
    this.pollId,
    this.history = false,
  });

  final String businessId;
  final String? pollId;
  final bool history;

  /// Figma's sheet tops out 52 under the status bar.
  static const double topGap = 52;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = _business(ref, businessId, pollId, history: history);
    final media = MediaQuery.of(context);
    final done = pollsDone(business);

    if (Layout.isTablet(context)) {
      // T9: the 560 dialog, capped at the window less the safe areas.
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: media.size.height - media.viewPadding.vertical - 96,
        ),
        child: _Polls(
          business: business,
          done: done,
          compact: true,
          layout: IqBrandHeaderLayout.leading,
          padding: const EdgeInsets.fromLTRB(
            IqSpace.s6,
            IqSpace.s6,
            IqSpace.s6,
            IqSpace.s6,
          ),
          bottomInset: 0,
        ),
      );
    }
    final lift = IqSheetRoute.liftOf(context);
    return CenteredContent(
      child: SizedBox(
        height: media.size.height - media.padding.top - topGap,
        child: AnimatedBuilder(
          animation: lift,
          builder: (context, child) => Material(
            color: IqColors.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(28 * (1 - lift.value)),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IqTopBar(
                variant: IqTopBarVariant.sheet,
                title: done ? 'You’re done' : 'Quick polls',
                onClose: () => context.pop(),
              ),
              Expanded(
                child: _Polls(
                  business: business,
                  done: done,
                  layout: IqBrandHeaderLayout.centered,
                  padding: EdgeInsets.fromLTRB(
                    IqSpace.s4,
                    0,
                    IqSpace.s4,
                    IqSpace.s3 + IqSpace.s2 + media.padding.bottom,
                  ),
                  bottomInset: media.padding.bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// B2 · Polls · Orchid Foods · full screen (345:15957): the poll sheet as a
/// sub page (Page top bar, Back, no dock), with Exp/BrandHeader Leading
/// across the full width.
class PollPage extends ConsumerWidget {
  const PollPage({
    super.key,
    required this.businessId,
    this.pollId,
    this.history = false,
  });

  final String businessId;
  final String? pollId;
  final bool history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = _business(ref, businessId, pollId, history: history);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: IqSystemUi.paper,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: IqColors.bg,
        body: SafeArea(
          bottom: false,
          child: CenteredContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IqTopBar(
                  variant: IqTopBarVariant.page,
                  title: 'Quick polls',
                  onBack: () => leave(context),
                ),
                Expanded(
                  child: _Polls(
                    business: business,
                    done: pollsDone(business),
                    layout: IqBrandHeaderLayout.leading,
                    padding: EdgeInsets.only(
                      bottom: IqSpace.s6 + MediaQuery.paddingOf(context).bottom,
                    ),
                    bottomInset: MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

PollBusiness? _business(
  WidgetRef ref,
  String businessId,
  String? pollId, {
  required bool history,
}) {
  final state = ref.watch(pollsProvider);
  final current = state.isReloading
      ? const <PollBusiness>[]
      : state.value ?? const <PollBusiness>[];
  final previous = history
      ? pollHistoryFor(
              ref.watch(pollHistoryProvider),
              ref.watch(accountProvider),
            )?.businesses ??
            const <PollBusiness>[]
      : const <PollBusiness>[];
  final business = mergePollBusinesses(
    previous,
    current,
  ).where((b) => b.id == businessId).firstOrNull;
  if (business == null || pollId == null) return business;
  final poll = business.polls.where((p) => p.id == pollId).firstOrNull;
  return poll == null ? null : business.only(poll);
}

/// Whether the sheet says "You’re done": every question answered.
bool pollsDone(PollBusiness? business) =>
    business != null && business.allAnswered;

class _Polls extends ConsumerStatefulWidget {
  const _Polls({
    required this.business,
    required this.done,
    required this.layout,
    required this.padding,
    required this.bottomInset,
    this.compact = false,
  });

  /// The tablet dialog (T9): the business on one line with the close
  /// button, the dialog sized to its question.
  final bool compact;

  final PollBusiness? business;
  final bool done;
  final IqBrandHeaderLayout layout;
  final EdgeInsets padding;
  final double bottomInset;

  @override
  ConsumerState<_Polls> createState() => _PollsState();
}

class _PollsState extends ConsumerState<_Polls> {
  final _picks = <String, int>{};
  String? _failed;
  bool _looked = false;

  /// The question on screen while the polls are walked one at a time.
  ({String poll, int question})? _at;

  /// The 800 ms beat that plays the moment a pick unlocks a hidden
  /// follow-up: the SparkleUnlock shows, the walk waits, and then the
  /// revealed question takes the current slot. Not user-skippable.
  bool _celebrating = false;

  static String _key(Poll poll, int question) => '${poll.id}#$question';

  /// The walk's picks by poll and question, sent together with Done
  /// (contract 14.1: the API takes a poll's answers at once).
  final _held = <String, Map<int, int>>{};
  bool _sending = false;

  /// [poll] with the walk's picks on it, nothing counted.
  Poll _view(Poll poll) {
    if (poll.voted) return poll;
    var view = poll;
    for (final MapEntry(key: q, value: choice)
        in (_held[poll.id] ?? const {}).entries) {
      view = view.withPick(choice, question: q);
    }
    return view;
  }

  final _queues = <String, LatestPollVote>{};
  int? _wanted;

  LatestPollVote _queueFor(Poll poll) {
    return _queues[poll.id] ??= LatestPollVote((choice) {
      return ref
          .read(pollsProvider.notifier)
          .vote(
            poll.id,
            choice,
            apply: () => _wanted == null || _wanted == choice,
          );
    });
  }

  Future<void> _vote(Poll poll, int choice) async {
    if (poll.chosen == choice && poll.voted) return;
    _wanted = choice;
    ref.read(pollsProvider.notifier).show(poll.withChange(choice));
    setState(() {
      _picks[_key(poll, 0)] = choice;
      _failed = null;
    });
    final outcome = await _queueFor(poll).enqueue(choice);
    if (!mounted) return;
    if (_wanted == choice) {
      setState(() => _picks.remove(_key(poll, 0)));
      await _counted(outcome);
    }
  }

  /// Records a walk pick on the held answers, and when the pick just
  /// unlocked a hidden follow-up, plays the Sparkle Unlock and moves the
  /// walk onto the revealed question. Under reduced motion the wait
  /// collapses so the reveal happens at once.
  void _pick(Poll poll, int question, int choice) {
    final before = _view(poll);
    final after = before.withPick(choice, question: question);
    final justUnlocked = before.unlockedBranchIn(after);
    setState(() => (_held[poll.id] ??= {})[question] = choice);
    if (justUnlocked) _celebrate(poll.id, question);
  }

  void _celebrate(String pollId, int fromQuestion) {
    setState(() => _celebrating = true);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final wait = reduced ? Duration.zero : IqSparkleUnlock.duration;
    Future<void>.delayed(wait, () {
      if (!mounted) return;
      final business = widget.business;
      // Recompute the walk now that the branch is open so we can jump onto
      // the newly revealed question.
      final steps = <({String pollId, int q})>[
        if (business != null)
          for (final p in business.polls)
            for (final q in _view(p).walkQuestions) (pollId: p.id, q: q),
      ];
      final current = steps.indexWhere(
        (s) => s.pollId == pollId && s.q == fromQuestion,
      );
      final nextIdx = current >= 0 && current + 1 < steps.length
          ? current + 1
          : null;
      setState(() {
        _celebrating = false;
        if (nextIdx != null) {
          _at = (poll: steps[nextIdx].pollId, question: steps[nextIdx].q);
        }
      });
    });
  }

  /// Done: each poll's answers go together; the results show once in.
  Future<void> _sendWalk(PollBusiness business) async {
    if (_sending) return;
    setState(() => _sending = true);
    var outcome = VoteOutcome.counted;
    for (final poll in business.polls) {
      if (poll.voted) continue;
      outcome = await ref
          .read(pollsProvider.notifier)
          .answer(poll.id, _view(poll).answers);
      if (outcome != VoteOutcome.counted) break;
    }
    if (!mounted) return;
    setState(() => _sending = false);
    await _counted(outcome);
  }

  Future<void> _counted(VoteOutcome outcome) async {
    setState(() {
      _failed = switch (outcome) {
        VoteOutcome.counted => null,
        VoteOutcome.offline => 'Couldn’t send. Check your connection.',
        VoteOutcome.closing when Flags.deleteAccount => null,
        VoteOutcome.closed => 'No longer accepting responses',
        VoteOutcome.recorded => 'Your response has already been recorded.',
        VoteOutcome.refused || VoteOutcome.closing => 'Couldn’t send.',
      };
    });
    if (outcome == VoteOutcome.counted) {
      final poll = widget.business?.polls.firstOrNull;
      final note = poll?.remainingChangeNote;
      if (note != null && mounted) {
        IqToast.show(context, note);
      }
      return;
    }
    if (outcome == VoteOutcome.closed || outcome == VoteOutcome.recorded) {
      if (mounted) {
        IqToast.show(
          context,
          outcome == VoteOutcome.closed
              ? 'No longer accepting responses'
              : 'Your response has already been recorded.',
          kind: IqToastKind.error,
        );
      }
    }
    errorHaptic();
    if (outcome == VoteOutcome.closing && Flags.deleteAccount) {
      await showClosingAccount(context, ref);
    }
  }

  /// A sheet opened for a business the list has not got yet (a push for a
  /// poll that came after the list loaded) reads the list again, once.
  void _lookFor() {
    if (_looked || !ref.read(pollsProvider).hasValue) return;
    _looked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(pollsProvider.notifier).refreshQuietly();
    });
  }

  @override
  Widget build(BuildContext context) {
    final business = widget.business;
    final now = ref.watch(clockProvider)();
    final leading = widget.layout == IqBrandHeaderLayout.leading;
    if (business == null) {
      _lookFor();
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: IqSpace.s4),
        child: Align(alignment: Alignment.topCenter, child: IqSkeleton()),
      );
    }
    Widget inset(Widget child) => leading && !widget.compact
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: IqSpace.s4),
            child: child,
          )
        : child;
    if (business.stepped && !widget.done) {
      return _stepper(business, now, inset);
    }
    return SingleChildScrollView(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          inset(_FailedVote(title: _failed)),
          _header(
            business,
            widget.done ? pollDoneDetail(business) : openPollNote,
          ),
          SizedBox(height: leading ? IqSpace.s4 : IqSpace.s3),
          for (final (i, card) in [
            for (final poll in business.polls)
              for (var q = 0; q < poll.questions.length; q++)
                if (q == 0 || (poll.asks(q) && poll.questions[q].answered))
                  _card(poll, now, question: q),
          ].indexed) ...[
            if (i > 0) const SizedBox(height: IqSpace.s3),
            inset(card),
          ],
        ],
      ),
    );
  }

  Widget _header(PollBusiness business, String detail) {
    if (!widget.compact) {
      return IqBrandHeader(
        layout: widget.layout,
        brand: business.name,
        detail: detail,
        cover: businessCover(business.banner),
        logo: businessLogo(business.logo),
      );
    }
    return Row(
      children: [
        ClipOval(child: businessLogo(business.logo, size: 40)),
        const SizedBox(width: IqSpace.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                business.name,
                style: IqWebText.bodyBase.copyWith(color: IqColors.fg),
              ),
              Text(
                detail,
                style: IqWebText.metaCaption.copyWith(color: IqColors.fg3),
              ),
            ],
          ),
        ),
        TabletClose(onTap: () => context.pop()),
      ],
    );
  }

  Widget _card(Poll poll, DateTime now, {int question = 0, Poll? walking}) {
    final asked = poll.questions[question];
    final closed = poll.closedAt(now);
    final shares = asked.shares;
    if (walking != null && !poll.voted) {
      return IqPollCard(
        key: ValueKey(_key(poll, question)),
        question: asked.question,
        state: closed ? IqPollCardState.closed : IqPollCardState.open,
        options: [
          for (final (i, choice) in asked.choices.indexed)
            IqPollCardOption(choice, shares[i] / 100),
        ],
        votes: asked.total,
        timeLeft: closed
            ? ''
            : '${pollTimeLeft(timeLeft(poll.closesAt, now)!)} left',
        chosen: 0,
        selected: walking.questions[question].chosen,
        hint: 'Pick one',
        onVote: closed || _sending || _celebrating
            ? null
            : (choice) => _pick(poll, question, choice),
      );
    }
    final changeable = poll.changeableAt(now);
    final voting = (!asked.answered || changeable) && !closed;
    return IqPollCard(
      key: ValueKey(_key(poll, question)),
      question: asked.question,
      state: asked.answered
          ? IqPollCardState.voted
          : closed
          ? IqPollCardState.closed
          : IqPollCardState.open,
      options: [
        for (final (i, choice) in asked.choices.indexed)
          IqPollCardOption(choice, shares[i] / 100),
      ],
      votes: asked.total,
      timeLeft: closed
          ? ''
          : '${pollTimeLeft(timeLeft(poll.closesAt, now)!)} left',
      chosen: asked.chosen ?? 0,
      selected: _picks[_key(poll, question)],
      hint: 'Pick one',
      onVote: !voting
          ? (choice) {
              if (closed) {
                IqToast.show(context, 'No longer accepting responses');
              } else {
                IqToast.show(
                  context,
                  'Your response has already been recorded.',
                  kind: IqToastKind.error,
                );
              }
            }
          : question == 0
          ? (choice) => _vote(poll, choice)
          : null,
    );
  }

  /// B2 · Polls · 3 questions (1600:33055 to 1600:33991): one question at a
  /// time under the business, which question it is and the step mark over
  /// it, and why a branched question is asked. Next question waits for the
  /// vote; Back returns to the question before (a skipped one is passed
  /// over, and counts as done on the mark); the last question's Done shows
  /// every result (1600:34175). A hidden follow-up joins the walk only once
  /// an answer unlocks its branch, and the pick that unlocked it is then
  /// locked: Back disappears so the answer that revealed the new question
  /// cannot be taken back.
  Widget _stepper(
    PollBusiness business,
    DateTime now,
    Widget Function(Widget) inset,
  ) {
    final steps = [
      for (final poll in business.polls)
        for (final q in _view(poll).walkQuestions)
          (poll: _view(poll), sent: poll, q: q),
    ];
    bool skipped(int i) => steps[i].poll.skips(steps[i].q);
    bool open(int i) =>
        !steps[i].poll.questions[steps[i].q].answered && !skipped(i);
    var at = _at == null
        ? -1
        : steps.indexWhere(
            (s) => s.poll.id == _at!.poll && s.q == _at!.question,
          );
    if (at < 0) {
      at =
          [for (var i = 0; i < steps.length; i++) i].where(open).firstOrNull ??
          0;
      // The walk holds this question until Next or Back moves it.
      _at = (poll: steps[at].poll.id, question: steps[at].q);
    }
    final step = steps[at];
    final asked = step.poll.questions[step.q];
    int? find(Iterable<int> order) =>
        order.where((i) => !skipped(i)).firstOrNull;
    final next = find([for (var i = at + 1; i < steps.length; i++) i]);
    // Once the current poll has unlocked a branch, the answers that did it
    // are final: hide Back even if a previous step is still there.
    final branchLocked = step.poll.hasUnlockedBranch;
    final back = branchLocked
        ? null
        : find([for (var i = at - 1; i >= 0; i--) i]);
    final branch = asked.showIf;
    final picked = branch == null
        ? null
        : step.poll.questions[branch.question].chosen;
    final because = branch == null || picked == null
        ? null
        : 'Because you picked '
              '${step.poll.questions[branch.question].choices[picked]}';
    void go(int i) =>
        setState(() => _at = (poll: steps[i].poll.id, question: steps[i].q));
    final leading = widget.layout == IqBrandHeaderLayout.leading;
    final ready = asked.answered || step.poll.closedAt(now);
    final nextButton = IqButton(
      label: next == null ? 'Done' : 'Next question',
      showIcon: false,
      width: double.infinity,
      disabled: !ready || _celebrating,
      loading: next == null && _sending,
      onTap: () => next == null ? _sendWalk(business) : go(next),
    );
    final scroll = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        widget.padding.left,
        widget.padding.top,
        widget.padding.right,
        IqSpace.s2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          inset(_FailedVote(title: _failed)),
          _header(business, openPollNote),
          SizedBox(height: leading ? IqSpace.s4 : IqSpace.s3),
          inset(
            Text(
              pollStepLabel(
                at: at,
                count: steps.length,
                last: next == null,
                skipped: [for (var i = 0; i < at; i++) i].any(skipped),
              ),
              style: IqText.label.copyWith(color: IqColors.fg2),
            ),
          ),
          const SizedBox(height: IqSpace.s2),
          inset(IqStepMark(step: IqStepMarkStep.at(at, steps.length))),
          if (because != null) ...[
            const SizedBox(height: IqSpace.s3),
            inset(
              Text(because, style: IqText.small.copyWith(color: IqColors.fg2)),
            ),
          ],
          const SizedBox(height: IqSpace.s3),
          inset(
            Stack(
              children: [
                _card(step.sent, now, question: step.q, walking: step.poll),
                if (_celebrating)
                  const Positioned.fill(child: IqSparkleUnlock()),
              ],
            ),
          ),
        ],
      ),
    );
    final compact = widget.compact;
    return Column(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) Flexible(child: scroll) else Expanded(child: scroll),
        if (compact)
          const SizedBox(height: 1, child: ColoredBox(color: IqColors.line)),
        Padding(
          padding: compact
              ? const EdgeInsets.all(IqSpace.s4)
              : EdgeInsets.fromLTRB(
                  IqSpace.s4,
                  IqSpace.s2,
                  IqSpace.s4,
                  IqSpace.s2 + widget.bottomInset,
                ),
          child: compact
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (back != null) ...[
                      IqButton(
                        label: 'Back',
                        kind: IqButtonKind.ghost,
                        showIcon: false,
                        width: 120,
                        onTap: () => go(back),
                      ),
                      const SizedBox(width: IqSpace.s3),
                    ],
                    SizedBox(width: 200, child: nextButton),
                  ],
                )
              : back == null
              ? nextButton
              : Row(
                  children: [
                    Expanded(
                      child: IqButton(
                        label: 'Back',
                        kind: IqButtonKind.secondary,
                        showIcon: false,
                        width: double.infinity,
                        onTap: () => go(back),
                      ),
                    ),
                    const SizedBox(width: IqSpace.s3),
                    Expanded(child: nextButton),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The error banner over the polls when a vote did not go in: no answer
/// from the API, or a refusal ([title] keeps the first sentence then, as
/// the withdraw sheet does). It opens its slot as it slides down (240 ms)
/// and closes it again (180 ms) once a vote counts; under reduced motion it
/// fades and the polls move in one step.
class _FailedVote extends StatelessWidget {
  const _FailedVote({required this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final title = this.title;
    return AnimatedSwitcher(
      duration: motion(context, IqDurations.mark, fade: true),
      reverseDuration: motion(context, IqDurations.ink, fade: true),
      switchInCurve: IqCurves.easeOut,
      switchOutCurve: IqCurves.easeOut,
      transitionBuilder: (child, animation) => reduced
          ? FadeTransition(opacity: animation, child: child)
          : SizeTransition(
              sizeFactor: animation,
              alignment: Alignment.topCenter,
              child: FadeTransition(opacity: animation, child: child),
            ),
      child: title != null
          ? Padding(
              key: ValueKey(title),
              padding: const EdgeInsets.only(bottom: IqSpace.s3),
              child: IqBanner(
                kind: IqBannerKind.error,
                title: title,
                showAction: false,
              ),
            )
          : const SizedBox(key: ValueKey(false), width: double.infinity),
    );
  }
}
