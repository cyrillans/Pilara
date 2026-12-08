import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as image;
import 'package:image_picker/image_picker.dart';

import '../services/pilara_api.dart';

class WeeklyChallengeScreen extends StatefulWidget {
  const WeeklyChallengeScreen({super.key, this.api});

  final PilaraApi? api;

  @override
  State<WeeklyChallengeScreen> createState() => _WeeklyChallengeScreenState();
}

class _WeeklyChallengeScreenState extends State<WeeklyChallengeScreen> {
  static const _maxCoverBytes = 512 * 1024;
  static const _wasteTypes = ['Organik', 'Anorganik', 'B3', 'Lainnya'];

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _targetController = TextEditingController(text: '3');
  final Map<String, TextEditingController> _categoryTargetControllers = {
    'Organik': TextEditingController(text: '5'),
    'Anorganik': TextEditingController(text: '5'),
    'B3': TextEditingController(text: '5'),
    'Lainnya': TextEditingController(text: '5'),
  };
  final Set<String> _selectedWasteTypes = {'Organik'};
  final _imagePicker = ImagePicker();
  WeeklyChallengeSnapshot? _snapshot;
  List<WeeklyChallengeHistoryEntry> _history = [];
  List<WeeklyChallenge> _adminChallenges = [];
  bool _isAdmin = false;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _editingDraftId;
  Uint8List? _editingDraftCoverBytes;
  Uint8List? _selectedCoverBytes;
  String? _error;
  String _objectiveType = 'scan_count';
  DateTime _startDate = _mondayOf(DateTime.now());

  bool get _isEnglish => Localizations.localeOf(context).languageCode == 'en';

  PilaraApi get _api => widget.api ?? PilaraApi.instance;

