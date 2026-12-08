import 'dart:convert';
import 'dart:typed_data';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'models.dart';

const _wasteTypes = {'Organik', 'Anorganik', 'B3', 'Lainnya'};
final _eventIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _tutorialIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
// Keep these counts aligned with the tutorial catalog in the Flutter app.
const _tutorialStepCounts = {
  't1': 6,
  't2': 6,
  't3': 6,
  't4': 6,
  't5': 5,
  't6': 6,
  't7': 5,
  't8': 4,
  't9': 5,
  't10': 4,
};
final _agendaItemIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _wastePointIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _wastePointTimePattern = RegExp(r'^(?:[01]\d|2[0-3])\.[0-5]\d$');
const _wastePointCategories = {'Organik', 'Anorganik', 'B3', 'Residu'};
final _zonedDateTimePattern = RegExp(
  r'(?:Z|[+-]\d{2}:\d{2})$',
  caseSensitive: false,
);
const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
const _maxAvatarBytes = 512 * 1024;
const _maxAvatarRequestBytes = ((_maxAvatarBytes + 2) ~/ 3) * 4 + 1024;
const _maxWeeklyChallengeCoverBytes = 512 * 1024;
const _maxWeeklyChallengeCoverRequestBytes =
    ((_maxWeeklyChallengeCoverBytes + 2) ~/ 3) * 4 + 1024;
const _maxReminderMinutesBefore = 7 * 24 * 60;

