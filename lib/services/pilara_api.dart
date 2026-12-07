import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/pilah_location.dart';

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class _SecureTokenStore implements TokenStore {
  const _SecureTokenStore();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'pilara_token';

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

String _resolveBaseUrl(String? baseUrl) {
  final configuredUrl = baseUrl ??
      const String.fromEnvironment(
        'PILARA_API_URL',
        defaultValue: '',
      );
  final resolvedUrl = configuredUrl.isNotEmpty
      ? configuredUrl
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:8080'
          : 'http://127.0.0.1:8080';

  if (kReleaseMode && configuredUrl.isEmpty) {
    throw StateError(
      'Set PILARA_API_URL to the deployed HTTPS backend URL for release builds.',
    );
  }

  final uri = Uri.tryParse(resolvedUrl);
  if (uri == null ||
      uri.host.isEmpty ||
      !{'http', 'https'}.contains(uri.scheme)) {
    throw ArgumentError.value(
      resolvedUrl,
      'PILARA_API_URL',
      'Must be an absolute HTTP or HTTPS URL.',
    );
  }
  if (kReleaseMode && uri.scheme != 'https') {
    throw ArgumentError.value(
      resolvedUrl,
      'PILARA_API_URL',
      'Release builds require an HTTPS API URL.',
    );
  }
  return resolvedUrl.replaceFirst(RegExp(r'/$'), '');
}

class PilaraApi {
  PilaraApi({
    http.Client? client,
    TokenStore? tokenStore,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _tokenStore = tokenStore ?? const _SecureTokenStore(),
        _baseUrl = _resolveBaseUrl(baseUrl);

  static final instance = PilaraApi();

  final http.Client _client;
  final TokenStore _tokenStore;
  final String _baseUrl;

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/register',
      body: {'name': name, 'email': email, 'password': password},
      authenticated: false,
    );
    return _saveAuthResponse(response);
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    return _saveAuthResponse(response);
  }

  Future<AppUser> loginWithGoogle({required String firebaseIdToken}) async {
    final response = await _request(
      'POST',
      '/api/auth/google',
      body: {'idToken': firebaseIdToken},
      authenticated: false,
    );
    return _saveAuthResponse(response);
  }

  Future<AppUser?> restoreSession() async {
    if (await _tokenStore.read() == null) return null;
    final response = await _request('GET', '/api/auth/me');
    return AppUser.fromJson(_object(response['user'], 'user'));
  }

  Future<AppUser> currentUser() async {
    final response = await _request('GET', '/api/auth/me');
    return AppUser.fromJson(_object(response['user'], 'user'));
  }

  Future<AppUser> updateProfile({
    required String name,
    required String bio,
  }) async {
    final response = await _request(
      'PATCH',
      '/api/auth/me',
      body: {'name': name, 'bio': bio},
    );
    return AppUser.fromJson(_object(response['user'], 'user'));
  }

  Future<AppUser> updateAvatar({
    required List<int> imageBytes,
    required String contentType,
  }) async {
    final response = await _request(
      'POST',
      '/api/me/avatar',
      body: {
        'imageBase64': base64Encode(imageBytes),
        'contentType': contentType,
      },
    );
    return AppUser.fromJson(_object(response['user'], 'user'));
  }

  Future<void> logout() => _tokenStore.delete();

  Future<List<PilahLocation>> wastePoints() async {
    final response = await _request(
      'GET',
      '/api/waste-points',
      authenticated: false,
    );
    final records = _list(response['wastePoints'], 'wastePoints');
    return records
        .map((item) => PilahLocation.fromJson(_object(item, 'wastePoint')))
        .toList();
  }

  Future<List<ArticleMetadata>> articles() async {
    final response = await _request(
      'GET',
      '/api/articles',
      authenticated: false,
    );
    final records = _list(response['articles'], 'articles');
    return records
        .map((item) => ArticleMetadata.fromJson(_object(item, 'article')))
        .toList();
  }

  Future<ActivitySummary> activities({DateTime? month}) async {
    final parameters = <String, String>{
      'timezoneOffsetMinutes':
          DateTime.now().timeZoneOffset.inMinutes.toString(),
    };
    if (month != null) {
      parameters['month'] = '${month.year.toString().padLeft(4, '0')}-'
          '${month.month.toString().padLeft(2, '0')}';
    }
    final path = Uri(
      path: '/api/me/activities',
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
    final response = await _request('GET', path);
    final records = _list(response['activities'], 'activities');
    final summary = _object(response['summary'], 'summary');
    return ActivitySummary(
      activities: records
          .map((item) => ActivityRecord.fromJson(_object(item, 'activity')))
          .toList(),
      totalPoints: _integer(summary['totalPoints'], 'totalPoints'),
      totalActivities: _integer(summary['totalActivities'], 'totalActivities'),
      sortedCount: _integer(summary['sortedCount'], 'sortedCount'),
      depositedCount: _integer(summary['depositedCount'], 'depositedCount'),
      depositedWeightKg:
          _number(summary['depositedWeightKg'], 'depositedWeightKg'),
      estimatedCo2eKg: _number(summary['estimatedCo2eKg'], 'estimatedCo2eKg'),
      currentDepositStreak:
          _integer(summary['currentDepositStreak'], 'currentDepositStreak'),
    );
  }

  Future<int> recordDeposit({
    required List<DepositMaterialInput> materials,
  }) async {
    final response = await _request(
      'POST',
      '/api/me/deposits',
      body: {
        'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        'materials': materials
            .map((item) => {
                  'material': item.material,
                  'weightKg': item.weightKg,
                })
            .toList(),
      },
    );
    return _integer(response['pointsAwarded'], 'pointsAwarded');
  }

  Future<void> recordClassification({
    required String wasteType,
    double? confidence,
  }) async {
    await _request(
      'POST',
      '/api/me/activities',
      body: {
        'wasteType': wasteType,
        if (confidence != null) 'confidence': confidence,
      },
    );
  }

  Future<List<TutorialProgress>> tutorialProgress() async {
    final response = await _request('GET', '/api/me/tutorial-progress');
    final records = _list(response['tutorialProgress'], 'tutorialProgress');
    return records
        .map(
          (item) =>
              TutorialProgress.fromJson(_object(item, 'tutorialProgress')),
        )
        .toList();
  }

  Future<TutorialProgress> saveTutorialProgress({
    required String tutorialId,
    required int completedSteps,
  }) async {
    final response = await _request(
      'PUT',
      '/api/me/tutorial-progress/${Uri.encodeComponent(tutorialId)}',
      body: {'completedSteps': completedSteps},
    );
    return TutorialProgress.fromJson({
      ..._object(response['progress'], 'progress'),
      'pointsAwarded': _integer(response['pointsAwarded'], 'pointsAwarded'),
    });
  }

  Future<void> resetTutorialProgress(String tutorialId) async {
    await _request(
      'DELETE',
      '/api/me/tutorial-progress/${Uri.encodeComponent(tutorialId)}',
    );
  }

  Future<WeeklyChallengeSnapshot> weeklyChallenge() async {
    final response = await _request('GET', '/api/me/weekly-challenge');
    final challenge = response['challenge'];
    final participation = response['participation'];
    return WeeklyChallengeSnapshot(
      challenge: challenge == null
          ? null
          : WeeklyChallenge.fromJson(_object(challenge, 'challenge')),
      participation: participation == null
          ? null
          : WeeklyChallengeParticipation.fromJson(
              _object(participation, 'participation'),
            ),
    );
  }

  Future<WeeklyChallengeParticipation> joinWeeklyChallenge(
    String challengeId,
  ) async {
    final response = await _request(
      'POST',
      '/api/me/weekly-challenges/${Uri.encodeComponent(challengeId)}/join',
    );
    return WeeklyChallengeParticipation.fromJson(
      _object(response['participation'], 'participation'),
    );
  }

  Future<List<WeeklyChallengeHistoryEntry>> weeklyChallengeHistory() async {
    final response = await _request(
      'GET',
      '/api/me/weekly-challenges/history',
    );
    return _list(response['history'], 'history')
        .map(
          (item) => WeeklyChallengeHistoryEntry.fromJson(
            _object(item, 'weeklyChallengeHistory'),
          ),
        )
        .toList();
  }

  Future<List<WeeklyChallenge>> adminWeeklyChallenges() async {
    final response = await _request('GET', '/api/admin/weekly-challenges');
    return _list(response['weeklyChallenges'], 'weeklyChallenges')
        .map(
          (item) => WeeklyChallenge.fromJson(_object(item, 'weeklyChallenge')),
        )
        .toList();
  }

  Future<WeeklyChallenge> createWeeklyChallenge({
    required String title,
    required String description,
    required String objectiveType,
    required int target,
    required DateTime startDate,
  }) async {
    final date = '${startDate.year.toString().padLeft(4, '0')}-'
        '${startDate.month.toString().padLeft(2, '0')}-'
        '${startDate.day.toString().padLeft(2, '0')}';
    final response = await _request(
      'POST',
      '/api/admin/weekly-challenges',
      body: {
        'title': title,
        'description': description,
        'objectiveType': objectiveType,
        'target': target,
        'startDate': date,
      },
    );
    return WeeklyChallenge.fromJson(
      _object(response['challenge'], 'challenge'),
    );
  }

  Future<WeeklyChallenge> publishWeeklyChallenge(String challengeId) async {
    final response = await _request(
      'POST',
      '/api/admin/weekly-challenges/'
          '${Uri.encodeComponent(challengeId)}/publish',
    );
    return WeeklyChallenge.fromJson(
      _object(response['challenge'], 'challenge'),
    );
  }

  Future<List<CommunityEvent>> events() async {
    final response = await _request('GET', '/api/me/events');
    final records = _list(response['events'], 'events');
    return records
        .map((item) => CommunityEvent.fromJson(_object(item, 'event')))
        .toList();
  }

  Future<CommunityEvent> joinEvent(String eventId) async {
    final response = await _request(
      'POST',
      '/api/me/events/${Uri.encodeComponent(eventId)}/registration',
    );
    return CommunityEvent.fromJson(_object(response['event'], 'event'));
  }

  Future<CommunityEvent> leaveEvent(String eventId) async {
    final response = await _request(
      'DELETE',
      '/api/me/events/${Uri.encodeComponent(eventId)}/registration',
    );
    return CommunityEvent.fromJson(_object(response['event'], 'event'));
  }

  Future<List<AgendaItem>> agendaItems() async {
    final response = await _request('GET', '/api/me/agenda');
    final records = _list(response['agendaItems'], 'agendaItems');
    return records
        .map((item) => AgendaItem.fromJson(_object(item, 'agendaItem')))
        .toList();
  }

  Future<AgendaItem> createAgendaItem({
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  }) async {
    final response = await _request(
      'POST',
      '/api/me/agenda',
      body: {
        'title': title,
        'description': description,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'reminderMinutesBefore': reminderMinutesBefore,
      },
    );
    return AgendaItem.fromJson(_object(response['agendaItem'], 'agendaItem'));
  }

  Future<AgendaItem> updateAgendaItem({
    required String id,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  }) async {
    final response = await _request(
      'PUT',
      '/api/me/agenda/${Uri.encodeComponent(id)}',
      body: {
        'title': title,
        'description': description,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'reminderMinutesBefore': reminderMinutesBefore,
      },
    );
    return AgendaItem.fromJson(_object(response['agendaItem'], 'agendaItem'));
  }

  Future<void> deleteAgendaItem(String id) async {
    await _request(
      'DELETE',
      '/api/me/agenda/${Uri.encodeComponent(id)}',
    );
  }

  Future<AppUser> _saveAuthResponse(Map<String, dynamic> response) async {
    final token = response['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException(
          'Respons autentikasi tidak menyertakan token.');
    }
    await _tokenStore.write(token);
    return AppUser.fromJson(_object(response['user'], 'user'));
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{'content-type': 'application/json'};
    if (authenticated) {
      final token = await _tokenStore.read();
      if (token == null || token.isEmpty) {
        throw const ApiException(401, 'Silakan masuk untuk melanjutkan.');
      }
      headers['authorization'] = 'Bearer $token';
    }

    final uri = Uri.parse('$_baseUrl$path');
    final encodedBody = body == null ? null : jsonEncode(body);
    final response = switch (method) {
      'GET' => await _client.get(uri, headers: headers),
      'POST' => await _client.post(uri, headers: headers, body: encodedBody),
      'PUT' => await _client.put(uri, headers: headers, body: encodedBody),
      'PATCH' => await _client.patch(uri, headers: headers, body: encodedBody),
      'DELETE' =>
        await _client.delete(uri, headers: headers, body: encodedBody),
      _ =>
        throw ArgumentError.value(method, 'method', 'Unsupported HTTP method'),
    };

    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Respons API harus berupa objek JSON.');
    }
    if (response.statusCode == 401 && authenticated) {
      await _tokenStore.delete();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'];
      final responseMessage = decoded['message'];
      final nestedMessage =
          error is Map<String, dynamic> ? error['message'] : null;
      final message = responseMessage is String
          ? responseMessage
          : nestedMessage is String
              ? nestedMessage
              : error is String
                  ? error
                  : 'Permintaan gagal (${response.statusCode}).';
      throw ApiException(response.statusCode, message);
    }
    return decoded;
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.bio = '',
    this.avatarUrl,
    this.isAdmin = false,
  });

  final int id;
  final String name;
  final String email;
  final String bio;
  final String? avatarUrl;
  final bool isAdmin;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: _integer(json['id'], 'id'),
        name: _string(json['name'], 'name'),
        email: _string(json['email'], 'email'),
        bio: json['bio'] is String ? json['bio'] as String : '',
        avatarUrl:
            json['avatarUrl'] is String ? json['avatarUrl'] as String : null,
        isAdmin: json['isAdmin'] == true,
      );
}

