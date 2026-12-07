import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pilara/screens/impact_calculator_screen.dart';
import 'package:pilara/screens/weekly_challenge_screen.dart';
import 'package:pilara/services/pilara_api.dart';

class _MemoryTokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'test-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}

void main() {
  testWidgets('weekly challenge shows an explicit empty state', (tester) async {
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/api/auth/me' => {
              'user': {
                'id': 42,
                'name': 'Pilara User',
                'email': 'user@example.com',
                'bio': '',
                'isAdmin': false,
              },
            },
          '/api/me/weekly-challenge' => {
              'challenge': null,
              'participation': null,
            },
          '/api/me/weekly-challenges/history' => {'history': <Object>[]},
          _ => throw StateError('Unexpected API request: ${request.url.path}'),
        };
        return http.Response(jsonEncode(response), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: WeeklyChallengeScreen(api: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('No active weekly challenge'), findsOneWidget);
    expect(
      find.text('A challenge will appear here when one is published.'),
      findsOneWidget,
    );
  });

  testWidgets('basic calculator handles button input and evaluation',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ImpactCalculatorScreen()),
    );
    await tester.tap(find.byType(Tab).at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2').last);
    await tester.tap(find.text('+'));
    await tester.tap(find.text('3').last);
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();

    expect(find.text('5').first, findsOneWidget);
  });
}
