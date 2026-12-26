import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:iqly_mobile/data/activations_data.dart';
import 'package:iqly_mobile/data/activations_service.dart';
import 'package:iqly_mobile/data/polls_data.dart';
import 'package:iqly_mobile/data/polls_service.dart';

import 'app_harness.dart';
import 'polls_notifications_help_harness.dart';

/// Quick polls at the Figma 9:41, with no wait (the activations come from
/// pumpApp).
List<Override> discoverOverrides({PollsService? polls}) => [
  pollsServiceProvider.overrideWithValue(polls ?? instantPolls()),
];

/// The first [count] demo activations, answering at once: one keeps the
/// briefs in reach on a phone, none leaves Discover empty with no briefs.
class FewActivations extends DemoActivationsService {
  FewActivations([this.count = 1])
    : super(clock: () => figmaNow, load: Duration.zero, delay: Duration.zero);

  final int count;

  @override
  Future<List<Activation>> activations({bool fresh = false}) async =>
      (await super.activations(fresh: fresh)).take(count).toList();
}

/// Discover with one activation over its briefs.
List<Override> shortDiscover() => [
  ...discoverOverrides(),
  activationsServiceProvider.overrideWithValue(FewActivations()),
];

/// Discover with nothing over its briefs.
List<Override> onlyBriefs() => [
  pollsServiceProvider.overrideWithValue(NoPolls()),
  activationsServiceProvider.overrideWithValue(FewActivations(0)),
];

class NoPolls extends DemoPollsService {
  NoPolls() : super(clock: () => figmaNow, delay: Duration.zero);

  @override
  Future<List<PollBusiness>> businesses({bool fresh = false}) async => const [];
}

/// The polls, notifications and help lane as Discover shows it.
List<Override> pollsLane({PollsService? polls}) => laneOverrides(polls: polls);
