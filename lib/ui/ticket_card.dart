import 'package:flutter/material.dart';

import '../core/motion.dart';
import '../theme/theme.dart';
import 'bookmark.dart';
import 'highlight.dart';
import 'perforation.dart';
import 'pressable.dart';
import 'urgency.dart';
import 'vector.dart';

enum IqTicketCardKind { hero, list }

/// Exp/TicketCard: a brief as a ticket. The main area carries who, what and
/// the deadline chip; the stub carries the reward pool, the rule and the
/// spots left ([spots], hidden when null for an open capacity). Hero is the
/// dark ticket for Closing soon, List the paper one. [showBookmark] reveals
/// an Exp/Bookmark (Ink on Hero, Paper on List) that flips through
/// [onBookmarkChanged]; [onTap] opens the brief.
///
/// Pressing scales the ticket to .98 (120 ms ease-out, back in 160), as the
/// kit's ActivationTicket does (spec 5.24, build extension); no scale under
/// reduced motion.
///
/// Figma over brief: the default Meta is the category ("Sunline · Marketing"), not the tier.
/// Figma over brief: the title box is 40 tall, so both kinds show at most two lines.
/// Figma over brief: the List bookmark sits top right (198, 6), the Hero one level with the chip (150, 136).
class IqTicketCard extends StatelessWidget {
  const IqTicketCard({
    super.key,
    this.kind = IqTicketCardKind.hero,
    this.title = 'A tagline for a solar kiosk network',
    this.meta = 'Sunline · Marketing',
    this.initial = 'S',
    this.reward = '₦150,000',
    this.rule = 'Top 10% paid',
    this.showRule = true,
    this.showBookmark = false,
    this.spots = '12 spots left',
    this.showSpotsMarker = true,
    this.urgency = '6h left',
    this.urgencyTone,
    this.bookmarkState = IqBookmarkState.off,
    this.onBookmarkChanged,
    this.onTap,
  });

  final IqTicketCardKind kind;
  final String title;
  final String meta;
  final String initial;
  final String reward;
  final String rule;
  final bool showRule;
  final bool showBookmark;
  final String? spots;

  /// Off for open capacity: Discover screens hide the Highlight marker
  /// behind "No limit".
  final bool showSpotsMarker;
  final String urgency;

  /// Defaults to Hot on Hero and Warm on List, as in Figma.
  final IqUrgencyTone? urgencyTone;
  final IqBookmarkState bookmarkState;
  final ValueChanged<IqBookmarkState>? onBookmarkChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hero = kind == IqTicketCardKind.hero;
    final width = hero ? 300.0 : 358.0;
    final height = hero ? 188.0 : 136.0;
    final stubX = hero ? 210.0 : 260.0;
    final text = hero ? IqColors.sidebarFg : IqColors.brand;
    final soft = hero ? IqColors.sidebarFg : IqColors.fg3;

