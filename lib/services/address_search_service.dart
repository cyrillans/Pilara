import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AddressSearchResult {
  const AddressSearchResult({
    required this.displayName,
    required this.address,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  final String displayName;
  final String address;
  final String city;
  final double latitude;
  final double longitude;

  factory AddressSearchResult.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Hasil pencarian alamat tidak valid.');
    }
    final displayName = value['display_name'];
    final rawLatitude = value['lat'];
    final rawLongitude = value['lon'];
    final addressDetails = value['address'];
    final latitude = rawLatitude is num
        ? rawLatitude.toDouble()
        : rawLatitude is String
            ? double.tryParse(rawLatitude)
            : null;
    final longitude = rawLongitude is num
        ? rawLongitude.toDouble()
        : rawLongitude is String
            ? double.tryParse(rawLongitude)
            : null;
    if (displayName is! String ||
        displayName.trim().isEmpty ||
        latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Hasil pencarian alamat tidak valid.');
    }
    final city = addressDetails is Map<String, dynamic>
        ? addressDetails['city'] ??
            addressDetails['town'] ??
            addressDetails['village'] ??
            addressDetails['municipality'] ??
            addressDetails['county']
        : null;
    return AddressSearchResult(
      displayName: displayName.trim(),
      address: displayName.trim(),
      city: city is String ? city.trim() : '',
      latitude: latitude,
      longitude: longitude,
    );
  }
}

class AddressSearchException implements Exception {
  const AddressSearchException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NominatimAddressSearch {
  NominatimAddressSearch({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  DateTime? _lastRequestAt;

  Future<List<AddressSearchResult>> search(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return const [];

    final lastRequestAt = _lastRequestAt;
    if (lastRequestAt != null) {
      final elapsed = DateTime.now().difference(lastRequestAt);
      if (elapsed < const Duration(seconds: 1)) {
        await Future<void>.delayed(const Duration(seconds: 1) - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();

    final response = await _client.get(
      Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': normalizedQuery,
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '5',
          'countrycodes': 'id',
        },
      ),
      headers: const {'User-Agent': 'com.kami.pilara/1.0'},
    );
    if (response.statusCode != 200) {
      throw AddressSearchException(
        'Pencarian alamat gagal (HTTP ${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Respons pencarian alamat tidak valid.');
    }
    return decoded.map(AddressSearchResult.fromJson).toList();
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
