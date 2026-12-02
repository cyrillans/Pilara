import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

enum ImpactMaterial {
  paper,
  mixedPlastic,
  aluminumCan,
  steelCan,
  glass,
  foodWaste,
}

extension ImpactMaterialDetails on ImpactMaterial {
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

double applyBasicOperation(double left, double right, String operation) {
  final result = switch (operation) {
    '+' => left + right,
    '−' => left - right,
    '×' => left * right,
    '÷' when right != 0 => left / right,
    '÷' => throw ArgumentError('Division by zero is undefined.'),
    _ => throw ArgumentError.value(operation, 'operation'),
  };
  if (!result.isFinite) {
    throw ArgumentError('The result is outside the calculator range.');
  }
  return result;
}

class ImpactCalculatorScreen extends StatelessWidget {
  const ImpactCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEnglish ? 'Calculator' : 'Kalkulator'),
          bottom: TabBar(
            tabs: [
              Tab(text: isEnglish ? 'CO₂ estimate' : 'Estimasi CO₂'),
              Tab(text: isEnglish ? 'Calculator' : 'Kalkulator'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _ImpactCalculator(),
            _BasicCalculator(),
          ],
        ),
      ),
    );
  }
}

class _ImpactCalculator extends StatefulWidget {
  const _ImpactCalculator();

  @override
  State<_ImpactCalculator> createState() => _ImpactCalculatorState();
}

class _ImpactCalculatorState extends State<_ImpactCalculator> {
  static final _weightPattern = RegExp(r'^[0-9]+([.,][0-9]*)?$');
  final _weightController = TextEditingController();
  ImpactMaterial _material = ImpactMaterial.paper;
  double? _result;
  String? _error;

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  void _calculate(bool isEnglish) {
    final input = _weightController.text.trim();
    final parsed = _weightPattern.hasMatch(input)
        ? double.tryParse(input.replaceAll(',', '.'))
        : null;
    if (parsed == null || !parsed.isFinite) {
      setState(() {
        _error = isEnglish
            ? 'Enter a valid weight in kilograms.'
            : 'Masukkan berat dalam kilogram yang valid.';
        _result = null;
      });
      return;
    }

    setState(() {
      _error = null;
      _result = calculateCo2eSavings(_material, parsed);
    });
  }

  Future<void> _openSource(bool isEnglish) async {
    final opened = await launchUrl(
      Uri.parse('https://www.epa.gov/waste-reduction-model'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEnglish
                ? 'Could not open the EPA source.'
                : 'Sumber EPA gagal dibuka.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          isEnglish
              ? 'Estimate avoided greenhouse-gas emissions by material and weight.'
              : 'Perkirakan emisi gas rumah kaca yang dihindari berdasarkan jenis dan berat material.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<ImpactMaterial>(
          initialValue: _material,
          decoration: InputDecoration(
            labelText: isEnglish ? 'Material' : 'Jenis material',
            border: const OutlineInputBorder(),
          ),
          items: ImpactMaterial.values
              .map(
                (material) => DropdownMenuItem(
                  value: material,
                  child: Text(material.label(isEnglish)),
                ),
              )
              .toList(),
          onChanged: (material) {
            if (material == null) return;
            setState(() {
              _material = material;
              _result = null;
              _error = null;
            });
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _weightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(
            labelText: isEnglish ? 'Weight (kg)' : 'Berat (kg)',
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {
            _result = null;
            _error = null;
          }),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => _calculate(isEnglish),
          icon: const Icon(Icons.calculate_outlined),
          label: Text(isEnglish ? 'Estimate' : 'Hitung estimasi'),
        ),
        if (_result case final result?) ...[
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish
                        ? 'Estimated avoided emissions'
                        : 'Estimasi emisi yang dihindari',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${result.toStringAsFixed(3)} kg CO₂e',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          isEnglish
              ? 'Educational estimate only. Factors compare recycling or composting with US average landfill disposal and are not Indonesia-specific.'
              : 'Hanya estimasi edukatif. Faktor membandingkan daur ulang atau pengomposan dengan rata-rata penimbunan sampah di AS, bukan data khusus Indonesia.',
          style: theme.textTheme.bodySmall,
        ),
        TextButton.icon(
          onPressed: () => _openSource(isEnglish),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(isEnglish
              ? 'Source: US EPA WARM v16'
              : 'Sumber: US EPA WARM v16'),
        ),
      ],
    );
  }
}

