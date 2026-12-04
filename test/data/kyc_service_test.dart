import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iqly_mobile/data/api_client.dart';
import 'package:iqly_mobile/data/token_store.dart';
import 'package:iqly_mobile/data/kyc_service.dart';

import 'live/live_data_fixtures.dart';

Map<String, Object?> statusJson({
  bool required = true,
  bool verified = false,
  int tier = 1,
  int requiredTier = 2,
  String nextCheck = 'document',
}) => {
  'required': required,
  'verified': verified,
  'provider': 'mock',
  'tier': tier,
  'method': 'nin',
  'last4': '1234',
  'verifiedAt': null,
  'requiredTier': requiredTier,
  'nextCheck': nextCheck,
  'checks': {
    'identity': 'passed',
    'bank_match': 'passed',
    'document': nextCheck == 'document' ? 'not_started' : 'passed',
    'selfie': 'not_started',
    'liveness': 'not_started',
    'aml_individual': 'passed',
  },
  'limits': {
    'documentKobo': 10000000,
    'biometricKobo': 100000000,
    'livenessRequired': false,
  },
};

void main() {
  test('parses progressive status and next check', () {
    final status = KycStatus.fromJson(statusJson());
    expect(status.tier, 1);
    expect(status.requiredTier, 2);
    expect(status.nextCheck, KycCheckKind.document);
    expect(status.checks[KycCheckKind.identity], KycCheckState.passed);
    expect(status.needsCheck, isTrue);
    expect(status.canWithdraw, isFalse);
  });

  test('verified tier is required for withdrawal', () {
    expect(
      KycStatus.fromJson(statusJson(verified: true)).canWithdraw,
      isFalse,
    );
    expect(
      KycStatus.fromJson(
        statusJson(verified: true, tier: 2, nextCheck: 'none'),
      ).canWithdraw,
      isTrue,
    );
    expect(
      KycStatus.fromJson(
        statusJson(required: false, nextCheck: 'none'),
      ).needsCheck,
      isFalse,
    );
  });

  test('unknown status enums fail closed', () {
    for (final change in [
      {'nextCheck': 'surprise'},
      {'provider': 'surprise'},
      {'method': 'surprise'},
      {
        'checks': {'surprise': 'passed'},
      },
      {
        'checks': {'identity': 'surprise'},
      },
    ]) {
      expect(
        () => KycStatus.fromJson({...statusJson(), ...change}),
        throwsFormatException,
      );
    }
  });

  test('withdrawal requires every check for the required tier', () {
    final checks = {
      'identity': 'passed',
      'bank_match': 'passed',
      'aml_individual': 'passed',
      'document': 'passed',
    };
    final ready = {
      ...statusJson(verified: true, tier: 2, nextCheck: 'none'),
      'checks': checks,
    };
    expect(KycStatus.fromJson(ready).canWithdraw, isTrue);
    for (final check in [
      'identity',
      'bank_match',
      'aml_individual',
      'document',
    ]) {
      for (final value in ['pending', 'failed', 'review', 'not_started']) {
        expect(
          KycStatus.fromJson({
            ...ready,
            'checks': {...checks, check: value},
          }).canWithdraw,
          isFalse,
          reason: '$check must be passed, not $value',
        );
      }
    }
    expect(
      KycStatus.fromJson({...ready, 'nextCheck': 'document'}).canWithdraw,
      isFalse,
    );
  });

  test('provider outage is not treated as verified', () async {
    final api = FakeApi()..offline = true;
    final service = KycService(api.api());
    await expectLater(service.status(), throwsA(isA<KycRefused>()));
  });

  test('missing KYC configuration has a calm setup message', () {
    final failure = const KycRefused(KycProblem.notConfigured);
    expect(
      kycError(failure),
      "Account verification isn’t set up yet. Please try again later.",
    );
  });

  test('configuration and review refusals never advance', () async {
    for (final code in ['KYC_NOT_CONFIGURED', 'KYC_REVIEW', 'KYC_FAILED']) {
      final api = FakeApi();
      api.on('GET', '/me/kyc', (_) => refused(503, code));
      await expectLater(
        KycService(api.api()).status(),
        throwsA(
          isA<KycRefused>().having(
            (e) => e.problem,
            'problem',
            code == 'KYC_REVIEW'
                ? KycProblem.review
                : code == 'KYC_FAILED'
                ? KycProblem.failed
                : code == 'KYC_NOT_CONFIGURED'
                ? KycProblem.notConfigured
                : KycProblem.unavailable,
          ),
        ),
      );
    }
  });

  test(
    'identity and evidence writes carry unique idempotency keys',
    () async {
      final api = FakeApi();
      api.data('POST', '/me/kyc', statusJson(nextCheck: 'document'));
      api.data('POST', '/me/kyc/document', statusJson(nextCheck: 'selfie'));
      api.data(
        'POST',
        '/me/kyc/selfie',
        statusJson(tier: 2, nextCheck: 'none'),
      );
      final service = KycService(api.api());
      await service.verify(
        const KycCheck(
          method: KycMethod.nin,
          number: '12345678901',
          firstName: 'Ada',
          lastName: 'Obi',
        ),
      );
      await service.upload(
        KycCheckKind.document,
        const KycEvidence(
          filename: 'id.png',
          bytes: [1, 2, 3],
          contentType: 'image/png',
        ),
      );
      await service.upload(
        KycCheckKind.selfie,
        const KycEvidence(
          filename: 'selfie.jpg',
          bytes: [4, 5, 6],
          contentType: 'image/jpeg',
        ),
      );
      final keys = [
        for (final request in api.requests)
          if (request.method == 'POST') request.headers['idempotency-key'],
      ];
      expect(keys, hasLength(3));
      expect(
        keys,
        everyElement(isA<String>().having((s) => s, 'key', isNotEmpty)),
      );
      expect(keys.toSet(), hasLength(3));
    },
  );

  test('retries reuse the key for the same logical attempt', () async {
    final api = FakeApi();
    api.data('POST', '/me/kyc', statusJson());
    api.data('POST', '/me/kyc/document', statusJson());
    var keys = 0;
    final service = KycService(api.api(), newKey: () => 'key-${++keys}');
    const check = KycCheck(
      method: KycMethod.nin,
      number: '12345678901',
      firstName: 'Ada',
      lastName: 'Obi',
    );
    const file = KycEvidence(
      filename: 'id.png',
      bytes: [1],
      contentType: 'image/png',
    );
    await service.verify(check);
    await service.verify(check);
    await service.upload(KycCheckKind.document, file);
    await service.upload(KycCheckKind.document, file);
    expect(api.to('/me/kyc').map((r) => r.headers['idempotency-key']), [
      'key-1',
      'key-1',
    ]);
    expect(
      api.to('/me/kyc/document').map((r) => r.headers['idempotency-key']),
      ['key-2', 'key-2'],
    );
    expect(keys, 2);
  });

  const identity = KycCheck(
    method: KycMethod.nin,
    number: '12345678901',
    firstName: 'Ada',
    lastName: 'Obi',
  );

  for (final code in [
    'KYC_MISMATCH',
    'KYC_FAILED',
    'KYC_BANK_MISMATCH',
    'KYC_NOT_CONFIGURED',
  ]) {
    test(
      '$code allows an identical identity check with a fresh key',
      () async {
        final api = FakeApi();
        api.on('POST', '/me/kyc', (_) => refused(422, code));
        var keys = 0;
        final service = KycService(
          api.api(),
          newKey: () => 'key-${++keys}',
        );
        await expectLater(
          service.verify(identity),
          throwsA(isA<KycRefused>()),
        );
        api.data('POST', '/me/kyc', statusJson());
        await service.verify(identity);
        expect(api.to('/me/kyc').map((r) => r.headers['idempotency-key']), [
          'key-1',
          'key-2',
        ]);
      },
    );
  }

  for (final code in [
    'KYC_PENDING',
    'KYC_REVIEW',
    'KYC_REVIEW_REQUIRED',
    'KYC_REJECTED',
    'VERIFICATION_IN_PROGRESS',
    'KYC_UNAVAILABLE',
    'INTERNAL_ERROR',
  ]) {
    test(
      '$code without a terminal marker preserves the identity key',
      () async {
        final api = FakeApi();
        api.on('POST', '/me/kyc', (_) => refused(503, code));
        var keys = 0;
        final service = KycService(
          api.api(),
          newKey: () => 'key-${++keys}',
        );
        await expectLater(
          service.verify(identity),
          throwsA(isA<KycRefused>()),
        );
        await expectLater(
          service.verify(identity),
          throwsA(isA<KycRefused>()),
        );
        expect(api.to('/me/kyc').map((r) => r.headers['idempotency-key']), [
          'key-1',
          'key-1',
        ]);
      },
    );
  }

  test(
    'a confirmed terminal provider error permits a fresh attempt',
    () async {
      final api = FakeApi();
      api.on(
        'POST',
        '/me/kyc',
        (_) => http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'KYC_UNAVAILABLE',
              'message': 'Provider response could not be read.',
              'details': {'attemptComplete': true},
            },
          }),
          422,
          headers: {'content-type': 'application/json'},
        ),
      );
      var keys = 0;
      final service = KycService(api.api(), newKey: () => 'key-${++keys}');
      await expectLater(
        service.verify(identity),
        throwsA(isA<KycRefused>()),
      );
      api.data('POST', '/me/kyc', statusJson());
      await service.verify(identity);
      expect(api.to('/me/kyc').map((r) => r.headers['idempotency-key']), [
        'key-1',
        'key-2',
      ]);
    },
  );

  test(
    'a dropped identity response preserves the key for recovery',
    () async {
      final api = FakeApi()..offline = true;
      var keys = 0;
      final service = KycService(api.api(), newKey: () => 'key-${++keys}');
      await expectLater(
        service.verify(identity),
        throwsA(isA<KycRefused>()),
      );
      api.offline = false;
      api.data('POST', '/me/kyc', statusJson());
      await service.verify(identity);
      expect(api.to('/me/kyc').map((r) => r.headers['idempotency-key']), [
        'key-1',
        'key-1',
      ]);
    },
  );

  test(
    'a late refusal cannot clear a newer identity attempt key',
    () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final sent = <String?>[];
      final client = MockClient((request) async {
        sent.add(request.headers['idempotency-key']);
        if (sent.length == 1) {
          started.complete();
          return response.future;
        }
        return ok(statusJson());
      });
      final api = ApiClient(
        tokens: MemoryTokenStore('test-session'),
        client: client,
        baseUrl: 'https://api.test',
      );
      var keys = 0;
      final service = KycService(api, newKey: () => 'key-${++keys}');
      final first = expectLater(
        service.verify(identity),
        throwsA(isA<KycRefused>()),
      );
      await started.future;
      const changed = KycCheck(
        method: KycMethod.nin,
        number: '12345678901',
        firstName: 'Ada',
        lastName: 'Okafor',
      );
      await service.verify(changed);
      response.complete(refused(422, 'KYC_MISMATCH'));
      await first;
      await service.verify(changed);
      expect(sent, ['key-1', 'key-2', 'key-2']);
      client.close();
    },
  );

  test(
    'uploads enforce size and check-specific file types before sending',
    () async {
      final api = FakeApi();
      final service = KycService(api.api());
      final oversized = KycEvidence(
        filename: 'id.png',
        bytes: List.filled(10 * 1024 * 1024 + 1, 0),
        contentType: 'image/png',
      );
      await expectLater(
        service.upload(KycCheckKind.document, oversized),
        throwsA(
          isA<KycRefused>().having(
            (e) => e.problem,
            'problem',
            KycProblem.invalid,
          ),
        ),
      );
      for (final check in [KycCheckKind.selfie, KycCheckKind.liveness]) {
        await expectLater(
          service.upload(
            check,
            const KycEvidence(
              filename: 'id.pdf',
              bytes: [1],
              contentType: 'application/pdf',
            ),
          ),
          throwsA(isA<KycRefused>()),
        );
      }
      expect(api.requests, isEmpty);
    },
  );
}
