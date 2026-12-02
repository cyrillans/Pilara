import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import 'pilara_api.dart';

class AgendaReminderService {
  AgendaReminderService({FlutterLocalNotificationsPlugin? notifications})
      : _notifications = notifications ?? FlutterLocalNotificationsPlugin();

  static final instance = AgendaReminderService();
  static const _payloadPrefix = 'pilara-agenda:';

  final FlutterLocalNotificationsPlugin _notifications;
  Future<void>? _initialization;
  bool get _supportsLocalScheduling =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));

    final initialized = await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    if (initialized == false) {
      throw StateError('Notifikasi agenda gagal diinisialisasi.');
    }
  }

  Future<bool> requestPermission() async {
    if (!_supportsLocalScheduling) return false;
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _notifications
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _notifications
              .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    return false;
  }

  Future<void> sync(
    List<AgendaItem> items, {
    bool canSchedule = true,
  }) async {
    if (!_supportsLocalScheduling) return;
    await initialize();
    final pending = await _notifications.pendingNotificationRequests();
    for (final notification in pending) {
      if (notification.payload?.startsWith(_payloadPrefix) ?? false) {
        await _notifications.cancel(id: notification.id);
      }
    }
    if (!canSchedule) return;

    final now = DateTime.now();
    for (final item in items) {
      final reminder = item.reminderMinutesBefore;
      if (reminder == null) continue;
      final triggerAt = item.startsAt.subtract(Duration(minutes: reminder));
      if (!triggerAt.isAfter(now)) continue;

      await _notifications.zonedSchedule(
        id: _notificationId(item.id),
        title: item.title,
        body: item.description.isEmpty
            ? 'Jadwal akan dimulai.'
            : item.description,
        scheduledDate: timezone.TZDateTime.from(triggerAt, timezone.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'pilara_agenda_reminders',
            'Pengingat agenda',
            channelDescription: 'Pengingat untuk jadwal pribadi Pilara.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: '$_payloadPrefix${item.id}',
      );
    }
  }

  Future<void> cancelAll() async {
    if (!_supportsLocalScheduling) return;
    await initialize();
    final pending = await _notifications.pendingNotificationRequests();
    for (final notification in pending) {
      if (notification.payload?.startsWith(_payloadPrefix) ?? false) {
        await _notifications.cancel(id: notification.id);
      }
    }
  }

  int _notificationId(String id) {
    var hash = 0x811c9dc5;
    for (final codeUnit in id.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
