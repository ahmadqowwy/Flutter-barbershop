import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/owner_management_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_management_widgets.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

class OwnerBarberSchedulesScreen extends StatefulWidget {
  const OwnerBarberSchedulesScreen({
    required this.authService,
    required this.barbershopId,
    required this.barber,
    this.onSessionExpired,
    super.key,
  });

  final AuthService authService;
  final int barbershopId;
  final OwnerBarberItem barber;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerBarberSchedulesScreen> createState() =>
      _OwnerBarberSchedulesScreenState();
}

class _OwnerBarberSchedulesScreenState
    extends State<OwnerBarberSchedulesScreen> {
  late Future<List<OwnerBarberScheduleItem>> _future;
  bool _isSaving = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<OwnerBarberScheduleItem>> _load() async {
    try {
      return await widget.authService.fetchOwnerBarberSchedules(
        barbershopId: widget.barbershopId,
        barberId: widget.barber.id,
      );
    } on ApiException catch (error) {
      notifySessionExpired(error, widget.onSessionExpired, mounted);
      rethrow;
    }
  }

  void _reload() {
    setState(() {
      _future = _load();
      _actionError = null;
    });
  }

  Future<void> _runMutation(
    Future<void> Function() action,
    String failureLabel,
  ) async {
    setState(() {
      _isSaving = true;
      _actionError = null;
    });
    try {
      await action();
      if (mounted) _reload();
    } on ApiException catch (error) {
      notifySessionExpired(error, widget.onSessionExpired, mounted);
      if (mounted) {
        final validation = error.validationErrors.values
            .expand((messages) => messages)
            .join(' ');
        setState(
          () => _actionError =
              '$failureLabel: ${validation.isNotEmpty ? validation : error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addSchedule() async {
    final input = await _showScheduleForm(context);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.createOwnerBarberSchedule(
        barbershopId: widget.barbershopId,
        barberId: widget.barber.id,
        day: input.day,
        startTime: input.startTime,
        endTime: input.endTime,
        status: input.status,
      );
    }, 'Jadwal gagal ditambahkan');
  }

  Future<void> _editSchedule(OwnerBarberScheduleItem schedule) async {
    final input = await _showScheduleForm(context, schedule: schedule);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.updateOwnerBarberSchedule(
        barbershopId: widget.barbershopId,
        barberId: widget.barber.id,
        scheduleId: schedule.id,
        day: input.day,
        startTime: input.startTime,
        endTime: input.endTime,
        status: input.status,
      );
    }, 'Jadwal gagal diperbarui');
  }

  Future<void> _deleteSchedule(OwnerBarberScheduleItem schedule) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus jadwal?',
      message:
          'Jadwal ${schedule.day} ${schedule.startTime}–${schedule.endTime} '
          'untuk ${widget.barber.name} akan dihapus.',
      confirmLabel: 'Hapus',
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      () => widget.authService.deleteOwnerBarberSchedule(
        barbershopId: widget.barbershopId,
        barberId: widget.barber.id,
        scheduleId: schedule.id,
      ),
      'Jadwal gagal dihapus',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text('Jadwal ${widget.barber.name}'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isSaving ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSaving ? null : _addSchedule,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah jadwal'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<OwnerBarberScheduleItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return OwnerEmptyState(
                icon: Icons.cloud_off_outlined,
                message: 'Jadwal barber gagal dimuat.\n${snapshot.error}',
                action: TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Coba lagi'),
                ),
              );
            }

            final schedules = snapshot.data ?? const [];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (_actionError != null)
                  OwnerErrorBanner(message: _actionError!),
                if (_isSaving) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                ],
                if (schedules.isEmpty)
                  OwnerEmptyState(
                    icon: Icons.schedule_rounded,
                    message:
                        'Belum ada jadwal kerja untuk ${widget.barber.name}. '
                        'Tambahkan jadwal agar pelanggan dapat memesan.',
                    action: FilledButton.icon(
                      onPressed: _isSaving ? null : _addSchedule,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah jadwal'),
                    ),
                  )
                else
                  ...schedules.map(
                    (schedule) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: Icon(
                          schedule.status
                              ? Icons.schedule_rounded
                              : Icons.schedule_outlined,
                          color: schedule.status
                              ? AppColors.accent
                              : AppColors.mutedText,
                        ),
                        title: Text(
                          '${schedule.day} · ${schedule.startTime}–${schedule.endTime}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(schedule.status ? 'Aktif' : 'Nonaktif'),
                        trailing: PopupMenuButton<String>(
                          enabled: !_isSaving,
                          onSelected: (action) {
                            if (action == 'edit') {
                              _editSchedule(schedule);
                            } else if (action == 'delete') {
                              _deleteSchedule(schedule);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Ubah')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ScheduleInput {
  const _ScheduleInput({
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.status,
  });

  final String day;
  final String startTime;
  final String endTime;
  final bool status;
}

Future<_ScheduleInput?> _showScheduleForm(
  BuildContext context, {
  OwnerBarberScheduleItem? schedule,
}) {
  return showDialog<_ScheduleInput>(
    context: context,
    builder: (context) => _ScheduleForm(schedule: schedule),
  );
}

class _ScheduleForm extends StatefulWidget {
  const _ScheduleForm({this.schedule});

  final OwnerBarberScheduleItem? schedule;

  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  final _formKey = GlobalKey<FormState>();
  late String _day = widget.schedule?.day ?? 'Senin';
  late final _startController = TextEditingController(
    text: widget.schedule?.startTime ?? '09:00',
  );
  late final _endController = TextEditingController(
    text: widget.schedule?.endTime ?? '17:00',
  );
  late bool _status = widget.schedule?.status ?? true;

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  String? _timeError(String? value) {
    if (value == null ||
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value.trim())) {
      return 'Gunakan format HH:mm (24 jam).';
    }
    return null;
  }

  int _toMinutes(String value) {
    final parts = value.trim().split(':');
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.schedule == null ? 'Tambah jadwal' : 'Ubah jadwal'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _days.contains(_day) ? _day : 'Senin',
                  decoration: const InputDecoration(
                    labelText: 'Hari',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final day in _days)
                      DropdownMenuItem(value: day, child: Text(day)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _day = value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _startController,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: 'Mulai (HH:mm)',
                          border: OutlineInputBorder(),
                        ),
                        validator: _timeError,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _endController,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: 'Selesai (HH:mm)',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final formatError = _timeError(value);
                          if (formatError != null) return formatError;
                          if (_toMinutes(value!) <=
                              _toMinutes(_startController.text)) {
                            return 'Jam selesai harus lebih besar dari jam mulai.';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Jadwal aktif'),
                  value: _status,
                  onChanged: (value) => setState(() => _status = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.pop(
              context,
              _ScheduleInput(
                day: _day,
                startTime: _startController.text,
                endTime: _endController.text,
                status: _status,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
