const pointsPerScan = 1;
const pointsPerTutorialCompletion = 10;
const pointsPerDeposit = 10;
const pointsPerWeeklyChallenge = 25;
const maxDepositMaterials = 6;
const maxDepositWeightKg = 10000.0;
const weeklyChallengeScanCount = 'scan_count';
const weeklyChallengeUniqueWasteTypes = 'unique_waste_types';
const weeklyChallengeWasteTypeCounts = 'waste_type_counts';
const weeklyChallengeMaxTarget = 100;
const weeklyChallengeWasteTypes = {'Organik', 'Anorganik', 'B3', 'Lainnya'};
const weeklyChallengeObjectiveTypes = {
  weeklyChallengeScanCount,
  weeklyChallengeUniqueWasteTypes,
  weeklyChallengeWasteTypeCounts,
};

const depositCo2eFactorsKgPerKg = {
  'paper': 3.990617,
  'mixedPlastic': 1.042542,
  'aluminumCan': 10.083539,
  'steelCan': 2.041844,
  'glass': 0.326664,
  'foodWaste': 0.720468,
};

class DepositMaterial {
  const DepositMaterial({required this.material, required this.weightKg});

  final String material;
  final double weightKg;

  double get estimatedCo2eKg => weightKg * depositCo2eFactorsKgPerKg[material]!;

  Map<String, Object?> toJson() => {
    'material': material,
    'weightKg': weightKg,
    'estimatedCo2eKg': estimatedCo2eKg,
  };
}

class Deposit {
  const Deposit({
    required this.materials,
    required this.occurredAt,
    required this.timezoneOffsetMinutes,
  });

  final List<DepositMaterial> materials;
  final DateTime occurredAt;
  final int timezoneOffsetMinutes;

  double get totalWeightKg =>
      materials.fold(0, (total, item) => total + item.weightKg);

  double get estimatedCo2eKg =>
      materials.fold(0, (total, item) => total + item.estimatedCo2eKg);
}

DateTime localCalendarDay(DateTime instant, int timezoneOffsetMinutes) {
  final local = instant.toUtc().add(Duration(minutes: timezoneOffsetMinutes));
  return DateTime.utc(local.year, local.month, local.day);
}

String localCalendarDateKey(DateTime instant, int timezoneOffsetMinutes) {
  final day = localCalendarDay(instant, timezoneOffsetMinutes);
  return '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

Map<int, int> calculateDailyDepositPoints({
  required Iterable<Map<String, Object?>> activities,
  required int timezoneOffsetMinutes,
}) {
  final deposits =
      activities.where((activity) => activity['category'] == 'Disetor').toList()
        ..sort((left, right) {
          final timeOrder = DateTime.parse(left['occurredAt']! as String)
              .compareTo(DateTime.parse(right['occurredAt']! as String));
          if (timeOrder != 0) return timeOrder;
          return (left['id']! as int).compareTo(right['id']! as int);
        });

  final maximumPointsByDay = <String, int>{};
  for (final deposit in deposits) {
    final offset = deposit['timezoneOffsetMinutes'];
    final depositOffset = offset is int ? offset : timezoneOffsetMinutes;
    final dayKey = localCalendarDateKey(
      DateTime.parse(deposit['occurredAt']! as String),
      depositOffset,
    );
    final storedPoints = deposit['points']! as int;
    final cappedPoints = storedPoints.clamp(0, pointsPerDeposit).toInt();
    final previousMaximum = maximumPointsByDay[dayKey] ?? 0;
    if (cappedPoints > previousMaximum) {
      maximumPointsByDay[dayKey] = cappedPoints;
    }
  }

  final seenDays = <String>{};
  final pointsByActivityId = <int, int>{};
  for (final deposit in deposits) {
    final offset = deposit['timezoneOffsetMinutes'];
    final depositOffset = offset is int ? offset : timezoneOffsetMinutes;
    final dayKey = localCalendarDateKey(
      DateTime.parse(deposit['occurredAt']! as String),
      depositOffset,
    );
    final activityId = deposit['id']! as int;
    pointsByActivityId[activityId] = seenDays.add(dayKey)
        ? maximumPointsByDay[dayKey] ?? 0
        : 0;
  }
  return pointsByActivityId;
}

int calculateDepositStreak({
  required Iterable<DateTime> depositTimes,
  required DateTime now,
  required int timezoneOffsetMinutes,
}) {
  final today = localCalendarDay(now, timezoneOffsetMinutes);
  final days =
      depositTimes
          .map((instant) => localCalendarDay(instant, timezoneOffsetMinutes))
          .toSet()
          .toList()
        ..sort((a, b) => b.compareTo(a));
  if (days.isEmpty ||
      days.first.isAfter(today) ||
      days.first.isBefore(today.subtract(const Duration(days: 1)))) {
    return 0;
  }

  var streak = 1;
  var previous = days.first;
  for (final day in days.skip(1)) {
    if (previous.difference(day).inDays != 1) break;
    streak++;
    previous = day;
  }
  return streak;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.createdAt,
    this.bio = '',
    this.avatarUrl,
    this.isAdmin = false,
  });

  final int id;
  final String name;
  final String email;
  final DateTime createdAt;
  final String bio;
  final String? avatarUrl;
  final bool isAdmin;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'bio': bio,
    'avatarUrl': avatarUrl,
    'isAdmin': isAdmin,
  };
}

