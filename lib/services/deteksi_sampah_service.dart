import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:image/image.dart' as img;

import 'pilala_firebase.dart';

class WasteDetectionResult {
  const WasteDetectionResult({
    required this.objectName,
    required this.category,
    required this.processingMethod,
  });

  final String objectName;
  final String category;
  final String processingMethod;
}

class DeteksiSampahService {
  static const _categories = {'Organik', 'Anorganik', 'B3', 'Lainnya'};
  static const _maxImageDimension = 1024;
  static const _jpegQuality = 80;

  static Uint8List prepareImageForGemini(Uint8List imageBytes) {
    final decodedImage = img.decodeImage(imageBytes);
    if (decodedImage == null) {
      throw const FormatException('Foto tidak dapat diproses.');
    }

    final orientedImage = img.bakeOrientation(decodedImage);
    final resizedImage = orientedImage.width >= orientedImage.height
        ? orientedImage.width > _maxImageDimension
            ? img.copyResize(
                orientedImage,
                width: _maxImageDimension,
                interpolation: img.Interpolation.linear,
              )
            : orientedImage
        : orientedImage.height > _maxImageDimension
            ? img.copyResize(
                orientedImage,
                height: _maxImageDimension,
                interpolation: img.Interpolation.linear,
              )
            : orientedImage;

    return Uint8List.fromList(
      img.encodeJpg(resizedImage, quality: _jpegQuality),
    );
  }

  Future<WasteDetectionResult> detectWaste({
    required Uint8List imageBytes,
    required String mimeType,
    bool respondInEnglish = false,
  }) async {
    await PilalaFirebase.initialize();
    PilalaFirebase.requireReady();

    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      systemInstruction: Content.system(
        'Kamu adalah ahli pemilahan sampah. Identifikasi objek utama pada '
        'gambar dan pilih kategori berdasarkan bahan objeknya. Organik '
        'mencakup sisa makanan dan daun; Anorganik mencakup plastik, kertas, '
        'kaca, dan logam; B3 hanya untuk benda yang jelas mengandung bahan '
        'berbahaya seperti baterai, lampu fluoresen, pestisida, cat, atau obat '
        'kedaluwarsa. Jangan jadikan B3 sebagai kategori default dan jangan '
        'mengategorikan plastik atau kemasan biasa sebagai B3; gunakan Lainnya '
        'untuk residu atau benda yang tidak sesuai kategori lain. Jika gambar '
        'kurang jelas, pilih kategori paling mungkin dan sebutkan '
        'ketidakpastian secara singkat. Berikan cara pengolahan yang aman dan '
        'praktis. ${respondInEnglish ? 'Respond in English.' : 'Jawab dalam bahasa Indonesia.'}',
      ),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseJsonSchema: const {
          'type': 'object',
          'properties': {
            'objectName': {'type': 'string'},
            'category': {
              'type': 'string',
              'enum': ['Organik', 'Anorganik', 'B3', 'Lainnya'],
            },
            'processingMethod': {'type': 'string'},
          },
          'required': ['objectName', 'category', 'processingMethod'],
        },
      ),
    );

    final response = await model.generateContent([
      Content.multi([
        TextPart(
          'Periksa gambar dan kembalikan hanya JSON dengan properti '
          'objectName, category, dan processingMethod.',
        ),
        InlineDataPart(mimeType, imageBytes),
      ]),
    ]);
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('Pilala tidak menghasilkan hasil deteksi.');
    }
    return parseResponse(text);
  }

  static WasteDetectionResult parseResponse(String response) {
    final decoded = jsonDecode(response);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format hasil deteksi tidak valid.');
    }

    final objectName = decoded['objectName'];
    final category = decoded['category'];
    final processingMethod = decoded['processingMethod'];
    if (objectName is! String ||
        objectName.trim().isEmpty ||
        category is! String ||
        !_categories.contains(category) ||
        processingMethod is! String ||
        processingMethod.trim().isEmpty) {
      throw const FormatException('Data hasil deteksi tidak lengkap.');
    }

    return WasteDetectionResult(
      objectName: objectName.trim(),
      category: category,
      processingMethod: processingMethod.trim(),
    );
  }
}
