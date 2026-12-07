import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pilara/services/deteksi_sampah_service.dart';

void main() {
  test('Gemini image preparation resizes and encodes a JPEG', () {
    final source = img.Image(width: 1600, height: 800);
    final input = Uint8List.fromList(img.encodePng(source));

    final prepared = DeteksiSampahService.prepareImageForGemini(input);
    final decoded = img.decodeImage(prepared);

    expect(decoded?.width, 1024);
    expect(decoded?.height, 512);
    expect(prepared.sublist(0, 2), [0xFF, 0xD8]);
  });

  test('Gemini response parser accepts a valid waste classification', () {
    final result = DeteksiSampahService.parseResponse(
      '{"objectName":"Botol plastik","category":"Anorganik",'
      '"processingMethod":"Bilas lalu pilah untuk didaur ulang."}',
    );

    expect(result.objectName, 'Botol plastik');
    expect(result.category, 'Anorganik');
    expect(result.processingMethod, 'Bilas lalu pilah untuk didaur ulang.');
  });

  test('Gemini response parser accepts the residual waste category', () {
    final result = DeteksiSampahService.parseResponse(
      '{"objectName":"Kemasan campuran","category":"Lainnya",'
      '"processingMethod":"Buang sesuai fasilitas residu setempat."}',
    );

    expect(result.category, 'Lainnya');
  });

  test('Gemini response parser rejects unsupported waste categories', () {
    expect(
      () => DeteksiSampahService.parseResponse(
        '{"objectName":"Sampah","category":"Residu",'
        '"processingMethod":"Pilah."}',
      ),
      throwsFormatException,
    );
  });
}