class ArticleMetadata {
  const ArticleMetadata({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.readTime,
    required this.author,
    required this.updatedDate,
    required this.headerImage,
  });

  final int id;
  final String title;
  final String description;
  final String category;
  final String readTime;
  final String author;
  final String updatedDate;
  final String headerImage;

  factory ArticleMetadata.fromJson(Map<String, dynamic> json) =>
      ArticleMetadata(
        id: _integer(json['id'], 'id'),
        title: _string(json['title'], 'title'),
        description: _string(json['description'], 'description'),
        category: _string(json['category'], 'category'),
        readTime: _string(json['readTime'], 'readTime'),
        author: _string(json['author'], 'author'),
        updatedDate: _string(json['updatedDate'], 'updatedDate'),
        headerImage: _string(json['headerImage'], 'headerImage'),
      );
}

class ActivitySummary {
  const ActivitySummary({
    required this.activities,
    required this.totalPoints,
    required this.totalActivities,
    required this.sortedCount,
    required this.depositedCount,
    required this.depositedWeightKg,
    required this.estimatedCo2eKg,
    required this.currentDepositStreak,
  });

  final List<ActivityRecord> activities;
  final int totalPoints;
  final int totalActivities;
  final int sortedCount;
  final int depositedCount;
  final double depositedWeightKg;
  final double estimatedCo2eKg;
  final int currentDepositStreak;

