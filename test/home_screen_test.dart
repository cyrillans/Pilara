import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/deposit_screen.dart';
import 'package:pilara/screens/home_screen.dart';

void main() {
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
}
