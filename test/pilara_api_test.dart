import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pilara/models/pilah_location.dart';
import 'package:pilara/services/pilara_api.dart';

class _MemoryTokenStore implements TokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async => token = null;
}

void main() {
  test('Android development defaults to the host machine API address',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });

    late http.Request capturedRequest;
    final api = PilaraApi(
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'token': 'session-token',
            'user': {
              'id': 42,
              'name': 'Pilara User',
              'email': 'user@example.com',
              'bio': '',
            },
          }),
          200,
        );
      }),
    );

    await api.login(email: 'user@example.com', password: 'password');

    expect(capturedRequest.url.host, '10.0.2.2');
    expect(capturedRequest.url.port, 8080);
  });

  test('Google login exchanges Firebase ID token for a Pilara session',
      () async {
    final tokenStore = _MemoryTokenStore();
    late http.Request capturedRequest;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'token': 'pilara-session-token',
            'user': {
              'id': 42,
              'name': 'Google User',
              'email': 'google@example.com',
              'bio': '',
            },
          }),
          200,
        );
      }),
    );

    final user = await api.loginWithGoogle(
      firebaseIdToken: 'firebase-id-token',
    );

    expect(capturedRequest.method, 'POST');
    expect(capturedRequest.url.path, '/api/auth/google');
    expect(capturedRequest.headers.containsKey('authorization'), isFalse);
    expect(jsonDecode(capturedRequest.body), {'idToken': 'firebase-id-token'});
    expect(tokenStore.token, 'pilara-session-token');
    expect(user.email, 'google@example.com');
  });

  test('API errors use the backend top-level message field', () async {
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'error': 'invalid_password',
            'message': 'Password harus berisi 8 sampai 72 karakter.',
          }),
          400,
        );
      }),
    );

    await expectLater(
      api.register(
        name: 'Pilara User',
        email: 'user@example.com',
        password: 'short',
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Password harus berisi 8 sampai 72 karakter.',
        ),
      ),
    );
  });

  test('avatar upload sends authenticated base64 JPEG and parses its URL',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    late http.Request capturedRequest;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'user': {
              'id': 42,
              'name': 'Pilara User',
              'email': 'user@example.com',
              'bio': '',
              'avatarUrl': 'data:image/jpeg;base64,/9j/2Q==',
            },
          }),
          200,
        );
      }),
    );

    final user = await api.updateAvatar(
      imageBytes: [0xff, 0xd8, 0xff, 0xd9],
      contentType: 'image/jpeg',
    );

    expect(capturedRequest.method, 'POST');
    expect(capturedRequest.url.path, '/api/me/avatar');
    expect(capturedRequest.headers['authorization'], 'Bearer session-token');
    expect(
      jsonDecode(capturedRequest.body),
      {
        'imageBase64': '/9j/2Q==',
        'contentType': 'image/jpeg',
      },
    );
    expect(user.avatarUrl, 'data:image/jpeg;base64,/9j/2Q==');
  });

  test('classification is sent to the authenticated activity endpoint',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    late http.Request capturedRequest;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response('{}', 201);
      }),
    );

    await api.recordClassification(wasteType: 'Organik');

    expect(capturedRequest.url.path, '/api/me/activities');
    expect(capturedRequest.headers['authorization'], 'Bearer session-token');
    expect(jsonDecode(capturedRequest.body), {'wasteType': 'Organik'});
  });

  test('tutorial progress is read, saved, and reset through authenticated API',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    final requests = <http.Request>[];
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'tutorialProgress': [
                {
                  'tutorialId': 't1',
                  'completedSteps': 2,
                  'updatedAt': '2026-11-27T10:00:00.000Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'PUT') {
          return http.Response(
            jsonEncode({
              'progress': {
                'tutorialId': 't1',
                'completedSteps': 3,
                'updatedAt': '2026-11-27T10:01:00.000Z',
              },
              'pointsAwarded': 10,
            }),
            200,
          );
        }
        return http.Response('', 204);
      }),
    );

    final progress = await api.tutorialProgress();
    expect(progress.single.completedSteps, 2);
    final saved = await api.saveTutorialProgress(
      tutorialId: 't1',
      completedSteps: 3,
    );
    await api.resetTutorialProgress('t1');

    expect(saved.completedSteps, 3);
    expect(saved.pointsAwarded, 10);
    expect(requests.map((request) => request.method), ['GET', 'PUT', 'DELETE']);
    expect(
      requests.map((request) => request.url.path),
      [
        '/api/me/tutorial-progress',
        '/api/me/tutorial-progress/t1',
        '/api/me/tutorial-progress/t1',
      ],
    );
    expect(
      requests.every(
        (request) => request.headers['authorization'] == 'Bearer session-token',
      ),
      isTrue,
    );
    expect(jsonDecode(requests[1].body), {'completedSteps': 3});
  });

  test('community events load, join, and leave through authenticated API',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    final requests = <http.Request>[];
    final event = {
      'id': 'cleanup-1',
      'title': 'Aksi Bersih',
      'description': 'Bersih-bersih lingkungan.',
      'location': 'Pekanbaru',
      'type': 'cleanup',
      'startsAt': '2026-12-01T10:00:00.000Z',
      'participantCount': 3,
      'capacity': 20,
      'isJoined': true,
      'registrationOpen': true,
      'coverImage': null,
    };
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
              jsonEncode({
                'events': [event]
              }),
              200);
        }
        return http.Response(jsonEncode({'event': event}), 200);
      }),
    );

    final events = await api.events();
    final joined = await api.joinEvent('cleanup-1');
    final left = await api.leaveEvent('cleanup-1');

    expect(events.single.participantCount, 3);
    expect(joined.isJoined, isTrue);
    expect(left.capacity, 20);
    expect(
      requests.map((request) => '${request.method} ${request.url.path}'),
      [
        'GET /api/me/events',
        'POST /api/me/events/cleanup-1/registration',
        'DELETE /api/me/events/cleanup-1/registration',
      ],
    );
    expect(
      requests.every(
        (request) => request.headers['authorization'] == 'Bearer session-token',
      ),
      isTrue,
    );
  });

  test('agenda items load, save, update, and delete with the account token',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    final requests = <http.Request>[];
    final startsAt = DateTime.utc(2026, 12, 12, 9);
    final item = {
      'id': 'agenda-1',
      'title': 'Setor sampah',
      'description': 'Bawa sampah anorganik.',
      'startsAt': startsAt.toIso8601String(),
      'reminderMinutesBefore': 30,
    };
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
              jsonEncode({
                'agendaItems': [item]
              }),
              200);
        }
        if (request.method == 'POST') {
          return http.Response(jsonEncode({'agendaItem': item}), 201);
        }
        if (request.method == 'PUT') {
          return http.Response(
            jsonEncode({
              'agendaItem': {...item, 'title': 'Jadwal diperbarui'},
            }),
            200,
          );
        }
        return http.Response('', 204);
      }),
    );

    final listed = await api.agendaItems();
    final created = await api.createAgendaItem(
      title: 'Setor sampah',
      description: 'Bawa sampah anorganik.',
      startsAt: startsAt,
      reminderMinutesBefore: 30,
    );
    final updated = await api.updateAgendaItem(
      id: 'agenda-1',
      title: 'Jadwal diperbarui',
      description: '',
      startsAt: startsAt,
      reminderMinutesBefore: null,
    );
    await api.deleteAgendaItem('agenda-1');

    expect(listed.single.startsAt.isAtSameMomentAs(startsAt), isTrue);
    expect(created.reminderMinutesBefore, 30);
    expect(updated.title, 'Jadwal diperbarui');
    expect(
      requests.map((request) => '${request.method} ${request.url.path}'),
      [
        'GET /api/me/agenda',
        'POST /api/me/agenda',
        'PUT /api/me/agenda/agenda-1',
        'DELETE /api/me/agenda/agenda-1',
      ],
    );
    expect(
      requests.every(
        (request) => request.headers['authorization'] == 'Bearer session-token',
      ),
      isTrue,
    );
    expect(jsonDecode(requests[1].body), {
      'title': 'Setor sampah',
      'description': 'Bawa sampah anorganik.',
      'startsAt': startsAt.toIso8601String(),
      'reminderMinutesBefore': 30,
    });
  });

  test('monthly activity response is parsed using the requested month',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    late http.Request capturedRequest;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        capturedRequest = request;
        expect(request.url.path, '/api/me/activities');
        expect(request.url.queryParameters['month'], '2026-10');
        return http.Response(
          jsonEncode({
            'activities': [
              {
                'id': 12,
                'title': 'Organik',
                'subtitle': 'Berhasil diidentifikasi',
                'category': 'Dipilah',
                'wasteType': 'Organik',
                'points': 0,
                'occurredAt': '2026-10-12T10:00:00.000Z',
              },
              {
                'id': 13,
                'title': 'Setoran sampah',
                'subtitle': '1.50 kg dilaporkan',
                'category': 'Disetor',
                'wasteType': 'Setoran',
                'points': 10,
                'materials': [
                  {
                    'material': 'paper',
                    'weightKg': 1.5,
                    'estimatedCo2eKg': 5.985925,
                  },
                ],
                'weightKg': 1.5,
                'estimatedCo2eKg': 5.985925,
                'occurredAt': '2026-10-13T10:00:00.000Z',
              },
            ],
            'summary': {
              'totalPoints': 10,
              'totalActivities': 2,
              'sortedCount': 1,
              'depositedCount': 1,
              'depositedWeightKg': 1.5,
              'estimatedCo2eKg': 5.985925,
              'currentDepositStreak': 2,
            },
          }),
          200,
        );
      }),
    );

    final result = await api.activities(month: DateTime(2026, 10));

    expect(result.totalActivities, 2);
    expect(result.activities.first.wasteType, 'Organik');
    expect(result.activities.first.points, 0);
    final deposit = result.activities.last;
    expect(deposit.materials.single.weightKg, 1.5);
    expect(deposit.estimatedCo2eKg, closeTo(5.985925, 0.000001));
    expect(result.depositedWeightKg, 1.5);
    expect(result.currentDepositStreak, 2);
    expect(
      capturedRequest.url.queryParameters['timezoneOffsetMinutes'],
      isNotNull,
    );
  });

  test(
      'deposit API sends all materials in one record and returns awarded points',
      () async {
    final tokenStore = _MemoryTokenStore()..token = 'session-token';
    late http.Request capturedRequest;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(jsonEncode({'pointsAwarded': 10}), 201);
      }),
    );

    final points = await api.recordDeposit(
      materials: const [
        DepositMaterialInput(material: 'paper', weightKg: 1.5),
        DepositMaterialInput(material: 'mixedPlastic', weightKg: 2),
      ],
    );

    expect(points, 10);
    expect(capturedRequest.url.path, '/api/me/deposits');
    expect(capturedRequest.headers['authorization'], 'Bearer session-token');
    expect(jsonDecode(capturedRequest.body), {
      'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
      'materials': [
        {'material': 'paper', 'weightKg': 1.5},
        {'material': 'mixedPlastic', 'weightKg': 2},
      ],
    });
  });

  test('level thresholds increase by 100 points without a maximum', () {
    ActivitySummary summary(int points) => ActivitySummary(
          activities: const [],
          totalPoints: points,
          totalActivities: 0,
          sortedCount: 0,
          depositedCount: 0,
          depositedWeightKg: 0,
          estimatedCo2eKg: 0,
          currentDepositStreak: 0,
        );

    expect(summary(99).level, 0);
    expect(summary(99).pointsToNextLevel, 1);
    expect(summary(100).level, 1);
    expect(summary(100).pointsToNextLevel, 100);
    expect(summary(200).level, 2);
    expect(summary(300).level, 3);
    expect(summary(10000).level, 100);
    expect(summary(10000).pointsToNextLevel, 100);
    expect(summary(10100).level, 101);
    expect(summary(10100).pointsToNextLevel, 100);
  });

  test('waste point metadata maps to the frontend location model', () {
    final location = PilahLocation.fromJson({
      'id': 'organic',
      'name': 'Titik Pilah Organik',
      'address': 'Jl. Contoh',
      'description': 'Menerima sampah organik.',
      'category': 'Organik',
      'city': 'Pekanbaru',
      'latitude': 0.5105,
      'longitude': 101.4515,
      'rating': 4.7,
      'openHour': '08.00',
      'closeHour': '17.00',
      'closedDays': [7],
      'accepts': ['daun', 'sisa makanan'],
      'phone': null,
    });

    expect(location.category, PilahCategory.organik);
    expect(location.city, 'Pekanbaru');
    expect(location.accepts, ['daun', 'sisa makanan']);
    expect(location.isOpenAt(DateTime(2026, 10, 12, 9)), isTrue);
  });
}