Handler createApp({
  required PilaraRepository repository,
  required String tokenSecret,
  required GoogleIdentityVerifier googleIdentityVerifier,
  Set<String> allowedOrigins = const {},
}) {
  final router = Router()
    ..get('/api/health', (request) => _healthHandler(request, repository))
    ..post(
      '/api/auth/register',
      (request) => _register(request, repository, tokenSecret),
    )
    ..post(
      '/api/auth/login',
      (request) => _login(request, repository, tokenSecret),
    )
    ..post(
      '/api/auth/google',
      (request) => _googleLogin(
        request,
        repository,
        tokenSecret,
        googleIdentityVerifier,
      ),
    )
    ..patch(
      '/api/auth/me',
      (request) => _updateCurrentUser(request, repository, tokenSecret),
    )
    ..get(
      '/api/auth/me',
      (request) => _currentUser(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/avatar',
      (request) => _updateCurrentUserAvatar(request, repository, tokenSecret),
    )
    ..get('/api/articles', (request) => _articles(request, repository))
    ..get('/api/waste-points', (request) => _wastePoints(request, repository))
    ..get(
      '/api/admin/waste-points',
      (request) => _adminWastePoints(request, repository, tokenSecret),
    )
    ..post(
      '/api/admin/waste-points',
      (request) => _createWastePoint(request, repository, tokenSecret),
    )
    ..put(
      '/api/admin/waste-points/<wastePointId>',
      (request, wastePointId) =>
          _updateWastePoint(request, repository, tokenSecret, wastePointId),
    )
    ..patch(
      '/api/admin/waste-points/<wastePointId>/active',
      (request, wastePointId) =>
          _setWastePointActive(request, repository, tokenSecret, wastePointId),
    )
    ..get(
      '/api/me/activities',
      (request) => _activities(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/activities',
      (request) => _createActivity(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/deposits',
      (request) => _createDeposit(request, repository, tokenSecret),
    )
    ..get(
      '/api/me/tutorial-progress',
      (request) => _tutorialProgress(request, repository, tokenSecret),
    )
    ..put(
      '/api/me/tutorial-progress/<tutorialId>',
      (request, tutorialId) =>
          _saveTutorialProgress(request, repository, tokenSecret, tutorialId),
    )
    ..delete(
      '/api/me/tutorial-progress/<tutorialId>',
      (request, tutorialId) =>
          _deleteTutorialProgress(request, repository, tokenSecret, tutorialId),
    )
    ..get(
      '/api/me/weekly-challenge',
      (request) => _weeklyChallenge(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/weekly-challenges/<challengeId>/join',
      (request, challengeId) =>
          _joinWeeklyChallenge(request, repository, tokenSecret, challengeId),
    )
    ..get(
      '/api/me/weekly-challenges/history',
      (request) => _weeklyChallengeHistory(request, repository, tokenSecret),
    )
    ..get(
      '/api/admin/weekly-challenges',
      (request) => _adminWeeklyChallenges(request, repository, tokenSecret),
    )
    ..post(
      '/api/admin/weekly-challenges',
      (request) => _createWeeklyChallenge(request, repository, tokenSecret),
    )
    ..put(
      '/api/admin/weekly-challenges/<challengeId>/draft',
      (request, challengeId) => _updateDraftWeeklyChallenge(
        request,
        repository,
        tokenSecret,
        challengeId,
      ),
    )
    ..patch(
      '/api/admin/weekly-challenges/<challengeId>/details',
      (request, challengeId) => _updatePublishedWeeklyChallengeText(
        request,
        repository,
        tokenSecret,
        challengeId,
      ),
    )
    ..post(
      '/api/admin/weekly-challenges/<challengeId>/cover',
      (request, challengeId) => _uploadWeeklyChallengeCover(
        request,
        repository,
        tokenSecret,
        challengeId,
      ),
    )
    ..delete(
      '/api/admin/weekly-challenges/<challengeId>',
      (request, challengeId) => _deleteDraftWeeklyChallenge(
        request,
        repository,
        tokenSecret,
        challengeId,
      ),
    )
    ..post(
      '/api/admin/weekly-challenges/<challengeId>/publish',
      (request, challengeId) => _publishWeeklyChallenge(
        request,
        repository,
        tokenSecret,
        challengeId,
      ),
    )
    ..post(
      '/api/admin/weekly-challenges/<challengeId>/cancel',
      (request, challengeId) =>
          _cancelWeeklyChallenge(request, repository, tokenSecret, challengeId),
    )
    ..get(
      '/api/me/events',
      (request) => _events(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/events/<eventId>/registration',
      (request, eventId) =>
          _joinEvent(request, repository, tokenSecret, eventId),
    )
    ..delete(
      '/api/me/events/<eventId>/registration',
      (request, eventId) =>
          _leaveEvent(request, repository, tokenSecret, eventId),
    )
    ..get(
      '/api/me/agenda',
      (request) => _agendaItems(request, repository, tokenSecret),
    )
    ..post(
      '/api/me/agenda',
      (request) => _createAgendaItem(request, repository, tokenSecret),
    )
    ..put(
      '/api/me/agenda/<agendaItemId>',
      (request, agendaItemId) =>
          _updateAgendaItem(request, repository, tokenSecret, agendaItemId),
    )
    ..delete(
      '/api/me/agenda/<agendaItemId>',
      (request, agendaItemId) =>
          _deleteAgendaItem(request, repository, tokenSecret, agendaItemId),
    );

  return Pipeline()
      .addMiddleware(_corsMiddleware(allowedOrigins))
      .addHandler(router.call);
}

Future<Response> _healthHandler(
  Request request,
  PilaraRepository repository,
) async {
  await repository.ping();
  return _jsonResponse(200, {'status': 'ok'});
}

Future<Response> _register(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final name = body['name'];
  final email = body['email'];
  final password = body['password'];
  if (name is! String || email is! String || password is! String) {
    return _badRequest();
  }

  final normalizedName = name.trim();
  final normalizedEmail = email.trim().toLowerCase();
  if (normalizedName.isEmpty || normalizedName.length > 80) {
    return _error(
      400,
      'invalid_name',
      'Nama harus berisi 1 sampai 80 karakter.',
    );
  }
  if (!_isEmail(normalizedEmail)) {
    return _error(400, 'invalid_email', 'Alamat email tidak valid.');
  }
  if (password.length < 8 || utf8.encode(password).length > 72) {
    return _error(
      400,
      'invalid_password',
      'Password harus berisi 8 sampai 72 karakter.',
    );
  }
  if (await repository.findUserByEmail(normalizedEmail) != null) {
    return _error(409, 'email_exists', 'Email sudah terdaftar.');
  }

  final user = await repository.createUser(
    name: normalizedName,
    email: normalizedEmail,
    passwordHash: BCrypt.hashpw(password, BCrypt.gensalt(logRounds: 12)),
  );
  if (user == null) {
    return _error(409, 'email_exists', 'Email sudah terdaftar.');
  }
  return _jsonResponse(201, {
    'token': _issueToken(user, tokenSecret),
    'user': user.toJson(),
  });
}

Future<Response> _login(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final email = body['email'];
  final password = body['password'];
  if (email is! String || password is! String) return _badRequest();

  final normalizedEmail = email.trim().toLowerCase();
  final passwordHash = await repository.findPasswordHash(normalizedEmail);
  final user = await repository.findUserByEmail(normalizedEmail);
  if (passwordHash == null ||
      user == null ||
      !BCrypt.checkpw(password, passwordHash)) {
    return _error(401, 'invalid_credentials', 'Email atau password salah.');
  }
  return _jsonResponse(200, {
    'token': _issueToken(user, tokenSecret),
    'user': user.toJson(),
  });
}

Future<Response> _googleLogin(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  GoogleIdentityVerifier verifyGoogleIdentity,
) async {
  final body = await _readJson(request);
  if (body == null) return _badRequest();
  final idToken = body['idToken'];
  if (idToken is! String || idToken.trim().isEmpty) return _badRequest();

  final identity = await verifyGoogleIdentity(idToken);
  if (identity == null) {
    return _error(
      401,
      'invalid_google_token',
      'Token Google tidak valid atau email belum terverifikasi.',
    );
  }

  final email = identity.email.trim().toLowerCase();
  if (!_isEmail(email)) {
    return _error(401, 'invalid_google_token', 'Email Google tidak valid.');
  }

  var user = await repository.findUserByEmail(email);
  if (user == null) {
    final name = identity.name.trim();
    user = await repository.createUser(
      name: name.isEmpty ? email.split('@').first : name,
      email: email,
      passwordHash: null,
    );
    user ??= await repository.findUserByEmail(email);
  }
  if (user == null) {
    return _error(500, 'account_creation_failed', 'Akun Pilara gagal dibuat.');
  }

  return _jsonResponse(200, {
    'token': _issueToken(user, tokenSecret),
    'user': user.toJson(),
  });
}

Future<Response> _currentUser(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final user = await repository.findUserById(userId);
  if (user == null) return _unauthorized();
  return _jsonResponse(200, {'user': user.toJson()});
}

Future<Response> _updateCurrentUser(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();

  final body = await _readJson(request);
  if (body == null) return _badRequest();
  final name = body['name'];
  final bio = body['bio'];
  if (name is! String || bio is! String) return _badRequest();

  final normalizedName = name.trim();
  final normalizedBio = bio.trim();
  if (normalizedName.isEmpty || normalizedName.length > 80) {
    return _error(
      400,
      'invalid_name',
      'Nama harus berisi 1 sampai 80 karakter.',
    );
  }
  if (normalizedBio.length > 280) {
    return _error(400, 'invalid_bio', 'Bio maksimal 280 karakter.');
  }

  final user = await repository.updateUserProfile(
    userId: userId,
    name: normalizedName,
    bio: normalizedBio,
  );
  if (user == null) return _unauthorized();
  return _jsonResponse(200, {'user': user.toJson()});
}

Future<Response> _updateCurrentUserAvatar(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();

  Map<String, dynamic>? body;
  try {
    body = await _readJson(request, maxBytes: _maxAvatarRequestBytes);
  } on _RequestTooLarge {
    return _error(413, 'avatar_too_large', 'Ukuran foto maksimal 512 KB.');
  }
  if (body == null) return _badRequest();

  final imageBase64 = body['imageBase64'];
  final contentType = body['contentType'];
  if (imageBase64 is! String || contentType is! String) {
    return _badRequest();
  }
  if (contentType != 'image/jpeg') {
    return _error(
      415,
      'unsupported_avatar_type',
      'Foto profil harus berformat JPEG.',
    );
  }
  if (imageBase64.length > ((_maxAvatarBytes + 2) ~/ 3) * 4) {
    return _error(413, 'avatar_too_large', 'Ukuran foto maksimal 512 KB.');
  }

  late final Uint8List imageBytes;
  try {
    imageBytes = base64Decode(imageBase64);
  } on FormatException {
    return _badRequest();
  }
  if (imageBytes.length > _maxAvatarBytes) {
    return _error(413, 'avatar_too_large', 'Ukuran foto maksimal 512 KB.');
  }
  if (!_isJpeg(imageBytes)) {
    return _error(
      415,
      'unsupported_avatar_type',
      'File yang dipilih bukan foto JPEG yang valid.',
    );
  }

  final user = await repository.updateUserAvatar(
    userId: userId,
    imageBytes: imageBytes,
    contentType: contentType,
  );
  if (user == null) return _unauthorized();
  return _jsonResponse(200, {'user': user.toJson()});
}

Future<Response> _articles(Request request, PilaraRepository repository) async {
  return _jsonResponse(200, {'articles': await repository.listArticles()});
}

Future<Response> _wastePoints(
  Request request,
  PilaraRepository repository,
) async {
  return _jsonResponse(200, {
    'wastePoints': await repository.listWastePoints(activeOnly: true),
  });
}

Future<Response> _adminWastePoints(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  return _jsonResponse(200, {
    'wastePoints': await repository.listWastePoints(activeOnly: false),
  });
}

Future<Response> _createWastePoint(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  final body = await _readJson(request);
  if (body == null) return _badRequest();
  final result = _validatedWastePointPayload(body);
  if (result.data == null) {
    return _error(400, 'invalid_waste_point', result.error!);
  }
  final point = await repository.createWastePoint(data: result.data!);
  return _jsonResponse(201, {'wastePoint': _wastePointResponse(point)});
}

Future<Response> _updateWastePoint(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String wastePointId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_wastePointIdPattern.hasMatch(wastePointId)) {
    return _error(400, 'invalid_waste_point_id', 'ID titik pilah tidak valid.');
  }
  final body = await _readJson(request);
  if (body == null) return _badRequest();
  final result = _validatedWastePointPayload(body);
  if (result.data == null) {
    return _error(400, 'invalid_waste_point', result.error!);
  }
  final point = await repository.updateWastePoint(
    wastePointId: wastePointId,
    data: result.data!,
  );
  if (point == null) {
    return _error(404, 'waste_point_not_found', 'Titik pilah tidak ditemukan.');
  }
  return _jsonResponse(200, {'wastePoint': _wastePointResponse(point)});
}

Future<Response> _setWastePointActive(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String wastePointId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_wastePointIdPattern.hasMatch(wastePointId)) {
    return _error(400, 'invalid_waste_point_id', 'ID titik pilah tidak valid.');
  }
  final body = await _readJson(request);
  if (body == null) return _badRequest();
  if (body.keys.any((key) => key != 'active') || body['active'] is! bool) {
    return _error(
      400,
      'invalid_waste_point_status',
      'Status titik pilah harus berupa nilai aktif atau nonaktif.',
    );
  }
  final point = await repository.setWastePointActive(
    wastePointId: wastePointId,
    active: body['active']! as bool,
  );
  if (point == null) {
    return _error(404, 'waste_point_not_found', 'Titik pilah tidak ditemukan.');
  }
  return _jsonResponse(200, {'wastePoint': _wastePointResponse(point)});
}

Map<String, Object?> _wastePointResponse(Map<String, Object?> point) => {
  for (final entry in point.entries)
    entry.key: entry.value is DateTime
        ? (entry.value! as DateTime).toUtc().toIso8601String()
        : entry.value,
};

({Map<String, Object?>? data, String? error}) _validatedWastePointPayload(
  Map<String, dynamic> body,
) {
  const allowedFields = {
    'name',
    'description',
    'category',
    'address',
    'city',
    'latitude',
    'longitude',
    'accepts',
    'openHour',
    'closeHour',
    'closedDays',
    'phone',
  };
  if (body.keys.any((key) => !allowedFields.contains(key))) {
    return (data: null, error: 'Request memuat kolom yang tidak didukung.');
  }
  String? textField(String name, int maxLength) {
    final value = body[name];
    if (value is! String ||
        value.trim().isEmpty ||
        value.trim().length > maxLength) {
      return null;
    }
    return value.trim();
  }

  final name = textField('name', 100);
  final description = textField('description', 500);
  final address = textField('address', 200);
  final city = textField('city', 100);
  final category = body['category'];
  final latitude = body['latitude'];
  final longitude = body['longitude'];
  final openHour = body['openHour'];
  final closeHour = body['closeHour'];
  final rawAccepts = body['accepts'];
  final rawClosedDays = body['closedDays'];
  final rawPhone = body['phone'];
  if (name == null ||
      description == null ||
      address == null ||
      city == null ||
      category is! String ||
      !_wastePointCategories.contains(category) ||
      latitude is! num ||
      !latitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude is! num ||
      !longitude.isFinite ||
      longitude < -180 ||
      longitude > 180 ||
      openHour is! String ||
      !_wastePointTimePattern.hasMatch(openHour) ||
      closeHour is! String ||
      !_wastePointTimePattern.hasMatch(closeHour) ||
      rawAccepts is! List ||
      rawAccepts.length > 20 ||
      rawAccepts.any(
        (value) =>
            value is! String || value.trim().isEmpty || value.length > 80,
      ) ||
      rawClosedDays is! List ||
      rawClosedDays.any((value) => value is! int || value < 1 || value > 7) ||
      rawPhone != null && (rawPhone is! String || rawPhone.length > 32)) {
    return (
      data: null,
      error:
          'Periksa nama, alamat, kategori, koordinat, jam, dan jenis sampah.',
    );
  }
  final closedDays = rawClosedDays.cast<int>().toSet().toList()..sort();
  final accepts = rawAccepts
      .cast<String>()
      .map((value) => value.trim())
      .toSet()
      .toList();
  final phone = rawPhone is String && rawPhone.trim().isNotEmpty
      ? rawPhone.trim()
      : null;
  return (
    data: {
      'name': name,
      'description': description,
      'category': category,
      'address': address,
      'city': city,
      'latitude': latitude.toDouble(),
      'longitude': longitude.toDouble(),
      'accepts': accepts,
      'acceptedWaste': [category],
      'openHour': openHour,
      'closeHour': closeHour,
      'closedDays': closedDays,
      'phone': phone,
    },
    error: null,
  );
}

Future<Response> _activities(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();

  DateTime? from;
  DateTime? until;
  final offsetParameter = request.url.queryParameters['timezoneOffsetMinutes'];
  final offsetMinutes = offsetParameter == null
      ? 0
      : int.tryParse(offsetParameter);
  if (offsetMinutes == null || offsetMinutes < -840 || offsetMinutes > 840) {
    return _error(
      400,
      'invalid_timezone_offset',
      'Offset zona waktu harus antara -840 dan 840 menit.',
    );
  }
  final month = request.url.queryParameters['month'];
  if (month != null) {
    final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(month);
    if (match == null) {
      return _error(400, 'invalid_month', 'Gunakan format bulan YYYY-MM.');
    }
    final year = int.parse(match[1]!);
    final monthNumber = int.parse(match[2]!);
    if (monthNumber < 1 || monthNumber > 12) {
      return _error(400, 'invalid_month', 'Bulan harus antara 01 dan 12.');
    }
    final offset = Duration(minutes: offsetMinutes);
    from = DateTime.utc(year, monthNumber).subtract(offset);
    until = DateTime.utc(year, monthNumber + 1).subtract(offset);
  }

  final activities = await repository.listActivities(
    userId: userId,
    from: from,
    until: until,
  );
  final allActivities = month == null
      ? activities
      : await repository.listActivities(userId: userId);
  final depositPoints = calculateDailyDepositPoints(
    activities: allActivities,
    timezoneOffsetMinutes: offsetMinutes,
  );
  final displayedActivities = activities.map((activity) {
    if (activity['category'] != 'Disetor') return activity;
    return {...activity, 'points': depositPoints[activity['id']! as int]!};
  }).toList();
  final totalPoints = displayedActivities.fold<int>(
    0,
    (sum, activity) => sum + (activity['points'] as int),
  );
  final deposits = displayedActivities
      .where((activity) => activity['category'] == 'Disetor')
      .toList();
  return _jsonResponse(200, {
    'activities': displayedActivities,
    'summary': {
      'totalPoints': totalPoints,
      'totalActivities': displayedActivities.length,
      'sortedCount': displayedActivities
          .where((item) => item['category'] == 'Dipilah')
          .length,
      'depositedCount': deposits.length,
      'depositedWeightKg': deposits.fold<double>(
        0,
        (sum, activity) => sum + _optionalNumber(activity['weightKg']),
      ),
      'estimatedCo2eKg': deposits.fold<double>(
        0,
        (sum, activity) => sum + _optionalNumber(activity['estimatedCo2eKg']),
      ),
      'currentDepositStreak': calculateDepositStreak(
        depositTimes: allActivities
            .where((activity) => activity['category'] == 'Disetor')
            .map(
              (activity) => DateTime.parse(activity['occurredAt']! as String),
            ),
        now: DateTime.now(),
        timezoneOffsetMinutes: offsetMinutes,
      ),
    },
  });
}

Future<Response> _createDeposit(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final timezoneOffsetValue = body['timezoneOffsetMinutes'] ?? 0;
  if (timezoneOffsetValue is! int ||
      timezoneOffsetValue < -840 ||
      timezoneOffsetValue > 840) {
    return _error(
      400,
      'invalid_timezone_offset',
      'Offset zona waktu harus antara -840 dan 840 menit.',
    );
  }

  final input = body['materials'];
  if (input is! List || input.isEmpty || input.length > maxDepositMaterials) {
    return _error(
      400,
      'invalid_deposit_materials',
      'Setoran harus berisi 1 sampai $maxDepositMaterials jenis material.',
    );
  }

  final materials = <DepositMaterial>[];
  final selectedMaterials = <String>{};
  for (final item in input) {
    if (item is! Map) {
      return _error(
        400,
        'invalid_deposit_material',
        'Setiap material harus berupa objek material dan berat.',
      );
    }
    final material = item['material'];
    final weightKg = item['weightKg'];
    if (material is! String ||
        !depositCo2eFactorsKgPerKg.containsKey(material) ||
        !selectedMaterials.add(material)) {
      return _error(
        400,
        'invalid_deposit_material',
        'Jenis material tidak dikenal atau dicantumkan lebih dari sekali.',
      );
    }
    if (weightKg is! num ||
        !weightKg.isFinite ||
        weightKg <= 0 ||
        weightKg > maxDepositWeightKg) {
      return _error(
        400,
        'invalid_deposit_weight',
        'Berat setiap material harus lebih dari 0 dan paling banyak '
            '$maxDepositWeightKg kg.',
      );
    }
    materials.add(
      DepositMaterial(material: material, weightKg: weightKg.toDouble()),
    );
  }

  final activity = await repository.createDeposit(
    userId: userId,
    deposit: Deposit(
      materials: materials,
      occurredAt: DateTime.now().toUtc(),
      timezoneOffsetMinutes: timezoneOffsetValue,
    ),
  );
  return _jsonResponse(201, {
    'activity': activity,
    'pointsAwarded': activity['points'],
  });
}

double _optionalNumber(Object? value) {
  if (value == null) return 0;
  if (value is! num) {
    throw StateError('Activity summary values must be numeric.');
  }
  return value.toDouble();
}

Future<Response> _createActivity(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final wasteType = body['wasteType'];
  final confidence = body['confidence'];
  if (wasteType is! String || !_wasteTypes.contains(wasteType)) {
    return _error(400, 'invalid_waste_type', 'Kategori sampah tidak dikenal.');
  }
  double? parsedConfidence;
  if (confidence != null) {
    if (confidence is! num ||
        !confidence.isFinite ||
        confidence < 0 ||
        confidence > 1) {
      return _error(
        400,
        'invalid_confidence',
        'Confidence harus bernilai 0 sampai 1.',
      );
    }
    parsedConfidence = confidence.toDouble();
  }

  final activity = await repository.createClassification(
    userId: userId,
    classification: Classification(
      wasteType: wasteType,
      confidence: parsedConfidence,
      occurredAt: DateTime.now().toUtc(),
    ),
  );
  return _jsonResponse(201, {'activity': activity});
}

Future<Response> _weeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final now = DateTime.now().toUtc();
  final challenge = await repository.currentWeeklyChallenge(now: now);
  final progress = challenge == null
      ? null
      : await repository.weeklyChallengeProgress(
          userId: userId,
          challengeId: challenge.id,
          now: now,
        );
  return _jsonResponse(200, {
    'challenge': challenge?.toJson(),
    'participation': progress == null
        ? null
        : {
            'joinedAt': progress.joinedAt.toUtc().toIso8601String(),
            'progress': progress.progress,
            'categoryProgress': progress.categoryProgress,
            'completedAt': progress.completedAt?.toUtc().toIso8601String(),
            'pointsAwarded': progress.pointsAwarded,
          },
  });
}

Future<Response> _joinWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  final now = DateTime.now().toUtc();
  final joined = await repository.joinWeeklyChallenge(
    userId: userId,
    challengeId: challengeId,
    now: now,
  );
  if (!joined) {
    return _error(
      409,
      'challenge_unavailable',
      'Tantangan tidak aktif atau pendaftarannya sudah ditutup.',
    );
  }
  final progress = await repository.weeklyChallengeProgress(
    userId: userId,
    challengeId: challengeId,
    now: now,
  );
  return _jsonResponse(200, {'participation': progress?.toJson()});
}

Future<Response> _weeklyChallengeHistory(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final history = await repository.weeklyChallengeHistory(
    userId: userId,
    now: DateTime.now().toUtc(),
  );
  return _jsonResponse(200, {
    'history': history.map((entry) => entry.toJson()).toList(),
  });
}

Future<Response> _adminWeeklyChallenges(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  final now = DateTime.now().toUtc();
  final challenges = await repository.listWeeklyChallenges();
  final challengeJson = await Future.wait(
    challenges.map((challenge) async {
      final status =
          challenge.status == 'published' && !challenge.endsAt.isAfter(now)
          ? 'expired'
          : challenge.status;
      final includeCover = status == 'draft' || status == 'published';
      return {
        ...challenge.toJson(includeCoverImageDataUrl: false),
        'coverImageDataUrl': includeCover
            ? await repository.weeklyChallengeCoverDataUrl(
                challengeId: challenge.id,
              )
            : null,
        'status': status,
      };
    }),
  );
  return _jsonResponse(200, {'weeklyChallenges': challengeJson});
}

Future<Response> _createWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final title = body['title'];
  final description = body['description'];
  final objectiveType = body['objectiveType'];
  final target = body['target'];
  final categoryTargets = objectiveType == weeklyChallengeWasteTypeCounts
      ? _weeklyChallengeCategoryTargets(body['categoryTargets'])
      : const <String, int>{};
  final startsAt = _weeklyChallengeStart(body['startDate']);
  if (title is! String || title.trim().isEmpty || title.trim().length > 100) {
    return _error(
      400,
      'invalid_challenge_title',
      'Judul tantangan harus berisi 1 sampai 100 karakter.',
    );
  }
  if (description is! String ||
      description.trim().isEmpty ||
      description.trim().length > 500) {
    return _error(
      400,
      'invalid_challenge_description',
      'Petunjuk tantangan harus berisi 1 sampai 500 karakter.',
    );
  }
  if (objectiveType is! String ||
      !weeklyChallengeObjectiveTypes.contains(objectiveType)) {
    return _error(
      400,
      'invalid_challenge_objective',
      'Jenis target tantangan tidak didukung.',
    );
  }
  final maxTarget = objectiveType == weeklyChallengeUniqueWasteTypes
      ? 4
      : weeklyChallengeMaxTarget;
  if (target is! int || target < 1 || target > maxTarget) {
    return _error(
      400,
      'invalid_challenge_target',
      'Target harus berupa angka antara 1 dan $maxTarget.',
    );
  }
  if (objectiveType == weeklyChallengeWasteTypeCounts &&
      (categoryTargets == null ||
          categoryTargets.values.fold(0, (sum, count) => sum + count) !=
              target)) {
    return _error(
      400,
      'invalid_challenge_category_targets',
      'Pilih target kategori yang valid dengan jumlah keseluruhan maksimal 100.',
    );
  }
  if (startsAt == null) {
    return _error(
      400,
      'invalid_challenge_start',
      'Tanggal mulai harus hari Senin dengan format YYYY-MM-DD WIB.',
    );
  }

  final challenge = await repository.createWeeklyChallenge(
    title: title.trim(),
    description: description.trim(),
    objectiveType: objectiveType,
    target: target,
    categoryTargets: categoryTargets ?? const {},
    startsAt: startsAt,
    endsAt: startsAt.add(const Duration(days: 7)),
  );
  return _jsonResponse(201, {'challenge': challenge.toJson()});
}

