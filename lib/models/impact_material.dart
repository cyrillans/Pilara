enum ImpactMaterial {
  paper,
  mixedPlastic,
  aluminumCan,
  steelCan,
  glass,
  foodWaste,
}

extension ImpactMaterialDetails on ImpactMaterial {
  String get apiValue => name;

  String label(bool isEnglish) => switch (this) {
        ImpactMaterial.paper => isEnglish ? 'Mixed paper' : 'Kertas campuran',
        ImpactMaterial.mixedPlastic =>
          isEnglish ? 'Mixed plastics' : 'Plastik campuran',
        ImpactMaterial.aluminumCan =>
          isEnglish ? 'Aluminum cans' : 'Kaleng aluminium',
        ImpactMaterial.steelCan => isEnglish ? 'Steel cans' : 'Kaleng baja',
        ImpactMaterial.glass => isEnglish ? 'Glass' : 'Kaca',
        ImpactMaterial.foodWaste =>
          isEnglish ? 'Food waste (composted)' : 'Sisa makanan (dikompos)',
      };

  double get kgCo2eSavedPerKg => switch (this) {
        ImpactMaterial.paper => 3.990617,
        ImpactMaterial.mixedPlastic => 1.042542,
        ImpactMaterial.aluminumCan => 10.083539,
        ImpactMaterial.steelCan => 2.041844,
        ImpactMaterial.glass => 0.326664,
        ImpactMaterial.foodWaste => 0.720468,
      };
}

double calculateCo2eSavings(ImpactMaterial material, double weightKg) {
  if (!weightKg.isFinite || weightKg < 0) {
    throw ArgumentError.value(weightKg, 'weightKg', 'Must be finite and >= 0.');
  }
  return material.kgCo2eSavedPerKg * weightKg;
}
