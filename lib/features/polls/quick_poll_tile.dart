import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/deadline.dart';
import '../../data/polls_data.dart';
import '../../ui/poll_tile.dart';
import '../discover/business_art.dart';
import 'polls_state.dart';

/// A business's quick poll as an Exp/PollTile (Horizontal): its first
/// question and how many there are, or Answered once all are. A business
/// whose polls have all closed dims to half and takes no taps (480:22779).
class QuickPollTile extends ConsumerWidget {
  const QuickPollTile({
    super.key,
    required this.business,
    this.onTap,
    this.showResults = false,
  });

  final PollBusiness business;
  final VoidCallback? onTap;
  final bool showResults;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closed = pollsClosed(business, ref.watch(clockProvider)());
    // Each Completed poll shows its own artwork; fall back to the business
    // cover when a poll carries none.
    final cover = business.polls.isEmpty
        ? business.cover
        : business.polls.first.imageUrl ?? business.cover;
    final tile = IqPollTile(
      layout: IqPollTileLayout.horizontal,
      state: business.allAnswered
          ? IqPollTileState.answered
          : IqPollTileState.open,
      question: business.headline,
      meta: business.allAnswered
          ? 'Answered'
          : questions(business.walkQuestionCount),
      cover: businessCover(cover),
      logo: businessLogo(business.logo),
      progress: business.inProgress ? business.progress : null,
      onTap: closed && !showResults ? null : onTap,
    );
    return closed && !showResults ? Opacity(opacity: 0.5, child: tile) : tile;
  }
}
