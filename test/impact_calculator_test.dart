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
}
