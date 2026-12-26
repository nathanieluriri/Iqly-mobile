import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session.dart';

/// Answers the person has moved on from that the API cannot take until the
/// rest of the poll is answered, by poll and question. They are final, so
/// they are kept on the phone for the account across a close or a restart.
class PollLocks extends Notifier<Map<String, Map<int, int>>> {
  static String keyFor(String? account) => 'polls.locked.${account ?? ''}';

  late String _key;

  @override
  Map<String, Map<int, int>> build() {
    _key = keyFor(ref.watch(accountProvider));
    final kept = ref.watch(sharedPreferencesProvider).getString(_key);
    if (kept == null) return const {};
    try {
      return {
        for (final MapEntry(key: poll, value: answers)
            in (jsonDecode(kept) as Map<String, dynamic>).entries)
          poll: {
            for (final MapEntry(key: question, value: choice)
                in (answers as Map<String, dynamic>).entries)
              int.parse(question): choice as int,
          },
      };
    } on Object {
      return const {};
    }
  }

  void lock(String poll, int question, int choice) => _keep({
    ...state,
    poll: {...?state[poll], question: choice},
  });

  void forget(String poll) {
    if (state.containsKey(poll)) _keep({...state}..remove(poll));
  }

  void _keep(Map<String, Map<int, int>> locks) {
    state = locks;
    final prefs = ref.read(sharedPreferencesProvider);
    if (locks.isEmpty) {
      prefs.remove(_key).ignore();
      return;
    }
    prefs
        .setString(
          _key,
          jsonEncode({
            for (final MapEntry(key: poll, value: answers) in locks.entries)
              poll: {
                for (final MapEntry(key: question, value: choice)
                    in answers.entries)
                  '$question': choice,
              },
          }),
        )
        .ignore();
  }
}

final pollLocksProvider =
    NotifierProvider<PollLocks, Map<String, Map<int, int>>>(PollLocks.new);
