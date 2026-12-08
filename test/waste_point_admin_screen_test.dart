import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:pilara/screens/waste_point_admin_screen.dart';
import 'package:pilara/services/pilara_api.dart';

class _MemoryTokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'admin-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}

void main() {
  testWidgets('admin can manually pin and publish a waste point',
      (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requests = <http.Request>[];
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(jsonEncode({'wastePoints': []}), 200);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'wastePoint': {
              ...body,
              'id': 'waste-point-1',
              'rating': 0,
              'active': true,
            },
          }),
          201,
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: WastePointAdminScreen(
          api: api,
          initialCenter: const LatLng(-6.9, 107.6),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah titik'));
    await tester.pumpAndSettle();

    final formList = find.byType(ListView).last;
    Future<void> enterField(String key, String value) async {
      final field = find.byKey(ValueKey('waste-point-$key'));
      var isVisible = false;
      for (var attempt = 0; attempt < 12; attempt++) {
        if (field.evaluate().isNotEmpty) {
          final rect = tester.getRect(field);
          isVisible = rect.top >= 0 && rect.bottom <= 900;
          if (isVisible) break;
        }
        await tester.drag(formList, const Offset(0, -250));
        await tester.pumpAndSettle();
      }
      expect(isVisible, isTrue, reason: 'field $key should be visible');
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await enterField('name', 'Bank Sampah Contoh');
    await enterField('description', 'Menerima sampah anorganik terpilah.');
    await enterField('address', 'Jl. Contoh No. 10');
    await enterField('city', 'Bandung');

    final map = find.byKey(const ValueKey('waste-point-location-map'));
    await tester.ensureVisible(map);
    await tester.tap(map);
    await tester.pumpAndSettle();
    expect(find.textContaining('Koordinat:'), findsOneWidget);

    final publishButton = find.text('Terbitkan titik');
    await tester.ensureVisible(publishButton);
    final filledButton = tester.widget<FilledButton>(
      find.ancestor(
        of: publishButton,
        matching: find.byType(FilledButton),
      ),
    );
    expect(filledButton.onPressed, isNotNull);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.text('Wajib diisi.'), findsNothing);
    expect(find.textContaining('Titik gagal disimpan:'), findsNothing);
    expect(find.textContaining('Pilih lokasi dengan mencari alamat'),
        findsNothing);
    final createRequest = requests.singleWhere(
      (request) => request.method == 'POST',
    );
    final payload = jsonDecode(createRequest.body) as Map<String, dynamic>;
    expect(createRequest.url.path, '/api/admin/waste-points');
    expect(payload['category'], 'Organik');
    expect(payload['active'], isNull);
    expect(payload['latitude'], isA<num>());
    expect(payload['longitude'], isA<num>());
    expect(find.text('Belum ada titik pilah terdaftar.'), findsOneWidget);
  });

  testWidgets('admin can deactivate a point from the management list',
      (tester) async {
    final requests = <http.Request>[];
    final point = {
      'id': 'waste-point-1',
      'name': 'Bank Sampah Contoh',
      'description': 'Menerima barang daur ulang.',
      'category': 'Anorganik',
      'address': 'Jl. Contoh No. 10',
      'city': 'Bandung',
      'latitude': -6.9147,
      'longitude': 107.6098,
      'rating': 0,
      'active': true,
      'openHour': '08.00',
      'closeHour': '17.00',
      'closedDays': [7],
      'accepts': ['botol plastik'],
      'phone': null,
    };
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'wastePoints': [point]
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'wastePoint': {...point, 'active': false},
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(home: WastePointAdminScreen(api: api)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final update = requests.singleWhere((request) => request.method == 'PATCH');
    expect(update.url.path, '/api/admin/waste-points/waste-point-1/active');
    expect(jsonDecode(update.body), {'active': false});
    expect(find.textContaining('Nonaktif'), findsOneWidget);
  });

  testWidgets('admin list reloads when a form closes without save success',
      (tester) async {
    var listRequests = 0;
    final point = {
      'id': 'waste-point-1',
      'name': 'Bank Sampah Tersimpan',
      'description': 'Menerima barang daur ulang.',
      'category': 'Anorganik',
      'address': 'Jl. Contoh No. 10',
      'city': 'Bandung',
      'latitude': -6.9147,
      'longitude': 107.6098,
      'rating': 0,
      'active': true,
      'openHour': '08.00',
      'closeHour': '17.00',
      'closedDays': [7],
      'accepts': ['botol plastik'],
      'phone': null,
    };
    final api = PilaraApi(
      baseUrl: 'http://localhost:8080',
      tokenStore: _MemoryTokenStore(),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          listRequests++;
          return http.Response(
            jsonEncode({
              'wastePoints': listRequests == 1 ? [] : [point],
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(home: WastePointAdminScreen(api: api)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Belum ada titik pilah terdaftar.'), findsOneWidget);

    await tester.tap(find.text('Tambah titik'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(listRequests, 2);
    expect(find.text('Bank Sampah Tersimpan'), findsOneWidget);
  });
}