Future<Response> _publishWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  final now = DateTime.now().toUtc();
  final challenge = await repository.publishWeeklyChallenge(
    challengeId: challengeId,
    now: now,
  );
  if (challenge != null) {
    return _jsonResponse(200, {'challenge': challenge.toJson()});
  }
  final exists = (await repository.listWeeklyChallenges()).any(
    (item) => item.id == challengeId,
  );
  if (!exists) {
    return _error(404, 'challenge_not_found', 'Tantangan tidak ditemukan.');
  }
  return _error(
    409,
    'challenge_schedule_unavailable',
    'Pekan tantangan sudah berakhir atau jadwal bertabrakan dengan tantangan lain.',
  );
}

Future<Response> _updateDraftWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final title = body['title'];
  final description = body['description'];
  final objectiveType = body['objectiveType'];
  final target = body['target'];
  final categoryTargets = objectiveType == weeklyChallengeWasteTypeCounts
      ? _weeklyChallengeCategoryTargets(body['categoryTargets'])
      : const <String, int>{};
  final startsAt = _weeklyChallengeStart(body['startDate']);
  if (title is! String || title.trim().isEmpty || title.trim().length > 100) {
    return _error(
      400,
      'invalid_challenge_title',
      'Judul tantangan harus berisi 1 sampai 100 karakter.',
    );
  }
  if (description is! String ||
      description.trim().isEmpty ||
      description.trim().length > 500) {
    return _error(
      400,
      'invalid_challenge_description',
      'Petunjuk tantangan harus berisi 1 sampai 500 karakter.',
    );
  }
  if (objectiveType is! String ||
      !weeklyChallengeObjectiveTypes.contains(objectiveType)) {
    return _error(
      400,
      'invalid_challenge_objective',
      'Jenis target tantangan tidak didukung.',
    );
  }
  final maxTarget = objectiveType == weeklyChallengeUniqueWasteTypes
      ? 4
      : weeklyChallengeMaxTarget;
  if (target is! int || target < 1 || target > maxTarget) {
    return _error(
      400,
      'invalid_challenge_target',
      'Target harus berupa angka antara 1 dan $maxTarget.',
    );
  }
  if (objectiveType == weeklyChallengeWasteTypeCounts &&
      (categoryTargets == null ||
          categoryTargets.values.fold(0, (sum, count) => sum + count) !=
              target)) {
    return _error(
      400,
      'invalid_challenge_category_targets',
      'Pilih target kategori yang valid dengan jumlah keseluruhan maksimal 100.',
    );
  }
  if (startsAt == null) {
    return _error(
      400,
      'invalid_challenge_start',
      'Tanggal mulai harus hari Senin dengan format YYYY-MM-DD WIB.',
    );
  }

  final challenge = await repository.updateDraftWeeklyChallenge(
    challengeId: challengeId,
    title: title.trim(),
    description: description.trim(),
    objectiveType: objectiveType,
    target: target,
    categoryTargets: categoryTargets ?? const {},
    startsAt: startsAt,
    endsAt: startsAt.add(const Duration(days: 7)),
  );
  if (challenge != null) {
    return _jsonResponse(200, {'challenge': challenge.toJson()});
  }
  return _weeklyChallengeStateError(
    repository,
    challengeId,
    conflictCode: 'draft_only',
    conflictMessage: 'Hanya tantangan draf yang dapat diubah sepenuhnya.',
  );
}