    final reduced = MediaQuery.disableAnimationsOf(context);
    return IqPressable(
      onTap: onTap,
      semanticLabel: title,
      builder: (context, pressed) => AnimatedScale(
        scale: pressed && !reduced ? IqScale.cardPress : 1,
        duration: pressMotion(context, pressed),
        curve: IqCurves.easeOut,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              if (hero)
                const Positioned.fill(
                  child: IqVector(
                    'assets/vectors/ticket-card-ticket-hero.svg',
                    color: IqColors.brand,
                  ),
                )
              else ...const [
                Positioned.fill(
                  child: IqVector(
                    'assets/vectors/ticket-card-ticket-list-fill.svg',
                    color: IqColors.card,
                  ),
                ),
                Positioned.fill(
                  child: IqVector(
                    'assets/vectors/ticket-card-ticket-list-stroke.svg',
                    color: IqColors.line,
                  ),
                ),
              ],
              Positioned(
                left: (hero ? 196 : 246) - 0.75,
                top: 13,
                bottom: 13,
                width: 1.5,
                child: IqPerforation(
                  color: hero ? IqColors.sidebarBorder : IqColors.line2,
                ),
              ),
              Positioned(
                left: 16,
                top: 16,
                width: hero ? 170 : 182,
                height: 26,
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: hero
                            ? IqColors.sidebarAccent
                            : IqColors.tintStrong,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        initial,
                        maxLines: 1,
                        style: IqText.label.copyWith(
                          color: hero ? IqColors.sidebarFg : IqColors.brand,
                        ),
                      ),
                    ),
                    const SizedBox(width: IqSpace.s2),
                    Expanded(
                      child: _Meta(
                        meta,
                        style: IqText.small.copyWith(
                          color: hero
                              ? IqColors.sidebarFg.withValues(alpha: 0.8)
                              : IqColors.fg3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                top: 52,
                width: hero ? 168 : 218,
                height: 40,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: IqText.cardTitle.copyWith(color: text),
                ),
              ),
              if (hero) ...[
                Positioned(
                  left: 16,
                  top: 144,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: showBookmark ? 126 : 172,
                    ),
                    child: IqUrgency(
                      text: urgency,
                      tone: urgencyTone ?? IqUrgencyTone.hot,
                    ),
                  ),
                ),
                if (showRule)
                  Positioned(left: 210, top: 67, right: 4, child: _rule(hero)),
              ] else
                Positioned(
                  left: 16,
                  top: 92,
                  width: 222,
                  child: Row(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: showRule ? 222 - _ruleGap : 222,
                        ),
                        child: IqUrgency(
                          text: urgency,
                          tone: urgencyTone ?? IqUrgencyTone.warm,
                        ),
                      ),
                      if (showRule) ...[
                        const SizedBox(width: _ruleGap),
                        Expanded(child: _rule(hero)),
                      ],
                    ],
                  ),
                ),
              Positioned(
                left: stubX,
                top: 28,
                right: IqSpace.s2,
                child: _Fit(
                  Text(
                    'Reward pool'.toUpperCase(),
                    maxLines: 1,
                    softWrap: false,
                    style: IqText.mono.copyWith(
                      color: hero ? soft.withValues(alpha: 0.75) : soft,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: stubX,
                top: 44,
                right: IqSpace.s2,
                child: _Fit(
                  Text(
                    reward,
                    maxLines: 1,
                    softWrap: false,
                    style: IqText.figureSmall.copyWith(color: text),
                  ),
                ),
              ),
              if (spots != null)
                Positioned(
                  left: hero ? 201 : 256,
                  top: hero ? 148 : 96,
                  child: showSpotsMarker
                      ? IqHighlight(
                          text: spots!,
                          tone: hero
                              ? IqHighlightTone.inverse
                              : IqHighlightTone.orange,
                          style: IqText.smallStrong,
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: IqSpace.s1,
                            vertical: 1,
                          ),
                          child: Text(
                            spots!,
                            maxLines: 1,
                            softWrap: false,
                            style: IqText.smallStrong.copyWith(
                              color: hero ? IqColors.primaryFg : IqColors.brand,
                            ),
                          ),
                        ),
                ),
              if (showBookmark)
                Positioned(
                  left: hero ? 150 : 198,
                  top: hero ? 136 : 6,
                  child: IqBookmark(
                    state: bookmarkState,
                    tone: hero ? IqBookmarkTone.ink : IqBookmarkTone.paper,
                    onChanged: onBookmarkChanged,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _ruleGap = 10;

  Widget _rule(bool hero) => Text(
    rule,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: IqText.small.copyWith(
      color: hero ? IqColors.primaryFg.withValues(alpha: 0.8) : IqColors.fg3,
    ),
  );
}

/// Shrinks a stub line that would touch the ticket's edge.
class _Fit extends StatelessWidget {
  const _Fit(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: child,
  );
}

/// "Business · Tier": a long business name gives way first, so the tier
/// after the last separator shows in full. When the tier would leave the name
/// less than 40 pt (large text), the whole line ellipsizes instead.
class _Meta extends StatelessWidget {
  const _Meta(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    Text part(String value) => Text(
      value,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final cut = text.lastIndexOf(' · ');
    if (cut < 0) return part(text);
    final tail = text.substring(cut);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: tail, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final fits = painter.width + 40 <= constraints.maxWidth;
        painter.dispose();
        if (!fits) return part(text);
        return Row(
          children: [
            Flexible(child: part(text.substring(0, cut))),
            part(tail),
          ],
        );
      },
    );
  }
}