  static const _firstLevelPoints = 100;
  static const _pointsPerLevel = 100;

  int get level => totalPoints < _firstLevelPoints
      ? 0
      : (totalPoints - _firstLevelPoints) ~/ _pointsPerLevel + 1;

  int get nextLevel => level + 1;

  int get pointsToNextLevel =>
      _firstLevelPoints + level * _pointsPerLevel - totalPoints;
}

class ActivityRecord {
  const ActivityRecord({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.wasteType,
    required this.points,
    required this.occurredAt,
    this.materials = const [],
    this.weightKg = 0,
    this.estimatedCo2eKg = 0,
  });

  final int id;
  final String title;
  final String subtitle;
  final String category;
  final String wasteType;
  final int points;
  final DateTime occurredAt;
  final List<DepositMaterialRecord> materials;
  final double weightKg;
  final double estimatedCo2eKg;

  factory ActivityRecord.fromJson(Map<String, dynamic> json) => ActivityRecord(
        id: _integer(json['id'], 'id'),
        title: _string(json['title'], 'title'),
        subtitle: _string(json['subtitle'], 'subtitle'),
        category: _string(json['category'], 'category'),
        wasteType: _string(json['wasteType'], 'wasteType'),
        points: _integer(json['points'], 'points'),
        occurredAt:
            DateTime.parse(_string(json['occurredAt'], 'occurredAt')).toLocal(),
        materials: json['materials'] == null
            ? const []
            : _list(json['materials'], 'materials')
                .map((item) => DepositMaterialRecord.fromJson(
                      _object(item, 'material'),
                    ))
                .toList(),
        weightKg: json['weightKg'] == null
            ? 0
            : _number(json['weightKg'], 'weightKg'),
        estimatedCo2eKg: json['estimatedCo2eKg'] == null
            ? 0
            : _number(json['estimatedCo2eKg'], 'estimatedCo2eKg'),
      );
}