Future<Response> _updatePublishedWeeklyChallengeText(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  final body = await _readJson(request);
  if (body == null) return _badRequest();
  if (body.keys.any((key) => !{'title', 'description'}.contains(key))) {
    return _error(
      400,
      'published_challenge_fields_immutable',
      'Tantangan terbit hanya boleh mengubah judul dan petunjuk.',
    );
  }

  final title = body['title'];
  final description = body['description'];
  if (title is! String || title.trim().isEmpty || title.trim().length > 100) {
    return _error(
      400,
      'invalid_challenge_title',
      'Judul tantangan harus berisi 1 sampai 100 karakter.',
    );
  }
  if (description is! String ||
      description.trim().isEmpty ||
      description.trim().length > 500) {
    return _error(
      400,
      'invalid_challenge_description',
      'Petunjuk tantangan harus berisi 1 sampai 500 karakter.',
    );
  }

  final challenge = await repository.updatePublishedWeeklyChallengeText(
    challengeId: challengeId,
    title: title.trim(),
    description: description.trim(),
    now: DateTime.now().toUtc(),
  );
  if (challenge != null) {
    return _jsonResponse(200, {'challenge': challenge.toJson()});
  }
  return _weeklyChallengeStateError(
    repository,
    challengeId,
    conflictCode: 'published_challenge_not_editable',
    conflictMessage:
        'Hanya tantangan terbit yang belum berakhir yang dapat dikoreksi.',
  );
}

