import 'dart:convert';

import 'package:firebase_admin_sdk/firebase_admin_sdk.dart';
import 'package:firebase_admin_sdk/auth.dart';
import 'package:google_cloud_firestore/google_cloud_firestore.dart';

import 'models.dart';

const _eventTypes = {'cleanup', 'workshop', 'bank'};

class FirestorePilaraRepository implements PilaraRepository {
  FirestorePilaraRepository._(this._firestore, this._firebaseApp);

  final Firestore _firestore;
  final FirebaseApp _firebaseApp;

  static FirestorePilaraRepository connect(String projectId) {
    final app = FirebaseApp.initializeApp(
      options: AppOptions(projectId: projectId),
    );
    return FirestorePilaraRepository._(app.firestore(), app);
  }

  @override
  Future<void> initialize() async {
    await ping();
    await Future.wait([
      _seedCollection('waste_points', _wastePoints),
      _seedCollection('articles', _articles),
    ]);
  }

  Future<void> _seedCollection(
    String collectionName,
    List<Map<String, Object?>> documents,
  ) async {
    await Future.wait(
      documents.map((data) async {
        final document = _firestore
            .collection(collectionName)
            .doc(data['id'].toString());
        await _firestore.runTransaction((transaction) async {
          if (!(await transaction.get(document)).exists) {
            transaction.create(document, data);
          }
        });
      }),
    );
  }

  @override
  Future<void> ping() async {
    await _firestore.collection('articles').limit(1).get();
  }

  @override
  Future<AppUser?> findUserByEmail(String email) async {
    final index = await _emailIndex(email).get();
    if (!index.exists) return null;
    final userId = _intField(index.data()!, 'userId');
    final user = await findUserById(userId);
    if (user == null) {
      throw StateError('Firestore email index points to a missing user.');
    }
    return user;
  }

  @override
  Future<AppUser?> findUserById(int id) async {
    final document = await _firestore.collection('users').doc('$id').get();
    final data = document.data();
    return data == null ? null : _userFromData(data);
  }

  @override
  Future<AppUser?> createUser({
    required String name,
    required String email,
    required String? passwordHash,
  }) async {
    final emailIndex = _emailIndex(email);
    final counter = _firestore.collection('_counters').doc('users');
    return _firestore.runTransaction((transaction) async {
      final existingEmail = await transaction.get(emailIndex);
      if (existingEmail.exists) return null;

      final counterSnapshot = await transaction.get(counter);
      final nextId =
          ((_optionalIntField(counterSnapshot.data(), 'value')) ?? 0) + 1;
      final user = AppUser(
        id: nextId,
        name: name,
        email: email,
        createdAt: DateTime.now().toUtc(),
      );
      transaction.create(_firestore.collection('users').doc('$nextId'), {
        'id': nextId,
        'name': name,
        'email': email,
        'passwordHash': ?passwordHash,
        'createdAt': user.createdAt,
        'role': 'user',
      });
      transaction.create(emailIndex, {'userId': nextId});
      transaction.set(counter, {'value': nextId});
      return user;
    });
  }

  @override
  Future<AppUser?> updateUserProfile({
    required int userId,
    required String name,
    required String bio,
  }) async {
    final userDocument = _firestore.collection('users').doc('$userId');
    final currentUser = await userDocument.get();
    if (!currentUser.exists) return null;
    await userDocument.update({'name': name, 'bio': bio});
    return findUserById(userId);
  }

  @override
  Future<AppUser?> updateUserAvatar({
    required int userId,
    required List<int> imageBytes,
    required String contentType,
  }) async {
    final userDocument = _firestore.collection('users').doc('$userId');
    final currentUser = await userDocument.get();
    if (!currentUser.exists) return null;

    final avatarUrl = 'data:$contentType;base64,${base64Encode(imageBytes)}';
    await userDocument.update({'avatarUrl': avatarUrl});
    return findUserById(userId);
  }

  @override
  Future<String?> findPasswordHash(String email) async {
    final index = await _emailIndex(email).get();
    if (!index.exists) return null;
    final userId = _intField(index.data()!, 'userId');
    final user = await _firestore.collection('users').doc('$userId').get();
    final data = user.data();
    if (data == null) {
      throw StateError('Firestore email index points to a missing user.');
    }
    final passwordHash = data['passwordHash'];
    if (passwordHash == null) return null;
    if (passwordHash is! String) {
      throw StateError('Firestore user has no valid password hash.');
    }
    return passwordHash;
  }