class GoogleIdentity {
  const GoogleIdentity({required this.email, required this.name});

  final String email;
  final String name;
}

typedef GoogleIdentityVerifier = Future<GoogleIdentity?> Function(
  String idToken,
);

class Classification {
  const Classification({
    required this.wasteType,
    required this.confidence,
    required this.occurredAt,
  });

  final String wasteType;
  final double? confidence;
  final DateTime occurredAt;
}

class TutorialProgress {
  const TutorialProgress({
    required this.tutorialId,
    required this.completedSteps,
    required this.updatedAt,
  });

  final String tutorialId;
  final int completedSteps;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'tutorialId': tutorialId,
    'completedSteps': completedSteps,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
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
    this.rewardPoints = pointsPerWeeklyChallenge,
    this.cancelledAt,
    this.coverImageDataUrl,
    this.categoryTargets = const {},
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
  final DateTime? cancelledAt;
  final String? coverImageDataUrl;
  final Map<String, int> categoryTargets;

  Map<String, Object?> toJson({bool includeCoverImageDataUrl = true}) => {
    'id': id,
    'title': title,
    'description': description,
    'objectiveType': objectiveType,
    'target': target,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
    'status': status,
    'rewardPoints': rewardPoints,
    'cancelledAt': cancelledAt?.toUtc().toIso8601String(),
    'categoryTargets': categoryTargets,
    if (includeCoverImageDataUrl) 'coverImageDataUrl': coverImageDataUrl,
  };
}

class WeeklyChallengeProgress {
  const WeeklyChallengeProgress({
    required this.challenge,
    required this.joinedAt,
    required this.progress,
    required this.pointsAwarded,
    this.completedAt,
    this.categoryProgress = const {},
  });

  final WeeklyChallenge challenge;
  final DateTime joinedAt;
  final int progress;
  final int pointsAwarded;
  final DateTime? completedAt;
  final Map<String, int> categoryProgress;

  bool get isCompleted => completedAt != null;

  Map<String, Object?> toJson() => {
    'challenge': challenge.toJson(includeCoverImageDataUrl: false),
    'joinedAt': joinedAt.toUtc().toIso8601String(),
    'progress': progress,
    'completedAt': completedAt?.toUtc().toIso8601String(),
    'pointsAwarded': pointsAwarded,
    'categoryProgress': categoryProgress,
  };
}

class WeeklyChallengeProgressResult {
  const WeeklyChallengeProgressResult({
    required this.progress,
    this.completedAt,
    this.categoryProgress = const {},
  });

  final int progress;
  final DateTime? completedAt;
  final Map<String, int> categoryProgress;
}

