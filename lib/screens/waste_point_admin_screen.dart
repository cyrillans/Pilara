import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/pilah_location.dart';
import '../services/address_search_service.dart';
import '../services/pilara_api.dart';

class WastePointAdminScreen extends StatefulWidget {
  const WastePointAdminScreen({
    super.key,
    this.api,
    this.initialCenter,
  });

  final PilaraApi? api;
  final LatLng? initialCenter;

  @override
  State<WastePointAdminScreen> createState() => _WastePointAdminScreenState();
}

class _WastePointAdminScreenState extends State<WastePointAdminScreen> {
  PilaraApi get _api => widget.api ?? PilaraApi.instance;

  List<PilahLocation> _points = [];
  final Set<String> _updatingStatuses = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPoints());
  }

  Future<void> _loadPoints() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final points = await _api.adminWastePoints();
      if (!mounted) return;
      setState(() {
        _points = points;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openForm([PilahLocation? point]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WastePointFormScreen(
          api: _api,
          point: point,
          initialCenter: widget.initialCenter,
        ),
      ),
    );
    if (!mounted) return;
    await _loadPoints();
  }

  Future<void> _setActive(PilahLocation point, bool active) async {
    if (!_updatingStatuses.add(point.id)) return;
    setState(() {});
    try {
      final updated = await _api.setWastePointActive(
          wastePointId: point.id, active: active);
      if (!mounted) return;
      setState(() {
        _points = [
          for (final item in _points) item.id == point.id ? updated : item,
        ];
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text('Status titik gagal diubah: $error')));
    } finally {
      if (mounted) setState(() => _updatingStatuses.remove(point.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Titik Pilah')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Tambah titik'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Gagal memuat titik pilah.\n$_error',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.error),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadPoints,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : _points.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_off_outlined,
                              size: 52,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Belum ada titik pilah terdaftar.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tambahkan lokasi nyata agar pengguna '
                              'menemukannya di peta.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadPoints,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                        itemCount: _points.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final point = _points[index];
                          return Card(
                            child: ListTile(
                              onTap: () => _openForm(point),
                              leading: CircleAvatar(
                                backgroundColor: colors.primaryContainer,
                                child: Icon(
                                  _categoryIcon(point.category),
                                  color: colors.primary,
                                ),
                              ),
                              title: Text(point.name),
                              subtitle: Text(
                                '${point.category.label} · ${point.city}\n'
                                '${point.address}\n'
                                '${point.isActive ? 'Aktif di peta' : 'Nonaktif'}'
                                '${point.rating > 0 ? ' · Rating ${point.rating.toStringAsFixed(1)}' : ''}',
                              ),
                              isThreeLine: true,
                              trailing: Switch(
                                value: point.isActive,
                                onChanged: _updatingStatuses.contains(point.id)
                                    ? null
                                    : (value) => _setActive(point, value),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  IconData _categoryIcon(PilahCategory category) => switch (category) {
        PilahCategory.organik => Icons.eco_outlined,
        PilahCategory.anorganik => Icons.recycling_outlined,
        PilahCategory.b3 => Icons.warning_amber_rounded,
        PilahCategory.residu => Icons.delete_outline_rounded,
      };
}

class WastePointFormScreen extends StatefulWidget {
  const WastePointFormScreen({
    super.key,
    required this.api,
    this.point,
    this.initialCenter,
  });

  final PilaraApi api;
  final PilahLocation? point;
  final LatLng? initialCenter;

  @override
  State<WastePointFormScreen> createState() => _WastePointFormScreenState();
}

class _WastePointFormScreenState extends State<WastePointFormScreen> {
  static const _fallbackCenter = LatLng(0.5071, 101.4478);
  static const _dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _acceptsController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressQueryController = TextEditingController();
  final _mapController = MapController();
  final _addressSearch = NominatimAddressSearch();

  late PilahCategory _category;
  late String _openHour;
  late String _closeHour;
  late List<int> _closedDays;
  late LatLng _mapCenter;
  LatLng? _selectedPoint;
  List<AddressSearchResult> _searchResults = [];
  bool _isSearching = false;
  bool _isSaving = false;
  String? _searchError;
  String? _error;

  PilahLocation? get _point => widget.point;
  bool get _hasPin => _selectedPoint != null;

  @override
  void initState() {
    super.initState();
    final point = _point;
    _category = point?.category ?? PilahCategory.organik;
    _openHour = point?.openHour ?? '08.00';
    _closeHour = point?.closeHour ?? '17.00';
    _closedDays = [...?point?.closedDays];
    _mapCenter = point == null
        ? widget.initialCenter ?? _fallbackCenter
        : LatLng(point.latitude, point.longitude);
    if (point != null) {
      _nameController.text = point.name;
      _descriptionController.text = point.description;
      _addressController.text = point.address;
      _cityController.text = point.city;
      _acceptsController.text = point.accepts.join(', ');
      _phoneController.text = point.phone ?? '';
      _selectedPoint = _mapCenter;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _acceptsController.dispose();
    _phoneController.dispose();
    _addressQueryController.dispose();
    _mapController.dispose();
    _addressSearch.close();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final query = _addressQueryController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _searchError = 'Masukkan alamat atau nama tempat untuk dicari.';
      });
      return;
    }
    setState(() {
      _isSearching = true;
      _searchError = null;
      _searchResults = [];
    });
    try {
      final results = await _addressSearch.search(query);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searchError = results.isEmpty
            ? 'Alamat tidak ditemukan. Kamu tetap dapat menentukan titik '
                'secara manual dengan mengetuk peta.'
            : null;
        _isSearching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searchError =
            'Pencarian alamat gagal: $error. Kamu tetap dapat memilih titik '
            'secara manual pada peta.';
        _isSearching = false;
      });
    }
  }

  void _selectSearchResult(AddressSearchResult result) {
    final point = LatLng(result.latitude, result.longitude);
    setState(() {
      _selectedPoint = point;
      _mapCenter = point;
      _addressController.text = result.address;
      if (result.city.isNotEmpty) _cityController.text = result.city;
      _searchResults = [];
      _searchError = null;
    });
    _mapController.move(point, 16);
  }

  Future<void> _pickTime({required bool opening}) async {
    final initial = _parseTime(opening ? _openHour : _closeHour);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final value = '${picked.hour.toString().padLeft(2, '0')}.'
        '${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (opening) {
        _openHour = value;
      } else {
        _closeHour = value;
      }
    });
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split('.');
    return TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final selectedPoint = _selectedPoint;
    if (selectedPoint == null) {
      setState(() => _error = 'Pilih lokasi dengan mencari alamat atau '
          'mengetuk peta.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final address = _addressController.text.trim();
    final city = _cityController.text.trim();
    final phone = _phoneController.text.trim().isEmpty
        ? null
        : _phoneController.text.trim();
    final accepts = _acceptsController.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
    try {
      final point = _point;
      if (point == null) {
        await widget.api.createWastePoint(
          name: name,
          description: description,
          category: _category.label,
          address: address,
          city: city,
          latitude: selectedPoint.latitude,
          longitude: selectedPoint.longitude,
          accepts: accepts,
          openHour: _openHour,
          closeHour: _closeHour,
          closedDays: _closedDays,
          phone: phone,
        );
      } else {
        await widget.api.updateWastePoint(
          wastePointId: point.id,
          name: name,
          description: description,
          category: _category.label,
          address: address,
          city: city,
          latitude: selectedPoint.latitude,
          longitude: selectedPoint.longitude,
          accepts: accepts,
          openHour: _openHour,
          closeHour: _closeHour,
          closedDays: _closedDays,
          phone: phone,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Titik gagal disimpan: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final point = _selectedPoint;
    return Scaffold(
      appBar: AppBar(
        title: Text(_point == null ? 'Tambah Titik Pilah' : 'Edit Titik Pilah'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            TextFormField(
              key: const ValueKey('waste-point-name'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nama lokasi',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              maxLength: 100,
              validator: _requiredValidator,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('waste-point-description'),
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Deskripsi',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              validator: _requiredValidator,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<PilahCategory>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Kategori utama',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final category in PilahCategory.values)
                  DropdownMenuItem(
                    value: category,
                    child: Text(category.label),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 20),
            Text(
              'Lokasi di peta',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addressQueryController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchAddress(),
                    decoration: const InputDecoration(
                      labelText: 'Cari alamat atau nama tempat',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Cari alamat',
                  onPressed: _isSearching ? null : _searchAddress,
                  icon: _isSearching
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 5, bottom: 8),
              child: Text(
                'Pencarian alamat oleh Nominatim · © OpenStreetMap contributors',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (_searchError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _searchError!,
                  style: TextStyle(color: colors.error),
                ),
              ),
            if (_searchResults.isNotEmpty)
              Card(
                child: Column(
                  children: [
                    for (final result in _searchResults)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined),
                        title: Text(result.displayName),
                        subtitle:
                            result.city.isEmpty ? null : Text(result.city),
                        onTap: () => _selectSearchResult(result),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            TextFormField(
              key: const ValueKey('waste-point-address'),
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Alamat lengkap',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 200,
              validator: _requiredValidator,
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey('waste-point-city'),
              controller: _cityController,
              decoration: const InputDecoration(
                labelText: 'Kota/Kabupaten',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              maxLength: 100,
              validator: _requiredValidator,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                key: const ValueKey('waste-point-location-map'),
                height: 240,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _mapCenter,
                        initialZoom: point == null ? 12 : 16,
                        onTap: (_, location) {
                          setState(() {
                            _selectedPoint = location;
                            _mapCenter = location;
                          });
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.kami.pilara',
                        ),
                        if (point != null)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _selectedPoint ?? point,
                                width: 48,
                                height: 48,
                                child: Icon(
                                  Icons.location_pin,
                                  color: colors.error,
                                  size: 44,
                                ),
                              ),
                            ],
                          )
                        else if (_hasPin)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _selectedPoint!,
                                width: 48,
                                height: 48,
                                child: Icon(
                                  Icons.location_pin,
                                  color: colors.error,
                                  size: 44,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Text(
                            'Ketuk peta untuk memilih atau mengoreksi pin',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedPoint == null
                  ? 'Pin belum dipilih.'
                  : 'Koordinat: ${_coordinateText(_selectedPoint!)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Text(
              'Informasi layanan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _acceptsController,
              decoration: const InputDecoration(
                labelText: 'Sampah/material yang diterima',
                hintText: 'Contoh: botol plastik, kardus, kaleng',
                helperText: 'Pisahkan dengan koma. Boleh dikosongkan.',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 500,
            ),
            const SizedBox(height: 12),
            Text(
              'Jam operasional',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(opening: true),
                    icon: const Icon(Icons.login_outlined),
                    label: Text('Buka $_openHour'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(opening: false),
                    icon: const Icon(Icons.logout_outlined),
                    label: Text('Tutup $_closeHour'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Hari tutup (opsional)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Wrap(
              spacing: 4,
              children: [
                for (var index = 0; index < _dayLabels.length; index++)
                  FilterChip(
                    label: Text(_dayLabels[index]),
                    selected: _closedDays.contains(index + 1),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _closedDays.add(index + 1);
                        } else {
                          _closedDays.remove(index + 1);
                        }
                        _closedDays.sort();
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Nomor telepon (opsional)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
              maxLength: 32,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: colors.error)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label:
                  Text(_point == null ? 'Terbitkan titik' : 'Simpan perubahan'),
            ),
          ],
        ),
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Wajib diisi.';
    return null;
  }

  String _coordinateText(LatLng point) =>
      '${point.latitude.toStringAsFixed(6)}, '
      '${point.longitude.toStringAsFixed(6)}';
}