  Future<GoogleIdentity?> verifyGoogleIdToken(String idToken) async {
    final auth = _firebaseApp.auth();
    try {
      final decoded = await auth.verifyIdToken(idToken, checkRevoked: true);
      if (decoded.firebase.signInProvider != 'google.com' ||
          decoded.emailVerified != true ||
          decoded.email == null) {
        return null;
      }

      final email = decoded.email!.trim().toLowerCase();
      final firebaseUser = await auth.getUser(decoded.uid);
      if (firebaseUser.disabled || !firebaseUser.emailVerified) return null;

      return GoogleIdentity(
        email: email,
        name: firebaseUser.displayName?.trim() ?? '',
      );
    } on FirebaseAuthAdminException {
      return null;
    }
  }

  DocumentReference<DocumentData> _emailIndex(String email) => _firestore
      .collection('_user_emails')
      .doc(base64Url.encode(utf8.encode(email)).replaceAll('=', ''));

  @override
  Future<List<Map<String, Object?>>> listWastePoints() async {
    final snapshot = await _firestore.collection('waste_points').get();
    final seedById = {
      for (final point in _wastePoints) point['id']!.toString(): point,
    };
    final points = snapshot.docs.map((document) {
      final defaults = seedById[document.id];
      return <String, Object?>{
        ...?defaults,
        ...Map<String, Object?>.from(document.data()),
      };
    }).toList();
    points.sort(
      (a, b) => (a['name']! as String).compareTo(b['name']! as String),
    );
    return points;
  }

  @override
  Future<List<Map<String, Object?>>> listArticles() async {
    final snapshot = await _firestore.collection('articles').get();
    final articles = snapshot.docs
        .map((document) => Map<String, Object?>.from(document.data()))
        .toList();
    articles.sort((a, b) => _intField(a, 'id').compareTo(_intField(b, 'id')));
    return articles;
  }