WeeklyChallengeProgressResult calculateWeeklyChallengeProgress({
  required WeeklyChallenge challenge,
  required DateTime joinedAt,
  required Iterable<Map<String, Object?>> activities,
}) {
  final scans =
      activities.where((activity) {
        if (activity['category'] != 'Dipilah') return false;
        final occurredAt = DateTime.parse(activity['occurredAt']! as String)
            .toUtc();
        return !occurredAt.isBefore(joinedAt.toUtc()) &&
            occurredAt.isBefore(challenge.endsAt.toUtc());
      }).toList()..sort(
        (left, right) =>
            DateTime.parse(left['occurredAt']! as String)
                .compareTo(DateTime.parse(right['occurredAt']! as String)),
      );

  if (challenge.objectiveType == weeklyChallengeScanCount) {
    final completed = scans.length >= challenge.target;
    return WeeklyChallengeProgressResult(
      progress: scans.length.clamp(0, challenge.target).toInt(),
      completedAt: completed
          ? DateTime.parse(scans[challenge.target - 1]['occurredAt']! as String)
                .toUtc()
          : null,
    );
  }
  if (challenge.objectiveType == weeklyChallengeUniqueWasteTypes) {
    final wasteTypes = <String>{};
    DateTime? completedAt;
    for (final scan in scans) {
      wasteTypes.add(scan['wasteType']! as String);
      if (wasteTypes.length >= challenge.target) {
        completedAt = DateTime.parse(scan['occurredAt']! as String).toUtc();
        break;
      }
    }
    return WeeklyChallengeProgressResult(
      progress: wasteTypes.length.clamp(0, challenge.target).toInt(),
      completedAt: completedAt,
    );
  }
  if (challenge.objectiveType == weeklyChallengeWasteTypeCounts) {
    final categoryProgress = {
      for (final wasteType in challenge.categoryTargets.keys) wasteType: 0,
    };
    DateTime? completedAt;
    for (final scan in scans) {
      final wasteType = scan['wasteType'];
      if (wasteType is! String) continue;
      final categoryTarget = challenge.categoryTargets[wasteType];
      if (categoryTarget == null) continue;

      final current = categoryProgress[wasteType]!;
      if (current < categoryTarget) {
        categoryProgress[wasteType] = current + 1;
      }
      if (categoryProgress.entries.every(
        (entry) => entry.value >= challenge.categoryTargets[entry.key]!,
      )) {
        completedAt = DateTime.parse(scan['occurredAt']! as String).toUtc();
        break;
      }
    }
    return WeeklyChallengeProgressResult(
      progress: categoryProgress.values.fold(0, (sum, count) => sum + count),
      completedAt: completedAt,
      categoryProgress: categoryProgress,
    );
  }
  throw StateError(
    'Weekly challenge objective "${challenge.objectiveType}" is unsupported.',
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

  CommunityEvent copyWith({
    int? participantCount,
    bool? isJoined,
    bool? registrationOpen,
  }) => CommunityEvent(
    id: id,
    title: title,
    description: description,
    location: location,
    type: type,
    startsAt: startsAt,
    participantCount: participantCount ?? this.participantCount,
    capacity: capacity,
    isJoined: isJoined ?? this.isJoined,
    registrationOpen: registrationOpen ?? this.registrationOpen,
    coverImage: coverImage,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'location': location,
    'type': type,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'participantCount': participantCount,
    'capacity': capacity,
    'isJoined': isJoined,
    'registrationOpen': registrationOpen,
    'coverImage': coverImage,
  };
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

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'reminderMinutesBefore': reminderMinutesBefore,
  };
}