Future<Response> _uploadWeeklyChallengeCover(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }

  Map<String, dynamic>? body;
  try {
    body = await _readJson(
      request,
      maxBytes: _maxWeeklyChallengeCoverRequestBytes,
    );
  } on _RequestTooLarge {
    return _error(
      413,
      'weekly_challenge_cover_too_large',
      'Ukuran sampul tantangan maksimal 512 KB.',
    );
  }
  if (body == null) return _badRequest();

  final imageBase64 = body['imageBase64'];
  final contentType = body['contentType'];
  if (imageBase64 is! String || contentType is! String) {
    return _badRequest();
  }
  if (contentType != 'image/jpeg') {
    return _error(
      415,
      'unsupported_weekly_challenge_cover_type',
      'Sampul tantangan harus berformat JPEG.',
    );
  }
  if (imageBase64.length > ((_maxWeeklyChallengeCoverBytes + 2) ~/ 3) * 4) {
    return _error(
      413,
      'weekly_challenge_cover_too_large',
      'Ukuran sampul tantangan maksimal 512 KB.',
    );
  }

  late final Uint8List imageBytes;
  try {
    imageBytes = base64Decode(imageBase64);
  } on FormatException {
    return _badRequest();
  }
  if (imageBytes.length > _maxWeeklyChallengeCoverBytes) {
    return _error(
      413,
      'weekly_challenge_cover_too_large',
      'Ukuran sampul tantangan maksimal 512 KB.',
    );
  }
  if (!_isJpeg(imageBytes)) {
    return _error(
      415,
      'unsupported_weekly_challenge_cover_type',
      'File yang dipilih bukan gambar JPEG yang valid.',
    );
  }

  final challenge = await repository.updateWeeklyChallengeCover(
    challengeId: challengeId,
    imageBytes: imageBytes,
    now: DateTime.now().toUtc(),
  );
  if (challenge != null) {
    return _jsonResponse(200, {'challenge': challenge.toJson()});
  }
  return _weeklyChallengeStateError(
    repository,
    challengeId,
    conflictCode: 'challenge_cover_not_editable',
    conflictMessage: 'Sampul hanya dapat diperbarui pada draf atau tantangan terbit yang belum berakhir.',
  );
}

