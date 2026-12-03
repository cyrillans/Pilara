import 'dart:io';

import 'package:backend_pilara/src/firestore_repository.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:backend_pilara/src/app.dart';

Future<void> main(List<String> args) async {
  final projectId =
      Platform.environment['FIREBASE_PROJECT_ID'] ??
      Platform.environment['GOOGLE_CLOUD_PROJECT'] ??
      Platform.environment['GCLOUD_PROJECT'];
  if (projectId == null || projectId.isEmpty) {
    throw StateError(
      'Set FIREBASE_PROJECT_ID atau GOOGLE_CLOUD_PROJECT ke ID project Firebase.',
    );
  }

  final tokenSecret = Platform.environment['JWT_SECRET'];
  if (tokenSecret == null || tokenSecret.length < 32) {
    throw StateError('Set JWT_SECRET ke rahasia acak minimal 32 karakter.');
  }

  final port = int.tryParse(Platform.environment['PORT'] ?? '8080');
  if (port == null || port < 1 || port > 65535) {
    throw StateError('PORT harus berupa angka antara 1 dan 65535.');
  }

  final repository = FirestorePilaraRepository.connect(projectId);
  await repository.initialize();
  final allowedOrigins = (Platform.environment['CORS_ALLOWED_ORIGINS'] ?? '')
      .split(',')
      .map((origin) => origin.trim())
      .where((origin) => origin.isNotEmpty)
      .toSet();
  final handler = Pipeline()
      .addMiddleware(logRequests())
      .addHandler(
        createApp(
          repository: repository,
          tokenSecret: tokenSecret,
          googleIdentityVerifier: repository.verifyGoogleIdToken,
          allowedOrigins: allowedOrigins,
        ),
      );

  final server = await serve(handler, InternetAddress.anyIPv4, port);
  stdout.writeln('Pilara backend listening on port ${server.port}');
}
