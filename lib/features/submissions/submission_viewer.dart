import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/responsive.dart';
import '../../core/transitions.dart';
import '../../theme/theme.dart';
import '../../ui/brief_hero.dart';
import '../../ui/brief_sections.dart';
import '../../ui/top_bar.dart';
import '../shell/tablet_sheet.dart';
import 'brief_art.dart';
import 'deliverable_body.dart';
import 'submissions_state.dart';

/// The original brief and the complete answer without leaving the result.
Future<void> showSubmissionViewer(BuildContext context, SubmissionItem item) async {
  await context.push<void>(
    '/submissions/${item.id}/result/view',
    extra: item,
  );
}

class SubmissionViewer extends StatelessWidget {
  const SubmissionViewer({super.key, required this.item});

  final SubmissionItem item;

  static const double _topGap = 52;

  @override
  Widget build(BuildContext context) {
    final pairs = parseDeliverablePairs(item.submission.body);
    if (Layout.isTablet(context)) return _tablet(context, pairs);
    final media = MediaQuery.of(context);
    final lift = IqSheetRoute.liftOf(context);
    return CenteredContent(
      child: SizedBox(
        height: media.size.height - media.padding.top - _topGap,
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
                title: 'Your submission',
                onClose: () => context.pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    IqSpace.s5,
                    IqSpace.s2,
                    IqSpace.s5,
                    IqSpace.s5,
                  ),
                  child: _body(pairs),
                ),
              ),
              SizedBox(
                height: math.max(media.viewPadding.bottom, IqSpace.s4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tablet(BuildContext context, List<DeliverablePair> pairs) {
    return Material(
      color: IqColors.card,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              IqSpace.s5,
              IqSpace.s3,
              IqSpace.s3,
              IqSpace.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Your submission',
                    style: IqText.title.copyWith(color: IqColors.fg),
                  ),
                ),
                const TabletClose(),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                IqSpace.s5,
                IqSpace.s3,
                IqSpace.s5,
                IqSpace.s5,
              ),
              child: _body(pairs),
            ),
          ),
          const SizedBox(height: IqSpace.s4),
        ],
      ),
    );
  }

  Widget _body(List<DeliverablePair> pairs) {
    final brief = item.brief;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (brief != null) ...[
          IqBriefHero(
            height: 232,
            showDots: false,
            showLogo: false,
            cover: briefCover(brief),
            logo: briefLogo(brief),
          ),
          const SizedBox(height: IqSpace.s4),
          Text(
            brief.title,
            style: IqText.headline.copyWith(color: IqColors.fg),
          ),
          const SizedBox(height: IqSpace.s6),
          Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: ClipOval(child: briefLogo(brief, size: 40)),
              ),
              const SizedBox(width: IqSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Posted by',
                      style: IqText.small.copyWith(color: IqColors.fg3),
                    ),
                    Text(
                      brief.businessName ?? 'Private business',
                      style: IqText.bodyStrong.copyWith(color: IqColors.fg),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: IqSpace.s5),
          BriefSections(brief: brief),
        ],
        const SizedBox(height: IqSpace.s5),
        _Section(
          title: 'Your answer',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item.submission.title,
                style: IqText.bodyStrong.copyWith(color: IqColors.fg),
              ),
              const SizedBox(height: IqSpace.s4),
              for (final (index, pair) in pairs.indexed) ...[
                if (index > 0) ...[
                  const SizedBox(height: IqSpace.s4),
                  const Divider(color: IqColors.line, height: 1),
                  const SizedBox(height: IqSpace.s4),
                ],
                if (pair.prompt case final prompt?) ...[
                  Text(
                    pairs.length == 1
                        ? 'Deliverable'
                        : 'Deliverable ${index + 1}',
                    style: IqText.smallStrong.copyWith(color: IqColors.brand),
                  ),
                  const SizedBox(height: IqSpace.s1),
                  Text(
                    prompt,
                    style: IqText.bodyStrong.copyWith(color: IqColors.fg),
                  ),
                  const SizedBox(height: IqSpace.s2),
                ],
                Text(
                  pair.answer,
                  style: IqText.body.copyWith(color: IqColors.fg2),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: IqText.title.copyWith(color: IqColors.fg)),
        const SizedBox(height: IqSpace.s2),
        DefaultTextStyle(
          style: IqText.body.copyWith(color: IqColors.fg2),
          child: child,
        ),
      ],
    );
  }
}
