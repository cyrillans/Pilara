import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pilara/services/address_search_service.dart';

void main() {
  test('address search parses coordinates and city from Nominatim', () async {
    late http.Request capturedRequest;
    final search = NominatimAddressSearch(
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode([
            {
              'display_name': 'Jalan Contoh, Bandung, Indonesia',
              'lat': '-6.9147',
              'lon': '107.6098',
              'address': {'city': 'Bandung'},
            },
          ]),
          200,
        );
      }),
    );

    final results = await search.search('Jalan Contoh, Bandung');

    expect(capturedRequest.url.host, 'nominatim.openstreetmap.org');
    expect(capturedRequest.url.queryParameters['q'], 'Jalan Contoh, Bandung');
    expect(capturedRequest.url.queryParameters['countrycodes'], 'id');
    expect(capturedRequest.headers['User-Agent'], 'com.kami.pilara/1.0');
    expect(results.single.city, 'Bandung');
    expect(results.single.latitude, -6.9147);
    expect(results.single.longitude, 107.6098);
  });

  test('address search rejects malformed results and reports HTTP errors',
      () async {
    final malformedSearch = NominatimAddressSearch(
      client: MockClient((_) async => http.Response('[{}]', 200)),
    );
    await expectLater(
      malformedSearch.search('Jalan Contoh'),
      throwsA(isA<FormatException>()),
    );

    final failedSearch = NominatimAddressSearch(
      client: MockClient((_) async => http.Response('unavailable', 503)),
    );
    await expectLater(
      failedSearch.search('Jalan Contoh'),
      throwsA(
        isA<AddressSearchException>().having(
          (error) => error.message,
          'message',
          contains('HTTP 503'),
        ),
      ),
    );
  });
}