class DepositMaterialInput {
  const DepositMaterialInput({
    required this.material,
    required this.weightKg,
  });

  final String material;
  final double weightKg;
}

class DepositMaterialRecord {
  const DepositMaterialRecord({
    required this.material,
    required this.weightKg,
    required this.estimatedCo2eKg,
  });

  final String material;
  final double weightKg;
  final double estimatedCo2eKg;

  factory DepositMaterialRecord.fromJson(Map<String, dynamic> json) =>
      DepositMaterialRecord(
        material: _string(json['material'], 'material'),
        weightKg: _number(json['weightKg'], 'weightKg'),
        estimatedCo2eKg: _number(json['estimatedCo2eKg'], 'estimatedCo2eKg'),
      );
}

class TutorialProgress {
  const TutorialProgress({
    required this.tutorialId,
    required this.completedSteps,
    required this.updatedAt,
    this.pointsAwarded = 0,
  });

  final String tutorialId;
  final int completedSteps;
  final DateTime updatedAt;
  final int pointsAwarded;

  factory TutorialProgress.fromJson(Map<String, dynamic> json) =>
      TutorialProgress(
        tutorialId: _string(json['tutorialId'], 'tutorialId'),
        completedSteps: _integer(json['completedSteps'], 'completedSteps'),
        updatedAt:
            DateTime.parse(_string(json['updatedAt'], 'updatedAt')).toLocal(),
        pointsAwarded: json.containsKey('pointsAwarded')
            ? _integer(json['pointsAwarded'], 'pointsAwarded')
            : 0,
      );
}

