import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/deposit_screen.dart';
import 'package:pilara/screens/home_screen.dart';
import 'package:pilara/services/app_preferences.dart';
import 'package:pilara/services/pilara_api.dart';

class _MemoryPreferenceStore implements AppPreferenceStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test('community empty state announces a future release', () {
    expect(AppStrings(0).t('events_empty'), 'Segera hadir di versi mendatang.');
    expect(AppStrings(1).t('events_empty'), 'Coming in a future version.');
  });

  testWidgets('shows the Pilara chat action on the Home screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.byTooltip('Tanya Pilara'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('community empty message is presented in a compact card', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            communityEventsLoader: () async => <CommunityEvent>[],
            agendaItemsLoader: () async => [],
            notificationsEnabled: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final card = find.byKey(const ValueKey('community-empty-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.text('Segera hadir di versi mendatang.'),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home deposit shortcut opens the deposit form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    final shortcut = find.text('Setor');
    expect(shortcut, findsOneWidget);

    await tester.tap(shortcut);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(DepositScreen), findsOneWidget);
  });

  testWidgets('notification badge is absent when there are no reminders', (
    WidgetTester tester,
  ) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            agendaItemsLoader: () async => [],
            preferences: preferences,
            notificationsEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('home-notification-badge')), findsNothing);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Belum ada notifikasi agenda'), findsOneWidget);
  });

  testWidgets('notification badge and sheet show upcoming agenda reminders', (
    WidgetTester tester,
  ) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    final agendaItem = AgendaItem(
      id: 'agenda-1',
      title: 'Jadwal pilah sampah',
      description: '',
      startsAt: DateTime.now().add(const Duration(hours: 1)),
      reminderMinutesBefore: 10,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            agendaItemsLoader: () async => [agendaItem],
            preferences: preferences,
            notificationsEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
        find.byKey(const ValueKey('home-notification-badge')), findsOneWidget);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Jadwal pilah sampah'), findsOneWidget);
    expect(
        find.textContaining('Pengingat: 10 menit sebelumnya'), findsOneWidget);
    expect(find.byTooltip('Hapus notifikasi'), findsNothing);
  });

  testWidgets('past agenda reminders remain until manually dismissed', (
    WidgetTester tester,
  ) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    final pastReminder = AgendaItem(
      id: 'agenda-past',
      title: 'Pengingat yang sudah lewat',
      description: '',
      startsAt: DateTime.now().subtract(const Duration(minutes: 30)),
      reminderMinutesBefore: 10,
    );
    final agendaItems = [pastReminder];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            agendaItemsLoader: () async => agendaItems,
            preferences: preferences,
            notificationsEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
        find.byKey(const ValueKey('home-notification-badge')), findsOneWidget);
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pengingat yang sudah lewat'), findsOneWidget);
    expect(find.textContaining('Sudah lewat'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Pengingat yang sudah lewat'), findsNothing);
    expect(find.text('Belum ada notifikasi agenda'), findsOneWidget);
    expect(agendaItems, contains(pastReminder));
    expect(
      await preferences.dismissedAgendaReminderIds(),
      contains(pastReminder.id),
    );
  });

  testWidgets('disabled agenda notifications do not show a badge', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            agendaItemsLoader: () async => throw StateError('should not load'),
            notificationsEnabled: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('home-notification-badge')), findsNothing);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Notifikasi agenda sedang dinonaktifkan'), findsOneWidget);
  });
}
