import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pilara/core/theme/app_theme.dart';
import 'package:pilara/screens/riwayat_screen.dart';
import 'package:pilara/services/pilara_api.dart';

void main() {
  testWidgets('date detail scrolls instead of overflowing with many activities',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime.now();
    final activities = List.generate(
      24,
      (index) => {
        'id': index + 1,
        'title': 'Activity ${index + 1}',
        'subtitle': 'Test activity',
        'category': 'Dipilah',
        'wasteType': 'Organik',
        'points': 1,
        'occurredAt': DateTime(
          today.year,
          today.month,
          today.day,
          index,
        ).toUtc().toIso8601String(),
      },
    );
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'activities': activities,
            'summary': {
              'totalPoints': activities.length,
              'totalActivities': activities.length,
              'sortedCount': activities.length,
              'depositedCount': 0,
              'depositedWeightKg': 0,
              'estimatedCo2eKg': 0,
              'currentDepositStreak': 0,
            },
          }),
          200,
        ),
      ),
    );

    final renderingErrors = <String>[];
    void collectRenderingErrors() {
      Object? error;
      while ((error = tester.takeException()) != null) {
        renderingErrors.add(error.toString());
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: RiwayatScreen(api: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    collectRenderingErrors();
    expect(renderingErrors, isEmpty, reason: 'main activity history screen');

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('activity-history-level')))
          .data,
      '0',
    );
    final dateCell = find.byKey(
      ValueKey('activity-calendar-day-${today.day}'),
    );
    final viewportHeight = tester.getSize(find.byType(CustomScrollView)).height;
    var dateCellIsVisible = false;
    for (var attempt = 0; attempt < 12; attempt++) {
      if (dateCell.evaluate().isNotEmpty) {
        final dateCellRect = tester.getRect(dateCell);
        dateCellIsVisible =
            dateCellRect.top >= 0 && dateCellRect.bottom <= viewportHeight;
        if (dateCellIsVisible) break;
      }
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    expect(dateCellIsVisible, isTrue);
    await tester.tap(dateCell);
    await tester.pumpAndSettle();
    collectRenderingErrors();

    expect(find.text('24 aktivitas'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.text('Activity 24'),
      ),
      findsOneWidget,
    );
    expect(renderingErrors, isEmpty, reason: 'selected date detail');
  });

  testWidgets('activity calendar has no vertical overflow on phone width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final renderingErrors = <String>[];
    void collectRenderingErrors() {
      Object? error;
      while ((error = tester.takeException()) != null) {
        renderingErrors.add(error.toString());
      }
    }

    await tester.pumpWidget(
      const MaterialApp(home: RiwayatScreen()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    collectRenderingErrors();
    expect(find.text('Total Poin Bulan Ini'), findsOneWidget);
    expect(find.text('Terus kumpulkan poinmu!'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump();
    collectRenderingErrors();

    expect(renderingErrors, isEmpty);
  });

  testWidgets('history surfaces and text use dark theme colors',
      (tester) async {
    final theme = AppTheme.darkTheme;
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'activities': [],
            'summary': {
              'totalPoints': 0,
              'totalActivities': 0,
              'sortedCount': 0,
              'depositedCount': 0,
              'depositedWeightKg': 0,
              'estimatedCo2eKg': 0,
              'currentDepositStreak': 0,
            },
          }),
          200,
        ),
      ),
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: theme,
        themeMode: ThemeMode.dark,
        home: RiwayatScreen(api: api),
      ),
    );
    await tester.pumpAndSettle();

    final title = tester.widget<Text>(find.text('Riwayat Aktivitas'));
    expect(title.style?.color, theme.colorScheme.onSurface);
    final calendarCard = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('Kalender Aktivitas'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (calendarCard.decoration! as BoxDecoration).color,
      theme.colorScheme.surface,
    );

    final today = DateTime.now();
    await tester.tap(
      find.byKey(ValueKey('activity-calendar-day-${today.day}')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada aktivitas pada hari ini.'), findsOneWidget);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).backgroundColor,
      theme.colorScheme.surface,
    );
  });
}

class _MemoryTokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'test-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}