class WeeklyChallenge {
  const WeeklyChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.objectiveType,
    required this.target,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.rewardPoints,
  });

  final String id;
  final String title;
  final String description;
  final String objectiveType;
  final int target;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final int rewardPoints;

  factory WeeklyChallenge.fromJson(Map<String, dynamic> json) =>
      WeeklyChallenge(
        id: _string(json['id'], 'id'),
        title: _string(json['title'], 'title'),
        description: _string(json['description'], 'description'),
        objectiveType: _string(json['objectiveType'], 'objectiveType'),
        target: _integer(json['target'], 'target'),
        startsAt:
            DateTime.parse(_string(json['startsAt'], 'startsAt')).toLocal(),
        endsAt: DateTime.parse(_string(json['endsAt'], 'endsAt')).toLocal(),
        status: _string(json['status'], 'status'),
        rewardPoints: _integer(json['rewardPoints'], 'rewardPoints'),
      );
}

class WeeklyChallengeParticipation {
  const WeeklyChallengeParticipation({
    required this.joinedAt,
    required this.progress,
    required this.pointsAwarded,
    this.completedAt,
  });

  final DateTime joinedAt;
  final int progress;
  final int pointsAwarded;
  final DateTime? completedAt;

  bool get isCompleted => completedAt != null;

  factory WeeklyChallengeParticipation.fromJson(
    Map<String, dynamic> json,
  ) =>
      WeeklyChallengeParticipation(
        joinedAt:
            DateTime.parse(_string(json['joinedAt'], 'joinedAt')).toLocal(),
        progress: _integer(json['progress'], 'progress'),
        pointsAwarded: _integer(json['pointsAwarded'], 'pointsAwarded'),
        completedAt: json['completedAt'] == null
            ? null
            : DateTime.parse(
                _string(json['completedAt'], 'completedAt'),
              ).toLocal(),
      );
}

class WeeklyChallengeSnapshot {
  const WeeklyChallengeSnapshot({
    required this.challenge,
    required this.participation,
  });