  static DateTime _mondayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day).subtract(
        Duration(days: date.weekday - DateTime.monday),
      );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _targetController.dispose();
    for (final controller in _categoryTargetControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final user = await _api.currentUser();
      final snapshot = await _api.weeklyChallenge();
      final history = await _api.weeklyChallengeHistory();
      final adminChallenges = user.isAdmin
          ? await _api.adminWeeklyChallenges()
          : <WeeklyChallenge>[];
      if (!mounted) return;
      setState(() {
        _isAdmin = user.isAdmin;
        _snapshot = snapshot;
        _history = history;
        _adminChallenges = adminChallenges;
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

  Future<void> _join(WeeklyChallenge challenge) async {
    setState(() => _isSaving = true);
    try {
      await _api.joinWeeklyChallenge(challenge.id);
      await _load();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _createDraft() async {
    final editingDraftId = _editingDraftId;
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final isCategoryTask = _objectiveType == 'waste_type_counts';
    final categoryTargets =
        isCategoryTask ? _readCategoryTargets() : const <String, int>{};
    final target = isCategoryTask
        ? categoryTargets?.values.fold(0, (sum, count) => sum + count)
        : int.tryParse(_targetController.text);
    final maxTarget = _objectiveType == 'unique_waste_types' ? 4 : 100;
    if (title.isEmpty ||
        description.isEmpty ||
        target == null ||
        target < 1 ||
        (isCategoryTask && categoryTargets == null)) {
      _showMessage(
        _isEnglish
            ? 'Enter a title, instructions, and valid category targets (combined maximum 100).'
            : 'Isi judul, petunjuk, dan target kategori yang valid (jumlah maksimal 100).',
      );
      return;
    }
    if (target > maxTarget) {
      _showMessage(
        _isEnglish
            ? 'The target cannot exceed $maxTarget.'
            : 'Target tidak boleh lebih dari $maxTarget.',
      );
      return;
    }
    if (_startDate.weekday != DateTime.monday) {
      _showMessage(
        _isEnglish
            ? 'The challenge must start on Monday (WIB).'
            : 'Tantangan harus dimulai pada hari Senin (WIB).',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      late final WeeklyChallenge savedChallenge;
      if (editingDraftId == null) {
        savedChallenge = await _api.createWeeklyChallenge(
          title: title,
          description: description,
          objectiveType: _objectiveType,
          target: target,
          categoryTargets: categoryTargets ?? const {},
          startDate: _startDate,
        );
        if (mounted) {
          setState(() => _editingDraftId = savedChallenge.id);
        }
      } else {
        savedChallenge = await _api.updateDraftWeeklyChallenge(
          challengeId: editingDraftId,
          title: title,
          description: description,
          objectiveType: _objectiveType,
          target: target,
          categoryTargets: categoryTargets ?? const {},
          startDate: _startDate,
        );
      }
      final coverBytes = _selectedCoverBytes;
      if (coverBytes != null) {
        final updatedChallenge = await _api.uploadWeeklyChallengeCover(
          challengeId: savedChallenge.id,
          imageBytes: coverBytes,
        );
        if (mounted) {
          setState(() {
            _editingDraftCoverBytes = updatedChallenge.coverImageBytes;
            _selectedCoverBytes = null;
          });
        }
      }
      if (!mounted) return;
      _clearDraftEditor();
      _showMessage(
        editingDraftId == null
            ? (_isEnglish
                ? 'Draft created. Publish it when ready.'
                : 'Draf dibuat. Terbitkan jika sudah siap.')
            : (_isEnglish ? 'Draft updated.' : 'Draf diperbarui.'),
      );
      await _load();
    } catch (error) {
      _showMessage(error.toString());
      if (editingDraftId == null && _editingDraftId != null) {
        await _load();
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<Uint8List?> _pickCoverImage() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 720,
      imageQuality: 82,
    );
    if (picked == null) return null;
    final decoded = image.decodeImage(await picked.readAsBytes());
    if (decoded == null) {
      _showMessage(
        _isEnglish
            ? 'The selected image could not be decoded.'
            : 'Gambar yang dipilih tidak dapat dibaca.',
      );
      return null;
    }

    final scale = math.min(
      1.0,
      math.min(1280 / decoded.width, 720 / decoded.height),
    );
    final resized = scale < 1
        ? image.copyResize(
            decoded,
            width: (decoded.width * scale).round(),
            height: (decoded.height * scale).round(),
          )
        : decoded;
    for (final quality in [82, 70, 58, 46, 34, 22]) {
      final bytes = Uint8List.fromList(
        image.encodeJpg(resized, quality: quality),
      );
      if (bytes.length <= _maxCoverBytes) return bytes;
    }
    _showMessage(
      _isEnglish
          ? 'The compressed image exceeds the 512 KB limit.'
          : 'Ukuran gambar setelah dikompres masih melebihi 512 KB.',
    );
    return null;
  }

  Future<void> _selectDraftCover() async {
    try {
      final bytes = await _pickCoverImage();
      if (bytes == null || !mounted) return;
      setState(() => _selectedCoverBytes = bytes);
    } on Exception catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _uploadPublishedCover(WeeklyChallenge challenge) async {
    try {
      final bytes = await _pickCoverImage();
      if (bytes == null || !mounted) return;
      setState(() => _isSaving = true);
      await _api.uploadWeeklyChallengeCover(
        challengeId: challenge.id,
        imageBytes: bytes,
      );
      _showMessage(
        _isEnglish
            ? 'Challenge cover updated.'
            : 'Sampul tantangan diperbarui.',
      );
      await _load();
    } on Exception catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _editDraft(WeeklyChallenge challenge) {
    setState(() {
      _editingDraftId = challenge.id;
      _editingDraftCoverBytes = challenge.coverImageBytes;
      _selectedCoverBytes = null;
      _titleController.text = challenge.title;
      _descriptionController.text = challenge.description;
      _objectiveType = challenge.objectiveType;
      _targetController.text = challenge.target.toString();
      _selectedWasteTypes
        ..clear()
        ..addAll(challenge.categoryTargets.keys);
      for (final wasteType in _wasteTypes) {
        _categoryTargetControllers[wasteType]!.text =
            challenge.categoryTargets[wasteType]?.toString() ?? '5';
      }
      _startDate = challenge.startsAt.toLocal();
    });
    _showMessage(
      _isEnglish
          ? 'Draft loaded into the admin form above.'
          : 'Draf dimuat ke formulir admin di atas.',
    );
  }

  void _clearDraftEditor() {
    _editingDraftId = null;
    _editingDraftCoverBytes = null;
    _selectedCoverBytes = null;
    _titleController.clear();
    _descriptionController.clear();
    _objectiveType = 'scan_count';
    _targetController.text = '3';
    _selectedWasteTypes
      ..clear()
      ..add('Organik');
    for (final controller in _categoryTargetControllers.values) {
      controller.text = '5';
    }
    _startDate = _mondayOf(DateTime.now());
  }

  Map<String, int>? _readCategoryTargets() {
    if (_selectedWasteTypes.isEmpty) return null;
    final targets = <String, int>{};
    for (final wasteType in _selectedWasteTypes) {
      final target = int.tryParse(
        _categoryTargetControllers[wasteType]!.text.trim(),
      );
      if (target == null || target < 1 || target > 100) return null;
      targets[wasteType] = target;
    }
    final total = targets.values.fold(0, (sum, count) => sum + count);
    return total <= 100 ? targets : null;
  }

  Future<void> _deleteDraft(WeeklyChallenge challenge) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_isEnglish ? 'Delete draft?' : 'Hapus draf?'),
        content: Text(
          _isEnglish
              ? '“${challenge.title}” has not been published and will be permanently deleted.'
              : '“${challenge.title}” belum diterbitkan dan akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_isEnglish ? 'Keep draft' : 'Jangan hapus'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_isEnglish ? 'Delete' : 'Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await _api.deleteDraftWeeklyChallenge(challenge.id);
      if (_editingDraftId == challenge.id) {
        setState(_clearDraftEditor);
      }
      _showMessage(_isEnglish ? 'Draft deleted.' : 'Draf dihapus.');
      await _load();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _editPublishedText(WeeklyChallenge challenge) async {
    final titleController = TextEditingController(text: challenge.title);
    final descriptionController =
        TextEditingController(text: challenge.description);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_isEnglish ? 'Correct challenge text' : 'Koreksi teks'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: _isEnglish ? 'Title' : 'Judul',
                ),
              ),
              TextField(
                controller: descriptionController,
                maxLength: 500,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: _isEnglish ? 'Instructions' : 'Petunjuk',
                ),
              ),
              Text(
                _isEnglish
                    ? 'Target, objective, and schedule cannot be changed after publishing.'
                    : 'Target, aturan, dan jadwal tidak dapat diubah setelah diterbitkan.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_isEnglish ? 'Cancel' : 'Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_isEnglish ? 'Save correction' : 'Simpan koreksi'),
          ),
        ],
      ),
    );
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    titleController.dispose();
    descriptionController.dispose();
    if (confirmed != true) return;
    if (title.isEmpty || description.isEmpty) {
      _showMessage(
        _isEnglish
            ? 'Title and instructions cannot be empty.'
            : 'Judul dan petunjuk tidak boleh kosong.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _api.updatePublishedWeeklyChallengeText(
        challengeId: challenge.id,
        title: title,
        description: description,
      );
      _showMessage(
        _isEnglish ? 'Challenge text corrected.' : 'Teks tantangan dikoreksi.',
      );
      await _load();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _cancelPublishedChallenge(WeeklyChallenge challenge) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_isEnglish ? 'Cancel challenge?' : 'Batalkan tantangan?'),
        content: Text(
          _isEnglish
              ? 'New joins and progress will stop. Participation history and points already earned will be kept.'
              : 'Peserta baru dan progres selanjutnya akan dihentikan. Riwayat partisipasi dan poin yang sudah diperoleh tetap disimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_isEnglish ? 'Keep challenge' : 'Jangan batalkan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_isEnglish ? 'Cancel challenge' : 'Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await _api.cancelWeeklyChallenge(challenge.id);
      _showMessage(
        _isEnglish
            ? 'Challenge cancelled; participant history was kept.'
            : 'Tantangan dibatalkan; riwayat peserta tetap disimpan.',
      );
      await _load();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _publish(WeeklyChallenge challenge) async {
    setState(() => _isSaving = true);
    try {
      await _api.publishWeeklyChallenge(challenge.id);
      _showMessage(
          _isEnglish ? 'Challenge published.' : 'Tantangan diterbitkan.');
      await _load();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickStartDate() async {
    final today = DateTime.now();
    final firstDate = _mondayOf(today);
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate.isBefore(firstDate) ? firstDate : _startDate,
      firstDate: firstDate,
      lastDate: DateTime(today.year + 2),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = _isEnglish;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'Weekly challenge' : 'Tantangan mingguan'),
        actions: [
          IconButton(
            tooltip: isEnglish ? 'Refresh' : 'Muat ulang',
            onPressed: _isLoading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorState(theme)
              : SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _currentChallengeCard(theme),
                        if (_isAdmin) ...[
                          const SizedBox(height: 20),
                          _adminPanel(theme),
                        ],
                        const SizedBox(height: 20),
                        _historySection(theme),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _errorState(ThemeData theme) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(
                _isEnglish
                    ? 'Weekly challenges could not be loaded.'
                    : 'Tantangan mingguan gagal dimuat.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _load,
                child: Text(_isEnglish ? 'Try again' : 'Coba lagi'),
              ),
            ],
          ),
        ),
      );

  Widget _currentChallengeCard(ThemeData theme) {
    final isEnglish = _isEnglish;
    final challenge = _snapshot?.challenge;
    if (challenge == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.emoji_events_outlined,
                size: 52,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                isEnglish
                    ? 'No active weekly challenge'
                    : 'Belum ada tantangan mingguan yang aktif',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                isEnglish
                    ? 'A challenge will appear here when one is published.'
                    : 'Tantangan akan muncul di sini setelah diterbitkan.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final participation = _snapshot!.participation;
    final now = DateTime.now().toUtc();
    final isOpen = !now.isBefore(challenge.startsAt.toUtc()) &&
        now.isBefore(challenge.endsAt.toUtc());
    final progress = participation?.progress ?? 0;
    final coverBytes = challenge.coverImageBytes;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (coverBytes != null) ...[
              _challengeCover(coverBytes, height: 190),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Icon(Icons.emoji_events, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    challenge.title,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Chip(
                  label: Text('+${challenge.rewardPoints}'),
                  avatar: const Icon(Icons.stars_outlined, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(challenge.description),
            const SizedBox(height: 12),
            Text(
              '${_objectiveLabel(challenge.objectiveType)}: '
              '${challenge.target}',
              style: theme.textTheme.titleSmall,
            ),
            if (challenge.objectiveType == 'waste_type_counts') ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final entry in challenge.categoryTargets.entries)
                    Text(
                      _categoryTargetLabel(
                        entry.key,
                        entry.value,
                        participation?.categoryProgress[entry.key],
                        isEnglish,
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '${_isEnglish ? 'Schedule' : 'Jadwal'}: '
              '${_wibDate(challenge.startsAt)} – '
              '${_wibDate(challenge.endsAt)} WIB',
            ),
            if (participation != null) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: (progress / challenge.target).clamp(0.0, 1.0),
              ),
              const SizedBox(height: 8),
              Text(
                participation.isCompleted
                    ? (isEnglish
                        ? 'Completed — +${participation.pointsAwarded} points'
                        : 'Selesai — +${participation.pointsAwarded} poin')
                    : (isEnglish
                        ? 'Progress: $progress/${challenge.target}'
                        : 'Progres: $progress/${challenge.target}'),
              ),
            ] else if (isOpen) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : () => _join(challenge),
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(isEnglish ? 'Join challenge' : 'Ikuti tantangan'),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              Text(
                isEnglish
                    ? 'Opens on ${_wibDate(challenge.startsAt)} at 00:00 WIB.'
                    : 'Dimulai ${_wibDate(challenge.startsAt)} pukul 00.00 WIB.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _adminPanel(ThemeData theme) {
    final isEnglish = _isEnglish;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEnglish
                  ? 'Admin: manage challenges'
                  : 'Admin: kelola tantangan',
              style: theme.textTheme.titleMedium,
            ),
            if (_editingDraftId != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEnglish ? 'Editing draft' : 'Mengedit draf',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed:
                        _isSaving ? null : () => setState(_clearDraftEditor),
                    child: Text(isEnglish ? 'Stop editing' : 'Batal edit'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: isEnglish ? 'Title' : 'Judul',
                border: const OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: _descriptionController,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isEnglish ? 'Instructions' : 'Petunjuk',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            _draftCoverSelector(isEnglish),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _objectiveType,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: isEnglish ? 'Objective' : 'Target aktivitas',
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: 'scan_count',
                  child: Text(
                    isEnglish ? 'Number of scans' : 'Jumlah scan',
                  ),
                ),
                if (_editingDraftId != null &&
                    _objectiveType == 'unique_waste_types')
                  DropdownMenuItem(
                    value: 'unique_waste_types',
                    enabled: false,
                    child: Text(
                      isEnglish
                          ? 'Existing: unique waste categories'
                          : 'Draf lama: kategori sampah unik',
                    ),
                  ),
                DropdownMenuItem(
                  value: 'waste_type_counts',
                  child: Text(
                    isEnglish
                        ? 'Scans by selected waste category'
                        : 'Scan per kategori sampah',
                  ),
                ),
              ],
              onChanged: _isSaving
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _objectiveType = value;
                      });
                    },
            ),
            const SizedBox(height: 12),
            if (_objectiveType == 'waste_type_counts')
              _categoryTargetsEditor(isEnglish, theme)
            else
              TextField(
                controller: _targetController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isEnglish
                      ? 'Target (max ${_objectiveType == 'unique_waste_types' ? 4 : 100})'
                      : 'Target (maks. ${_objectiveType == 'unique_waste_types' ? 4 : 100})',
                  border: const OutlineInputBorder(),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _pickStartDate,
              icon: const Icon(Icons.calendar_month),
              label: Text(
                '${isEnglish ? 'Start date (Monday WIB)' : 'Tanggal mulai (Senin WIB)'}: '
                '${_wibDate(_startDate)}',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _createDraft,
                icon: Icon(
                  _editingDraftId == null
                      ? Icons.save_outlined
                      : Icons.edit_outlined,
                ),
                label: Text(
                  _editingDraftId == null
                      ? (isEnglish ? 'Create draft' : 'Buat draf')
                      : (isEnglish ? 'Save draft' : 'Simpan draf'),
                ),
              ),
            ),
            if (_adminChallenges.isNotEmpty) ...[
              const Divider(height: 28),
              Text(
                isEnglish ? 'Scheduled challenges' : 'Tantangan terjadwal',
                style: theme.textTheme.titleSmall,
              ),
              for (final challenge in _adminChallenges)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(challenge.title),
                  subtitle: Text(
                    '${_challengeTargetSummary(challenge)} • '
                    '${_statusLabel(challenge.status)} • '
                    '${_wibDate(challenge.startsAt)} WIB',
                  ),
                  trailing: _challengeActions(challenge),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _draftCoverSelector(bool isEnglish) {
    final selectedBytes = _selectedCoverBytes;
    final existingBytes = _editingDraftCoverBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: selectedBytes != null
                ? Image.memory(selectedBytes, fit: BoxFit.cover)
                : existingBytes != null
                    ? _coverImage(existingBytes)
                    : Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: const Icon(Icons.image_outlined, size: 44),
                      ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _isSaving ? null : _selectDraftCover,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(
            isEnglish
                ? (existingBytes == null && selectedBytes == null
                    ? 'Add cover'
                    : 'Change cover')
                : (existingBytes == null && selectedBytes == null
                    ? 'Tambah sampul'
                    : 'Ganti sampul'),
          ),
        ),
        Text(
          isEnglish
              ? 'JPEG, compressed to 512 KB maximum.'
              : 'JPEG, dikompres hingga maksimal 512 KB.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _categoryTargetsEditor(bool isEnglish, ThemeData theme) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEnglish
                ? 'Select categories and scan targets'
                : 'Pilih kategori dan jumlah scan',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          for (final wasteType in _wasteTypes)
            Row(
              children: [
                Checkbox(
                  value: _selectedWasteTypes.contains(wasteType),
                  onChanged: _isSaving
                      ? null
                      : (selected) {
                          setState(() {
                            if (selected == true) {
                              _selectedWasteTypes.add(wasteType);
                            } else {
                              _selectedWasteTypes.remove(wasteType);
                            }
                          });
                        },
                ),
                Expanded(child: Text(_wasteTypeLabel(wasteType, isEnglish))),
                if (_selectedWasteTypes.contains(wasteType))
                  SizedBox(
                    width: 112,
                    child: TextField(
                      controller: _categoryTargetControllers[wasteType],
                      keyboardType: TextInputType.number,
                      maxLength: 3,
                      decoration: InputDecoration(
                        labelText: isEnglish ? 'Scans' : 'Scan',
                        border: const OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 4),
          Text(
            isEnglish
                ? 'Combined target across selected categories: 1–100 scans.'
                : 'Jumlah seluruh target kategori: 1–100 scan.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      );

  Widget _challengeCover(Uint8List imageBytes, {required double height}) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: _coverImage(imageBytes),
        ),
      );

  Widget _coverImage(Uint8List imageBytes) => Image.memory(
        imageBytes,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image_outlined, size: 40),
        ),
      );

  Widget _historySection(ThemeData theme) {
    final isEnglish = _isEnglish;
    final cancelledLabel = isEnglish ? 'Cancelled' : 'Dibatalkan';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isEnglish ? 'Your history' : 'Riwayat partisipasi',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_history.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                isEnglish
                    ? 'No participation history yet.'
                    : 'Belum ada riwayat partisipasi.',
              ),
            ),
          )
        else
          for (final entry in _history)
            Card(
              child: ListTile(
                leading: Icon(
                  entry.isCompleted ? Icons.emoji_events : Icons.history,
                  color: theme.colorScheme.primary,
                ),
                title: Text(entry.challenge.title),
                subtitle: Text(
                  [
                    if (entry.challenge.status == 'cancelled') cancelledLabel,
                    '${entry.progress}/${entry.challenge.target}',
                    _wibDate(entry.challenge.startsAt),
                  ].join(' • '),
                ),
                trailing: Text(
                  entry.isCompleted
                      ? '+${entry.pointsAwarded}'
                      : entry.challenge.status == 'cancelled'
                          ? (isEnglish ? 'Cancelled' : 'Dibatalkan')
                          : (isEnglish ? 'Incomplete' : 'Belum selesai'),
                ),
              ),
            ),
      ],
    );
  }

  Widget _challengeActions(WeeklyChallenge challenge) {
    final isEnglish = _isEnglish;
    final actions = switch (challenge.status) {
      'draft' => <PopupMenuEntry<String>>[
          PopupMenuItem(
            value: 'edit_draft',
            child: Text(isEnglish ? 'Edit draft' : 'Edit draf'),
          ),
          PopupMenuItem(
            value: 'delete_draft',
            child: Text(isEnglish ? 'Delete draft' : 'Hapus draf'),
          ),
          PopupMenuItem(
            value: 'publish',
            child: Text(isEnglish ? 'Publish' : 'Terbitkan'),
          ),
        ],
      'published' => <PopupMenuEntry<String>>[
          PopupMenuItem(
            value: 'edit_cover',
            child: Text(isEnglish ? 'Add/change cover' : 'Tambah/ganti sampul'),
          ),
          PopupMenuItem(
            value: 'edit_text',
            child: Text(
              isEnglish
                  ? 'Correct title/instructions'
                  : 'Koreksi judul/petunjuk',
            ),
          ),
          PopupMenuItem(
            value: 'cancel',
            child: Text(isEnglish ? 'Cancel challenge' : 'Batalkan tantangan'),
          ),
        ],
      _ => const <PopupMenuEntry<String>>[],
    };
    if (actions.isEmpty) {
      return Text(_statusLabel(challenge.status));
    }
    return PopupMenuButton<String>(
      enabled: !_isSaving,
      tooltip: isEnglish ? 'Challenge actions' : 'Aksi tantangan',
      onSelected: (action) {
        switch (action) {
          case 'edit_draft':
            _editDraft(challenge);
            break;
          case 'delete_draft':
            _deleteDraft(challenge);
            break;
          case 'publish':
            _publish(challenge);
            break;
          case 'edit_text':
            _editPublishedText(challenge);
            break;
          case 'edit_cover':
            _uploadPublishedCover(challenge);
            break;
          case 'cancel':
            _cancelPublishedChallenge(challenge);
            break;
        }
      },
      itemBuilder: (context) => actions,
    );
  }

  String _statusLabel(String status) => switch (status) {
        'draft' => _isEnglish ? 'Draft' : 'Draf',
        'published' => _isEnglish ? 'Published' : 'Terbit',
        'expired' => _isEnglish ? 'Expired' : 'Berakhir',
        'cancelled' => _isEnglish ? 'Cancelled' : 'Dibatalkan',
        _ => status,
      };

  String _objectiveLabel(String objectiveType) {
    if (objectiveType == 'unique_waste_types') {
      return _isEnglish ? 'Unique categories' : 'Kategori unik';
    }
    if (objectiveType == 'waste_type_counts') {
      return _isEnglish ? 'Scans by category' : 'Target scan per kategori';
    }
    return _isEnglish ? 'Scans' : 'Scan';
  }

  String _challengeTargetSummary(WeeklyChallenge challenge) {
    if (challenge.objectiveType == 'waste_type_counts') {
      return challenge.categoryTargets.entries
          .map(
            (entry) => _categoryTargetLabel(
              entry.key,
              entry.value,
              null,
              _isEnglish,
            ),
          )
          .join(', ');
    }
    return '${_objectiveLabel(challenge.objectiveType)}: ${challenge.target}';
  }

  String _wasteTypeLabel(String wasteType, bool isEnglish) =>
      switch (wasteType) {
        'Organik' => isEnglish ? 'Organic' : 'Organik',
        'Anorganik' => isEnglish ? 'Non-organic' : 'Anorganik',
        'B3' => 'B3',
        'Lainnya' => isEnglish ? 'Other' : 'Lainnya',
        _ => wasteType,
      };

  String _categoryTargetLabel(
    String wasteType,
    int target,
    int? progress,
    bool isEnglish,
  ) {
    final progressLabel = progress == null ? '$target' : '$progress/$target';
    return '${_wasteTypeLabel(wasteType, isEnglish)} $progressLabel';
  }

  String _wibDate(DateTime value) {
    final date = value.toUtc().add(const Duration(hours: 7));
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}