Future<Response> _deleteDraftWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  if (await repository.deleteDraftWeeklyChallenge(challengeId: challengeId)) {
    return Response(204);
  }
  return _weeklyChallengeStateError(
    repository,
    challengeId,
    conflictCode: 'draft_only',
    conflictMessage: 'Hanya tantangan draf yang dapat dihapus.',
  );
}

Future<Response> _cancelWeeklyChallenge(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String challengeId,
) async {
  final accessError = await _adminAuthorizationError(
    request,
    repository,
    tokenSecret,
  );
  if (accessError != null) return accessError;
  if (!_eventIdPattern.hasMatch(challengeId)) {
    return _error(400, 'invalid_challenge_id', 'ID tantangan tidak valid.');
  }
  final challenge = await repository.cancelWeeklyChallenge(
    challengeId: challengeId,
    now: DateTime.now().toUtc(),
  );
  if (challenge != null) {
    return _jsonResponse(200, {'challenge': challenge.toJson()});
  }
  return _weeklyChallengeStateError(
    repository,
    challengeId,
    conflictCode: 'challenge_not_cancelable',
    conflictMessage:
        'Hanya tantangan terbit yang belum berakhir yang dapat dibatalkan.',
  );
}

Future<Response> _weeklyChallengeStateError(
  PilaraRepository repository,
  String challengeId, {
  required String conflictCode,
  required String conflictMessage,
}) async {
  final exists = (await repository.listWeeklyChallenges()).any(
    (challenge) => challenge.id == challengeId,
  );
  if (!exists) {
    return _error(404, 'challenge_not_found', 'Tantangan tidak ditemukan.');
  }
  return _error(409, conflictCode, conflictMessage);
}

