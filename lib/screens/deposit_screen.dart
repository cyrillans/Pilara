import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/impact_material.dart';
import '../services/pilara_api.dart';

class DepositScreen extends StatefulWidget {
  const DepositScreen({super.key});

  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends State<DepositScreen> {
  final List<_DepositMaterialRow> _rows = [_DepositMaterialRow()];
  bool _isSubmitting = false;
  String? _error;

  bool get _isEnglish => Localizations.localeOf(context).languageCode == 'en';

  @override
  void dispose() {
    for (final row in _rows) {
      row.weightController.dispose();
    }
    super.dispose();
  }

  void _addMaterial() {
    final selected = _rows.map((row) => row.material).toSet();
    final availableMaterials = ImpactMaterial.values
        .where((material) => !selected.contains(material))
        .toList();
    if (availableMaterials.isEmpty) return;
    setState(() {
      _rows.add(_DepositMaterialRow(material: availableMaterials.first));
      _error = null;
    });
  }

  void _removeMaterial(int index) {
    final row = _rows.removeAt(index);
    row.weightController.dispose();
    setState(() => _error = null);
  }

  Future<void> _submit() async {
    final materials = <DepositMaterialInput>[];
    for (final row in _rows) {
      final weightText = row.weightController.text.trim().replaceAll(',', '.');
      final weight = double.tryParse(weightText);
      if (weight == null || !weight.isFinite || weight <= 0 || weight > 10000) {
        setState(() {
          _error = _isEnglish
              ? 'Enter a weight greater than 0 and no more than 10,000 kg for every material.'
              : 'Masukkan berat lebih dari 0 dan maksimal 10.000 kg untuk setiap material.';
        });
        return;
      }
      materials.add(
        DepositMaterialInput(
          material: row.material.apiValue,
          weightKg: weight,
        ),
      );
    }

    setState(() {
      _error = null;
      _isSubmitting = true;
    });
    try {
      final pointsAwarded =
          await PilaraApi.instance.recordDeposit(materials: materials);
      if (!mounted) return;
      Navigator.of(context).pop(pointsAwarded);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = _isEnglish;
    final theme = Theme.of(context);
    final selected = _rows.map((row) => row.material).toSet();
    final totalWeight = _rows.fold<double>(
      0,
      (sum, row) =>
          sum +
          (double.tryParse(row.weightController.text.replaceAll(',', '.')) ??
              0),
    );
    final estimatedCo2e = _rows.fold<double>(0, (sum, row) {
      final weight =
          double.tryParse(row.weightController.text.replaceAll(',', '.')) ?? 0;
      return sum + calculateCo2eSavings(row.material, weight);
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'Record a deposit' : 'Catat Setoran'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            isEnglish
                ? 'Record the materials and weight from one waste deposit.'
                : 'Catat jenis material dan berat dari satu kali setoran sampah.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          for (var index = 0; index < _rows.length; index++) ...[
            _buildMaterialCard(index, selected, isEnglish),
            const SizedBox(height: 12),
          ],
          if (_rows.length < ImpactMaterial.values.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _isSubmitting ? null : _addMaterial,
                icon: const Icon(Icons.add_rounded),
                label: Text(isEnglish ? 'Add material' : 'Tambah material'),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish ? 'Reported total' : 'Total yang dilaporkan',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${totalWeight.toStringAsFixed(2)} kg',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${isEnglish ? 'Estimated avoided CO₂e' : 'Estimasi CO₂e yang dihindari'}: '
                    '${estimatedCo2e.toStringAsFixed(2)} kg CO₂e',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isEnglish
                        ? 'For example, 3 kg mixed paper × 3.990617 kg CO₂e/kg = 11.97 kg CO₂e avoided. This is an EPA WARM comparison with US average landfill disposal, not direct emissions from the deposit.'
                        : 'Contoh: 3 kg kertas campuran × 3,990617 kg CO₂e/kg = 11,97 kg CO₂e yang dihindari. Ini perbandingan EPA WARM dengan rata-rata penimbunan sampah di AS, bukan emisi langsung dari setoran.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isEnglish
                ? 'Deposits are self-reported. The CO₂e figure is an educational estimate, not verified impact. Only the first deposit on each local calendar day earns 10 points; later deposits that day earn 0.'
                : 'Setoran dicatat berdasarkan laporanmu sendiri. Estimasi CO₂e bersifat edukatif, bukan dampak terverifikasi. Hanya setoran pertama pada setiap hari kalender lokal yang mendapat 10 poin; setoran berikutnya pada hari yang sama mendapat 0.',
            style: theme.textTheme.bodySmall,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isSubmitting ? null : _submit,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              _isSubmitting
                  ? (isEnglish ? 'Saving...' : 'Menyimpan...')
                  : (isEnglish ? 'Confirm deposit' : 'Konfirmasi Setoran'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMaterialCard(
    int index,
    Set<ImpactMaterial> selected,
    bool isEnglish,
  ) {
    final row = _rows[index];
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<ImpactMaterial>(
                    initialValue: row.material,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Material',
                    ),
                    items: ImpactMaterial.values
                        .where(
                          (material) =>
                              material == row.material ||
                              !selected.contains(material),
                        )
                        .map(
                          (material) => DropdownMenuItem(
                            value: material,
                            child: Text(
                              material.label(isEnglish),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (value) {
                            if (value == null) return;
                            setState(() {
                              row.material = value;
                              _error = null;
                            });
                          },
                  ),
                ),
                if (_rows.length > 1)
                  IconButton(
                    tooltip: isEnglish ? 'Remove material' : 'Hapus material',
                    onPressed:
                        _isSubmitting ? null : () => _removeMaterial(index),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: row.weightController,
              enabled: !_isSubmitting,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*([.,]\d*)?$')),
              ],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: isEnglish ? 'Weight (kg)' : 'Berat (kg)',
                hintText: 'e.g. 1.5',
                suffixText: 'kg',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DepositMaterialRow {
  _DepositMaterialRow({this.material = ImpactMaterial.paper});

  ImpactMaterial material;
  final TextEditingController weightController = TextEditingController();
}
