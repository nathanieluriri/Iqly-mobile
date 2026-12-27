import '../ui/avatar.dart';

/// One winner of a decided challenge.
class RankedWinner {
  const RankedWinner({
    required this.rank,
    required this.name,
    required this.amountKobo,
    this.avatar,
  });

  final int rank;
  final String name;
  final int amountKobo;
  final IqAvatarSpec? avatar;

  static RankedWinner? fromJson(Object? json) {
    if (json is! Map) return null;
    final rank = json['rank'];
    final amount = json['amount'];
    if (rank is! num || amount is! num) return null;
    final name = '${json['name'] ?? json['contributorName'] ?? ''}'.trim();
    return RankedWinner(
      rank: rank.toInt(),
      name: name.isEmpty ? 'Anonymous' : name,
      amountKobo: amount.toInt(),
      avatar: avatarSpecOf(json['avatar']),
    );
  }
}

/// A decided challenge on the leaderboard: its first three winners, how many
/// there are, and where the person came when they won.
class ChallengeBoard {
  const ChallengeBoard({
    required this.id,
    required this.title,
    required this.winners,
    required this.top,
    this.businessName,
    this.logo,
    this.yourRank,
    this.yourAmountKobo,
  });

  final String id;
  final String title;
  final String? businessName;
  final String? logo;
  final int winners;
  final List<RankedWinner> top;
  final int? yourRank;
  final int? yourAmountKobo;

  static ChallengeBoard? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final top = json['top'];
    final you = json['you'];
    final winners = json['winners'];
    return ChallengeBoard(
      id: json['id'] as String,
      title: '${json['title'] ?? 'Untitled'}',
      businessName: json['businessName'] as String?,
      logo: json['logoUrl'] as String?,
      winners: winners is num ? winners.toInt() : 0,
      top: [
        if (top is List)
          for (final row in top) ?RankedWinner.fromJson(row),
      ],
      yourRank: you is Map ? (you['rank'] as num?)?.toInt() : null,
      yourAmountKobo: you is Map ? (you['amount'] as num?)?.toInt() : null,
    );
  }
}

/// The avatar an API row carries. A photo comes without its bytes, so it
/// reads as none.
IqAvatarSpec? avatarSpecOf(Object? json) =>
    json is Map ? IqAvatarSpec.fromJson(json.cast<String, Object?>()) : null;