  @override
  Future<Map<String, Object?>> createClassification({
    required int userId,
    required Classification classification,
  }) async {
    final counter = _firestore.collection('_counters').doc('activities');
    final id = await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(counter);
      final nextId = (_optionalIntField(snapshot.data(), 'value') ?? 0) + 1;
      transaction.set(counter, {'value': nextId});
      return nextId;
    });
    final data = <String, Object?>{
      'id': id,
      'title': classification.wasteType,
      'subtitle': 'Berhasil diidentifikasi',
      'category': 'Dipilah',
      'wasteType': classification.wasteType,
      'points': pointsPerScan,
      'confidence': classification.confidence,
      'occurredAt': classification.occurredAt.toUtc(),
    };
    await _activities(userId).doc('$id').create(data);
    return _activityFromData(data);
  }

  @override
  Future<Map<String, Object?>> createDeposit({
    required int userId,
    required Deposit deposit,
  }) async {
    final counter = _firestore.collection('_counters').doc('activities');
    final localDayStart = localCalendarDay(
      deposit.occurredAt,
      deposit.timezoneOffsetMinutes,
    ).subtract(Duration(minutes: deposit.timezoneOffsetMinutes));
    final localDayEnd = localDayStart.add(const Duration(days: 1));
    final rewardMarker = _firestore
        .collection('_deposit_daily_rewards')
        .doc(
          '$userId-${localCalendarDateKey(deposit.occurredAt, deposit.timezoneOffsetMinutes)}',
        );
    final depositsForLocalDay = _activities(userId)
        .where('occurredAt', WhereFilter.greaterThanOrEqual, localDayStart)
        .where('occurredAt', WhereFilter.lessThan, localDayEnd);
    return _firestore.runTransaction((transaction) async {
      final counterSnapshot = await transaction.get(counter);
      final rewardSnapshot = await transaction.get(rewardMarker);
      final existingActivities = await transaction.getQuery(
        depositsForLocalDay,
      );
      final hasPreviousDeposit = existingActivities.docs.any(
        (document) => document.data()['category'] == 'Disetor',
      );
      final id = (_optionalIntField(counterSnapshot.data(), 'value') ?? 0) + 1;
      final pointsAwarded = rewardSnapshot.exists || hasPreviousDeposit
          ? 0
          : pointsPerDeposit;
      final totalWeightKg = deposit.totalWeightKg;
      final estimatedCo2eKg = deposit.estimatedCo2eKg;
      final data = <String, Object?>{
        'id': id,
        'title': 'Setoran sampah',
        'subtitle': '${totalWeightKg.toStringAsFixed(2)} kg dilaporkan',
        'category': 'Disetor',
        'wasteType': 'Setoran',
        'points': pointsAwarded,
        'confidence': null,
        'materials': deposit.materials.map((item) => item.toJson()).toList(),
        'weightKg': totalWeightKg,
        'estimatedCo2eKg': estimatedCo2eKg,
        'occurredAt': deposit.occurredAt.toUtc(),
      };
      final activityReference = _activities(userId).doc('$id');
      transaction.create(activityReference, {
        ...data,
        'timezoneOffsetMinutes': deposit.timezoneOffsetMinutes,
      });
      if (!rewardSnapshot.exists) {
        transaction.create(rewardMarker, {
          'localDate': localCalendarDateKey(
            deposit.occurredAt,
            deposit.timezoneOffsetMinutes,
          ),
          'firstDepositActivityId': id,
          'pointsAwarded': pointsAwarded,
          'occurredAt': deposit.occurredAt.toUtc(),
        });
      }
      transaction.set(counter, {'value': id});
      return _activityFromData({
        ...data,
        'timezoneOffsetMinutes': deposit.timezoneOffsetMinutes,
      });
    });
  }

  @override
  Future<List<Map<String, Object?>>> listActivities({
    required int userId,
    DateTime? from,
    DateTime? until,
  }) async {
    Query<DocumentData> query = _activities(userId);
    if (from != null) {
      query = query.where(
        'occurredAt',
        WhereFilter.greaterThanOrEqual,
        from.toUtc(),
      );
    }
    if (until != null) {
      query = query.where('occurredAt', WhereFilter.lessThan, until.toUtc());
    }
    final snapshot = await query.orderBy('occurredAt', descending: true).get();
    return snapshot.docs
        .map((document) => _activityFromData(document.data()))
        .toList();
  }

  @override
  Future<List<TutorialProgress>> listTutorialProgress({
    required int userId,
  }) async {
    final snapshot = await _tutorialProgress(userId).get();
    final progress = snapshot.docs.map((document) {
      final data = document.data();
      return TutorialProgress(
        tutorialId: document.id,
        completedSteps: _intField(data, 'completedSteps'),
        updatedAt: _dateField(data, 'updatedAt'),
      );
    }).toList()..sort((a, b) => a.tutorialId.compareTo(b.tutorialId));
    return progress;
  }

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
    await _tutorialProgress(userId).doc(tutorialId).set({
      'completedSteps': completedSteps,
      'updatedAt': progress.updatedAt,
    });
    return progress;
  }

  @override
  Future<bool> awardTutorialCompletion({
    required int userId,
    required String tutorialId,
    required DateTime occurredAt,
  }) async {
    final completion = _tutorialCompletions(userId).doc(tutorialId);
    final counter = _firestore.collection('_counters').doc('activities');
    return _firestore.runTransaction((transaction) async {
      if ((await transaction.get(completion)).exists) return false;

      final counterSnapshot = await transaction.get(counter);
      final id = (_optionalIntField(counterSnapshot.data(), 'value') ?? 0) + 1;
      final time = occurredAt.toUtc();
      final activity = <String, Object?>{
        'id': id,
        'title': 'Materi belajar selesai',
        'subtitle': 'Tutorial $tutorialId diselesaikan',
        'category': 'Belajar',
        'wasteType': 'Edukasi',
        'points': pointsPerTutorialCompletion,
        'confidence': null,
        'occurredAt': time,
      };

      transaction.create(completion, {
        'activityId': id,
        'points': pointsPerTutorialCompletion,
        'awardedAt': time,
      });
      transaction.create(_activities(userId).doc('$id'), activity);
      transaction.set(counter, {'value': id});
      return true;
    });
  }

  @override
  Future<void> deleteTutorialProgress({
    required int userId,
    required String tutorialId,
  }) async {
    await _tutorialProgress(userId).doc(tutorialId).delete();
  }

  @override
  Future<List<WeeklyChallenge>> listWeeklyChallenges() async {
    final snapshot = await _weeklyChallenges().get();
    final challenges =
        snapshot.docs
            .map(
              (document) =>
                  _weeklyChallengeFromData(document.id, document.data()),
            )
            .toList()
          ..sort((left, right) => right.startsAt.compareTo(left.startsAt));
    return challenges;
  }

  @override
  Future<WeeklyChallenge?> currentWeeklyChallenge({
    required DateTime now,
  }) async {
    final challenges = await listWeeklyChallenges();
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
    final document = _weeklyChallenges().doc();
    final challenge = WeeklyChallenge(
      id: document.id,
      title: title,
      description: description,
      objectiveType: objectiveType,
      target: target,
      startsAt: startsAt.toUtc(),
      endsAt: endsAt.toUtc(),
      status: 'draft',
    );
    await document.create({
      'title': challenge.title,
      'description': challenge.description,
      'objectiveType': challenge.objectiveType,
      'target': challenge.target,
      'startsAt': challenge.startsAt,
      'endsAt': challenge.endsAt,
      'status': challenge.status,
      'rewardPoints': challenge.rewardPoints,
      'createdAt': DateTime.now().toUtc(),
    });
    return challenge;
  }

  @override
  Future<WeeklyChallenge?> publishWeeklyChallenge({
    required String challengeId,
    required DateTime now,
  }) async {
    final document = _weeklyChallenges().doc(challengeId);
    final challenges = _weeklyChallenges();
    final publishLock = _firestore
        .collection('_locks')
        .doc('weekly_challenge_publish');
    return _firestore.runTransaction((transaction) async {
      await transaction.get(publishLock);
      final snapshot = await transaction.get(document);
      if (!snapshot.exists) return null;
      final allChallenges = await transaction.getQuery(challenges);
      final challenge = _weeklyChallengeFromData(document.id, snapshot.data()!);
      if (challenge.status == 'published') return challenge;
      if (challenge.status != 'draft' || !challenge.endsAt.isAfter(now)) {
        return null;
      }

      final conflicts = allChallenges.docs.any((other) {
        if (other.id == challengeId) return false;
        final otherChallenge = _weeklyChallengeFromData(other.id, other.data());
        return otherChallenge.status == 'published' &&
            challenge.startsAt.isBefore(otherChallenge.endsAt) &&
            challenge.endsAt.isAfter(otherChallenge.startsAt);
      });
      if (conflicts) return null;

      transaction.update(document, {
        'status': 'published',
        'publishedAt': now.toUtc(),
      });
      transaction.set(publishLock, {'updatedAt': now.toUtc()});
      return _copyWeeklyChallenge(challenge, status: 'published');
    });
  }

  @override
  Future<bool> joinWeeklyChallenge({
    required int userId,
    required String challengeId,
    required DateTime now,
  }) async {
    final challengeDocument = _weeklyChallenges().doc(challengeId);
    final participation = _weeklyChallengeParticipation(userId)
        .doc(challengeId);
    return _firestore.runTransaction((transaction) async {
      final challengeSnapshot = await transaction.get(challengeDocument);
      final participationSnapshot = await transaction.get(participation);
      final data = challengeSnapshot.data();
      if (data == null) return false;
      final challenge = _weeklyChallengeFromData(challengeId, data);
      if (challenge.status != 'published' ||
          now.isBefore(challenge.startsAt) ||
          !now.isBefore(challenge.endsAt)) {
        return false;
      }
      if (participationSnapshot.exists) return true;
      transaction.create(participation, {
        'joinedAt': now.toUtc(),
        'progress': 0,
        'completedAt': null,
        'pointsAwarded': 0,
      });
      return true;
    });
  }

  @override
  Future<WeeklyChallengeProgress?> weeklyChallengeProgress({
    required int userId,
    required String challengeId,
    required DateTime now,
  }) async {
    final challengeDocument = _weeklyChallenges().doc(challengeId);
    final challengeSnapshot = await challengeDocument.get();
    final challengeData = challengeSnapshot.data();
    if (challengeData == null) return null;
    final challenge = _weeklyChallengeFromData(challengeId, challengeData);
    final participation = _weeklyChallengeParticipation(userId)
        .doc(challengeId);
    final participationSnapshot = await participation.get();
    final participationData = participationSnapshot.data();
    if (participationData == null) return null;

    final joinedAt = _dateField(participationData, 'joinedAt');
    final existingCompletion = participationData['completedAt'];
    if (existingCompletion != null) {
      return _weeklyChallengeProgressFromData(challenge, participationData);
    }

    final activities = await listActivities(
      userId: userId,
      from: joinedAt,
      until: challenge.endsAt,
    );
    final result = calculateWeeklyChallengeProgress(
      challenge: challenge,
      joinedAt: joinedAt,
      activities: activities,
    );
    final counter = _firestore.collection('_counters').doc('activities');
    await _firestore.runTransaction((transaction) async {
      final currentParticipation = await transaction.get(participation);
      final currentChallenge = await transaction.get(challengeDocument);
      final currentData = currentParticipation.data();
      if (currentData == null || currentData['completedAt'] != null) return;
      if (currentChallenge.data() == null) {
        throw StateError(
          'Weekly challenge disappeared during progress update.',
        );
      }

      if (result.completedAt == null) {
        transaction.update(participation, {
          'progress': result.progress,
          'updatedAt': now.toUtc(),
        });
        return;
      }

      final counterSnapshot = await transaction.get(counter);
      final activityId =
          (_optionalIntField(counterSnapshot.data(), 'value') ?? 0) + 1;
      final completionActivity = <String, Object?>{
        'id': activityId,
        'title': 'Tantangan selesai: ${challenge.title}',
        'subtitle': 'Tantangan mingguan diselesaikan',
        'category': 'Tantangan',
        'wasteType': 'Tantangan mingguan',
        'points': challenge.rewardPoints,
        'confidence': null,
        'occurredAt': result.completedAt,
      };
      transaction.update(participation, {
        'progress': result.progress,
        'completedAt': result.completedAt,
        'pointsAwarded': challenge.rewardPoints,
        'completionActivityId': activityId,
        'updatedAt': now.toUtc(),
      });
      transaction.create(
        _activities(userId).doc('$activityId'),
        completionActivity,
      );
      transaction.set(counter, {'value': activityId});
    });

    final updatedParticipation = await participation.get();
    final updatedData = updatedParticipation.data();
    if (updatedData == null) {
      throw StateError('Weekly challenge participation disappeared.');
    }
    return _weeklyChallengeProgressFromData(challenge, updatedData);
  }

  @override
  Future<List<WeeklyChallengeProgress>> weeklyChallengeHistory({
    required int userId,
    required DateTime now,
  }) async {
    final snapshot = await _weeklyChallengeParticipation(userId).get();
    final history = await Future.wait(
      snapshot.docs.map((document) async {
        final progress = await weeklyChallengeProgress(
          userId: userId,
          challengeId: document.id,
          now: now,
        );
        if (progress == null) {
          throw StateError(
            'Weekly challenge participation has no challenge record.',
          );
        }
        return progress;
      }),
    );
    history.sort(
      (left, right) =>
          right.challenge.startsAt.compareTo(left.challenge.startsAt),
    );
    return history;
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
  }) async {
    final snapshot = await _firestore.collection('events').get();
    final published = snapshot.docs.where((document) {
      final data = document.data();
      final isPublished = data['published'];
      if (isPublished == null) return false;
      if (isPublished is! bool) {
        throw StateError('Firestore event field "published" must be a bool.');
      }
      return isPublished && _dateField(data, 'startsAt').isAfter(now);
    });
    final events = await Future.wait(
      published.map((document) async {
        final membership = await _eventRegistrations(userId)
            .doc(document.id)
            .get();
        return _eventFromData(
          document.id,
          document.data(),
          joined: membership.exists,
          now: now,
        );
      }),
    );
    return events..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<CommunityEvent?> joinEvent({
    required int userId,
    required String eventId,
    required DateTime joinedAt,
  }) {
    final eventDocument = _firestore.collection('events').doc(eventId);
    final registration = _eventRegistrations(userId).doc(eventId);
    final now = joinedAt.toUtc();
    return _firestore.runTransaction((transaction) async {
      final eventSnapshot = await transaction.get(eventDocument);
      final registrationSnapshot = await transaction.get(registration);
      final data = eventSnapshot.data();
      if (data == null) return null;
      if (data['published'] != true) return null;
      final event = _eventFromData(
        eventId,
        data,
        joined: registrationSnapshot.exists,
        now: now,
      );
      if (registrationSnapshot.exists) return event;
      if (!event.registrationOpen) return null;

      final participantCount = event.participantCount + 1;
      transaction.create(registration, {'userId': userId, 'joinedAt': now});
      transaction.update(eventDocument, {'participantCount': participantCount});
      return event.copyWith(
        participantCount: participantCount,
        isJoined: true,
        registrationOpen:
            event.capacity == null || participantCount < event.capacity!,
      );
    });
  }

  @override
  Future<CommunityEvent?> leaveEvent({
    required int userId,
    required String eventId,
  }) {
    final eventDocument = _firestore.collection('events').doc(eventId);
    final registration = _eventRegistrations(userId).doc(eventId);
    final now = DateTime.now().toUtc();
    return _firestore.runTransaction((transaction) async {
      final eventSnapshot = await transaction.get(eventDocument);
      final registrationSnapshot = await transaction.get(registration);
      final data = eventSnapshot.data();
      if (data == null) return null;
      final event = _eventFromData(
        eventId,
        data,
        joined: registrationSnapshot.exists,
        now: now,
      );
      if (!registrationSnapshot.exists) return event;

      final participantCount = event.participantCount > 0
          ? event.participantCount - 1
          : 0;
      transaction.delete(registration);
      transaction.update(eventDocument, {'participantCount': participantCount});
      return event.copyWith(
        participantCount: participantCount,
        isJoined: false,
        registrationOpen:
            event.startsAt.isAfter(now) &&
            (event.capacity == null || participantCount < event.capacity!),
      );
    });
  }

  @override
  Future<List<AgendaItem>> listAgendaItems({required int userId}) async {
    final snapshot = await _agendaItems(userId).get();
    final items = snapshot.docs
        .map((document) => _agendaItemFromData(document.id, document.data()))
        .toList();
    return items..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<AgendaItem> createAgendaItem({
    required int userId,
    required String title,
    required String description,
    required DateTime startsAt,
    required int? reminderMinutesBefore,
  }) async {
    final document = _agendaItems(userId).doc();
    final item = AgendaItem(
      id: document.id,
      title: title,
      description: description,
      startsAt: startsAt.toUtc(),
      reminderMinutesBefore: reminderMinutesBefore,
    );
    await document.create({
      'title': item.title,
      'description': item.description,
      'startsAt': item.startsAt,
      'reminderMinutesBefore': item.reminderMinutesBefore,
    });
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
    final document = _agendaItems(userId).doc(agendaItemId);
    if (!(await document.get()).exists) return null;

    final item = AgendaItem(
      id: agendaItemId,
      title: title,
      description: description,
      startsAt: startsAt.toUtc(),
      reminderMinutesBefore: reminderMinutesBefore,
    );
    await document.update({
      'title': item.title,
      'description': item.description,
      'startsAt': item.startsAt,
      'reminderMinutesBefore': item.reminderMinutesBefore,
    });
    return item;
  }

  @override
  Future<bool> deleteAgendaItem({
    required int userId,
    required String agendaItemId,
  }) async {
    final document = _agendaItems(userId).doc(agendaItemId);
    if (!(await document.get()).exists) return false;
    await document.delete();
    return true;
  }

  CollectionReference<DocumentData> _activities(int userId) =>
      _firestore.collection('users/$userId/activities');

  CollectionReference<DocumentData> _weeklyChallenges() =>
      _firestore.collection('weekly_challenges');

  CollectionReference<DocumentData> _weeklyChallengeParticipation(int userId) =>
      _firestore.collection('users/$userId/weekly_challenge_participation');

  CollectionReference<DocumentData> _tutorialProgress(int userId) =>
      _firestore.collection('users/$userId/tutorial_progress');

  CollectionReference<DocumentData> _tutorialCompletions(int userId) =>
      _firestore.collection('users/$userId/tutorial_completions');

  CollectionReference<DocumentData> _eventRegistrations(int userId) =>
      _firestore.collection('users/$userId/event_registrations');

  CollectionReference<DocumentData> _agendaItems(int userId) =>
      _firestore.collection('users/$userId/agenda');

  AgendaItem _agendaItemFromData(String id, DocumentData data) => AgendaItem(
    id: id,
    title: _stringField(data, 'title'),
    description: _stringField(data, 'description'),
    startsAt: _dateField(data, 'startsAt'),
    reminderMinutesBefore: _optionalIntField(data, 'reminderMinutesBefore'),
  );

  WeeklyChallenge _weeklyChallengeFromData(String id, DocumentData data) {
    final objectiveType = _stringField(data, 'objectiveType');
    final status = _stringField(data, 'status');
    if (!weeklyChallengeObjectiveTypes.contains(objectiveType) ||
        !{'draft', 'published'}.contains(status)) {
      throw StateError('Firestore weekly challenge has invalid configuration.');
    }
    return WeeklyChallenge(
      id: id,
      title: _stringField(data, 'title'),
      description: _stringField(data, 'description'),
      objectiveType: objectiveType,
      target: _intField(data, 'target'),
      startsAt: _dateField(data, 'startsAt'),
      endsAt: _dateField(data, 'endsAt'),
      status: status,
      rewardPoints:
          _optionalIntField(data, 'rewardPoints') ?? pointsPerWeeklyChallenge,
    );
  }

  WeeklyChallengeProgress _weeklyChallengeProgressFromData(
    WeeklyChallenge challenge,
    DocumentData data,
  ) => WeeklyChallengeProgress(
    challenge: challenge,
    joinedAt: _dateField(data, 'joinedAt'),
    progress: _intField(data, 'progress'),
    pointsAwarded: _intField(data, 'pointsAwarded'),
    completedAt: data['completedAt'] == null
        ? null
        : _dateField(data, 'completedAt'),
  );

  WeeklyChallenge _copyWeeklyChallenge(
    WeeklyChallenge challenge, {
    required String status,
  }) => WeeklyChallenge(
    id: challenge.id,
    title: challenge.title,
    description: challenge.description,
    objectiveType: challenge.objectiveType,
    target: challenge.target,
    startsAt: challenge.startsAt,
    endsAt: challenge.endsAt,
    status: status,
    rewardPoints: challenge.rewardPoints,
  );

  CommunityEvent _eventFromData(
    String id,
    DocumentData data, {
    required bool joined,
    required DateTime now,
  }) {
    final type = _stringField(data, 'type');
    if (!_eventTypes.contains(type)) {
      throw StateError('Firestore event field "type" is not supported.');
    }
    final startsAt = _dateField(data, 'startsAt');
    final participantCount = _optionalIntField(data, 'participantCount') ?? 0;
    final capacity = _optionalIntField(data, 'capacity');
    if (participantCount < 0 || (capacity != null && capacity < 1)) {
      throw StateError('Firestore event capacity/count is invalid.');
    }
    return CommunityEvent(
      id: id,
      title: _stringField(data, 'title'),
      description: _optionalStringField(data, 'description') ?? '',
      location: _stringField(data, 'location'),
      type: type,
      startsAt: startsAt,
      participantCount: participantCount,
      capacity: capacity,
      isJoined: joined,
      registrationOpen:
          startsAt.isAfter(now) &&
          (capacity == null || participantCount < capacity),
      coverImage: _optionalStringField(data, 'coverImage'),
    );
  }

  AppUser _userFromData(DocumentData data) => AppUser(
    id: _intField(data, 'id'),
    name: _stringField(data, 'name'),
    email: _stringField(data, 'email'),
    createdAt: _dateField(data, 'createdAt'),
    bio: _optionalStringField(data, 'bio') ?? '',
    avatarUrl: _optionalStringField(data, 'avatarUrl'),
    isAdmin: _optionalStringField(data, 'role') == 'admin',
  );

  Map<String, Object?> _activityFromData(DocumentData data) => {
    'id': _intField(data, 'id'),
    'title': _stringField(data, 'title'),
    'subtitle': _stringField(data, 'subtitle'),
    'category': _stringField(data, 'category'),
    'wasteType': _stringField(data, 'wasteType'),
    'points': _intField(data, 'points'),
    'timezoneOffsetMinutes': _optionalIntField(data, 'timezoneOffsetMinutes'),
    'confidence': (data['confidence'] as num?)?.toDouble(),
    'materials': _materialsField(data),
    'weightKg': _optionalDoubleField(data, 'weightKg') ?? 0,
    'estimatedCo2eKg': _optionalDoubleField(data, 'estimatedCo2eKg') ?? 0,
    'occurredAt': _dateField(data, 'occurredAt').toIso8601String(),
  };

  static List<Map<String, Object?>> _materialsField(Map<String, Object?> data) {
    final value = data['materials'];
    if (value == null) return const [];
    if (value is! List) {
      throw StateError('Firestore field "materials" must be a list.');
    }
    return value.map((item) {
      if (item is! Map) {
        throw StateError('Firestore deposit material must be an object.');
      }
      final material = Map<String, Object?>.from(item);
      return {
        'material': _stringField(material, 'material'),
        'weightKg': _doubleField(material, 'weightKg'),
        'estimatedCo2eKg': _doubleField(material, 'estimatedCo2eKg'),
      };
    }).toList();
  }

  static String _stringField(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is! String) {
      throw StateError('Firestore field "$field" must be a string.');
    }
    return value;
  }

  static int _intField(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is! num) {
      throw StateError('Firestore field "$field" must be a number.');
    }
    return value.toInt();
  }

  static String? _optionalStringField(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value == null) return null;
    if (value is! String) {
      throw StateError('Firestore field "$field" must be a string.');
    }
    return value;
  }

  static int? _optionalIntField(Map<String, Object?>? data, String field) {
    if (data == null) return null;
    final value = data[field];
    if (value == null) return null;
    if (value is! num) {
      throw StateError('Firestore field "$field" must be a number.');
    }
    return value.toInt();
  }

  static double _doubleField(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is! num || !value.isFinite) {
      throw StateError('Firestore field "$field" must be a finite number.');
    }
    return value.toDouble();
  }

  static double? _optionalDoubleField(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value == null) return null;
    return _doubleField(data, field);
  }

  static DateTime _dateField(Map<String, Object?> data, String field) {
    final value = data[field];
    return switch (value) {
      Timestamp() => value.toDate(),
      DateTime() => value.toUtc(),
      _ => throw StateError('Firestore field "$field" must be a timestamp.'),
    };
  }

  @override
  Future<void> close() => _firebaseApp.close();
}

