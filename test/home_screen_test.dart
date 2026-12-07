import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/deposit_screen.dart';
import 'package:pilara/screens/home_screen.dart';
import 'package:pilara/services/pilara_api.dart';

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
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContent(
            agendaItemsLoader: () async => [],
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

    expect(find.text('Belum ada pengingat agenda mendatang'), findsOneWidget);
  });

  testWidgets('notification badge and sheet show upcoming agenda reminders', (
    WidgetTester tester,
  ) async {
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
