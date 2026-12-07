import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/models/impact_material.dart';
import 'package:pilara/screens/impact_calculator_screen.dart';

void main() {
  group('CO2e impact estimates', () {
    test('converts aluminum weight to the EPA WARM-based estimate', () {
      expect(
        calculateCo2eSavings(ImpactMaterial.aluminumCan, 2),
        closeTo(20.167078, 0.000001),
      );
    });

    test('estimates avoided CO2e for three kilograms of mixed paper', () {
      expect(
        calculateCo2eSavings(ImpactMaterial.paper, 3),
        closeTo(11.971851, 0.000001),
      );
    });

    test('zero weight produces no estimated savings', () {
      expect(calculateCo2eSavings(ImpactMaterial.paper, 0), 0);
    });

    test('rejects negative or non-finite weights', () {
      expect(
        () => calculateCo2eSavings(ImpactMaterial.glass, -1),
        throwsArgumentError,
      );
      expect(
        () => calculateCo2eSavings(ImpactMaterial.glass, double.infinity),
        throwsArgumentError,
      );
    });
  });

  group('basic arithmetic', () {
    test('calculates the supported operations', () {
      expect(applyBasicOperation(2, 3, '+'), 5);
      expect(applyBasicOperation(8, 3, '−'), 5);
      expect(applyBasicOperation(4, 3, '×'), 12);
      expect(applyBasicOperation(12, 3, '÷'), 4);
    });

    test('rejects division by zero', () {
      expect(
        () => applyBasicOperation(4, 0, '÷'),
        throwsArgumentError,
      );
    });
  });

  testWidgets('shows the avoided CO2e calculation and its units',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ImpactCalculatorScreen(),
      ),
    );
    await tester.enterText(find.byType(TextField), '3');
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estimate').first);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        '3.00 kg Mixed paper × 3.990617 kg CO₂e/kg = 11.97 kg CO₂e avoided.',
      ),
      findsOneWidget,
    );
  });
}
