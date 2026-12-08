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

Map<String, Object?> _challengeJson({
  required String id,
  required String status,
  String title = 'Weekly challenge',
  DateTime? cancelledAt,
  String? coverImageDataUrl,
}) =>
    {
      'id': id,
      'title': title,
      'description': 'Complete the weekly target.',
      'objectiveType': 'scan_count',
      'target': 3,
      'startsAt': '2026-06-08T00:00:00.000Z',
      'endsAt': '2026-06-15T00:00:00.000Z',
      'status': status,
      'rewardPoints': 25,
      'cancelledAt': cancelledAt?.toIso8601String(),
      'coverImageDataUrl': coverImageDataUrl,
    };

void main() {
  test('weekly challenge decodes its inline JPEG cover data', () {
    final imageBytes = [0xff, 0xd8, 0x01, 0xff, 0xd9];
    final challenge = WeeklyChallenge.fromJson(
      Map<String, dynamic>.from(
        _challengeJson(
          id: 'cover',
          status: 'published',
          coverImageDataUrl:
              'data:image/jpeg;base64,${base64Encode(imageBytes)}',
        ),
      ),
    );

    expect(challenge.coverImageBytes, imageBytes);
  });

  test('non-JSON server errors become readable API exceptions', () async {
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient(
        (request) async => http.Response('Internal Server Error', 500),
      ),
    );

    await expectLater(
      api.uploadWeeklyChallengeCover(
        challengeId: 'draft-id',
        imageBytes: [0xff, 0xd8, 0xff, 0xd9],
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 500)
            .having((error) => error.message, 'message', contains('500')),
      ),
    );
  });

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

  testWidgets('cancelled participation history stays visible above safe area',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 32);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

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
          '/api/me/weekly-challenges/history' => {
              'history': [
                {
                  'challenge': _challengeJson(
                    id: 'cancelled',
                    title: 'Cancelled misinformation challenge',
                    status: 'cancelled',
                    cancelledAt: DateTime.utc(2026, 6, 10),
                  ),
                  'joinedAt': '2026-06-09T01:00:00.000Z',
                  'progress': 1,
                  'pointsAwarded': 0,
                  'completedAt': null,
                },
              ],
            },
          _ => throw StateError('Unexpected API request: ${request.url.path}'),
        };
        return http.Response(jsonEncode(response), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: WeeklyChallengeScreen(api: api)),
    );
    await tester.pumpAndSettle();

    final historyTitle = find.text('Cancelled misinformation challenge');
    final historyCardFinder =
        find.ancestor(of: historyTitle, matching: find.byType(Card)).first;
    await tester.scrollUntilVisible(historyCardFinder, 80);
    await tester.pumpAndSettle();

    expect(historyTitle, findsOneWidget);
    expect(find.text('Cancelled'), findsWidgets);
    final historyCard = tester.getRect(historyCardFinder);
    final scaffoldContext = tester.element(find.byType(Scaffold));
    final safeBottom = MediaQuery.paddingOf(scaffoldContext).bottom;
    final screenHeight = MediaQuery.sizeOf(scaffoldContext).height;
    expect(historyCard.bottom, lessThanOrEqualTo(screenHeight - safeBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin menu exposes safe actions for each challenge state',
      (tester) async {
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/api/auth/me' => {
              'user': {
                'id': 42,
                'name': 'Pilara Admin',
                'email': 'admin@example.com',
                'bio': '',
                'isAdmin': true,
              },
            },
          '/api/me/weekly-challenge' => {
              'challenge': null,
              'participation': null,
            },
          '/api/me/weekly-challenges/history' => {'history': <Object>[]},
          '/api/admin/weekly-challenges' => {
              'weeklyChallenges': [
                _challengeJson(id: 'draft', status: 'draft'),
                _challengeJson(id: 'published', status: 'published'),
              ],
            },
          _ => throw StateError('Unexpected API request: ${request.url.path}'),
        };
        return http.Response(jsonEncode(response), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: WeeklyChallengeScreen(api: api)),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Challenge actions').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit draft'), findsOneWidget);
    expect(find.text('Delete draft'), findsOneWidget);
    expect(find.text('Publish'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Challenge actions').last);
    await tester.pumpAndSettle();
    expect(find.text('Add/change cover'), findsOneWidget);
    expect(find.text('Correct title/instructions'), findsOneWidget);
    expect(find.text('Cancel challenge'), findsWidgets);
  });

  testWidgets('admin creates a challenge with per-category scan targets',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, dynamic>? submittedBody;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/admin/weekly-challenges') {
          submittedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'challenge': {
                ..._challengeJson(
                  id: 'category-draft',
                  status: 'draft',
                ),
                'objectiveType': 'waste_type_counts',
                'target': 10,
                'categoryTargets': {'Organik': 5, 'B3': 5},
              },
            }),
            201,
          );
        }
        final response = switch (request.url.path) {
          '/api/auth/me' => {
              'user': {
                'id': 42,
                'name': 'Pilara Admin',
                'email': 'admin@example.com',
                'bio': '',
                'isAdmin': true,
              },
            },
          '/api/me/weekly-challenge' => {
              'challenge': null,
              'participation': null,
            },
          '/api/me/weekly-challenges/history' => {'history': <Object>[]},
          '/api/admin/weekly-challenges' => {'weeklyChallenges': <Object>[]},
          _ => throw StateError('Unexpected API request: ${request.url.path}'),
        };
        return http.Response(jsonEncode(response), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: WeeklyChallengeScreen(api: api)),
    );
    await tester.pumpAndSettle();

    final objectiveField = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(objectiveField);
    await tester.tap(objectiveField);
    await tester.pumpAndSettle();
    expect(find.text('Unique waste categories'), findsNothing);
    await tester.tap(find.text('Scans by selected waste category').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final b3Checkbox = find.byType(Checkbox).at(2);
    await tester.ensureVisible(b3Checkbox);
    await tester.tap(b3Checkbox);
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField).at(0), 'Pilah B3 dan organik');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Pilah lima sampah dari setiap kategori.',
    );
    final createDraftButton = find.byIcon(Icons.save_outlined);
    await tester.ensureVisible(createDraftButton);
    await tester.tap(createDraftButton);
    await tester.pumpAndSettle();

    expect(submittedBody?['objectiveType'], 'waste_type_counts');
    expect(submittedBody?['target'], 10);
    expect(submittedBody?['categoryTargets'], {'Organik': 5, 'B3': 5});
    expect(tester.takeException(), isNull);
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