class _BasicCalculator extends StatefulWidget {
  const _BasicCalculator();

  @override
  State<_BasicCalculator> createState() => _BasicCalculatorState();
}

class _BasicCalculatorState extends State<_BasicCalculator> {
  String _display = '0';
  String? _operation;
  double? _storedValue;
  bool _replaceDisplay = false;
  String? _error;

  String _format(double value) {
    if (!value.isFinite) return 'Error';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsPrecision(10).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void _press(String key) {
    setState(() {
      _error = null;
      if (key == 'AC') {
        _display = '0';
        _operation = null;
        _storedValue = null;
        _replaceDisplay = false;
        return;
      }
      if (key == '⌫') {
        if (_replaceDisplay) {
          _display = '0';
          _replaceDisplay = false;
        } else if (_display.length <= 1 ||
            (_display.length == 2 && _display.startsWith('-'))) {
          _display = '0';
        } else {
          _display = _display.substring(0, _display.length - 1);
        }
        return;
      }
      if (key == '±') {
        if (_display != '0') {
          _display =
              _display.startsWith('-') ? _display.substring(1) : '-$_display';
        }
        return;
      }
      if (key == '%') {
        final value = double.tryParse(_display);
        if (value != null) _display = _format(value / 100);
        return;
      }
      if (key == '.') {
        if (_replaceDisplay) {
          _display = '0.';
          _replaceDisplay = false;
        } else if (!_display.contains('.')) {
          _display = '$_display.';
        }
        return;
      }
      if (key == '+' || key == '−' || key == '×' || key == '÷') {
        final value = double.tryParse(_display);
        if (value == null) return;
        if (_operation != null && !_replaceDisplay) {
          _evaluate(value);
        } else {
          _storedValue = value;
        }
        _operation = key;
        _replaceDisplay = true;
        return;
      }
      if (key == '=') {
        final right = double.tryParse(_display);
        if (_operation != null && _storedValue != null && right != null) {
          _evaluate(right);
          _operation = null;
          _storedValue = null;
          _replaceDisplay = true;
        }
        return;
      }
      if (_replaceDisplay) {
        _display = key;
        _replaceDisplay = false;
      } else {
        _display = _display == '0' ? key : '$_display$key';
      }
    });
  }

  void _evaluate(double right) {
    try {
      _display = _format(
        applyBasicOperation(_storedValue!, right, _operation!),
      );
      _storedValue = double.parse(_display);
    } on ArgumentError catch (error) {
      _display = '0';
      _error = error.message.toString();
      _operation = null;
      _storedValue = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final keys = const [
      'AC',
      '±',
      '%',
      '÷',
      '7',
      '8',
      '9',
      '×',
      '4',
      '5',
      '6',
      '−',
      '1',
      '2',
      '3',
      '+',
      '⌫',
      '0',
      '.',
      '=',
    ];
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isEnglish ? 'Basic arithmetic' : 'Operasi hitung dasar',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            alignment: Alignment.centerRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_operation != null && _storedValue != null)
                  Text(
                    '${_format(_storedValue!)} $_operation',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: theme.colorScheme.secondary),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Text(
                    _display,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_error != null)
                  Text(
                    isEnglish
                        ? 'Cannot divide by zero'
                        : 'Tidak dapat membagi dengan nol',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: keys.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 56,
            ),
            itemBuilder: (context, index) {
              final key = keys[index];
              final isOperation = {'÷', '×', '−', '+', '='}.contains(key);
              return FilledButton(
                onPressed: () => _press(key),
                style: FilledButton.styleFrom(
                  backgroundColor: isOperation
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerHighest,
                  foregroundColor: isOperation
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  key,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
