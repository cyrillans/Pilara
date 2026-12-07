import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/localization/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../services/app_preferences.dart';
import '../services/deteksi_sampah_service.dart';
import '../services/kebersihan_ai_service.dart';
import '../services/pilara_api.dart';

const Color _chatDarkText = Color(0xFF1F2A24);

Future<void> showPilaraChat(
  BuildContext context, {
  String? contextMessage,
  Future<void> Function()? onClassificationRecorded,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PilaraChatSheet(
      lang: AppPreferences.instance.language.value,
      contextMessage: contextMessage,
      onClassificationRecorded: onClassificationRecorded,
    ),
  );
}

class PilaraChatSheet extends StatefulWidget {
  final int lang;
  final String? contextMessage;
  final Future<void> Function()? onClassificationRecorded;

  const PilaraChatSheet({
    super.key,
    required this.lang,
    this.contextMessage,
    this.onClassificationRecorded,
  });

  @override
  State<PilaraChatSheet> createState() => _PilaraChatSheetState();
}

class _PilaraChatSheetState extends State<PilaraChatSheet> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final KebersihanAIService _chatService = KebersihanAIService();
  final DeteksiSampahService _detectionService = DeteksiSampahService();
  final List<Map<String, dynamic>> _messages = [];
  bool _isTyping = false;
  String? _setupError;
  ChatSession? _chat;

  @override
  void initState() {
    super.initState();
    final strings = AppStrings(widget.lang);
    _messages.add({'text': strings.t('chat_welcome'), 'isUser': false});
    _startChat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _startChat() async {
    setState(() => _isTyping = true);
    try {
      _chat = await _chatService.startChat(context: widget.contextMessage);
    } on Exception catch (error) {
      if (!mounted) return;
      _setupError = error.toString();
      _messages.add({
        'text':
            '${widget.lang == 0 ? 'Pilara belum siap' : 'Pilara is not ready'}: $error',
        'isUser': false,
        'isError': true,
      });
    } finally {
      if (mounted) {
        setState(() => _isTyping = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isTyping || _setupError != null) return;

    setState(() {
      _messages.add({'text': text, 'isUser': true});
      _isTyping = true;
      _controller.clear();
    });
    _scrollToBottom();

    try {
      final chat =
          _chat ?? await _chatService.startChat(context: widget.contextMessage);
      _chat = chat;
      final response = await _chatService.sendMessage(chat, text);
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add({'text': response, 'isUser': false});
      });
      _scrollToBottom();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'text':
              '${widget.lang == 0 ? 'Pesan gagal diproses' : 'Message failed'}: $error',
          'isUser': false,
          'isError': true,
        });
      });
    } finally {
      if (mounted) {
        setState(() => _isTyping = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _showImageOptions() async {
    if (_isTyping || _setupError != null) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            if (defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS)
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(widget.lang == 0 ? 'Ambil foto' : 'Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title:
                  Text(widget.lang == 0 ? 'Pilih dari galeri' : 'Choose photo'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _detectImage(source);
  }

  Future<void> _detectImage(ImageSource source) async {
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (image == null) return;

      final bytes = await image.readAsBytes();
      setState(() {
        _messages.add({
          'text': widget.lang == 0
              ? 'Tolong identifikasi sampah pada foto ini.'
              : 'Please identify the waste in this photo.',
          'isUser': true,
          'imageBytes': bytes,
        });
        _isTyping = true;
      });
      _scrollToBottom();

      final result = await _detectionService.detectWaste(
        imageBytes: bytes,
        mimeType: _mimeType(image.name),
        respondInEnglish: widget.lang != 0,
      );
      String? saveError;
      try {
        await PilaraApi.instance.recordClassification(
          wasteType: result.category,
        );
        await widget.onClassificationRecorded?.call();
      } on Exception catch (error) {
        saveError = error.toString();
      }
      if (!mounted) return;
      setState(() {
        _messages.add({
          'text': widget.lang == 0
              ? 'Nama: ${result.objectName}\n'
                  'Kategori: ${result.category}\n'
                  'Cara pengolahan: ${result.processingMethod}'
              : 'Item: ${result.objectName}\n'
                  'Category: ${result.category}\n'
                  'How to handle: ${result.processingMethod}',
          'isUser': false,
        });
        if (saveError != null) {
          _messages.add({
            'text': widget.lang == 0
                ? 'Hasil berhasil dikenali, tetapi gagal disimpan ke riwayat: $saveError'
                : 'The image was recognized, but saving it to history failed: $saveError',
            'isUser': false,
            'isError': true,
          });
        }
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'text':
              '${widget.lang == 0 ? 'Foto gagal dianalisis' : 'Image analysis failed'}: $error',
          'isUser': false,
          'isError': true,
        });
      });
    } finally {
      if (mounted) {
        setState(() => _isTyping = false);
        _scrollToBottom();
      }
    }
  }

  String _mimeType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.lang);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = theme.colorScheme.surface;
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom:
                      BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? theme.colorScheme.primaryContainer
                          : AppColors.mint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.smart_toy_rounded,
                      color: AppColors.primaryGreen,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    strings.t('chat_title'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: onSurface,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: onSurface),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length + (_isTyping ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length && _isTyping) {
                    return _buildTypingIndicator();
                  }
                  final message = _messages[index];
                  return _buildMessageBubble(
                    message['text'] as String,
                    message['isUser'] as bool,
                    imageBytes: message['imageBytes'] is Uint8List
                        ? message['imageBytes'] as Uint8List
                        : null,
                    isError: message['isError'] == true,
                  );
                },
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                16 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: surface,
                border: Border(
                  top: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: widget.lang == 0 ? 'Kirim foto' : 'Send a photo',
                    onPressed: _isTyping || _setupError != null
                        ? null
                        : _showImageOptions,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      readOnly: _setupError != null,
                      style: TextStyle(color: onSurface),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: strings.t('chat_hint'),
                        hintStyle: TextStyle(
                          color: muted,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.primaryGreen,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: AppColors.white,
                        size: 20,
                      ),
                      onPressed: _isTyping || _setupError != null
                          ? null
                          : _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    String text,
    bool isUser, {
    Uint8List? imageBytes,
    bool isError = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final aiBubbleColor =
        isDark ? theme.colorScheme.surfaceContainerHighest : AppColors.mint;
    final aiTextColor = isDark ? theme.colorScheme.onSurface : _chatDarkText;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isError
              ? const Color(0xFFFFEBEE)
              : isUser
                  ? AppColors.primaryGreen
                  : aiBubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (imageBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  imageBytes,
                  width: 220,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              text,
              style: TextStyle(
                color: isError
                    ? Colors.red.shade800
                    : isUser
                        ? AppColors.white
                        : aiTextColor,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: AppColors.mint,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(20),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dot(),
            const SizedBox(width: 4),
            _dot(),
            const SizedBox(width: 4),
            _dot(),
          ],
        ),
      ),
    );
  }

  Widget _dot() => Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.primaryGreen,
          shape: BoxShape.circle,
        ),
      );
}
