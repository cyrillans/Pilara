import 'dart:convert';

import 'package:backend_pilara/src/app.dart';
import 'package:backend_pilara/src/models.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'in_memory_repository.dart';

void main() {
  const secret = 'test-secret-with-at-least-thirty-two-characters';
  late InMemoryRepository repository;
  late Handler app;
  late GoogleIdentityVerifier verifyGoogleIdentity;
  String? token;

  Request request(
    String method,
    String path, {
    Object? body,
    String? bearerToken,
    String? origin,
  }) {
    final headers = <String, String>{};
    if (body != null) headers['content-type'] = 'application/json';
    if (bearerToken != null) {
      headers['authorization'] = 'Bearer $bearerToken';
    }
    if (origin != null) headers['origin'] = origin;
    return Request(
      method,
      Uri.parse('http://localhost$path'),
      headers: headers,
      body: body == null ? null : jsonEncode(body),
    );
  }

  setUp(() {
    repository = InMemoryRepository();
    verifyGoogleIdentity = (idToken) async {
      if (idToken != 'valid-google-id-token') return null;
      return const GoogleIdentity(
        email: 'google@example.com',
        name: 'Google User',
      );
    };
    app = createApp(
      repository: repository,
      tokenSecret: secret,
      googleIdentityVerifier: (idToken) => verifyGoogleIdentity(idToken),
      allowedOrigins: const {'https://pilara.example'},
    );
    token = null;
  });

  test('health endpoint reports server and database availability', () async {
    final response = await app(request('GET', '/api/health'));

    expect(response.statusCode, 200);
    expect(jsonDecode(await response.readAsString()), {'status': 'ok'});
  });

  test('registration hashes password and issues a bearer token', () async {
    final response = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'USER@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );

    expect(response.statusCode, 201);
    final body = jsonDecode(await response.readAsString()) as Map;
    expect(body['token'], isA<String>());
    expect(body['user']['email'], 'user@example.com');
    token = body['token'] as String;

    final me = await app(request('GET', '/api/auth/me', bearerToken: token));
    expect(me.statusCode, 200);
    expect(jsonDecode(await me.readAsString())['user']['name'], 'Pilara User');
  });

  test('profile can update name and bio but not email', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'user@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    final updated = await app(
      request(
        'PATCH',
        '/api/auth/me',
        bearerToken: token,
        body: {
          'name': 'Updated User',
          'bio': 'Suka memilah sampah.',
          'email': 'changed@example.com',
        },
      ),
    );
    expect(updated.statusCode, 200);
    final updatedUser =
        (jsonDecode(await updated.readAsString()) as Map)['user'] as Map;
    expect(updatedUser['name'], 'Updated User');
    expect(updatedUser['bio'], 'Suka memilah sampah.');
    expect(updatedUser['email'], 'user@example.com');

    final current = await app(
      request('GET', '/api/auth/me', bearerToken: token),
    );
    final currentUser =
        (jsonDecode(await current.readAsString()) as Map)['user'] as Map;
    expect(currentUser['name'], 'Updated User');
    expect(currentUser['bio'], 'Suka memilah sampah.');

    final invalid = await app(
      request(
        'PATCH',
        '/api/auth/me',
        bearerToken: token,
        body: {'name': ' ', 'bio': 'Bio'},
      ),
    );
    expect(invalid.statusCode, 400);
  });

  test(
    'avatar upload requires auth and returns the persisted profile URL',
    () async {
      final image = base64Encode([0xff, 0xd8, 0xff, 0xd9]);
      final payload = {'imageBase64': image, 'contentType': 'image/jpeg'};

      final unauthorized = await app(
        request('POST', '/api/me/avatar', body: payload),
      );
      expect(unauthorized.statusCode, 401);

      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Pilara User',
            'email': 'avatar@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;

      final response = await app(
        request('POST', '/api/me/avatar', bearerToken: token, body: payload),
      );
      expect(response.statusCode, 200);
      final user =
          (jsonDecode(await response.readAsString()) as Map)['user'] as Map;
      expect(user['avatarUrl'], 'data:image/jpeg;base64,$image');

      final current = await app(
        request('GET', '/api/auth/me', bearerToken: token),
      );
      expect(
        (jsonDecode(await current.readAsString()) as Map)['user']['avatarUrl'],
        user['avatarUrl'],
      );
    },
  );

  test(
    'avatar upload rejects unsupported types and invalid image data',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Pilara User',
            'email': 'avatar-validation@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;

      final unsupportedType = await app(
        request(
          'POST',
          '/api/me/avatar',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0xff, 0xd8, 0xff, 0xd9]),
            'contentType': 'image/png',
          },
        ),
      );
      expect(unsupportedType.statusCode, 415);

      final invalidJpeg = await app(
        request(
          'POST',
          '/api/me/avatar',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0, 1, 2, 3]),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(invalidJpeg.statusCode, 415);
    },
  );

  test(
    'avatar upload rejects images larger than the Firestore-safe limit',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Pilara User',
            'email': 'large-avatar@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;

      final image = List<int>.filled(512 * 1024 + 1, 0);
      image[0] = 0xff;
      image[1] = 0xd8;
      image[2] = 0xff;
      image[3] = 0xd9;
      final response = await app(
        request(
          'POST',
          '/api/me/avatar',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode(image),
            'contentType': 'image/jpeg',
          },
        ),
      );

      expect(response.statusCode, 413);
      expect(
        (jsonDecode(await response.readAsString()) as Map)['error'],
        'avatar_too_large',
      );
    },
  );

  test('registration rejects malformed data and duplicate emails', () async {
    final invalid = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {'name': '', 'email': 'not-an-email', 'password': 'short'},
      ),
    );
    expect(invalid.statusCode, 400);

    final user = {
      'name': 'Pilara User',
      'email': 'user@example.com',
      'password': 'correct-horse-battery',
    };
    expect(
      (await app(request('POST', '/api/auth/register', body: user))).statusCode,
      201,
    );
    final duplicate = await app(
      request('POST', '/api/auth/register', body: user),
    );
    expect(duplicate.statusCode, 409);
  });

  test('login rejects invalid credentials', () async {
    final response = await app(
      request(
        'POST',
        '/api/auth/login',
        body: {'email': 'missing@example.com', 'password': 'wrong-password'},
      ),
    );

    expect(response.statusCode, 401);
    expect(
      jsonDecode(await response.readAsString())['error'],
      'invalid_credentials',
    );
  });

  test('login returns a token for the registered account', () async {
    final credentials = {
      'name': 'Pilara User',
      'email': 'user@example.com',
      'password': 'correct-horse-battery',
    };
    await app(request('POST', '/api/auth/register', body: credentials));

    final response = await app(
      request(
        'POST',
        '/api/auth/login',
        body: {
          'email': credentials['email'],
          'password': credentials['password'],
        },
      ),
    );
    expect(response.statusCode, 200);
    final body = jsonDecode(await response.readAsString()) as Map;
    expect(body['token'], isA<String>());
    expect(body['user']['email'], 'user@example.com');
  });

  test(
    'Google login creates a passwordless user and issues a Pilara token',
    () async {
      final response = await app(
        request(
          'POST',
          '/api/auth/google',
          body: {'idToken': 'valid-google-id-token'},
        ),
      );

      expect(response.statusCode, 200);
      final body = jsonDecode(await response.readAsString()) as Map;
      expect(body['user']['email'], 'google@example.com');
      expect(body['user']['name'], 'Google User');
      expect(body['token'], isA<String>());

      final passwordLogin = await app(
        request(
          'POST',
          '/api/auth/login',
          body: {
            'email': 'google@example.com',
            'password': 'any-password-here',
          },
        ),
      );
      expect(passwordLogin.statusCode, 401);
    },
  );

  test('Google login rejects unverified Firebase tokens', () async {
    verifyGoogleIdentity = (idToken) async => null;
    final response = await app(
      request('POST', '/api/auth/google', body: {'idToken': 'invalid-token'}),
    );

    expect(response.statusCode, 401);
    expect(
      jsonDecode(await response.readAsString())['error'],
      'invalid_google_token',
    );
  });

  test('Google login reuses an existing email/password account', () async {
    await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Existing User',
          'email': 'google@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );

    final response = await app(
      request(
        'POST',
        '/api/auth/google',
        body: {'idToken': 'valid-google-id-token'},
      ),
    );

    expect(response.statusCode, 200);
    final body = jsonDecode(await response.readAsString()) as Map;
    expect(body['user']['name'], 'Existing User');
    expect(
      (await app(
        request(
          'POST',
          '/api/auth/login',
          body: {
            'email': 'google@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      )).statusCode,
      200,
    );
  });

  test('catalog endpoints return frontend-compatible data', () async {
    final articles = await app(request('GET', '/api/articles'));
    final points = await app(request('GET', '/api/waste-points'));

    expect(articles.statusCode, 200);
    expect(jsonDecode(await articles.readAsString())['articles'], hasLength(1));
    expect(points.statusCode, 200);
    expect(jsonDecode(await points.readAsString())['wastePoints'], isEmpty);
  });

  test(
    'waste-point administration is protected and active points are public',
    () async {
      final unauthenticatedAdminList = await app(
        request('GET', '/api/admin/waste-points'),
      );
      expect(unauthenticatedAdminList.statusCode, 401);

      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Map Admin',
            'email': 'map-admin@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;

      final pointData = {
        'name': 'Bank Sampah Contoh',
        'description': 'Menerima sampah anorganik yang telah dipilah.',
        'category': 'Anorganik',
        'address': 'Jl. Contoh No. 10',
        'city': 'Bandung',
        'latitude': -6.9147,
        'longitude': 107.6098,
        'accepts': ['botol plastik', 'kardus'],
        'openHour': '08.00',
        'closeHour': '17.00',
        'closedDays': [7],
        'phone': null,
      };
      final deniedCreate = await app(
        request(
          'POST',
          '/api/admin/waste-points',
          bearerToken: token,
          body: pointData,
        ),
      );
      expect(deniedCreate.statusCode, 403);

      repository.setUserAsAdminForTest(1);
      final invalidCoordinates = await app(
        request(
          'POST',
          '/api/admin/waste-points',
          bearerToken: token,
          body: {...pointData, 'latitude': 120},
        ),
      );
      expect(invalidCoordinates.statusCode, 400);

      final createdResponse = await app(
        request(
          'POST',
          '/api/admin/waste-points',
          bearerToken: token,
          body: pointData,
        ),
      );
      expect(createdResponse.statusCode, 201);
      final created =
          (jsonDecode(await createdResponse.readAsString())
                  as Map)['wastePoint']
              as Map;
      final pointId = created['id'] as String;
      expect(created['active'], isTrue);
      expect(created['rating'], 0);
      expect(created['acceptedWaste'], ['Anorganik']);
      expect(DateTime.tryParse(created['createdAt'] as String), isNotNull);
      expect(DateTime.tryParse(created['updatedAt'] as String), isNotNull);

      final publicResponse = await app(request('GET', '/api/waste-points'));
      var publicPoints =
          (jsonDecode(await publicResponse.readAsString())
                  as Map)['wastePoints']
              as List;
      expect(publicPoints, hasLength(1));
      expect(publicPoints.single['id'], pointId);

      final updatedResponse = await app(
        request(
          'PUT',
          '/api/admin/waste-points/$pointId',
          bearerToken: token,
          body: {...pointData, 'name': 'Bank Sampah Diperbarui'},
        ),
      );
      expect(updatedResponse.statusCode, 200);
      final updated =
          (jsonDecode(await updatedResponse.readAsString())
                  as Map)['wastePoint']
              as Map;
      expect(updated['name'], 'Bank Sampah Diperbarui');
      expect(updated['active'], isTrue);
      expect(DateTime.tryParse(updated['updatedAt'] as String), isNotNull);

      final deactivatedResponse = await app(
        request(
          'PATCH',
          '/api/admin/waste-points/$pointId/active',
          bearerToken: token,
          body: {'active': false},
        ),
      );
      expect(deactivatedResponse.statusCode, 200);
      final deactivated =
          (jsonDecode(await deactivatedResponse.readAsString())
                  as Map)['wastePoint']
              as Map;
      expect(deactivated['active'], isFalse);
      expect(DateTime.tryParse(deactivated['updatedAt'] as String), isNotNull);

      final hiddenResponse = await app(request('GET', '/api/waste-points'));
      publicPoints =
          (jsonDecode(await hiddenResponse.readAsString())
                  as Map)['wastePoints']
              as List;
      expect(publicPoints, isEmpty);

      final adminListResponse = await app(
        request('GET', '/api/admin/waste-points', bearerToken: token),
      );
      final adminPoints =
          (jsonDecode(await adminListResponse.readAsString())
                  as Map)['wastePoints']
              as List;
      expect(adminPoints.single['active'], isFalse);
    },
  );

  test(
    'classification history is authenticated and awards one point per scan',
    () async {
      final unauthorized = await app(
        request(
          'POST',
          '/api/me/activities',
          body: {'wasteType': 'Organik', 'confidence': 0.94},
        ),
      );
      expect(unauthorized.statusCode, 401);

      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Pilara User',
            'email': 'user@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;

      final created = await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Organik', 'confidence': 0.94},
        ),
      );
      expect(created.statusCode, 201);
      final activity = jsonDecode(await created.readAsString())['activity'];
      expect(activity['category'], 'Dipilah');
      expect(activity['points'], 1);

      final createdWithoutConfidence = await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Anorganik'},
        ),
      );
      expect(createdWithoutConfidence.statusCode, 201);
      final withoutConfidenceBody = jsonDecode(
        await createdWithoutConfidence.readAsString(),
      );
      expect(withoutConfidenceBody['activity']['confidence'], isNull);
      expect(withoutConfidenceBody['activity']['points'], 1);

      final history = await app(
        request('GET', '/api/me/activities', bearerToken: token),
      );
      final body = jsonDecode(await history.readAsString());
      expect(body['activities'], hasLength(2));
      expect(body['summary']['totalPoints'], 2);
    },
  );

  test('activity validation and month query return explicit errors', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'user@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    final invalidActivity = await app(
      request(
        'POST',
        '/api/me/activities',
        bearerToken: token,
        body: {'wasteType': 'Organik', 'confidence': 2},
      ),
    );
    final invalidMonth = await app(
      request('GET', '/api/me/activities?month=2026-13', bearerToken: token),
    );
    final invalidTimezoneOffset = await app(
      request(
        'GET',
        '/api/me/activities?month=2026-11&timezoneOffsetMinutes=841',
        bearerToken: token,
      ),
    );
    expect(invalidActivity.statusCode, 400);
    expect(invalidMonth.statusCode, 400);
    expect(invalidTimezoneOffset.statusCode, 400);
  });

  test('deposits award points only for the first local-day deposit', () async {
    final unauthorized = await app(
      request(
        'POST',
        '/api/me/deposits',
        body: {
          'materials': [
            {'material': 'paper', 'weightKg': 1},
          ],
        },
      ),
    );
    expect(unauthorized.statusCode, 401);

    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Deposit User',
          'email': 'deposit@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    final invalid = await app(
      request(
        'POST',
        '/api/me/deposits',
        bearerToken: token,
        body: {
          'timezoneOffsetMinutes': 420,
          'materials': [
            {'material': 'paper', 'weightKg': 0},
          ],
        },
      ),
    );
    expect(invalid.statusCode, 400);

    final invalidTimezoneOffset = await app(
      request(
        'POST',
        '/api/me/deposits',
        bearerToken: token,
        body: {
          'timezoneOffsetMinutes': 841,
          'materials': [
            {'material': 'paper', 'weightKg': 1},
          ],
        },
      ),
    );
    expect(invalidTimezoneOffset.statusCode, 400);

    final created = await app(
      request(
        'POST',
        '/api/me/deposits',
        bearerToken: token,
        body: {
          'timezoneOffsetMinutes': 420,
          'materials': [
            {'material': 'paper', 'weightKg': 1.5},
            {'material': 'mixedPlastic', 'weightKg': 2},
          ],
        },
      ),
    );
    expect(created.statusCode, 201);
    final createdBody = jsonDecode(await created.readAsString());
    expect(createdBody['pointsAwarded'], pointsPerDeposit);
    expect(createdBody['activity']['points'], pointsPerDeposit);
    expect(createdBody['activity']['materials'], hasLength(2));
    expect(createdBody['activity']['weightKg'], 3.5);
    expect(
      createdBody['activity']['estimatedCo2eKg'],
      closeTo(8.071009, 0.000001),
    );

    final secondDeposit = await app(
      request(
        'POST',
        '/api/me/deposits',
        bearerToken: token,
        body: {
          'materials': [
            {'material': 'paper', 'weightKg': 1},
          ],
        },
      ),
    );
    expect(secondDeposit.statusCode, 201);
    expect(jsonDecode(await secondDeposit.readAsString())['pointsAwarded'], 0);

    final history = await app(
      request(
        'GET',
        '/api/me/activities?timezoneOffsetMinutes=420',
        bearerToken: token,
      ),
    );
    final historyBody = jsonDecode(await history.readAsString());
    expect(historyBody['summary']['totalPoints'], 10);
    expect(
      (historyBody['activities'] as List)
          .map((activity) => activity['points'])
          .toSet(),
      {0, 10},
    );
    expect(historyBody['summary']['depositedCount'], 2);
    expect(historyBody['summary']['depositedWeightKg'], 4.5);
    expect(
      historyBody['summary']['estimatedCo2eKg'],
      closeTo(12.061626, 0.000001),
    );
    expect(historyBody['summary']['currentDepositStreak'], 1);
  });

  test(
    'legacy deposit history is normalized to one reward per local day',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Deposit User',
            'email': 'legacy-deposit@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;
      final userId = (await repository.findUserByEmail(
        'legacy-deposit@example.com',
      ))!.id;

      repository
        ..addDepositForTest(
          userId: userId,
          occurredAt: DateTime.utc(2026, 4, 1, 1),
          points: pointsPerDeposit,
          timezoneOffsetMinutes: 420,
        )
        ..addDepositForTest(
          userId: userId,
          occurredAt: DateTime.utc(2026, 4, 1, 4),
          points: pointsPerDeposit,
          timezoneOffsetMinutes: 420,
        )
        ..addDepositForTest(
          userId: userId,
          occurredAt: DateTime.utc(2026, 4, 1, 17),
          points: pointsPerDeposit,
          timezoneOffsetMinutes: 420,
        );

      final response = await app(
        request(
          'GET',
          '/api/me/activities?timezoneOffsetMinutes=420',
          bearerToken: token,
        ),
      );
      final body = jsonDecode(await response.readAsString());
      expect(body['summary']['totalPoints'], 20);
      expect(
        (body['activities'] as List)
            .map((activity) => activity['points'])
            .toList(),
        [10, 0, 10],
      );
    },
  );

  test(
    'deposit streak uses unique local calendar days and expires after gaps',
    () {
      final now = DateTime.utc(2026, 1, 3, 8);
      expect(
        calculateDepositStreak(
          depositTimes: [
            DateTime.utc(2026, 1, 3, 1),
            DateTime.utc(2026, 1, 2, 16),
            DateTime.utc(2026, 1, 2, 8),
          ],
          now: now,
          timezoneOffsetMinutes: 420,
        ),
        2,
      );
      expect(
        calculateDepositStreak(
          depositTimes: [DateTime.utc(2026, 1, 1, 16)],
          now: now,
          timezoneOffsetMinutes: 420,
        ),
        0,
      );
    },
  );

  test(
    'tutorial progress is authenticated, user-scoped, and resettable',
    () async {
      final firstRegistration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'First User',
            'email': 'first@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      final firstToken =
          (jsonDecode(await firstRegistration.readAsString()) as Map)['token']
              as String;

      final unauthorized = await app(
        request('GET', '/api/me/tutorial-progress'),
      );
      expect(unauthorized.statusCode, 401);

      final saved = await app(
        request(
          'PUT',
          '/api/me/tutorial-progress/t1',
          bearerToken: firstToken,
          body: {'completedSteps': 3},
        ),
      );
      expect(saved.statusCode, 200);
      final savedProgress =
          (jsonDecode(await saved.readAsString()) as Map)['progress'] as Map;
      expect(savedProgress['tutorialId'], 't1');
      expect(savedProgress['completedSteps'], 3);

      final secondRegistration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Second User',
            'email': 'second@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      final secondToken =
          (jsonDecode(await secondRegistration.readAsString()) as Map)['token']
              as String;
      final secondUserProgress = await app(
        request('GET', '/api/me/tutorial-progress', bearerToken: secondToken),
      );
      expect(
        jsonDecode(await secondUserProgress.readAsString())['tutorialProgress'],
        isEmpty,
      );

      final invalid = await app(
        request(
          'PUT',
          '/api/me/tutorial-progress/t1',
          bearerToken: firstToken,
          body: {'completedSteps': 101},
        ),
      );
      expect(invalid.statusCode, 400);

      final reset = await app(
        request(
          'DELETE',
          '/api/me/tutorial-progress/t1',
          bearerToken: firstToken,
        ),
      );
      expect(reset.statusCode, 204);
      final firstUserProgress = await app(
        request('GET', '/api/me/tutorial-progress', bearerToken: firstToken),
      );
      expect(
        jsonDecode(await firstUserProgress.readAsString())['tutorialProgress'],
        isEmpty,
      );
    },
  );

  test('tutorial completion awards ten points only once', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'user@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final userToken =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    Future<Map<String, dynamic>> completeTutorial() async {
      final response = await app(
        request(
          'PUT',
          '/api/me/tutorial-progress/t1',
          bearerToken: userToken,
          body: {'completedSteps': 6},
        ),
      );
      expect(response.statusCode, 200);
      return jsonDecode(await response.readAsString()) as Map<String, dynamic>;
    }

    final firstCompletion = await completeTutorial();
    expect(firstCompletion['pointsAwarded'], 10);
    final repeatedCompletion = await completeTutorial();
    expect(repeatedCompletion['pointsAwarded'], 0);

    final reset = await app(
      request('DELETE', '/api/me/tutorial-progress/t1', bearerToken: userToken),
    );
    expect(reset.statusCode, 204);
    expect((await completeTutorial())['pointsAwarded'], 0);

    final history = await app(
      request('GET', '/api/me/activities', bearerToken: userToken),
    );
    final body = jsonDecode(await history.readAsString()) as Map;
    expect(body['activities'], hasLength(1));
    expect(body['activities'][0]['category'], 'Belajar');
    expect(body['activities'][0]['points'], 10);
    expect(body['summary']['totalPoints'], 10);
  });

  test('tutorial progress cannot exceed its known step count', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'user@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final userToken =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    final tooManySteps = await app(
      request(
        'PUT',
        '/api/me/tutorial-progress/t1',
        bearerToken: userToken,
        body: {'completedSteps': 7},
      ),
    );
    expect(tooManySteps.statusCode, 400);

    final unknownTutorial = await app(
      request(
        'PUT',
        '/api/me/tutorial-progress/t11',
        bearerToken: userToken,
        body: {'completedSteps': 1},
      ),
    );
    expect(unknownTutorial.statusCode, 404);
  });

  test('agenda items are authenticated, user-scoped, and editable', () async {
    final unauthorized = await app(request('GET', '/api/me/agenda'));
    expect(unauthorized.statusCode, 401);

    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Agenda User',
          'email': 'agenda@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final userToken =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;

    final startsAt = DateTime.now().toUtc().add(const Duration(days: 2));
    final created = await app(
      request(
        'POST',
        '/api/me/agenda',
        bearerToken: userToken,
        body: {
          'title': 'Setor sampah',
          'description': 'Bawa sampah anorganik.',
          'startsAt': startsAt.toIso8601String(),
          'reminderMinutesBefore': 30,
        },
      ),
    );
    expect(created.statusCode, 201);
    final createdItem =
        (jsonDecode(await created.readAsString()) as Map)['agendaItem'] as Map;
    expect(createdItem['title'], 'Setor sampah');
    expect(createdItem['reminderMinutesBefore'], 30);
    final agendaItemId = createdItem['id'] as String;

    final listed = await app(
      request('GET', '/api/me/agenda', bearerToken: userToken),
    );
    expect(
      (jsonDecode(await listed.readAsString()) as Map)['agendaItems'],
      hasLength(1),
    );

    final updated = await app(
      request(
        'PUT',
        '/api/me/agenda/$agendaItemId',
        bearerToken: userToken,
        body: {
          'title': 'Jadwal diperbarui',
          'description': '',
          'startsAt': startsAt.add(const Duration(hours: 1)).toIso8601String(),
          'reminderMinutesBefore': null,
        },
      ),
    );
    expect(updated.statusCode, 200);
    final updatedItem =
        (jsonDecode(await updated.readAsString()) as Map)['agendaItem'] as Map;
    expect(updatedItem['title'], 'Jadwal diperbarui');
    expect(updatedItem['reminderMinutesBefore'], isNull);

    final otherUserRegistration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Other User',
          'email': 'other-agenda@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final otherUserToken =
        (jsonDecode(await otherUserRegistration.readAsString()) as Map)['token']
            as String;
    final otherUserAgenda = await app(
      request('GET', '/api/me/agenda', bearerToken: otherUserToken),
    );
    expect(
      (jsonDecode(await otherUserAgenda.readAsString()) as Map)['agendaItems'],
      isEmpty,
    );
    final inaccessible = await app(
      request(
        'DELETE',
        '/api/me/agenda/$agendaItemId',
        bearerToken: otherUserToken,
      ),
    );
    expect(inaccessible.statusCode, 404);

    final deleted = await app(
      request('DELETE', '/api/me/agenda/$agendaItemId', bearerToken: userToken),
    );
    expect(deleted.statusCode, 204);
    final missing = await app(
      request('DELETE', '/api/me/agenda/$agendaItemId', bearerToken: userToken),
    );
    expect(missing.statusCode, 404);
  });

  test('agenda validates required fields and reminder bounds', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Agenda User',
          'email': 'agenda-validation@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final userToken =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;
    final response = await app(
      request(
        'POST',
        '/api/me/agenda',
        bearerToken: userToken,
        body: {
          'title': '  ',
          'description': '',
          'startsAt': '2026-12-01T10:00:00',
          'reminderMinutesBefore': 10081,
        },
      ),
    );
    expect(response.statusCode, 400);
    expect(
      (jsonDecode(await response.readAsString()) as Map)['error'],
      'invalid_agenda_title',
    );

    final invalidDate = await app(
      request(
        'POST',
        '/api/me/agenda',
        bearerToken: userToken,
        body: {
          'title': 'Setor sampah',
          'description': '',
          'startsAt': '2026-12-01T10:00:00',
          'reminderMinutesBefore': 10,
        },
      ),
    );
    expect(invalidDate.statusCode, 400);
    expect(
      (jsonDecode(await invalidDate.readAsString()) as Map)['error'],
      'invalid_agenda_start',
    );

    final invalidReminder = await app(
      request(
        'POST',
        '/api/me/agenda',
        bearerToken: userToken,
        body: {
          'title': 'Setor sampah',
          'description': '',
          'startsAt': '2026-12-01T10:00:00Z',
          'reminderMinutesBefore': 10081,
        },
      ),
    );
    expect(invalidReminder.statusCode, 400);
    expect(
      (jsonDecode(await invalidReminder.readAsString()) as Map)['error'],
      'invalid_agenda_reminder',
    );
  });

  test('weekly challenge participation tracks scans and awards once', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Challenge User',
          'email': 'challenge@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;
    final now = DateTime.now().toUtc();
    repository.addWeeklyChallengeForTest(
      id: 'active-week',
      startsAt: now.subtract(const Duration(minutes: 1)),
      endsAt: now.add(const Duration(days: 7)),
      objectiveType: weeklyChallengeScanCount,
      target: 2,
    );

    final joined = await app(
      request(
        'POST',
        '/api/me/weekly-challenges/active-week/join',
        bearerToken: token,
      ),
    );
    expect(joined.statusCode, 200);

    for (final wasteType in ['Organik', 'Anorganik']) {
      final scan = await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': wasteType},
        ),
      );
      expect(scan.statusCode, 201);
    }

    final current = await app(
      request('GET', '/api/me/weekly-challenge', bearerToken: token),
    );
    final participation =
        (jsonDecode(await current.readAsString()) as Map)['participation']
            as Map;
    expect(participation['progress'], 2);
    expect(participation['pointsAwarded'], pointsPerWeeklyChallenge);
    expect(participation['completedAt'], isA<String>());

    final repeatedRead = await app(
      request('GET', '/api/me/weekly-challenge', bearerToken: token),
    );
    expect(
      (jsonDecode(await repeatedRead.readAsString())
          as Map)['participation']['pointsAwarded'],
      pointsPerWeeklyChallenge,
    );
    final activities = await app(
      request('GET', '/api/me/activities', bearerToken: token),
    );
    final records =
        (jsonDecode(await activities.readAsString()) as Map)['activities']
            as List;
    expect(
      records.where((item) => item['category'] == 'Tantangan'),
      hasLength(1),
    );

    final history = await app(
      request('GET', '/api/me/weekly-challenges/history', bearerToken: token),
    );
    expect(
      (jsonDecode(await history.readAsString()) as Map)['history'],
      hasLength(1),
    );
  });

  test('unique-category challenge requires distinct scan categories', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Category User',
          'email': 'category-challenge@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;
    final now = DateTime.now().toUtc();
    repository.addWeeklyChallengeForTest(
      id: 'unique-week',
      startsAt: now.subtract(const Duration(minutes: 1)),
      endsAt: now.add(const Duration(days: 7)),
      objectiveType: weeklyChallengeUniqueWasteTypes,
      target: 2,
    );
    await app(
      request(
        'POST',
        '/api/me/weekly-challenges/unique-week/join',
        bearerToken: token,
      ),
    );
    for (var index = 0; index < 2; index++) {
      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Organik'},
        ),
      );
    }

    final repeatedCategory = await app(
      request('GET', '/api/me/weekly-challenge', bearerToken: token),
    );
    final incomplete =
        (jsonDecode(await repeatedCategory.readAsString())
                as Map)['participation']
            as Map;
    expect(incomplete['progress'], 1);
    expect(incomplete['pointsAwarded'], 0);

    await app(
      request(
        'POST',
        '/api/me/activities',
        bearerToken: token,
        body: {'wasteType': 'B3'},
      ),
    );
    final completed = await app(
      request('GET', '/api/me/weekly-challenge', bearerToken: token),
    );
    expect(
      (jsonDecode(await completed.readAsString())
          as Map)['participation']['pointsAwarded'],
      pointsPerWeeklyChallenge,
    );
  });

  test(
    'category-count challenge requires every configured scan target',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Category Count User',
            'email': 'category-count@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;
      final now = DateTime.now().toUtc();
      repository.addWeeklyChallengeForTest(
        id: 'category-count-week',
        startsAt: now.subtract(const Duration(minutes: 1)),
        endsAt: now.add(const Duration(days: 7)),
        objectiveType: weeklyChallengeWasteTypeCounts,
        target: 4,
        categoryTargets: const {'B3': 2, 'Organik': 2},
      );
      await app(
        request(
          'POST',
          '/api/me/weekly-challenges/category-count-week/join',
          bearerToken: token,
        ),
      );

      for (var index = 0; index < 3; index++) {
        await app(
          request(
            'POST',
            '/api/me/activities',
            bearerToken: token,
            body: {'wasteType': 'B3'},
          ),
        );
      }
      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Anorganik'},
        ),
      );
      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Organik'},
        ),
      );

      final partialResponse = await app(
        request('GET', '/api/me/weekly-challenge', bearerToken: token),
      );
      final partial =
          (jsonDecode(await partialResponse.readAsString())
                  as Map)['participation']
              as Map;
      expect(partial['progress'], 3);
      expect(partial['categoryProgress'], {'B3': 2, 'Organik': 1});
      expect(partial['pointsAwarded'], 0);

      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Organik'},
        ),
      );
      final completedResponse = await app(
        request('GET', '/api/me/weekly-challenge', bearerToken: token),
      );
      final completed =
          (jsonDecode(await completedResponse.readAsString())
                  as Map)['participation']
              as Map;
      expect(completed['progress'], 4);
      expect(completed['categoryProgress'], {'B3': 2, 'Organik': 2});
      expect(completed['pointsAwarded'], pointsPerWeeklyChallenge);
    },
  );

  test(
    'weekly challenge administration enforces roles and schedules',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Admin Candidate',
            'email': 'challenge-admin@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;
      final denied = await app(
        request('GET', '/api/admin/weekly-challenges', bearerToken: token),
      );
      expect(denied.statusCode, 403);

      repository.setUserAsAdminForTest(1);
      final localNow = DateTime.now().toUtc().add(const Duration(hours: 7));
      final daysUntilMonday = (DateTime.monday - localNow.weekday + 7) % 7;
      final monday = DateTime.utc(
        localNow.year,
        localNow.month,
        localNow.day,
      ).add(Duration(days: daysUntilMonday == 0 ? 7 : daysUntilMonday));
      String dateString(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      Map<String, Object?> challengeBody(String startDate) => {
        'title': 'Pilah dua kategori',
        'description': 'Lakukan pemilahan dari fitur scan.',
        'objectiveType': weeklyChallengeScanCount,
        'target': 2,
        'startDate': startDate,
      };

      final maxScanTarget = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: {
            ...challengeBody(dateString(monday.add(const Duration(days: 14)))),
            'target': weeklyChallengeMaxTarget,
          },
        ),
      );
      expect(maxScanTarget.statusCode, 201);

      final maxCategoryTarget = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: {
            ...challengeBody(dateString(monday.add(const Duration(days: 21)))),
            'objectiveType': weeklyChallengeWasteTypeCounts,
            'target': weeklyChallengeMaxTarget,
            'categoryTargets': const {'Organik': 50, 'B3': 50},
          },
        ),
      );
      expect(maxCategoryTarget.statusCode, 201);

      final excessiveCategoryTarget = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: {
            ...challengeBody(dateString(monday.add(const Duration(days: 28)))),
            'objectiveType': weeklyChallengeWasteTypeCounts,
            'target': weeklyChallengeMaxTarget,
            'categoryTargets': const {'Organik': 51, 'B3': 50},
          },
        ),
      );
      expect(excessiveCategoryTarget.statusCode, 400);

      final invalidWeekday = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(dateString(monday.add(const Duration(days: 1)))),
        ),
      );
      expect(invalidWeekday.statusCode, 400);

      final firstDraft = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(dateString(monday)),
        ),
      );
      expect(firstDraft.statusCode, 201);
      final first =
          (jsonDecode(await firstDraft.readAsString()) as Map)['challenge']
              as Map;
      expect(
        DateTime.parse(first['startsAt'] as String),
        DateTime.utc(
          monday.year,
          monday.month,
          monday.day,
        ).subtract(const Duration(hours: 7)),
      );

      final secondDraft = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(dateString(monday)),
        ),
      );
      final second =
          (jsonDecode(await secondDraft.readAsString()) as Map)['challenge']
              as Map;
      final published = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${first['id']}/publish',
          bearerToken: token,
        ),
      );
      expect(published.statusCode, 200);
      final upcoming = await app(
        request('GET', '/api/me/weekly-challenge', bearerToken: token),
      );
      expect(
        (jsonDecode(await upcoming.readAsString()) as Map)['challenge']['id'],
        first['id'],
      );
      final currentMonday = DateTime.utc(
        localNow.year,
        localNow.month,
        localNow.day,
      ).subtract(Duration(days: localNow.weekday - DateTime.monday));
      final currentDraft = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(dateString(currentMonday)),
        ),
      );
      final currentChallenge =
          (jsonDecode(await currentDraft.readAsString()) as Map)['challenge']
              as Map;
      final currentPublished = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${currentChallenge['id']}/publish',
          bearerToken: token,
        ),
      );
      expect(currentPublished.statusCode, 200);
      final current = await app(
        request('GET', '/api/me/weekly-challenge', bearerToken: token),
      );
      final currentBody = jsonDecode(await current.readAsString()) as Map;
      expect(currentBody['challenge']['id'], currentChallenge['id']);
      expect(currentBody['participation'], isNull);
      final joinedCurrent = await app(
        request(
          'POST',
          '/api/me/weekly-challenges/${currentChallenge['id']}/join',
          bearerToken: token,
        ),
      );
      expect(joinedCurrent.statusCode, 200);
      expect(
        (jsonDecode(await joinedCurrent.readAsString())
            as Map)['participation']['progress'],
        0,
      );
      final overlapping = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${second['id']}/publish',
          bearerToken: token,
        ),
      );
      expect(overlapping.statusCode, 409);
    },
  );

  test(
    'admins can safely manage challenge drafts and published corrections',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Challenge Admin',
            'email': 'challenge-lifecycle@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;
      repository.setUserAsAdminForTest(1);

      final localNow = DateTime.now().toUtc().add(const Duration(hours: 7));
      final daysUntilMonday = (DateTime.monday - localNow.weekday + 7) % 7;
      final monday = DateTime.utc(
        localNow.year,
        localNow.month,
        localNow.day,
      ).add(Duration(days: daysUntilMonday == 0 ? 7 : daysUntilMonday));
      String dateString(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      Map<String, Object?> challengeBody({
        required String title,
        required String description,
        required String objectiveType,
        required int target,
        required DateTime mondayStart,
      }) => {
        'title': title,
        'description': description,
        'objectiveType': objectiveType,
        'target': target,
        'startDate': dateString(mondayStart),
      };

      final draftResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(
            title: 'Draf lama',
            description: 'Petunjuk lama.',
            objectiveType: weeklyChallengeScanCount,
            target: 2,
            mondayStart: monday,
          ),
        ),
      );
      expect(draftResponse.statusCode, 201);
      final draft =
          (jsonDecode(await draftResponse.readAsString()) as Map)['challenge']
              as Map;
      final draftId = draft['id'] as String;

      final unauthorizedCoverResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/$draftId/cover',
          body: {
            'imageBase64': base64Encode([0xff, 0xd8, 0x01, 0xff, 0xd9]),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(unauthorizedCoverResponse.statusCode, 401);

      final unsupportedCoverResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/$draftId/cover',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0xff, 0xd8, 0x01, 0xff, 0xd9]),
            'contentType': 'image/png',
          },
        ),
      );
      expect(unsupportedCoverResponse.statusCode, 415);

      final invalidJpegResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/$draftId/cover',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0x00, 0x01, 0x02]),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(invalidJpegResponse.statusCode, 415);

      final oversizedCoverResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/$draftId/cover',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode(List<int>.filled(512 * 1024 + 1, 0xff)),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(oversizedCoverResponse.statusCode, 413);

      final uploadedCoverResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/$draftId/cover',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0xff, 0xd8, 0x01, 0xff, 0xd9]),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(uploadedCoverResponse.statusCode, 200);
      final uploadedCover =
          (jsonDecode(await uploadedCoverResponse.readAsString())
                  as Map)['challenge']
              as Map;
      expect(
        uploadedCover['coverImageDataUrl'],
        startsWith('data:image/jpeg;base64,'),
      );

      final adminChallengesResponse = await app(
        request('GET', '/api/admin/weekly-challenges', bearerToken: token),
      );
      final listedChallenges =
          (jsonDecode(await adminChallengesResponse.readAsString())
                  as Map)['weeklyChallenges']
              as List;
      final listedDraft = listedChallenges.singleWhere(
        (challenge) => challenge['id'] == draftId,
      ) as Map;
      expect(
        listedDraft['coverImageDataUrl'],
        startsWith('data:image/jpeg;base64,'),
      );

      final updatedDraftResponse = await app(
        request(
          'PUT',
          '/api/admin/weekly-challenges/$draftId/draft',
          bearerToken: token,
          body: challengeBody(
            title: 'Draf diperbarui',
            description: 'Petunjuk yang benar.',
            objectiveType: weeklyChallengeUniqueWasteTypes,
            target: 3,
            mondayStart: monday.add(const Duration(days: 7)),
          ),
        ),
      );
      expect(updatedDraftResponse.statusCode, 200);
      final updatedDraft =
          (jsonDecode(await updatedDraftResponse.readAsString())
                  as Map)['challenge']
              as Map;
      expect(updatedDraft['title'], 'Draf diperbarui');
      expect(updatedDraft['objectiveType'], weeklyChallengeUniqueWasteTypes);
      expect(updatedDraft['target'], 3);

      final deleted = await app(
        request(
          'DELETE',
          '/api/admin/weekly-challenges/$draftId',
          bearerToken: token,
        ),
      );
      expect(deleted.statusCode, 204);

      final publishableDraft = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges',
          bearerToken: token,
          body: challengeBody(
            title: 'Tantangan terbit',
            description: 'Petunjuk awal.',
            objectiveType: weeklyChallengeScanCount,
            target: 2,
            mondayStart: monday,
          ),
        ),
      );
      final publishable =
          (jsonDecode(await publishableDraft.readAsString())
                  as Map)['challenge']
              as Map;
      final published = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${publishable['id']}/publish',
          bearerToken: token,
        ),
      );
      expect(published.statusCode, 200);

      final correctedResponse = await app(
        request(
          'PATCH',
          '/api/admin/weekly-challenges/${publishable['id']}/details',
          bearerToken: token,
          body: {
            'title': 'Judul yang benar',
            'description': 'Petunjuk yang benar.',
          },
        ),
      );
      expect(correctedResponse.statusCode, 200);
      final corrected =
          (jsonDecode(await correctedResponse.readAsString())
                  as Map)['challenge']
              as Map;
      expect(corrected['title'], 'Judul yang benar');
      expect(corrected['target'], 2);

      final immutableFieldsResponse = await app(
        request(
          'PATCH',
          '/api/admin/weekly-challenges/${publishable['id']}/details',
          bearerToken: token,
          body: {
            'title': 'Judul yang benar',
            'description': 'Petunjuk yang benar.',
            'target': 1,
          },
        ),
      );
      expect(immutableFieldsResponse.statusCode, 400);

      final cancelledResponse = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${publishable['id']}/cancel',
          bearerToken: token,
        ),
      );
      expect(cancelledResponse.statusCode, 200);
      final cancelled =
          (jsonDecode(await cancelledResponse.readAsString())
                  as Map)['challenge']
              as Map;
      expect(cancelled['status'], 'cancelled');
      expect(cancelled['cancelledAt'], isA<String>());

      final cancelledCoverUpdate = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/${publishable['id']}/cover',
          bearerToken: token,
          body: {
            'imageBase64': base64Encode([0xff, 0xd8, 0x01, 0xff, 0xd9]),
            'contentType': 'image/jpeg',
          },
        ),
      );
      expect(cancelledCoverUpdate.statusCode, 409);

      final cancelledCannotBeDeleted = await app(
        request(
          'DELETE',
          '/api/admin/weekly-challenges/${publishable['id']}',
          bearerToken: token,
        ),
      );
      expect(cancelledCannotBeDeleted.statusCode, 409);

      final adminList = await app(
        request('GET', '/api/admin/weekly-challenges', bearerToken: token),
      );
      final challenges =
          (jsonDecode(await adminList.readAsString())
                  as Map)['weeklyChallenges']
              as List;
      expect(
        challenges.where((item) => item['status'] == 'cancelled'),
        hasLength(1),
      );

      final expiredAt = DateTime.now().toUtc();
      repository.addWeeklyChallengeForTest(
        id: 'expired-challenge',
        startsAt: expiredAt.subtract(const Duration(days: 14)),
        endsAt: expiredAt.subtract(const Duration(days: 7)),
        objectiveType: weeklyChallengeScanCount,
        target: 2,
      );
      final expiredCorrection = await app(
        request(
          'PATCH',
          '/api/admin/weekly-challenges/expired-challenge/details',
          bearerToken: token,
          body: {'title': 'Too late', 'description': 'Too late to edit.'},
        ),
      );
      final expiredCancellation = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/expired-challenge/cancel',
          bearerToken: token,
        ),
      );
      expect(expiredCorrection.statusCode, 409);
      expect(expiredCancellation.statusCode, 409);
    },
  );

  test(
    'cancelling a challenge preserves history and freezes new progress',
    () async {
      final registration = await app(
        request(
          'POST',
          '/api/auth/register',
          body: {
            'name': 'Challenge Participant',
            'email': 'challenge-cancel@example.com',
            'password': 'correct-horse-battery',
          },
        ),
      );
      token =
          (jsonDecode(await registration.readAsString()) as Map)['token']
              as String;
      repository.setUserAsAdminForTest(1);
      final now = DateTime.now().toUtc();
      repository.addWeeklyChallengeForTest(
        id: 'cancel-active',
        startsAt: now.subtract(const Duration(minutes: 1)),
        endsAt: now.add(const Duration(days: 7)),
        objectiveType: weeklyChallengeScanCount,
        target: 2,
      );

      final joined = await app(
        request(
          'POST',
          '/api/me/weekly-challenges/cancel-active/join',
          bearerToken: token,
        ),
      );
      expect(joined.statusCode, 200);
      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'Organik'},
        ),
      );
      final beforeCancel = await app(
        request('GET', '/api/me/weekly-challenge', bearerToken: token),
      );
      expect(
        (jsonDecode(await beforeCancel.readAsString())
            as Map)['participation']['progress'],
        1,
      );

      final cancelled = await app(
        request(
          'POST',
          '/api/admin/weekly-challenges/cancel-active/cancel',
          bearerToken: token,
        ),
      );
      expect(cancelled.statusCode, 200);

      await app(
        request(
          'POST',
          '/api/me/activities',
          bearerToken: token,
          body: {'wasteType': 'B3'},
        ),
      );
      final historyResponse = await app(
        request('GET', '/api/me/weekly-challenges/history', bearerToken: token),
      );
      final history =
          (jsonDecode(await historyResponse.readAsString()) as Map)['history']
              as List;
      final entry = history.single as Map;
      expect(entry['challenge']['status'], 'cancelled');
      expect(entry['progress'], 1);
      expect(entry['pointsAwarded'], 0);

      final lateJoin = await app(
        request(
          'POST',
          '/api/me/weekly-challenges/cancel-active/join',
          bearerToken: token,
        ),
      );
      expect(lateJoin.statusCode, 409);
    },
  );

  test('cancellation keeps challenge points already awarded', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Completed Participant',
          'email': 'challenge-complete@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    token =
        (jsonDecode(await registration.readAsString()) as Map)['token']
            as String;
    repository.setUserAsAdminForTest(1);
    final now = DateTime.now().toUtc();
    repository.addWeeklyChallengeForTest(
      id: 'cancel-completed',
      startsAt: now.subtract(const Duration(minutes: 1)),
      endsAt: now.add(const Duration(days: 7)),
      objectiveType: weeklyChallengeScanCount,
      target: 1,
    );
    await app(
      request(
        'POST',
        '/api/me/weekly-challenges/cancel-completed/join',
        bearerToken: token,
      ),
    );
    await app(
      request(
        'POST',
        '/api/me/activities',
        bearerToken: token,
        body: {'wasteType': 'Organik'},
      ),
    );
    await app(request('GET', '/api/me/weekly-challenge', bearerToken: token));

    final cancelled = await app(
      request(
        'POST',
        '/api/admin/weekly-challenges/cancel-completed/cancel',
        bearerToken: token,
      ),
    );
    expect(cancelled.statusCode, 200);

    final historyResponse = await app(
      request('GET', '/api/me/weekly-challenges/history', bearerToken: token),
    );
    final history =
        (jsonDecode(await historyResponse.readAsString()) as Map)['history']
            as List;
    final entry = history.single as Map;
    expect(entry['challenge']['status'], 'cancelled');
    expect(entry['pointsAwarded'], pointsPerWeeklyChallenge);
    expect(entry['completedAt'], isA<String>());
  });

  test('event registrations persist and enforce capacity', () async {
    final startsAt = DateTime.now().toUtc().add(const Duration(days: 2));
    repository.addEventForTest(
      id: 'clean-up-2026',
      startsAt: startsAt,
      capacity: 1,
    );
    repository.addEventForTest(
      id: 'past-event',
      startsAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
    );

    final firstRegistration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'First User',
          'email': 'first@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final firstToken =
        (jsonDecode(await firstRegistration.readAsString()) as Map)['token']
            as String;

    expect((await app(request('GET', '/api/me/events'))).statusCode, 401);
    final listed = await app(
      request('GET', '/api/me/events', bearerToken: firstToken),
    );
    final events =
        jsonDecode(await listed.readAsString())['events'] as List<dynamic>;
    expect(events, hasLength(1));
    expect(events.single['isJoined'], isFalse);
    expect(events.single['participantCount'], 0);

    final joined = await app(
      request(
        'POST',
        '/api/me/events/clean-up-2026/registration',
        bearerToken: firstToken,
      ),
    );
    final joinedEvent =
        (jsonDecode(await joined.readAsString()) as Map)['event'] as Map;
    expect(joined.statusCode, 200);
    expect(joinedEvent['isJoined'], isTrue);
    expect(joinedEvent['participantCount'], 1);

    final duplicateJoin = await app(
      request(
        'POST',
        '/api/me/events/clean-up-2026/registration',
        bearerToken: firstToken,
      ),
    );
    final duplicateEvent =
        (jsonDecode(await duplicateJoin.readAsString()) as Map)['event'] as Map;
    expect(duplicateEvent['participantCount'], 1);
    expect(duplicateEvent['isJoined'], isTrue);

    final secondRegistration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Second User',
          'email': 'second@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final secondToken =
        (jsonDecode(await secondRegistration.readAsString()) as Map)['token']
            as String;
    final secondUserEvents = await app(
      request('GET', '/api/me/events', bearerToken: secondToken),
    );
    final secondUserEvent =
        (jsonDecode(await secondUserEvents.readAsString())['events'] as List)
                .single
            as Map;
    expect(secondUserEvent['participantCount'], 1);
    expect(secondUserEvent['isJoined'], isFalse);

    final full = await app(
      request(
        'POST',
        '/api/me/events/clean-up-2026/registration',
        bearerToken: secondToken,
      ),
    );
    expect(full.statusCode, 409);

    final unavailable = await app(
      request(
        'POST',
        '/api/me/events/missing-event/registration',
        bearerToken: secondToken,
      ),
    );
    expect(unavailable.statusCode, 409);
    final expired = await app(
      request(
        'POST',
        '/api/me/events/past-event/registration',
        bearerToken: secondToken,
      ),
    );
    expect(expired.statusCode, 409);

    final left = await app(
      request(
        'DELETE',
        '/api/me/events/clean-up-2026/registration',
        bearerToken: firstToken,
      ),
    );
    final leftEvent =
        (jsonDecode(await left.readAsString()) as Map)['event'] as Map;
    expect(leftEvent['isJoined'], isFalse);
    expect(leftEvent['participantCount'], 0);
    expect(
      (await app(
        request(
          'DELETE',
          '/api/me/events/missing-event/registration',
          bearerToken: firstToken,
        ),
      )).statusCode,
      404,
    );
    expect(
      (await app(
        request(
          'POST',
          '/api/me/events/clean-up-2026/registration',
          bearerToken: secondToken,
        ),
      )).statusCode,
      200,
    );
  });

  test('monthly activity query applies the client timezone offset', () async {
    final registration = await app(
      request(
        'POST',
        '/api/auth/register',
        body: {
          'name': 'Pilara User',
          'email': 'user@example.com',
          'password': 'correct-horse-battery',
        },
      ),
    );
    final registrationBody =
        jsonDecode(await registration.readAsString()) as Map;
    final userId = registrationBody['user']['id'] as int;
    token = registrationBody['token'] as String;

    final targetMonth = DateTime.utc(2026, 11);
    repository.addActivityForTest(
      userId: userId,
      occurredAt: targetMonth.subtract(const Duration(minutes: 390)),
    );

    final response = await app(
      request(
        'GET',
        '/api/me/activities?month=2026-11&timezoneOffsetMinutes=420',
        bearerToken: token,
      ),
    );

    expect(response.statusCode, 200);
    expect(
      jsonDecode(await response.readAsString())['activities'],
      hasLength(1),
    );
  });

  test('OPTIONS requests include CORS headers', () async {
    final response = await app(
      request('OPTIONS', '/api/auth/login', origin: 'https://pilara.example'),
    );

    expect(response.statusCode, 204);
    expect(
      response.headers['access-control-allow-headers'],
      'Authorization, Content-Type',
    );
    expect(
      response.headers['access-control-allow-methods'],
      'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    );
    expect(
      response.headers['access-control-allow-origin'],
      'https://pilara.example',
    );
  });

  test('CORS rejects unconfigured non-local origins', () async {
    final response = await app(
      request('GET', '/api/articles', origin: 'https://untrusted.example'),
    );

    expect(response.statusCode, 403);
  });
}