Future<Response?> _adminAuthorizationError(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final user = await repository.findUserById(userId);
  if (user == null) return _unauthorized();
  if (!user.isAdmin) {
    return _error(403, 'admin_required', 'Akses khusus admin diperlukan.');
  }
  return null;
}

Map<String, int>? _weeklyChallengeCategoryTargets(Object? value) {
  if (value is! Map || value.isEmpty) return null;

  final targets = <String, int>{};
  for (final entry in value.entries) {
    final wasteType = entry.key;
    final target = entry.value;
    if (wasteType is! String ||
        !weeklyChallengeWasteTypes.contains(wasteType) ||
        target is! int ||
        target < 1) {
      return null;
    }
    targets[wasteType] = target;
  }
  final total = targets.values.fold(0, (sum, target) => sum + target);
  return total <= weeklyChallengeMaxTarget ? targets : null;
}

DateTime? _weeklyChallengeStart(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final date = DateTime.tryParse('${value}T00:00:00Z');
  if (date == null ||
      date.toIso8601String().substring(0, 10) != value ||
      date.weekday != DateTime.monday) {
    return null;
  }
  return date.subtract(const Duration(hours: 7));
}

Future<Response> _tutorialProgress(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final progress = await repository.listTutorialProgress(userId: userId);
  return _jsonResponse(200, {
    'tutorialProgress': progress.map((item) => item.toJson()).toList(),
  });
}

Future<Response> _saveTutorialProgress(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String tutorialId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_tutorialIdPattern.hasMatch(tutorialId)) {
    return _error(400, 'invalid_tutorial_id', 'ID tutorial tidak valid.');
  }
  final totalSteps = _tutorialStepCounts[tutorialId];
  if (totalSteps == null) {
    return _error(404, 'tutorial_not_found', 'Materi belajar tidak ditemukan.');
  }

  final body = await _readJson(request);
  if (body == null) return _badRequest();
  final completedSteps = body['completedSteps'];
  if (completedSteps is! int ||
      completedSteps < 0 ||
      completedSteps > totalSteps) {
    return _error(
      400,
      'invalid_completed_steps',
      'completedSteps harus antara 0 dan $totalSteps untuk materi ini.',
    );
  }

  final updatedAt = DateTime.now().toUtc();
  final progress = await repository.saveTutorialProgress(
    userId: userId,
    tutorialId: tutorialId,
    completedSteps: completedSteps,
    updatedAt: updatedAt,
  );
  var pointsAwarded = 0;
  if (completedSteps == totalSteps &&
      await repository.awardTutorialCompletion(
        userId: userId,
        tutorialId: tutorialId,
        occurredAt: updatedAt,
      )) {
    pointsAwarded = pointsPerTutorialCompletion;
  }
  return _jsonResponse(200, {
    'progress': progress.toJson(),
    'pointsAwarded': pointsAwarded,
  });
}

Future<Response> _deleteTutorialProgress(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String tutorialId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_tutorialIdPattern.hasMatch(tutorialId)) {
    return _error(400, 'invalid_tutorial_id', 'ID tutorial tidak valid.');
  }

  await repository.deleteTutorialProgress(
    userId: userId,
    tutorialId: tutorialId,
  );
  return Response(204);
}

Future<Response> _events(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final events = await repository.listEvents(
    userId: userId,
    now: DateTime.now().toUtc(),
  );
  return _jsonResponse(200, {
    'events': events.map((event) => event.toJson()).toList(),
  });
}

Future<Response> _joinEvent(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String eventId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_eventIdPattern.hasMatch(eventId)) {
    return _error(400, 'invalid_event_id', 'ID acara tidak valid.');
  }
  final event = await repository.joinEvent(
    userId: userId,
    eventId: eventId,
    joinedAt: DateTime.now().toUtc(),
  );
  if (event == null) {
    return _error(
      409,
      'event_unavailable',
      'Pendaftaran acara sudah ditutup atau kapasitasnya penuh.',
    );
  }
  return _jsonResponse(200, {'event': event.toJson()});
}

Future<Response> _leaveEvent(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String eventId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_eventIdPattern.hasMatch(eventId)) {
    return _error(400, 'invalid_event_id', 'ID acara tidak valid.');
  }
  final event = await repository.leaveEvent(userId: userId, eventId: eventId);
  if (event == null) {
    return _error(404, 'event_not_found', 'Acara tidak ditemukan.');
  }
  return _jsonResponse(200, {'event': event.toJson()});
}

Future<Response> _agendaItems(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final agendaItems = await repository.listAgendaItems(userId: userId);
  return _jsonResponse(200, {
    'agendaItems': agendaItems.map((item) => item.toJson()).toList(),
  });
}

Future<Response> _createAgendaItem(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final title = body['title'];
  final description = body['description'];
  final startsAt = _parseZonedDateTime(body['startsAt']);
  final reminderMinutesBefore = body['reminderMinutesBefore'];
  if (title is! String || title.trim().isEmpty || title.trim().length > 100) {
    return _error(
      400,
      'invalid_agenda_title',
      'Judul jadwal harus berisi 1 sampai 100 karakter.',
    );
  }
  if (description is! String || description.trim().length > 500) {
    return _error(
      400,
      'invalid_agenda_description',
      'Deskripsi jadwal maksimal 500 karakter.',
    );
  }
  if (startsAt == null) {
    return _error(
      400,
      'invalid_agenda_start',
      'Waktu jadwal harus berupa tanggal ISO 8601 dengan zona waktu.',
    );
  }
  if (!_isValidReminderMinutes(reminderMinutesBefore)) {
    return _invalidAgendaReminder();
  }

  final item = await repository.createAgendaItem(
    userId: userId,
    title: title.trim(),
    description: description.trim(),
    startsAt: startsAt,
    reminderMinutesBefore: reminderMinutesBefore as int?,
  );
  return _jsonResponse(201, {'agendaItem': item.toJson()});
}