  final WeeklyChallenge? challenge;
  final WeeklyChallengeParticipation? participation;
}

class WeeklyChallengeHistoryEntry {
  const WeeklyChallengeHistoryEntry({
    required this.challenge,
    required this.joinedAt,
    required this.progress,
    required this.pointsAwarded,
    this.completedAt,
  });

  final WeeklyChallenge challenge;
  final DateTime joinedAt;
  final int progress;
  final int pointsAwarded;
  final DateTime? completedAt;

  bool get isCompleted => completedAt != null;

  factory WeeklyChallengeHistoryEntry.fromJson(
    Map<String, dynamic> json,
  ) =>
      WeeklyChallengeHistoryEntry(
        challenge:
            WeeklyChallenge.fromJson(_object(json['challenge'], 'challenge')),
        joinedAt:
            DateTime.parse(_string(json['joinedAt'], 'joinedAt')).toLocal(),
        progress: _integer(json['progress'], 'progress'),
        pointsAwarded: _integer(json['pointsAwarded'], 'pointsAwarded'),
        completedAt: json['completedAt'] == null
            ? null
            : DateTime.parse(
                _string(json['completedAt'], 'completedAt'),
              ).toLocal(),
      );
}

class CommunityEvent {
  const CommunityEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.type,
    required this.startsAt,
    required this.participantCount,
    required this.capacity,
    required this.isJoined,
    required this.registrationOpen,
    this.coverImage,
  });

  final String id;
  final String title;
  final String description;
  final String location;
  final String type;
  final DateTime startsAt;
  final int participantCount;
  final int? capacity;
  final bool isJoined;
  final bool registrationOpen;
  final String? coverImage;

  factory CommunityEvent.fromJson(Map<String, dynamic> json) => CommunityEvent(
        id: _string(json['id'], 'id'),
        title: _string(json['title'], 'title'),
        description: _string(json['description'], 'description'),
        location: _string(json['location'], 'location'),
        type: _string(json['type'], 'type'),
        startsAt:
            DateTime.parse(_string(json['startsAt'], 'startsAt')).toLocal(),
        participantCount:
            _integer(json['participantCount'], 'participantCount'),
        capacity: json['capacity'] == null
            ? null
            : _integer(json['capacity'], 'capacity'),
        isJoined: json['isJoined'] is bool
            ? json['isJoined'] as bool
            : throw const FormatException(
                'Field "isJoined" harus berupa bool.'),
        registrationOpen: json['registrationOpen'] is bool
            ? json['registrationOpen'] as bool
            : throw const FormatException(
                'Field "registrationOpen" harus berupa bool.',
              ),
        coverImage: json['coverImage'] == null
            ? null
            : _string(json['coverImage'], 'coverImage'),
      );
}

class AgendaItem {
  const AgendaItem({
    required this.id,
    required this.title,
    required this.description,
    required this.startsAt,
    required this.reminderMinutesBefore,
  });

  final String id;
  final String title;
  final String description;
  final DateTime startsAt;
  final int? reminderMinutesBefore;

  factory AgendaItem.fromJson(Map<String, dynamic> json) => AgendaItem(
        id: _string(json['id'], 'id'),
        title: _string(json['title'], 'title'),
        description: _string(json['description'], 'description'),
        startsAt:
            DateTime.parse(_string(json['startsAt'], 'startsAt')).toLocal(),
        reminderMinutesBefore: json['reminderMinutesBefore'] == null
            ? null
            : _integer(json['reminderMinutesBefore'], 'reminderMinutesBefore'),
      );
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

Map<String, dynamic> _object(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  throw FormatException('Field "$field" harus berupa objek.');
}

List<Object?> _list(Object? value, String field) {
  if (value is List<Object?>) return value;
  throw FormatException('Field "$field" harus berupa daftar.');
}

String _string(Object? value, String field) {
  if (value is String) return value;
  throw FormatException('Field "$field" harus berupa teks.');
}

int _integer(Object? value, String field) {
  if (value is num) return value.toInt();
  throw FormatException('Field "$field" harus berupa angka.');
}

double _number(Object? value, String field) {
  if (value is num && value.isFinite) return value.toDouble();
  throw FormatException('Field "$field" harus berupa angka yang valid.');
}
