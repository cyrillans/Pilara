import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/points_guide_screen.dart';

void main() {
  testWidgets('points guide explains active and deferred earning rules',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('id'),
        supportedLocales: [Locale('id'), Locale('en')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: PointsGuideScreen(),
      ),
    );

    expect(find.text('Scan AI'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);
    expect(find.text('+10/hari'), findsOneWidget);
    expect(find.textContaining('Setoran mandiri pertama'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('target aktivitas yang tercatat di aplikasi'),
      250,
    );
    expect(find.text('+25'), findsOneWidget);
    expect(
      find.textContaining('Aktivitas tidak diverifikasi secara independen.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('Level 2 pada 200, Level 3 pada 300'),
      300,
    );
    expect(
      find.textContaining('Level 2 pada 200, Level 3 pada 300'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('Streak setoran menghitung'),
      300,
    );
    expect(find.textContaining('Streak setoran menghitung'), findsOneWidget);
  });
}
