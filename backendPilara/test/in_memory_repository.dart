import 'dart:convert';

import 'package:backend_pilara/src/models.dart';

class InMemoryRepository implements PilaraRepository {
  final Map<int, AppUser> _users = {};
  final Map<String, String> _passwordHashes = {};
  final List<Map<String, Object?>> _activities = [];
  final Map<int, Map<String, TutorialProgress>> _tutorialProgress = {};
  final Set<String> _tutorialCompletionAwards = {};
  final Map<String, WeeklyChallenge> _weeklyChallenges = {};
  final Map<String, WeeklyChallengeProgress> _weeklyChallengeParticipations =
      {};
  final Map<String, CommunityEvent> _events = {};
  final Map<String, Set<int>> _eventRegistrations = {};
  final Map<int, Map<String, AgendaItem>> _agendaItems = {};
  int _nextUserId = 1;
  int _nextActivityId = 1;
  int _nextAgendaItemId = 1;
  int _nextWeeklyChallengeId = 1;

  void setUserAsAdminForTest(int userId) {
    final user = _users[userId];
    if (user == null) throw StateError('Test user does not exist.');
    _users[userId] = AppUser(
      id: user.id,
      name: user.name,
      email: user.email,
      createdAt: user.createdAt,
      bio: user.bio,
      avatarUrl: user.avatarUrl,
      isAdmin: true,
    );
  }

  void addActivityForTest({required int userId, required DateTime occurredAt}) {
    _activities.add({
      'id': _nextActivityId++,
      'title': 'Organik',
      'subtitle': 'Berhasil diidentifikasi',
      'category': 'Dipilah',
      'wasteType': 'Organik',
      'points': 0,
      'confidence': 0.9,
      'occurredAt': occurredAt.toUtc().toIso8601String(),
      'userId': userId,
    });
  }

  void addEventForTest({
    required String id,
    required DateTime startsAt,
    int? capacity,
  }) {
    _events[id] = CommunityEvent(
      id: id,
      title: 'Aksi Bersih Kota',
      description: 'Kegiatan kebersihan komunitas.',
      location: 'Pekanbaru',
      type: 'cleanup',
      startsAt: startsAt.toUtc(),
      participantCount: 0,
      capacity: capacity,
      isJoined: false,
      registrationOpen: true,
    );
  }

