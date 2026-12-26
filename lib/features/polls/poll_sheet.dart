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
import 'poll_locks.dart';
import 'polls_state.dart';
import '../shell/tablet_sheet.dart' show TabletClose;

/// B2 · Polls · Orchid Foods · open (33:169), voted (33:289) and done
/// (480:22679): one business's polls in a sheet on paper (radius 28) over
/// the Quick polls page, behind Flags.polls, its top 52 under the status
/// bar. Exp/BrandHeader (Centered) says how long the polls take; once every
/// question is answered the title turns to "You’re done" and the header
/// says the answers went in. A pick stays on the phone and can move until
/// Next or Done saves it; a saved answer is final. One that does not go in
/// keeps the pick, with the error haptic and banner. Dragging the sheet up
/// opens the same polls as a page (345:15957).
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
  String? _failed;
  bool _looked = false;

  /// The answer picked on the question on screen, not saved yet.
  ({String poll, int question, int choice})? _pick;

  /// The question kept on screen while its answer goes in and, when that
  /// answer unlocks a hidden follow-up, while the Sparkle Unlock plays.
  ({String poll, int question})? _held;
  bool _celebrating = false;

  bool get _sending => _held != null && !_celebrating;

  static String _key(String poll, int question) => '$poll#$question';

  /// [poll] with the answers locked on this phone on it, nothing counted.
  Poll _view(Poll poll) {
    if (poll.voted) return poll;
    var view = poll;
    final locked = ref.read(pollLocksProvider)[poll.id] ?? const {};
    for (final MapEntry(key: q, value: choice) in locked.entries) {
      if (q >= view.questions.length || view.questions[q].answered) continue;
      if (choice >= view.questions[q].choices.length) continue;
      view = view.withPick(choice, question: q);
    }
    return view;
  }

  /// Next or Done: saves the pick for good. The API takes the first answer
  /// alone and a finished poll whole, but not a set with a gap, so an
  /// answer between the two is locked on the phone and goes with the last.
  Future<void> _save(Poll poll, int question, int choice) async {
    if (_held != null) return;
    final before = _view(poll);
    final after = before.withPick(choice, question: question);
    setState(() {
      _held = (poll: poll.id, question: question);
      _failed = null;
    });
    final polls = ref.read(pollsProvider.notifier);
    final locks = ref.read(pollLocksProvider.notifier);
    final VoteOutcome outcome;
    if (after.voted) {
      outcome = await polls.answer(poll.id, after.answers);
      if (outcome == VoteOutcome.counted) locks.forget(poll.id);
    } else if (question == 0) {
      outcome = await polls.vote(poll.id, choice);
    } else {
      locks.lock(poll.id, question, choice);
      outcome = VoteOutcome.counted;
    }
    if (!mounted) return;
    if (outcome == VoteOutcome.counted) {
      _pick = null;
      if (before.unlockedBranchIn(after)) {
        setState(() => _celebrating = true);
        if (!MediaQuery.disableAnimationsOf(context)) {
          await Future<void>.delayed(IqSparkleUnlock.duration);
          if (!mounted) return;
        }
      }
    }
    setState(() {
      _held = null;
      _celebrating = false;
    });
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
    if (outcome == VoteOutcome.counted) return;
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

  /// One question at a time under the business (1600:33055 to 1600:33991),
  /// each saved before the next, then every result (1600:34175). A hidden
  /// follow-up is never hinted at: it joins the count only once the saved
  /// answers ask it, and the button reads Next only when the pick on screen
  /// leads to another question.
  @override
  Widget build(BuildContext context) {
    ref.watch(pollLocksProvider);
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
    final steps = [
      for (final poll in business.polls)
        for (final q in _view(poll).walkQuestions)
          (poll: _view(poll), saved: poll, q: q),
    ];
    final held = _held;
    final at = held == null
        ? steps.indexWhere(
            (s) => !s.poll.questions[s.q].answered && !s.poll.closedAt(now),
          )
        : steps.indexWhere(
            (s) => s.poll.id == held.poll && s.q == held.question,
          );
    final step = at < 0 ? null : steps[at];
    final branch = step?.poll.questions[step.q].showIf;
    final because = branch == null
        ? null
        : step!.poll.questions[branch.question];
    final pick = _pick;
    final choice =
        step != null && pick?.poll == step.poll.id && pick?.question == step.q
        ? pick!.choice
        : null;
    final compact = widget.compact;
    final scroll = SingleChildScrollView(
      padding: step == null
          ? widget.padding
          : widget.padding.copyWith(bottom: IqSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          inset(_FailedVote(title: _failed)),
          _header(
            business,
            widget.done && step == null
                ? pollDoneDetail(business)
                : openPollNote,
          ),
          SizedBox(height: leading ? IqSpace.s4 : IqSpace.s3),
          if (step != null && steps.length > 1) ...[
            inset(
              Text(
                pollStepLabel(at: at, count: steps.length),
                style: IqText.label.copyWith(color: IqColors.fg2),
              ),
            ),
            const SizedBox(height: IqSpace.s2),
            inset(IqStepMark(step: IqStepMarkStep.at(at, steps.length))),
            const SizedBox(height: IqSpace.s3),
          ],
          if (because?.chosen case final picked?) ...[
            inset(
              Text(
                'Because you picked ${because!.choices[picked]}',
                style: IqText.small.copyWith(color: IqColors.fg2),
              ),
            ),
            const SizedBox(height: IqSpace.s3),
          ],
          if (step != null)
            KeyedSubtree(
              key: ValueKey(_key(step.poll.id, step.q)),
              child: inset(
                Stack(
                  children: [
                    _askCard(step.saved, step.q, now, choice),
                    if (_celebrating)
                      const Positioned.fill(child: IqSparkleUnlock()),
                  ],
                ),
              ),
            )
          else
            for (final (i, card) in [
              for (final s in steps)
                if (s.q == 0 || s.poll.questions[s.q].answered) s,
            ].indexed) ...[
              if (i > 0) const SizedBox(height: IqSpace.s3),
              KeyedSubtree(
                key: ValueKey(_key(card.poll.id, card.q)),
                child: inset(
                  Stack(children: [_resultCard(card.poll, card.q, now)]),
                ),
              ),
            ],
        ],
      ),
    );
    final button = step == null || choice == null
        ? null
        : IqButton(
            label: _leadsOn(steps, step.poll, step.q, choice, now)
                ? 'Next'
                : 'Done',
            showIcon: false,
            width: compact ? 200 : double.infinity,
            disabled: _celebrating,
            loading: _sending,
            onTap: () => _save(step.saved, step.q, choice),
          );
    return Column(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) Flexible(child: scroll) else Expanded(child: scroll),
        _Slot(
          child: button == null
              ? null
              : Padding(
                  key: const ValueKey('save'),
                  padding: compact
                      ? const EdgeInsets.all(IqSpace.s4)
                      : EdgeInsets.fromLTRB(
                          IqSpace.s4,
                          IqSpace.s2,
                          IqSpace.s4,
                          IqSpace.s2 + widget.bottomInset,
                        ),
                  child: compact
                      ? Align(alignment: Alignment.centerRight, child: button)
                      : button,
                ),
        ),
      ],
    );
  }

  /// Whether another question follows once [choice] answers [question].
  bool _leadsOn(
    List<({Poll poll, Poll saved, int q})> steps,
    Poll poll,
    int question,
    int choice,
    DateTime now,
  ) {
    if (!poll.withPick(choice, question: question).voted) return true;
    return steps.any(
      (s) =>
          s.poll.id != poll.id &&
          !s.poll.questions[s.q].answered &&
          !s.poll.closedAt(now),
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

  static String _timeLeft(Poll poll, DateTime now) => poll.closedAt(now)
      ? ''
      : '${pollTimeLeft(timeLeft(poll.closesAt, now)!)} left';

  static List<IqPollCardOption> _options(PollQuestion asked) {
    final shares = asked.shares;
    return [
      for (final (i, choice) in asked.choices.indexed)
        IqPollCardOption(choice, shares[i] / 100),
    ];
  }

  Widget _askCard(Poll poll, int question, DateTime now, int? choice) {
    final asked = poll.questions[question];
    return IqPollCard(
      question: asked.question,
      options: _options(asked),
      votes: asked.total,
      timeLeft: _timeLeft(poll, now),
      selected: choice,
      hint: 'Pick one',
      onVote: _held != null
          ? null
          : (choice) => setState(() {
              _pick = (poll: poll.id, question: question, choice: choice);
              _failed = null;
            }),
    );
  }

  Widget _resultCard(Poll poll, int question, DateTime now) {
    final asked = poll.questions[question];
    return IqPollCard(
      question: asked.question,
      state: asked.answered ? IqPollCardState.voted : IqPollCardState.closed,
      options: _options(asked),
      votes: asked.total,
      timeLeft: _timeLeft(poll, now),
      chosen: asked.chosen ?? 0,
      onVote: (_) => IqToast.show(
        context,
        asked.answered
            ? 'Your response has already been recorded.'
            : 'No longer accepting responses',
      ),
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
  Widget build(BuildContext context) => _Slot(
    child: title == null
        ? null
        : Padding(
            key: ValueKey(title),
            padding: const EdgeInsets.only(bottom: IqSpace.s3),
            child: IqBanner(
              kind: IqBannerKind.error,
              title: title!,
              showAction: false,
            ),
          ),
  );
}

/// Opens as its [child] comes and closes as it goes; nothing while null.
class _Slot extends StatelessWidget {
  const _Slot({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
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
      child:
          child ?? const SizedBox(key: ValueKey(false), width: double.infinity),
    );
  }
}