abstract interface class PilaraRepository {
  Future<void> initialize();
  Future<void> close();
  Future<void> ping();
  Future<AppUser?> findUserByEmail(String email);
  Future<String?> findPasswordHash(String email);
  Future<AppUser?> findUserById(int id);
  Future<AppUser?> createUser({
    required String name,
    required String email,
    required String? passwordHash,
  });
  Future<AppUser?> updateUserProfile({
    required int userId,
    required String name,
    required String bio,
  });
  Future<AppUser?> updateUserAvatar({
    required int userId,
    required List<int> imageBytes,
    required String contentType,
  });
  Future<List<Map<String, Object?>>> listWastePoints({bool activeOnly = true});
  Future<Map<String, Object?>> createWastePoint({
    required Map<String, Object?> data,
  });
  Future<Map<String, Object?>?> updateWastePoint({
    required String wastePointId,
    required Map<String, Object?> data,
  });
  Future<Map<String, Object?>?> setWastePointActive({
    required String wastePointId,
    required bool active,
  });
  Future<List<Map<String, Object?>>> listArticles();
  Future<Map<String, Object?>> createClassification({
    required int userId,
    required Classification classification,
  });
  Future<Map<String, Object?>> createDeposit({
    required int userId,
    required Deposit deposit,
  });
  Future<List<Map<String, Object?>>> listActivities({
    required int userId,
    DateTime? from,
    DateTime? until,
  });
  Future<List<TutorialProgress>> listTutorialProgress({required int userId});
  Future<TutorialProgress> saveTutorialProgress({
    required int userId,
    required String tutorialId,
    required int completedSteps,
    required DateTime updatedAt,
  });
  Future<bool> awardTutorialCompletion({
    required int userId,
    required String tutorialId,
    required DateTime occurredAt,
  });
  Future<void> deleteTutorialProgress({
    required int userId,
    required String tutorialId,
  });
  Future<List<WeeklyChallenge>> listWeeklyChallenges();
  Future<WeeklyChallenge?> currentWeeklyChallenge({required DateTime now});
  Future<WeeklyChallenge> createWeeklyChallenge({
    required String title,
    required String description,
    required String objectiveType,
    required int target,
    required DateTime startsAt,
    required DateTime endsAt,
    Map<String, int> categoryTargets = const {},
  });
  Future<WeeklyChallenge?> updateDraftWeeklyChallenge({
    required String challengeId,
    required String title,
    required String description,
    required String objectiveType,
    required int target,
    required DateTime startsAt,
    required DateTime endsAt,
    Map<String, int> categoryTargets = const {},
  });
  Future<bool> deleteDraftWeeklyChallenge({required String challengeId});
  Future<WeeklyChallenge?> updatePublishedWeeklyChallengeText({
    required String challengeId,
    required String title,
    required String description,
    required DateTime now,
  });
  Future<WeeklyChallenge?> cancelWeeklyChallenge({
    required String challengeId,
    required DateTime now,
  });
  Future<WeeklyChallenge?> updateWeeklyChallengeCover({
    required String challengeId,
    required List<int> imageBytes,
    required DateTime now,
  });
  Future<String?> weeklyChallengeCoverDataUrl({required String challengeId});
  Future<WeeklyChallenge?> publishWeeklyChallenge({
    required String challengeId,
    required DateTime now,
  });
  Future<bool> joinWeeklyChallenge({
    required int userId,
    required String challengeId,
    required DateTime now,
  });
  Future<WeeklyChallengeProgress?> weeklyChallengeProgress({
    required int userId,
    required String challengeId,
    required DateTime now,
  });
  Future<List<WeeklyChallengeProgress>> weeklyChallengeHistory({
    required int userId,
    required DateTime now,
  });
  Future<void> refreshWeeklyChallengeProgress({
    required int userId,
    required DateTime now,
  });
  Future<List<CommunityEvent>> listEvents({
    required int userId,
    required DateTime now,
  });
  Future<CommunityEvent?> joinEvent({
    required int userId,
    required String eventId,
    required DateTime joinedAt,
  });
  Future<CommunityEvent?> leaveEvent({
    required int userId,
    required String eventId,
  });
  Future<List<AgendaItem>> listAgendaItems({required int userId});
  Future<AgendaItem> createAgendaItem({
    required int userId,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  });
  Future<AgendaItem?> updateAgendaItem({
    required int userId,
    required String agendaItemId,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  });
  Future<bool> deleteAgendaItem({
    required int userId,
    required String agendaItemId,
  });
}
