import 'dart:typed_data';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

// ==================================================================
// MODEL DATA HASIL
// ==================================================================
class WasteInfo {
  final String title;
  final String description;
  final String action;
  final Color color;
  final IconData icon;

  const WasteInfo({
    required this.title,
    required this.description,
    required this.action,
    required this.color,
    required this.icon,
  });
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  // Tema Warna
  static const Color _primary = Color(0xFF2E7D32);
  static const Color _primaryDark = Color(0xFF1B5E20);
  static const Color _bgColor = Color(0xFFF7F9F7);

  // Kontrol Kamera & Model
  final ImagePicker _picker = ImagePicker();
  CameraController? _cameraController;
  Interpreter? _interpreter;
  List<String> _labels = [];
  
  // State Flash
  FlashMode _flashMode = FlashMode.off;

  // State Aplikasi
  bool _isInitializing = true;
  bool _isProcessing = false;
  bool _isTakingPicture = false;
  String? _cameraError;
  
  // State Hasil
  File? _imageFile;
  String? _prediction;
  double? _confidence;
  List<Map<String, dynamic>> _topPredictions = [];
  bool _isUnknownObject = false;

  // Ambang Batas Keyakinan
  static const double _confidenceThreshold = 0.60;

  static const Map<String, WasteInfo> _wasteData = {
    'organik': WasteInfo(
      title: 'Sampah Organik',
      description: 'Sisa makhluk hidup, seperti daun, sisa makanan, dan sayur.',
      action: 'Dapat dijadikan kompos, biopori, atau pakan maggot.',
      color: Color(0xFF4CAF50),
      icon: Icons.eco_rounded,
    ),
    'anorganik': WasteInfo(
      title: 'Sampah Anorganik',
      description: 'Sampah non-hayati seperti plastik, kertas, kaleng, dan botol.',
      action: 'Bisa didaur ulang, disetor ke bank sampah, atau dijadikan kerajinan.',
      color: Color(0xFF2196F3),
      icon: Icons.recycling_rounded,
    ),
    'b3': WasteInfo(
      title: 'Limbah B3 (Berbahaya)',
      description: 'Bahan Berbahaya dan Beracun, seperti baterai, lampu, dan limbah elektronik.',
      action: 'JANGAN dibuang ke tempat sampah biasa. Buang ke TPS khusus B3 terdekat.',
      color: Color(0xFFF44336),
      icon: Icons.warning_amber_rounded,
    ),
    'lainnya': WasteInfo(
      title: 'Sampah Lainnya',
      description: 'Jenis sampah yang tidak masuk kategori utama atau tidak dikenali.',
      action: 'Pastikan untuk memisahkan sampah ini dari organik dan anorganik.',
      color: Color(0xFF9E9E9E),
      icon: Icons.delete_outline_rounded,
    ),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeEverything();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      controller.dispose();
      _cameraController = null;
    } else if (state == AppLifecycleState.resumed && _imageFile == null) {
      _initializeCamera();
    }
  }

  Future<void> _initializeEverything() async {
    setState(() {
      _isInitializing = true;
      _cameraError = null;
    });

    try {
      await _loadModel();
      await _initializeCamera();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = e.toString();
      });
    }
  }

  Future<void> _loadModel() async {
    if (_interpreter != null) return;

    try {
      _interpreter = await Interpreter.fromAsset('assets/models/model.tflite');
      
      try {
        final text = await rootBundle.loadString('assets/models/labels.txt');
        _labels = text.split('\n').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toList();
      } catch (_) {
        _labels = ['anorganik', 'b3', 'lainnya', 'organik'];
      }
    } catch (e) {
      throw Exception('Gagal memuat model kecerdasan buatan.');
    }
  }

  Future<void> _initializeCamera() async {
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('Kamera tidak ditemukan.');

      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      
      try {
        await controller.setFlashMode(_flashMode);
      } catch (e) {
        // Abaikan jika kamera tidak mendukung flash
      }

      if (!mounted) {
        controller.dispose();
        return;
      }

      _cameraController = controller;
      setState(() {
        _isInitializing = false;
        _cameraError = null;
      });
    } catch (e) {
      controller?.dispose();
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = e.toString();
      });
    }
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    
    try {
      setState(() {
        _flashMode = _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
      });
      await _cameraController!.setFlashMode(_flashMode);
    } catch (e) {
      _showError('Gagal menyalakan flash.');
    }
  }

  Future<void> _takePicture() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isTakingPicture) return;

    setState(() => _isTakingPicture = true);

    try {
      final photo = await controller.takePicture();
      if (!mounted) return;
      setState(() => _isTakingPicture = false);
      _processImage(File(photo.path));
    } catch (e) {
      setState(() => _isTakingPicture = false);
      _showError('Gagal mengambil foto.');
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;
    try {
      final selected = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
      if (selected == null) return;
      _processImage(File(selected.path));
    } catch (e) {
      _showError('Gagal membuka galeri.');
    }
  }

  Future<void> _processImage(File file) async {
    setState(() {
      _imageFile = file;
      _prediction = null;
      _confidence = null;
      _topPredictions.clear();
      _isUnknownObject = false;
      _isProcessing = true;
    });

    await _classifyImage(file);
  }

  // ==================================================================
  // LOGIKA AI DAN NORMALISASI (FIXED)
  // ==================================================================
  Future<void> _classifyImage(File file) async {
    if (_interpreter == null) {
      setState(() => _isProcessing = false);
      _showError('Model AI belum siap.');
      return;
    }

    try {
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception('Gambar korup.');
      
      final resized = img.copyResize(decoded, width: 224, height: 224, interpolation: img.Interpolation.linear);

      // 1. Konversi ke Float32List (Lebih stabil untuk TFLite)
      var input = Float32List(1 * 224 * 224 * 3);
      int pixelIndex = 0;
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          final pixel = resized.getPixel(x, y);
          // Normalisasi -1 sampai 1 (sama persis dengan train.py)
          input[pixelIndex++] = (pixel.r - 127.5) / 127.5;
          input[pixelIndex++] = (pixel.g - 127.5) / 127.5;
          input[pixelIndex++] = (pixel.b - 127.5) / 127.5;
        }
      }

      // 2. Reshape dan jalankan model
      final inputTensor = input.reshape([1, 224, 224, 3]);
      var output = List.filled(1 * _labels.length, 0.0).reshape([1, _labels.length]);

      _interpreter!.run(inputTensor, output);
      
      final scores = output[0];

      // 3. Proses Hasil Prediksi
      List<Map<String, dynamic>> predictions = [];
      for (var i = 0; i < scores.length; i++) {
        predictions.add({
          'label': _labels[i],
          'score': scores[i],
        });
      }
      
      predictions.sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
      
      // 4. Filter Top-2 & Minimal 10%
      final topFiltered = predictions
          .where((p) => (p['score'] as double) >= 0.10)
          .take(2)
          .toList();

      if (topFiltered.isEmpty) {
        topFiltered.add(predictions.first); 
      }

      final bestScore = topFiltered.first['score'] as double;
      final bestLabel = topFiltered.first['label'] as String;
      
      if (!mounted) return;
      setState(() {
        _topPredictions = topFiltered;
        _confidence = bestScore;
        
        // Jika skor rendah atau prediksinya "lainnya"
        if (bestScore < _confidenceThreshold || bestLabel == 'lainnya') {
          _isUnknownObject = true;
        } else {
          _isUnknownObject = false;
          _prediction = bestLabel;
        }
        _isProcessing = false;
      });
      
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showError('Gagal mengidentifikasi gambar.');
    }
  }

  void _selectManualCategory(String label) {
    setState(() {
      _isUnknownObject = false;
      _prediction = label;
      _confidence = null; 
    });
  }

  void _reset() {
    setState(() {
      _imageFile = null;
      _prediction = null;
      _confidence = null;
      _topPredictions.clear();
      _isUnknownObject = false;
      _isProcessing = false;
    });
    _initializeCamera();
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Colors.green)));
    }

    if (_cameraError != null && _imageFile == null) {
      return _buildErrorView();
    }

    return Scaffold(
      backgroundColor: _imageFile != null ? _bgColor : Colors.black,
      body: _imageFile != null ? _buildResultView() : _buildCameraView(),
    );
  }

  // ==================================================================
  // LAYAR 1: KAMERA
  // ==================================================================
  Widget _buildCameraView() {
    return Stack(
      fit: StackFit.expand,
      children: [
        _cameraController != null && _cameraController!.value.isInitialized
            ? SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _cameraController!.value.previewSize!.height,
                    height: _cameraController!.value.previewSize!.width,
                    child: CameraPreview(_cameraController!),
                  ),
                ),
              )
            : const ColoredBox(color: Colors.black),

        _buildScanningOverlay(),
        _buildTransparentHeader(),
        _buildCameraControls(),
      ],
    );
  }

  Widget _buildScanningOverlay() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxSize = constraints.maxWidth * 0.75;
        return Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.6), 
                      Colors.transparent, 
                      Colors.transparent, 
                      Colors.black.withOpacity(0.8)
                    ],
                    stops: const [0, 0.2, 0.7, 1],
                  ),
                ),
              ),
            ),
            Center(
              child: Container(
                width: boxSize,
                height: boxSize,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Stack(
                  children: [
                    _buildBracket(Alignment.topLeft, isLeft: true, isTop: true),
                    _buildBracket(Alignment.topRight, isLeft: false, isTop: true),
                    _buildBracket(Alignment.bottomLeft, isLeft: true, isTop: false),
                    _buildBracket(Alignment.bottomRight, isLeft: false, isTop: false),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: constraints.maxHeight * 0.22,
              left: 0, right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Letakkan objek di dalam kotak', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBracket(Alignment alignment, {required bool isLeft, required bool isTop}) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 30, height: 30,
        decoration: BoxDecoration(
          border: Border(
            top: isTop ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            bottom: !isTop ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            left: isLeft ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            right: !isLeft ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildTransparentHeader() {
    return Positioned(
      top: 0, left: 0, right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _circleButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.pop(context)),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Identifikasi Sampah', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, shadows: [Shadow(color: Colors.black45, blurRadius: 4)])),
                    Text('Kenali jenis sampahmu', style: TextStyle(color: Colors.white70, fontSize: 12, shadows: [Shadow(color: Colors.black45, blurRadius: 4)])),
                  ],
                ),
              ),
              _circleButton(
                icon: _flashMode == FlashMode.torch ? Icons.flash_on_rounded : Icons.flash_off_rounded, 
                onTap: _toggleFlash,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.black.withOpacity(0.4),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: Colors.white, size: 22)),
      ),
    );
  }

  Widget _buildCameraControls() {
    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24, top: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _bottomActionBtn(
                icon: Icons.photo_library_rounded, 
                label: 'Galeri',
                onTap: _pickFromGallery,
              ),
              GestureDetector(
                onTap: _isTakingPicture ? null : _takePicture,
                child: Container(
                  width: 76, height: 76,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                  child: Container(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: _isTakingPicture 
                        ? const Center(child: CircularProgressIndicator(color: _primary))
                        : const Icon(Icons.camera_alt_rounded, color: _primaryDark, size: 32),
                  ),
                ),
              ),
              _bottomActionBtn(
                icon: Icons.lightbulb_outline_rounded, 
                label: 'Tips',
                onTap: _showPhotoTips,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomActionBtn({required IconData icon, required String label, required VoidCallback onTap}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(width: 56, height: 56, child: Icon(icon, color: Colors.white, size: 26)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }

  void _showPhotoTips() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tips Foto Sampah', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _primaryDark)),
            const SizedBox(height: 20),
            _buildTipRow(Icons.center_focus_strong_rounded, 'Dekatkan Objek', 'Pastikan sampah memenuhi kotak panduan.'),
            _buildTipRow(Icons.light_mode_rounded, 'Cahaya Terang', 'Gunakan cahaya alami atau nyalakan flash.'),
            _buildTipRow(Icons.wallpaper_rounded, 'Latar Polos', 'Hindari latar belakang yang ramai/berantakan.'),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(backgroundColor: _primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: const Text('Mengerti', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildTipRow(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: _primaryDark),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================================
  // LAYAR 2: HASIL IDENTIFIKASI
  // ==================================================================
  Widget _buildResultView() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: _reset,
                  icon: const Icon(Icons.arrow_back_rounded, color: _primaryDark),
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                ),
                const SizedBox(width: 12),
                const Text('Hasil Identifikasi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _primaryDark)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.file(_imageFile!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 20),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _isProcessing
                  ? _buildLoadingCard()
                  : _isUnknownObject
                      ? _buildUnknownCard()
                      : _buildSuccessCard(),
            ),
          ),

          _buildResultBottomBar(),
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: const Column(
        children: [
          CircularProgressIndicator(color: _primary),
          SizedBox(height: 16),
          Text('Menganalisis gambar...', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildUnknownCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDE7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFF59D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.help_outline_rounded, size: 36, color: Color(0xFFF57F17)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Belum Bisa Mengenali', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFFE65100))),
                    Text('Model AI tidak yakin dengan objek ini.', style: TextStyle(fontSize: 13, color: Colors.orange.shade800)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Coba foto lebih dekat, dengan cahaya terang dan latar polos. Atau pilih kategori secara manual:', style: TextStyle(fontSize: 13, color: Colors.black87, height: 1.4)),
          
          const Divider(height: 24),
          const Text('Tebakan Terdekat:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey)),
          const SizedBox(height: 8),
          
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _topPredictions.map((pred) {
              final label = pred['label'];
              final score = (pred['score'] as double) * 100;
              final info = _wasteData[label];
              return ActionChip(
                avatar: Icon(info?.icon ?? Icons.question_mark, size: 16, color: info?.color ?? Colors.grey),
                label: Text('${info?.title ?? label} (${score.toStringAsFixed(0)}%)'),
                onPressed: () => _selectManualCategory(label),
                backgroundColor: Colors.white,
                side: BorderSide(color: (info?.color ?? Colors.grey).withOpacity(0.3)),
              );
            }).toList(),
          ),
          
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _showManualSelectionSheet(),
            icon: const Icon(Icons.list_alt_rounded, size: 18),
            label: const Text('Pilih Kategori Manual'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _primaryDark,
              side: const BorderSide(color: _primaryDark),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessCard() {
    final info = _wasteData[_prediction] ?? _wasteData['lainnya']!;
    final confidencePct = _confidence != null ? '${((_confidence!) * 100).toStringAsFixed(1)}%' : 'Manual';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: info.color.withOpacity(0.3), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: info.color.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(info.icon, color: info.color, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Terdeteksi sebagai', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                    Text(info.title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: info.color)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(confidencePct, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _primaryDark)),
                  const Text('Keyakinan', style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
            ],
          ),
          const Divider(height: 32),
          Text(info.description, style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: info.color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: info.color.withOpacity(0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_rounded, color: info.color, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    info.action,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: info.color, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => _showManualSelectionSheet(),
              child: const Text('Bukan kategori ini? Ganti manual', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
          )
        ],
      ),
    );
  }

  void _showManualSelectionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pilih Kategori Manual', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _primaryDark)),
            const SizedBox(height: 16),
            ..._wasteData.entries.map((e) {
              final info = e.value;
              return ListTile(
                leading: CircleAvatar(backgroundColor: info.color.withOpacity(0.1), child: Icon(info.icon, color: info.color)),
                title: Text(info.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(info.description, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  Navigator.pop(ctx);
                  _selectManualCategory(e.key);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildResultBottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Foto Ulang'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _pickFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Pilih Galeri'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_rounded, size: 72, color: Colors.grey),
                const SizedBox(height: 24),
                const Text('Kamera Tidak Tersedia', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Text(_cameraError ?? 'Pastikan izin kamera sudah diberikan.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _initializeEverything,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Coba Lagi', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}