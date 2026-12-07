import 'package:flutter/material.dart';

import '../services/pilara_api.dart';

class WeeklyChallengeScreen extends StatefulWidget {
  const WeeklyChallengeScreen({super.key, this.api});

  final PilaraApi? api;

  @override
  State<WeeklyChallengeScreen> createState() => _WeeklyChallengeScreenState();
}

class _WeeklyChallengeScreenState extends State<WeeklyChallengeScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _targetController = TextEditingController(text: '3');
  WeeklyChallengeSnapshot? _snapshot;
  List<WeeklyChallengeHistoryEntry> _history = [];
  List<WeeklyChallenge> _adminChallenges = [];
  bool _isAdmin = false;
  bool _isLoading = true;
  bool _isSaving = false;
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
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final target = int.tryParse(_targetController.text);
    final maxTarget = _objectiveType == 'unique_waste_types' ? 4 : 100;
    if (title.isEmpty || description.isEmpty || target == null || target < 1) {
      _showMessage(
        _isEnglish
            ? 'Enter a title, instructions, and a valid target.'
            : 'Isi judul, petunjuk, dan target yang valid.',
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
      await _api.createWeeklyChallenge(
        title: title,
        description: description,
        objectiveType: _objectiveType,
        target: target,
        startDate: _startDate,
      );
      _titleController.clear();
      _descriptionController.clear();
      _showMessage(
        _isEnglish
            ? 'Draft created. Publish it when ready.'
            : 'Draf dibuat. Terbitkan jika sudah siap.',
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: _mondayOf(today),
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
              : RefreshIndicator(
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            DropdownButtonFormField<String>(
              initialValue: _objectiveType,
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
                DropdownMenuItem(
                  value: 'unique_waste_types',
                  child: Text(
                    isEnglish
                        ? 'Unique waste categories'
                        : 'Kategori sampah unik',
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
                icon: const Icon(Icons.save_outlined),
                label: Text(isEnglish ? 'Create draft' : 'Buat draf'),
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
                    '${challenge.status} • ${_wibDate(challenge.startsAt)} WIB',
                  ),
                  trailing: challenge.status == 'draft'
                      ? TextButton(
                          onPressed:
                              _isSaving ? null : () => _publish(challenge),
                          child: Text(isEnglish ? 'Publish' : 'Terbitkan'),
                        )
                      : null,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _historySection(ThemeData theme) {
    final isEnglish = _isEnglish;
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
                  '${entry.progress}/${entry.challenge.target} • '
                  '${_wibDate(entry.challenge.startsAt)}',
                ),
                trailing: Text(
                  entry.isCompleted
                      ? '+${entry.pointsAwarded}'
                      : (isEnglish ? 'Incomplete' : 'Belum selesai'),
                ),
              ),
            ),
      ],
    );
  }

  String _objectiveLabel(String objectiveType) {
    if (objectiveType == 'unique_waste_types') {
      return _isEnglish ? 'Unique categories' : 'Kategori unik';
    }
    return _isEnglish ? 'Scans' : 'Scan';
  }

  String _wibDate(DateTime value) {
    final date = value.toUtc().add(const Duration(hours: 7));
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}
