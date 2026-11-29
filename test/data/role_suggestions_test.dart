import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/data/api_client.dart';
import 'package:iqly_mobile/data/reference_data.dart';
import 'package:iqly_mobile/data/role_suggestions.dart';
import 'package:iqly_mobile/features/onboarding/role_picker_field.dart';
import 'package:iqly_mobile/features/onboarding/onboarding_sheets.dart';

import '../support/live_api.dart';

void main() {
  test('bundled roles include the shared examples and keep a custom role', () {
    final roles = mergeRoleSuggestions(['  Community   organizer  ']);
    expect(roles, contains('Community organizer'));
    expect(roles, contains('Software Engineer'));
    expect(roles, contains('UX Researcher'));
    expect(roles.length, greaterThan(200));
    expect(roles, isNot(contains('community organizer')));
  });

  test('live roles are merged with the bundle and the saved role', () async {
    final api = FakeApi({
      'GET /profiles/contributors/roles': (_) =>
          answer(['Marine Engineer', 'software engineer']),
    });
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api.client)],
    );
    addTearDown(container.dispose);

    final options = await container.read(
      roleSuggestionsProvider('Community organiser').future,
    );
    expect(options.map((option) => option.value), contains('Marine Engineer'));
    expect(
      options.map((option) => option.value),
      contains('software engineer'),
    );
    expect(
      options.map((option) => option.value),
      contains('Community organiser'),
    );
    expect(
      options.where(
        (option) => option.value.toLowerCase() == 'software engineer',
      ),
      hasLength(1),
    );
    expect(api.to('GET /profiles/contributors/roles'), hasLength(1));
  });

  test('offline roles keep the bundle and the saved role', () async {
    final api = FakeApi()..offline = true;
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api.client)],
    );
    addTearDown(container.dispose);

    final options = await container.read(
      roleSuggestionsProvider('Community organiser').future,
    );
    expect(
      options.map((option) => option.value),
      contains('Software Engineer'),
    );
    expect(
      options.map((option) => option.value),
      contains('Community organiser'),
    );
  });

  testWidgets('Roles opens a searchable sheet and preserves a saved role', (
    tester,
  ) async {
    final api = FakeApi({
      'GET /profiles/contributors/roles': (_) => answer(['Marine Engineer']),
    });
    String? picked;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api.client)],
        child: MaterialApp(
          home: Scaffold(
            body: RolePickerField(
              value: 'Community organiser',
              onChanged: (value) => picked = value,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Community organiser'));
    await tester.pumpAndSettle();
    expect(find.byType(OptionSheet), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, 'Community');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(OptionSheet),
        matching: find.text('Community organiser'),
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(EditableText).last, 'Marine');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(OptionSheet),
        matching: find.text('Marine Engineer'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Marine Engineer'));
    await tester.pumpAndSettle();
    expect(picked, 'Marine Engineer');
  });

  test('role options use the shared reference value type', () {
    expect(
      mergeRoleSuggestions(['Custom role'])
          .map((role) => RefOption(role, role)),
      hasLength(mergeRoleSuggestions(['Custom role']).length),
    );
  });
}