  void addWeeklyChallengeForTest({
    required String id,
    required DateTime startsAt,
    required DateTime endsAt,
    required String objectiveType,
    required int target,
  }) {
    _weeklyChallenges[id] = WeeklyChallenge(
      id: id,
      title: 'Tantangan Uji',
      description: 'Selesaikan target mingguan.',
      objectiveType: objectiveType,
      target: target,
      startsAt: startsAt.toUtc(),
      endsAt: endsAt.toUtc(),
      status: 'published',
    );
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<void> close() async {}

  @override
  Future<void> ping() async {}

  @override
  Future<AppUser?> findUserByEmail(String email) async =>
      _users.values.where((user) => user.email == email).firstOrNull;

  @override
  Future<String?> findPasswordHash(String email) async =>
      _passwordHashes[email];

  @override
  Future<AppUser?> findUserById(int id) async => _users[id];

  @override
  Future<AppUser?> createUser({
    required String name,
    required String email,
    required String? passwordHash,
  }) async {
    final user = AppUser(
      id: _nextUserId++,
      name: name,
      email: email,
      createdAt: DateTime.now().toUtc(),
    );
    _users[user.id] = user;
    if (passwordHash != null) {
      _passwordHashes[email] = passwordHash;
    }
    return user;
  }

  @override
  Future<AppUser?> updateUserProfile({
    required int userId,
    required String name,
    required String bio,
  }) async {
    final user = _users[userId];
    if (user == null) return null;
    final updatedUser = AppUser(
      id: user.id,
      name: name,
      email: user.email,
      createdAt: user.createdAt,
      bio: bio,
      avatarUrl: user.avatarUrl,
      isAdmin: user.isAdmin,
    );
    _users[userId] = updatedUser;
    return updatedUser;
  }

  @override
  Future<AppUser?> updateUserAvatar({
    required int userId,
    required List<int> imageBytes,
    required String contentType,
  }) async {
    final user = _users[userId];
    if (user == null) return null;
    final updatedUser = AppUser(
      id: user.id,
      name: user.name,
      email: user.email,
      createdAt: user.createdAt,
      bio: user.bio,
      avatarUrl: 'data:$contentType;base64,${base64Encode(imageBytes)}',
      isAdmin: user.isAdmin,
    );
    _users[userId] = updatedUser;
    return updatedUser;
  }

  @override
  Future<List<Map<String, Object?>>> listWastePoints() async => [
    {
      'id': 'organic',
      'name': 'Titik Pilah Organik',
      'address': 'Lokasi pengelolaan sampah organik',
      'description': 'Menerima sampah organik.',
      'category': 'Organik',
      'city': 'Pekanbaru',
      'latitude': 0.5105,
      'longitude': 101.4515,
      'accepts': ['sisa makanan', 'daun', 'ranting', 'kulit buah'],
      'acceptedWaste': ['Organik'],
      'openHour': '08.00',
      'closeHour': '17.00',
      'closedDays': [7],
      'phone': null,
      'rating': 4.7,
      'openTime': '08.00 - 17.00',
      'icon': 'eco',
    },
  ];

  @override
  Future<List<Map<String, Object?>>> listArticles() async => [
    {
      'id': 1,
      'title': 'Mengenal Jenis Sampah dan Pentingnya Pemilahan',
      'description': 'Memahami jenis sampah.',
      'category': 'Edukasi',
      'readTime': '6 menit',
      'author': 'Pilara',
      'updatedDate': '12 Oktober 2026',
      'headerImage': 'https://example.com/article.jpg',
    },
  ];

  @override
  Future<Map<String, Object?>> createClassification({
    required int userId,
    required Classification classification,
  }) async {
    final activity = <String, Object?>{
      'id': _nextActivityId++,
      'title': classification.wasteType,
      'subtitle': 'Berhasil diidentifikasi',
      'category': 'Dipilah',
      'wasteType': classification.wasteType,
      'points': pointsPerScan,
      'confidence': classification.confidence,
      'occurredAt': classification.occurredAt.toUtc().toIso8601String(),
    };
    _activities.add({...activity, 'userId': userId});
    return activity;
  }

  @override
  Future<Map<String, Object?>> createDeposit({
    required int userId,
    required Deposit deposit,
  }) async {
    final totalWeightKg = deposit.totalWeightKg;
    final localDate = localCalendarDateKey(
      deposit.occurredAt,
      deposit.timezoneOffsetMinutes,
    );
    final alreadyDepositedThatDay = _activities.any((activity) {
      if (activity['userId'] != userId || activity['category'] != 'Disetor') {
        return false;
      }
      final existingOffset = activity['timezoneOffsetMinutes'];
      final offset = existingOffset is int
          ? existingOffset
          : deposit.timezoneOffsetMinutes;
      return localCalendarDateKey(
            DateTime.parse(activity['occurredAt']! as String),
            offset,
          ) ==
          localDate;
    });
    final pointsAwarded = alreadyDepositedThatDay ? 0 : pointsPerDeposit;
    final activity = <String, Object?>{
      'id': _nextActivityId++,
      'title': 'Setoran sampah',
      'subtitle': '${totalWeightKg.toStringAsFixed(2)} kg dilaporkan',
      'category': 'Disetor',
      'wasteType': 'Setoran',
      'points': pointsAwarded,
      'confidence': null,
      'materials': deposit.materials.map((item) => item.toJson()).toList(),
      'weightKg': totalWeightKg,
      'estimatedCo2eKg': deposit.estimatedCo2eKg,
      'occurredAt': deposit.occurredAt.toUtc().toIso8601String(),
      'timezoneOffsetMinutes': deposit.timezoneOffsetMinutes,
    };
    _activities.add({...activity, 'userId': userId});
    return activity;
  }

  void addDepositForTest({
    required int userId,
    required DateTime occurredAt,
    required int points,
    int? timezoneOffsetMinutes,
  }) {
    _activities.add({
      'id': _nextActivityId++,
      'title': 'Setoran sampah',
      'subtitle': '1.00 kg dilaporkan',
      'category': 'Disetor',
      'wasteType': 'Setoran',
      'points': points,
      'confidence': null,
      'materials': const [],
      'weightKg': 1.0,
      'estimatedCo2eKg': 0.0,
      'occurredAt': occurredAt.toUtc().toIso8601String(),
      'timezoneOffsetMinutes': timezoneOffsetMinutes,
      'userId': userId,
    });
  }

  @override
  Future<List<Map<String, Object?>>> listActivities({
    required int userId,
    DateTime? from,
    DateTime? until,
  }) async {
    return _activities
        .where((activity) {
          if (activity['userId'] != userId) return false;
          final occurredAt = DateTime.parse(activity['occurredAt']! as String);
          if (from != null && occurredAt.isBefore(from)) return false;
          if (until != null && !occurredAt.isBefore(until)) return false;
          return true;
        })
        .map((activity) {
          final result = Map<String, Object?>.from(activity)..remove('userId');
          return result;
        })
        .toList();
  }

  @override
  Future<List<TutorialProgress>> listTutorialProgress({
    required int userId,
  }) async =>
      (_tutorialProgress[userId]?.values.toList() ?? [])
        ..sort((a, b) => a.tutorialId.compareTo(b.tutorialId));

  @override
  Future<TutorialProgress> saveTutorialProgress({
    required int userId,
    required String tutorialId,
    required int completedSteps,
    required DateTime updatedAt,
  }) async {
    final progress = TutorialProgress(
      tutorialId: tutorialId,
      completedSteps: completedSteps,
      updatedAt: updatedAt.toUtc(),
    );
    (_tutorialProgress[userId] ??= {})[tutorialId] = progress;
    return progress;
  }

  @override
  Future<bool> awardTutorialCompletion({
    required int userId,
    required String tutorialId,
    required DateTime occurredAt,
  }) async {
    if (!_tutorialCompletionAwards.add('$userId:$tutorialId')) return false;
    _activities.add({
      'id': _nextActivityId++,
      'title': 'Materi belajar selesai',
      'subtitle': 'Tutorial $tutorialId diselesaikan',
      'category': 'Belajar',
      'wasteType': 'Edukasi',
      'points': pointsPerTutorialCompletion,
      'confidence': null,
      'occurredAt': occurredAt.toUtc().toIso8601String(),
      'userId': userId,
    });
    return true;
  }

  @override
  Future<void> deleteTutorialProgress({
    required int userId,
    required String tutorialId,
  }) async {
    _tutorialProgress[userId]?.remove(tutorialId);
  }

  @override
  Future<List<WeeklyChallenge>> listWeeklyChallenges() async {
    return _weeklyChallenges.values.toList()
      ..sort((left, right) => right.startsAt.compareTo(left.startsAt));
  }

  @override
  Future<WeeklyChallenge?> currentWeeklyChallenge({
    required DateTime now,
  }) async {
    final challenges = _weeklyChallenges.values.toList()
      ..sort((left, right) => right.startsAt.compareTo(left.startsAt));
    final current = challenges.where(
      (challenge) =>
          challenge.status == 'published' &&
          !challenge.startsAt.isAfter(now) &&
          challenge.endsAt.isAfter(now),
    );
    if (current.length > 1) {
      throw StateError('Multiple weekly challenges are active at once.');
    }
    if (current.isNotEmpty) return current.first;
    final upcoming = challenges.where(
      (challenge) =>
          challenge.status == 'published' && challenge.startsAt.isAfter(now),
    );
    return upcoming.isEmpty ? null : upcoming.last;
  }

  @override
  Future<WeeklyChallenge> createWeeklyChallenge({
    required String title,
    required String description,
    required String objectiveType,
    required int target,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    final challenge = WeeklyChallenge(
      id: 'weekly-${_nextWeeklyChallengeId++}',
      title: title,
      description: description,
      objectiveType: objectiveType,
      target: target,
      startsAt: startsAt.toUtc(),
      endsAt: endsAt.toUtc(),
      status: 'draft',
    );
    _weeklyChallenges[challenge.id] = challenge;
    return challenge;
  }

  @override
  Future<WeeklyChallenge?> publishWeeklyChallenge({
    required String challengeId,
    required DateTime now,
  }) async {
    final challenge = _weeklyChallenges[challengeId];
    if (challenge == null) return null;
    if (challenge.status == 'published') return challenge;
    if (challenge.status != 'draft' || !challenge.endsAt.isAfter(now)) {
      return null;
    }
    final hasConflict = _weeklyChallenges.values.any(
      (other) =>
          other.id != challengeId &&
          other.status == 'published' &&
          challenge.startsAt.isBefore(other.endsAt) &&
          challenge.endsAt.isAfter(other.startsAt),
    );
    if (hasConflict) return null;
    final published = WeeklyChallenge(
      id: challenge.id,
      title: challenge.title,
      description: challenge.description,
      objectiveType: challenge.objectiveType,
      target: challenge.target,
      startsAt: challenge.startsAt,
      endsAt: challenge.endsAt,
      status: 'published',
      rewardPoints: challenge.rewardPoints,
    );
    _weeklyChallenges[challengeId] = published;
    return published;
  }

  @override
  Future<bool> joinWeeklyChallenge({
    required int userId,
    required String challengeId,
    required DateTime now,
  }) async {
    final challenge = _weeklyChallenges[challengeId];
    if (challenge == null ||
        challenge.status != 'published' ||
        now.isBefore(challenge.startsAt) ||
        !now.isBefore(challenge.endsAt)) {
      return false;
    }
    final key = '$userId:$challengeId';
    _weeklyChallengeParticipations.putIfAbsent(
      key,
      () => WeeklyChallengeProgress(
        challenge: challenge,
        joinedAt: now.toUtc(),
        progress: 0,
        pointsAwarded: 0,
      ),
    );
    return true;
  }

  @override
  Future<WeeklyChallengeProgress?> weeklyChallengeProgress({
    required int userId,
    required String challengeId,
    required DateTime now,
  }) async {
    final key = '$userId:$challengeId';
    final existing = _weeklyChallengeParticipations[key];
    if (existing == null) return null;
    if (existing.isCompleted) return existing;
    final activities = await listActivities(
      userId: userId,
      from: existing.joinedAt,
      until: existing.challenge.endsAt,
    );
    final result = calculateWeeklyChallengeProgress(
      challenge: existing.challenge,
      joinedAt: existing.joinedAt,
      activities: activities,
    );
    if (result.completedAt != null) {
      final completed = WeeklyChallengeProgress(
        challenge: existing.challenge,
        joinedAt: existing.joinedAt,
        progress: result.progress,
        completedAt: result.completedAt,
        pointsAwarded: existing.challenge.rewardPoints,
      );
      _weeklyChallengeParticipations[key] = completed;
      _activities.add({
        'id': _nextActivityId++,
        'title': 'Tantangan selesai: ${existing.challenge.title}',
        'subtitle': 'Tantangan mingguan diselesaikan',
        'category': 'Tantangan',
        'wasteType': 'Tantangan mingguan',
        'points': existing.challenge.rewardPoints,
        'confidence': null,
        'occurredAt': result.completedAt!.toIso8601String(),
        'userId': userId,
      });
      return completed;
    }
    final updated = WeeklyChallengeProgress(
      challenge: existing.challenge,
      joinedAt: existing.joinedAt,
      progress: result.progress,
      pointsAwarded: 0,
    );
    _weeklyChallengeParticipations[key] = updated;
    return updated;
  }

  @override
  Future<List<WeeklyChallengeProgress>> weeklyChallengeHistory({
    required int userId,
    required DateTime now,
  }) async {
    final entries = <WeeklyChallengeProgress>[];
    for (final entry in _weeklyChallengeParticipations.entries) {
      if (!entry.key.startsWith('$userId:')) continue;
      final challengeId = entry.key.substring('$userId:'.length);
      final updated = await weeklyChallengeProgress(
        userId: userId,
        challengeId: challengeId,
        now: now,
      );
      if (updated != null) entries.add(updated);
    }
    entries.sort(
      (left, right) =>
          right.challenge.startsAt.compareTo(left.challenge.startsAt),
    );
    return entries;
  }

  @override
  Future<void> refreshWeeklyChallengeProgress({
    required int userId,
    required DateTime now,
  }) async {
    final challenge = await currentWeeklyChallenge(now: now);
    if (challenge == null) return;
    await weeklyChallengeProgress(
      userId: userId,
      challengeId: challenge.id,
      now: now,
    );
  }

  @override
  Future<List<CommunityEvent>> listEvents({
    required int userId,
    required DateTime now,
  }) async =>
      _events.values
          .where((event) => event.startsAt.isAfter(now))
          .map((event) => _eventForUser(event, userId, now))
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  @override
  Future<CommunityEvent?> joinEvent({
    required int userId,
    required String eventId,
    required DateTime joinedAt,
  }) async {
    final event = _events[eventId];
    if (event == null) return null;
    final registrations = _eventRegistrations.putIfAbsent(eventId, () => {});
    if (registrations.contains(userId)) {
      return _eventForUser(event, userId, joinedAt);
    }
    if (!event.startsAt.isAfter(joinedAt) ||
        (event.capacity != null && event.participantCount >= event.capacity!)) {
      return null;
    }
    registrations.add(userId);
    final updated = event.copyWith(
      participantCount: event.participantCount + 1,
      registrationOpen:
          event.capacity == null ||
          event.participantCount + 1 < event.capacity!,
    );
    _events[eventId] = updated.copyWith(isJoined: false);
    return _eventForUser(updated, userId, joinedAt);
  }

  @override
  Future<CommunityEvent?> leaveEvent({
    required int userId,
    required String eventId,
  }) async {
    final event = _events[eventId];
    if (event == null) return null;
    final removed = _eventRegistrations[eventId]?.remove(userId) ?? false;
    final updated = removed
        ? event.copyWith(
            participantCount: event.participantCount > 0
                ? event.participantCount - 1
                : 0,
            registrationOpen:
                event.startsAt.isAfter(DateTime.now()) &&
                (event.capacity == null ||
                    event.participantCount - 1 < event.capacity!),
          )
        : event;
    _events[eventId] = updated.copyWith(isJoined: false);
    return _eventForUser(updated, userId, DateTime.now());
  }

  @override
  Future<List<AgendaItem>> listAgendaItems({required int userId}) async =>
      (_agendaItems[userId]?.values.toList() ?? [])
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  @override
  Future<AgendaItem> createAgendaItem({
    required int userId,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  }) async {
    final id = 'agenda-${_nextAgendaItemId++}';
    final item = AgendaItem(
      id: id,
      title: title,
      description: description,
      startsAt: startsAt.toUtc(),
      reminderMinutesBefore: reminderMinutesBefore,
    );
    (_agendaItems[userId] ??= {})[id] = item;
    return item;
  }

  @override
  Future<AgendaItem?> updateAgendaItem({
    required int userId,
    required String agendaItemId,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  }) async {
    final userAgenda = _agendaItems[userId];
    if (userAgenda == null || !userAgenda.containsKey(agendaItemId)) {
      return null;
    }
    final item = AgendaItem(
      id: agendaItemId,
      title: title,
      description: description,
      startsAt: startsAt.toUtc(),
      reminderMinutesBefore: reminderMinutesBefore,
    );
    userAgenda[agendaItemId] = item;
    return item;
  }

  @override
  Future<bool> deleteAgendaItem({
    required int userId,
    required String agendaItemId,
  }) async => _agendaItems[userId]?.remove(agendaItemId) != null;

  CommunityEvent _eventForUser(CommunityEvent event, int userId, DateTime now) {
    final count = event.participantCount;
    return event.copyWith(
      isJoined: _eventRegistrations[event.id]?.contains(userId) ?? false,
      registrationOpen:
          event.startsAt.isAfter(now) &&
          (event.capacity == null || count < event.capacity!),
    );
  }
}
