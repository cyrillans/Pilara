import 'package:flutter/material.dart';

import '../services/app_preferences.dart';
import '../services/agenda_reminder_service.dart';
import '../services/pilara_api.dart';

class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key});

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  DateTime _displayedMonth =
      DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDate;
  List<AgendaItem> _items = [];
  bool _isLoading = true;
  bool _notificationPermissionDenied = false;
  String? _loadError;
  String? _reminderError;

  @override
  void initState() {
    super.initState();
    _loadAgenda();
  }

  Future<void> _loadAgenda() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _reminderError = null;
    });
    try {
      final items = await PilaraApi.instance.agendaItems();
      final hasUpcomingReminders = items.any((item) {
        final reminder = item.reminderMinutesBefore;
        return reminder != null &&
            item.startsAt
                .subtract(Duration(minutes: reminder))
                .isAfter(DateTime.now());
      });
      var canSchedule = AppPreferences.instance.notificationsEnabled;
      if (hasUpcomingReminders && canSchedule) {
        try {
          canSchedule =
              await AgendaReminderService.instance.requestPermission();
        } catch (error) {
          canSchedule = false;
          _reminderError = error.toString();
        }
      }
      try {
        await AgendaReminderService.instance.sync(
          items,
          canSchedule: canSchedule,
        );
      } catch (error) {
        _reminderError = error.toString();
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _notificationPermissionDenied =
            AppPreferences.instance.notificationsEnabled &&
                hasUpcomingReminders &&
                !canSchedule;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
  }

  List<AgendaItem> get _visibleItems {
    final items = _items.where((item) {
      final date = item.startsAt;
      final sameMonth = date.year == _displayedMonth.year &&
          date.month == _displayedMonth.month;
      if (!sameMonth) return false;
      if (_selectedDate == null) return true;
      return date.year == _selectedDate!.year &&
          date.month == _selectedDate!.month &&
          date.day == _selectedDate!.day;
    }).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return items;
  }

  void _changeMonth(int offset) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + offset,
      );
      _selectedDate = null;
    });
  }

  Future<void> _showEditor([AgendaItem? item]) async {
    final draft = await showModalBottomSheet<_AgendaDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _AgendaForm(item: item),
    );
    if (draft == null) return;

    try {
      if (item == null) {
        await PilaraApi.instance.createAgendaItem(
          title: draft.title,
          description: draft.description,
          startsAt: draft.startsAt,
          reminderMinutesBefore: draft.reminderMinutesBefore,
        );
      } else {
        await PilaraApi.instance.updateAgendaItem(
          id: item.id,
          title: draft.title,
          description: draft.description,
          startsAt: draft.startsAt,
          reminderMinutesBefore: draft.reminderMinutesBefore,
        );
      }
      await _loadAgenda();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _deleteItem(AgendaItem item) async {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEnglish ? 'Delete schedule?' : 'Hapus jadwal?'),
        content: Text(
          isEnglish
              ? 'This schedule and its reminder will be removed.'
              : 'Jadwal dan pengingatnya akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(isEnglish ? 'Cancel' : 'Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isEnglish ? 'Delete' : 'Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PilaraApi.instance.deleteAgendaItem(item.id);
      await _loadAgenda();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'Agenda' : 'Agenda'),
        actions: [
          IconButton(
            onPressed: _loadAgenda,
            tooltip: isEnglish ? 'Refresh' : 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditor(),
        icon: const Icon(Icons.add),
        label: Text(isEnglish ? 'Schedule' : 'Jadwalkan'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? _ErrorState(
                  message: _loadError!,
                  onRetry: _loadAgenda,
                  isEnglish: isEnglish,
                )
              : RefreshIndicator(
                  onRefresh: _loadAgenda,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      if (_notificationPermissionDenied)
                        _Notice(
                          message: isEnglish
                              ? 'Notifications are disabled. Schedules are saved, but reminders will not appear on this device.'
                              : 'Izin notifikasi belum aktif. Jadwal tetap tersimpan, tetapi pengingat tidak akan muncul di perangkat ini.',
                        ),
                      if (_reminderError != null)
                        _Notice(
                          message: isEnglish
                              ? 'Could not synchronize reminders: $_reminderError'
                              : 'Pengingat gagal disinkronkan: $_reminderError',
                        ),
                      _buildCalendar(isEnglish),
                      const SizedBox(height: 18),
                      Text(
                        _selectedDate == null
                            ? (isEnglish
                                ? 'Schedules this month'
                                : 'Jadwal bulan ini')
                            : MaterialLocalizations.of(context)
                                .formatMediumDate(_selectedDate!),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      if (_visibleItems.isEmpty)
                        _EmptyAgenda(isEnglish: isEnglish)
                      else
                        ..._visibleItems.map(_buildAgendaItem),
                    ],
                  ),
                ),
    );
  }

  Widget _buildCalendar(bool isEnglish) {
    final monthName =
        MaterialLocalizations.of(context).formatMonthYear(_displayedMonth);
    final firstWeekday = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    ).weekday;
    final daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final cellCount = ((firstWeekday - 1 + daysInMonth + 6) ~/ 7) * 7;
    final weekdayLabels = isEnglish
        ? const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
        : const ['S', 'S', 'R', 'K', 'J', 'S', 'M'];
    final daysWithItems = _items
        .where(
          (item) =>
              item.startsAt.year == _displayedMonth.year &&
              item.startsAt.month == _displayedMonth.month,
        )
        .map((item) => item.startsAt.day)
        .toSet();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                  tooltip: isEnglish ? 'Previous month' : 'Bulan sebelumnya',
                ),
                Expanded(
                  child: Text(
                    monthName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right),
                  tooltip: isEnglish ? 'Next month' : 'Bulan berikutnya',
                ),
              ],
            ),
            Row(
              children: [
                for (final day in weekdayLabels)
                  Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cellCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisExtent: 42,
              ),
              itemBuilder: (context, index) {
                final day = index - firstWeekday + 2;
                if (day < 1 || day > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date =
                    DateTime(_displayedMonth.year, _displayedMonth.month, day);
                final selected = _selectedDate != null &&
                    date.year == _selectedDate!.year &&
                    date.month == _selectedDate!.month &&
                    date.day == _selectedDate!.day;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _selectedDate = date),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: selected
                            ? BoxDecoration(
                                color: Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                              )
                            : null,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            color: selected
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                          ),
                        ),
                      ),
                      if (daysWithItems.contains(day))
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            if (_selectedDate != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _selectedDate = null),
                  child: Text(
                      isEnglish ? 'Show whole month' : 'Tampilkan sebulan'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgendaItem(AgendaItem item) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(item.startsAt),
    );
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.event_note_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(item.title),
        subtitle: Text(
          '${localizations.formatMediumDate(item.startsAt)} • $time'
          '${item.description.isEmpty ? '' : '\n${item.description}'}'
          '${item.reminderMinutesBefore == null ? '' : '\n${isEnglish ? 'Reminder' : 'Pengingat'}: ${_formatReminder(item.reminderMinutesBefore!, isEnglish)}'}',
        ),
        isThreeLine:
            item.description.isNotEmpty || item.reminderMinutesBefore != null,
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            if (action == 'edit') _showEditor(item);
            if (action == 'delete') _deleteItem(item);
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'edit',
              child: Text(isEnglish ? 'Edit' : 'Ubah'),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(isEnglish ? 'Delete' : 'Hapus'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatReminder(int minutes, bool isEnglish) {
    if (minutes == 0) return isEnglish ? 'At start time' : 'Saat mulai';
    if (minutes < 60) {
      return isEnglish ? '$minutes min before' : '$minutes menit sebelumnya';
    }
    if (minutes < 1440) {
      final hours = minutes ~/ 60;
      return isEnglish ? '$hours hr before' : '$hours jam sebelumnya';
    }
    final days = minutes ~/ 1440;
    return isEnglish ? '$days day(s) before' : '$days hari sebelumnya';
  }
}