const _wastePoints = <Map<String, Object?>>[
  {
    'id': 'organic',
    'name': 'Titik Pilah Organik',
    'address': 'Lokasi pengelolaan sampah organik',
    'description':
        'Menerima sampah organik seperti sisa makanan, daun, dan limbah dapur.',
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
  {
    'id': 'recyclables',
    'name': 'Titik Daur Ulang Anorganik',
    'address': 'Lokasi pengumpulan sampah anorganik',
    'description': 'Menerima botol plastik, kardus, kertas, kaleng, dan material daur ulang.',
    'category': 'Anorganik',
    'city': 'Pekanbaru',
    'latitude': 0.5028,
    'longitude': 101.4430,
    'accepts': ['botol plastik', 'kaleng', 'kardus', 'kertas'],
    'acceptedWaste': ['Anorganik'],
    'openHour': '08.00',
    'closeHour': '18.00',
    'closedDays': [7],
    'phone': null,
    'rating': 4.8,
    'openTime': '08.00 - 18.00',
    'icon': 'recycling',
  },
  {
    'id': 'hazardous',
    'name': 'Titik Pengumpulan B3',
    'address': 'Lokasi khusus limbah B3',
    'description': 'Area khusus untuk pengumpulan limbah berbahaya seperti baterai dan lampu.',
    'category': 'B3',
    'city': 'Pekanbaru',
    'latitude': 0.5135,
    'longitude': 101.4400,
    'accepts': ['baterai', 'lampu', 'obat kedaluwarsa', 'elektronik kecil'],
    'acceptedWaste': ['B3'],
    'openHour': '09.00',
    'closeHour': '16.00',
    'closedDays': [7],
    'phone': null,
    'rating': 4.6,
    'openTime': '09.00 - 16.00',
    'icon': 'warning',
  },
  {
    'id': 'mixed',
    'name': 'Titik Sampah Campuran',
    'address': 'Lokasi pengelolaan sampah lainnya',
    'description': 'Tempat pengumpulan untuk kategori sampah yang belum termasuk kategori utama.',
    'category': 'Residu',
    'city': 'Pekanbaru',
    'latitude': 0.4980,
    'longitude': 101.4540,
    'accepts': ['popok', 'tisu bekas', 'puntung rokok', 'sapu rusak'],
    'acceptedWaste': ['Lainnya'],
    'openHour': '08.00',
    'closeHour': '17.00',
    'closedDays': [7],
    'phone': null,
    'rating': 4.5,
    'openTime': '08.00 - 17.00',
    'icon': 'delete',
  },
];

const _articles = <Map<String, Object?>>[
  {
    'id': 1,
    'title': 'Mengenal Jenis Sampah dan Pentingnya Pemilahan',
    'description': 'Memahami jenis sampah merupakan langkah awal untuk melakukan pemilahan dan pengelolaan sampah dengan lebih tepat.',
    'category': 'Edukasi',
    'readTime': '6 menit',
    'author': 'Pilara',
    'updatedDate': '12 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1532996122724-e3c354a0b15b?auto=format&fit=crop&w=1200&q=80',
  },
  {
    'id': 2,
    'title': 'Mengapa Sampah Plastik Menjadi Persoalan Lingkungan?',
    'description': 'Mengenal penggunaan plastik, dampaknya terhadap pengelolaan sampah, dan kebiasaan yang dapat dilakukan untuk menguranginya.',
    'category': 'Lingkungan',
    'readTime': '7 menit',
    'author': 'Pilara',
    'updatedDate': '10 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1604187351574-c75ca79f5807?auto=format&fit=crop&w=1200&q=80',
  },
  {
    'id': 3,
    'title': 'Cara Memilah Sampah dari Rumah',
    'description': 'Langkah praktis memulai kebiasaan memilah sampah dari rumah agar pengelolaan sampah menjadi lebih mudah.',
    'category': 'Tips',
    'readTime': '6 menit',
    'author': 'Pilara',
    'updatedDate': '8 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1542601906990-b4d3fb778b09?auto=format&fit=crop&w=1200&q=80',
  },
  {
    'id': 4,
    'title': 'Mengenal Sampah Organik dan Pengelolaannya',
    'description': 'Mengenal sampah organik, contoh yang sering ditemukan, serta pilihan pengelolaan yang dapat dilakukan.',
    'category': 'Edukasi',
    'readTime': '7 menit',
    'author': 'Pilara',
    'updatedDate': '5 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=1200&q=80',
  },
  {
    'id': 5,
    'title': 'Mengenal Sampah yang Mengandung B3 dan Limbah Elektronik',
    'description': 'Mengapa baterai, barang elektronik rusak, dan beberapa produk rumah tangga perlu dipilah secara khusus.',
    'category': 'Edukasi',
    'readTime': '7 menit',
    'author': 'Pilara',
    'updatedDate': '3 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1605600659908-0ef719419d41?auto=format&fit=crop&w=1200&q=80',
  },
  {
    'id': 6,
    'title': 'Pengelolaan Sampah dari Rumah hingga Fasilitas Pengolahan',
    'description': 'Memahami perjalanan sampah setelah dipilah dan mengapa pemilahan dari sumber sangat penting.',
    'category': 'Lingkungan',
    'readTime': '8 menit',
    'author': 'Pilara',
    'updatedDate': '1 Oktober 2026',
    'headerImage': 'https://images.unsplash.com/photo-1532996122724-e3c354a0b15b?auto=format&fit=crop&w=1200&q=80',
  },
];