Future<Response> _updateAgendaItem(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String agendaItemId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_agendaItemIdPattern.hasMatch(agendaItemId)) {
    return _error(400, 'invalid_agenda_id', 'ID jadwal tidak valid.');
  }
  final body = await _readJson(request);
  if (body == null) return _badRequest();

  final title = body['title'];
  final description = body['description'];
  final startsAt = _parseZonedDateTime(body['startsAt']);
  final reminderMinutesBefore = body['reminderMinutesBefore'];
  if (title is! String || title.trim().isEmpty || title.trim().length > 100) {
    return _error(
      400,
      'invalid_agenda_title',
      'Judul jadwal harus berisi 1 sampai 100 karakter.',
    );
  }
  if (description is! String || description.trim().length > 500) {
    return _error(
      400,
      'invalid_agenda_description',
      'Deskripsi jadwal maksimal 500 karakter.',
    );
  }
  if (startsAt == null) {
    return _error(
      400,
      'invalid_agenda_start',
      'Waktu jadwal harus berupa tanggal ISO 8601 dengan zona waktu.',
    );
  }
  if (!_isValidReminderMinutes(reminderMinutesBefore)) {
    return _invalidAgendaReminder();
  }

  final item = await repository.updateAgendaItem(
    userId: userId,
    agendaItemId: agendaItemId,
    title: title.trim(),
    description: description.trim(),
    startsAt: startsAt,
    reminderMinutesBefore: reminderMinutesBefore as int?,
  );
  if (item == null) {
    return _error(404, 'agenda_item_not_found', 'Jadwal tidak ditemukan.');
  }
  return _jsonResponse(200, {'agendaItem': item.toJson()});
}

Future<Response> _deleteAgendaItem(
  Request request,
  PilaraRepository repository,
  String tokenSecret,
  String agendaItemId,
) async {
  final userId = _userIdFromRequest(request, tokenSecret);
  if (userId == null) return _unauthorized();
  if (!_agendaItemIdPattern.hasMatch(agendaItemId)) {
    return _error(400, 'invalid_agenda_id', 'ID jadwal tidak valid.');
  }
  final deleted = await repository.deleteAgendaItem(
    userId: userId,
    agendaItemId: agendaItemId,
  );
  if (!deleted) {
    return _error(404, 'agenda_item_not_found', 'Jadwal tidak ditemukan.');
  }
  return Response(204);
}

DateTime? _parseZonedDateTime(Object? value) {
  if (value is! String || !_zonedDateTimePattern.hasMatch(value)) return null;
  return DateTime.tryParse(value)?.toUtc();
}

bool _isValidReminderMinutes(Object? value) =>
    value == null ||
    (value is int && value >= 0 && value <= _maxReminderMinutesBefore);

Response _invalidAgendaReminder() => _error(
  400,
  'invalid_agenda_reminder',
  'Pengingat harus berupa menit dari 0 sampai 10080 atau null.',
);

Future<Map<String, dynamic>?> _readJson(
  Request request, {
  int? maxBytes,
}) async {
  try {
    late final String body;
    if (maxBytes == null) {
      body = await request.readAsString();
    } else {
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in request.read()) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const _RequestTooLarge();
        }
        bytes.add(chunk);
      }
      body = utf8.decode(bytes.takeBytes());
    }
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

bool _isJpeg(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0xff &&
    bytes[1] == 0xd8 &&
    bytes[bytes.length - 2] == 0xff &&
    bytes.last == 0xd9;

class _RequestTooLarge implements Exception {
  const _RequestTooLarge();
}

String _issueToken(AppUser user, String secret) => JWT(
  {'userId': user.id},
  issuer: 'pilara',
  subject: user.id.toString(),
).sign(SecretKey(secret), expiresIn: const Duration(hours: 12));

int? _userIdFromRequest(Request request, String secret) {
  final authorization = request.headers['authorization'];
  if (authorization == null || !authorization.startsWith('Bearer ')) {
    return null;
  }
  try {
    final jwt = JWT.verify(
      authorization.substring('Bearer '.length),
      SecretKey(secret),
      issuer: 'pilara',
    );
    final payload = jwt.payload;
    if (payload is Map && payload['userId'] is int) {
      return payload['userId'] as int;
    }
  } on JWTException {
    return null;
  }
  return null;
}

bool _isEmail(String value) =>
    value.length <= 254 &&
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

Middleware _corsMiddleware(Set<String> allowedOrigins) =>
    (handler) => (request) async {
      final origin = request.headers['origin'];
      if (origin != null && !_isAllowedOrigin(origin, allowedOrigins)) {
        return _error(403, 'origin_not_allowed', 'Origin tidak diizinkan.');
      }
      final headers = <String, String>{
        'access-control-allow-methods':
            'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        'access-control-allow-headers': 'Authorization, Content-Type',
        'access-control-max-age': '86400',
      };
      if (origin != null) {
        headers['access-control-allow-origin'] = origin;
        headers['vary'] = 'Origin';
      }
      if (request.method == 'OPTIONS') {
        return Response(204, headers: headers);
      }
      final response = await handler(request);
      return response.change(headers: headers);
    };

bool _isAllowedOrigin(String origin, Set<String> configuredOrigins) {
  if (configuredOrigins.contains(origin)) return true;
  final uri = Uri.tryParse(origin);
  return uri != null &&
      uri.hasAuthority &&
      uri.path.isEmpty &&
      uri.query.isEmpty &&
      uri.fragment.isEmpty &&
      uri.scheme == 'http' &&
      (uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1');
}

Response _jsonResponse(int statusCode, Map<String, Object?> body) =>
    Response(statusCode, body: jsonEncode(body), headers: _jsonHeaders);

Response _badRequest() =>
    _error(400, 'invalid_request', 'Request harus berupa JSON yang valid.');

Response _unauthorized() => _error(
  401,
  'unauthorized',
  'Token tidak ada, tidak valid, atau kedaluwarsa.',
);

Response _error(int statusCode, String code, String message) =>
    _jsonResponse(statusCode, {'error': code, 'message': message});