class _AgendaDraft {
  const _AgendaDraft({
    required this.title,
    required this.description,
    required this.startsAt,
    required this.reminderMinutesBefore,
  });

  final String title;
  final String description;
  final DateTime startsAt;
  final int? reminderMinutesBefore;
}

class _AgendaForm extends StatefulWidget {
  const _AgendaForm({this.item});

  final AgendaItem? item;

  @override
  State<_AgendaForm> createState() => _AgendaFormState();
}

class _AgendaFormState extends State<_AgendaForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late DateTime _startsAt;
  late String _reminderSelection;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _titleController = TextEditingController(text: item?.title ?? '');
    _descriptionController =
        TextEditingController(text: item?.description ?? '');
    _startsAt = item?.startsAt ?? DateTime.now().add(const Duration(hours: 1));
    _reminderSelection = item?.reminderMinutesBefore?.toString() ?? 'none';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startsAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _startsAt = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _startsAt.hour,
        _startsAt.minute,
      );
    });
  }

  Future<void> _chooseTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _startsAt = DateTime(
        _startsAt.year,
        _startsAt.month,
        _startsAt.day,
        selected.hour,
        selected.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final reminderMinutes =
        _reminderSelection == 'none' ? null : int.parse(_reminderSelection);
    if (reminderMinutes != null &&
        !_startsAt
            .subtract(Duration(minutes: reminderMinutes))
            .isAfter(DateTime.now())) {
      final isEnglish = Localizations.localeOf(context).languageCode == 'en';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEnglish
                ? 'This reminder time has already passed. Choose a later time or disable the reminder.'
                : 'Waktu pengingat sudah lewat. Pilih waktu yang lebih dekat atau matikan pengingat.',
          ),
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      _AgendaDraft(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        startsAt: _startsAt,
        reminderMinutesBefore: reminderMinutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final localizations = MaterialLocalizations.of(context);
    final reminders = <String, String>{
      'none': isEnglish ? 'No reminder' : 'Tanpa pengingat',
      '0': isEnglish ? 'At start time' : 'Saat jadwal dimulai',
      '5': isEnglish ? '5 minutes before' : '5 menit sebelumnya',
      '10': isEnglish ? '10 minutes before' : '10 menit sebelumnya',
      '30': isEnglish ? '30 minutes before' : '30 menit sebelumnya',
      '60': isEnglish ? '1 hour before' : '1 jam sebelumnya',
      '1440': isEnglish ? '1 day before' : '1 hari sebelumnya',
      '10080': isEnglish ? '1 week before' : '1 minggu sebelumnya',
    };
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                widget.item == null
                    ? (isEnglish ? 'New schedule' : 'Jadwal baru')
                    : (isEnglish ? 'Edit schedule' : 'Ubah jadwal'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: isEnglish ? 'Title' : 'Judul',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? (isEnglish ? 'Title is required.' : 'Judul wajib diisi.')
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isEnglish
                      ? 'Description (optional)'
                      : 'Deskripsi (opsional)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _chooseDate,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(localizations.formatMediumDate(_startsAt)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _chooseTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(
                      localizations.formatTimeOfDay(
                        TimeOfDay.fromDateTime(_startsAt),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _reminderSelection,
                decoration: InputDecoration(
                  labelText: isEnglish ? 'Reminder' : 'Pengingat',
                  border: const OutlineInputBorder(),
                ),
                items: reminders.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _reminderSelection = value);
                  }
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                child: Text(isEnglish ? 'Save schedule' : 'Simpan jadwal'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
    required this.isEnglish,
  });

  final String message;
  final VoidCallback onRetry;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              child: Text(isEnglish ? 'Try again' : 'Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAgenda extends StatelessWidget {
  const _EmptyAgenda({required this.isEnglish});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          const Icon(Icons.event_available_outlined, size: 44),
          const SizedBox(height: 10),
          Text(
            isEnglish ? 'No schedules for this selection' : 'Belum ada jadwal',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message),
      ),
    );
  }
}
