import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/impact_calculator_screen.dart';
import 'package:pilara/screens/weekly_challenge_screen.dart';

void main() {
  testWidgets('weekly challenge shows an explicit empty state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: WeeklyChallengeScreen()),
    );

    expect(find.text('No active weekly challenge'), findsOneWidget);
    expect(
      find.text('A challenge will appear here when one is published.'),
      findsOneWidget,
    );
  });

  testWidgets('basic calculator handles button input and evaluation',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ImpactCalculatorScreen()),
    );
    await tester.tap(find.byType(Tab).at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2').last);
    await tester.tap(find.text('+'));
    await tester.tap(find.text('3').last);
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();

    expect(find.text('5').first, findsOneWidget);
  });
}
