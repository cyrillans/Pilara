const pointsPerScan = 1;
const pointsPerTutorialCompletion = 10;
const pointsPerDeposit = 10;
const maxDepositMaterials = 6;
const maxDepositWeightKg = 10000.0;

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
  const Deposit({required this.materials, required this.occurredAt});

  final List<DepositMaterial> materials;
  final DateTime occurredAt;

  double get totalWeightKg =>
      materials.fold(0, (total, item) => total + item.weightKg);

  double get estimatedCo2eKg =>
      materials.fold(0, (total, item) => total + item.estimatedCo2eKg);
}

int calculateDepositStreak({
  required Iterable<DateTime> depositTimes,
  required DateTime now,
  required int timezoneOffsetMinutes,
}) {
  DateTime localDay(DateTime instant) {
    final local = instant.toUtc().add(Duration(minutes: timezoneOffsetMinutes));
    return DateTime.utc(local.year, local.month, local.day);
  }

  final today = localDay(now);
  final days = depositTimes.map(localDay).toSet().toList()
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
  });

  final int id;
  final String name;
  final String email;
  final DateTime createdAt;
  final String bio;
  final String? avatarUrl;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'bio': bio,
    'avatarUrl': avatarUrl,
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
  Future<List<Map<String, Object?>>> listWastePoints();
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
