import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/deadline.dart';
import '../../core/session.dart';
import '../../data/api_client.dart';
import '../../data/kyc_service.dart';

const kycRefreshTtl = Duration(minutes: 15);

class KycController extends Notifier<KycState> {
  var _request = 0;

  @override
  KycState build() {
    ref.watch(accountProvider);
    ref.watch(kycServiceProvider);
    Future.microtask(() {
      if (ref.mounted) refresh();
    });
    return const KycState();
  }

  KycService get service => ref.read(kycServiceProvider);

  bool _current(int request) => ref.mounted && request == _request;

  Future<KycStatus?> refresh({bool force = true}) async {
    final now = ref.read(clockProvider)();
    if (!force &&
        state.fetchedAt != null &&
        now.isBefore(state.fetchedAt!.add(kycRefreshTtl))) {
      return state.status;
    }
    final request = ++_request;
    state = state.copyWith(loading: true, busy: false);
    try {
      final status = await service.status();
      if (!_current(request)) return null;
      state = KycState(
        status: status,
        loading: false,
        fetchedAt: ref.read(clockProvider)(),
      );
      return status;
    } on KycRefused catch (error) {
      if (_current(request)) {
        // A status *fetch* failed: the nudge may say "unavailable", but only
        // because we genuinely could not read the status, not because a
        // verification attempt was rejected. `statusError` is the single
        // channel the nudge watches; `error` also feeds the sheet banner.
        state = state.copyWith(
          loading: false,
          busy: false,
          error: error,
          statusError: error,
        );
      }
    } on Object {
      if (_current(request)) {
        state = state.copyWith(
          loading: false,
          busy: false,
          error: const KycRefused(KycProblem.unavailable),
          statusError: const KycRefused(KycProblem.unavailable),
        );
      }
    }
    return null;
  }

  Future<KycStatus?> verify(KycCheck check) =>
      _write((service) => service.verify(check));

  Future<KycStatus?> upload(KycCheckKind check, KycEvidence file) =>
      _write((service) => service.upload(check, file));

  Future<KycStatus?> _write(
    Future<KycStatus> Function(KycService service) send,
  ) async {
    if (!ref.mounted || state.busy) return state.status;
    final request = ++_request;
    final target = service;
    state = state.copyWith(busy: true);
    try {
      final status = await send(target);
      if (!_current(request)) return null;
      state = KycState(
        status: status,
        loading: false,
        fetchedAt: ref.read(clockProvider)(),
      );
      return status;
    } on KycRefused catch (error) {
      if (_current(request)) {
        // A verify / upload attempt was rejected (mismatch, failed check, etc.).
        // This is NOT a status outage: we deliberately leave `statusError`
        // untouched so the Discover nudge keeps showing the last good step
        // ("Complete KYC") instead of flipping to "KYC status unavailable".
        // The sheet still surfaces `error` inline with its "Try again" banner.
        state = state.copyWith(busy: false, error: error);
      }
    } on Object {
      if (_current(request)) {
        state = state.copyWith(
          busy: false,
          error: const KycRefused(KycProblem.unavailable),
        );
      }
    }
    return null;
  }
}

class KycState {
  const KycState({
    this.status,
    this.loading = true,
    this.busy = false,
    this.error,
    this.statusError,
    this.fetchedAt,
  });

  final KycStatus? status;
  final bool loading;
  final bool busy;

  /// Any last failure — status fetch or a rejected verify / upload. Only the
  /// KYC sheet reads this so a failed attempt can still show "Try again".
  final KycRefused? error;

  /// A failure to *read* the status. This is the only error the nudge watches:
  /// when it is set we genuinely do not know where the user stands, so the
  /// nudge collapses to "KYC status unavailable". A rejected verification
  /// attempt never sets this, so the nudge keeps its last good step copy.
  final KycRefused? statusError;
  final DateTime? fetchedAt;

  KycState copyWith({
    KycStatus? status,
    bool? loading,
    bool? busy,
    KycRefused? error,
    KycRefused? statusError,
    DateTime? fetchedAt,
  }) => KycState(
    status: status ?? this.status,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: error ?? this.error,
    statusError: statusError ?? this.statusError,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
}

final kycControllerProvider =
    NotifierProvider.autoDispose<KycController, KycState>(KycController.new);

/// Keeps a connectivity listener only while a Discover requirement remains.
final kycNudgeRefreshProvider = Provider<void>((ref) {
  final status = ref.watch(kycControllerProvider).status;
  if (status?.canSubmit == true && status?.canWithdraw == true) return;
  final api = ref.watch(apiClientProvider);
  if (api == null) return;
  final subscription = api.reachable.listen((_) {
    unawaited(ref.read(kycControllerProvider.notifier).refresh(force: false));
  });
  ref.onDispose(subscription.cancel);
});
