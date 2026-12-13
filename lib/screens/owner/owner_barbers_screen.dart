import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/models/owner_management_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_barber_schedules_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_management_widgets.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

class OwnerBarbersScreen extends StatefulWidget {
  const OwnerBarbersScreen({
    required this.authService,
    this.onSessionExpired,
    super.key,
  });

  final AuthService authService;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerBarbersScreen> createState() => _OwnerBarbersScreenState();
}

class _OwnerBarbersScreenState extends State<OwnerBarbersScreen> {
  late Future<({List<OwnerBarbershop> shops, List<OwnerBarberItem> barbers})>
  _future;
  int? _selectedShopId;
  bool _isSaving = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<({List<OwnerBarbershop> shops, List<OwnerBarberItem> barbers})>
  _load() async {
    try {
      final shops = await widget.authService.fetchOwnerBarbershops();
      final shopId = _selectedShopId ?? (shops.isEmpty ? null : shops.first.id);
      if (shopId == null) {
        return (shops: shops, barbers: const <OwnerBarberItem>[]);
      }
      final barbers = await widget.authService.fetchOwnerBarbers(shopId);
      return (shops: shops, barbers: barbers);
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
        setState(() => _actionError = '$failureLabel: ${error.message}');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addBarber(int shopId) async {
    final input = await _showBarberForm(context);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.createOwnerBarber(
        barbershopId: shopId,
        name: input.name,
        specialty: input.specialty,
        photo: input.photo,
      );
    }, 'Barber gagal ditambahkan');
  }

  Future<void> _editBarber(int shopId, OwnerBarberItem barber) async {
    final input = await _showBarberForm(context, barber: barber);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.updateOwnerBarber(
        barbershopId: shopId,
        barberId: barber.id,
        name: input.name,
        specialty: input.specialty,
        photo: input.photo,
      );
    }, 'Barber gagal diperbarui');
  }

  Future<void> _deleteBarber(int shopId, OwnerBarberItem barber) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus barber?',
      message:
          '“${barber.name}” beserta jadwal kerjanya akan dihapus. '
          'Reservasi yang terkait juga akan ikut terhapus.',
      confirmLabel: 'Hapus',
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      () => widget.authService.deleteOwnerBarber(
        barbershopId: shopId,
        barberId: barber.id,
      ),
      'Barber gagal dihapus',
    );
  }

  Future<void> _openSchedules(int shopId, OwnerBarberItem barber) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => OwnerBarberSchedulesScreen(
          authService: widget.authService,
          barbershopId: shopId,
          barber: barber,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Kelola Barber'),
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
      body: SafeArea(
        child:
            FutureBuilder<
              ({List<OwnerBarbershop> shops, List<OwnerBarberItem> barbers})
            >(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return OwnerEmptyState(
                    icon: Icons.cloud_off_outlined,
                    message: 'Data barber gagal dimuat.\n${snapshot.error}',
                    action: TextButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba lagi'),
                    ),
                  );
                }

                final data = snapshot.data!;
                if (data.shops.isEmpty) {
                  return const OwnerEmptyState(
                    icon: Icons.storefront_outlined,
                    message:
                        'Belum ada barbershop. Tambahkan barbershop terlebih '
                        'dahulu melalui menu Kelola Barbershop.',
                  );
                }

                final shopId = _selectedShopId ?? data.shops.first.id;
                final shop = data.shops.firstWhere(
                  (candidate) => candidate.id == shopId,
                  orElse: () => data.shops.first,
                );

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    if (_actionError != null)
                      OwnerErrorBanner(message: _actionError!),
                    if (_isSaving) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                    ],
                    OwnerShopPicker(
                      shops: data.shops,
                      selectedShopId: shop.id,
                      onChanged: (id) {
                        setState(() {
                          _selectedShopId = id;
                          _future = _load();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ketuk barber untuk mengelola jadwal kerjanya.',
                      style: TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (data.barbers.isEmpty)
                      OwnerEmptyState(
                        icon: Icons.person_pin_circle_outlined,
                        message:
                            'Belum ada barber di ${shop.name}. '
                            'Tambahkan barber pertama untuk barbershop ini.',
                        action: FilledButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _addBarber(shop.id),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Tambah barber'),
                        ),
                      )
                    else
                      ...data.barbers.map(
                        (barber) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            onTap: _isSaving
                                ? null
                                : () => _openSchedules(shop.id, barber),
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.greenTint,
                              child: Icon(
                                Icons.content_cut_rounded,
                                color: AppColors.accent,
                              ),
                            ),
                            title: Text(
                              barber.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (barber.specialty.trim().isNotEmpty)
                                  barber.specialty.trim(),
                                'Ketuk untuk jadwal kerja',
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              enabled: !_isSaving,
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _editBarber(shop.id, barber);
                                } else if (action == 'delete') {
                                  _deleteBarber(shop.id, barber);
                                } else if (action == 'schedule') {
                                  _openSchedules(shop.id, barber);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'schedule',
                                  child: Text('Jadwal kerja'),
                                ),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Ubah'),
                                ),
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
      floatingActionButton:
          FutureBuilder<
            ({List<OwnerBarbershop> shops, List<OwnerBarberItem> barbers})
          >(
            future: _future,
            builder: (context, snapshot) {
              final shops = snapshot.data?.shops ?? const <OwnerBarbershop>[];
              if (shops.isEmpty) return const SizedBox.shrink();
              final shopId = _selectedShopId ?? shops.first.id;
              return FloatingActionButton.extended(
                onPressed: _isSaving ? null : () => _addBarber(shopId),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah barber'),
              );
            },
          ),
    );
  }
}

class _BarberInput {
  const _BarberInput({
    required this.name,
    required this.specialty,
    required this.photo,
  });

  final String name;
  final String specialty;
  final String? photo;
}

Future<_BarberInput?> _showBarberForm(
  BuildContext context, {
  OwnerBarberItem? barber,
}) {
  return showDialog<_BarberInput>(
    context: context,
    builder: (context) => _BarberForm(barber: barber),
  );
}

class _BarberForm extends StatefulWidget {
  const _BarberForm({this.barber});

  final OwnerBarberItem? barber;

  @override
  State<_BarberForm> createState() => _BarberFormState();
}

class _BarberFormState extends State<_BarberForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.barber?.name);
  late final _specialtyController = TextEditingController(
    text: widget.barber?.specialty,
  );
  late final _photoController = TextEditingController(
    text: widget.barber?.photo,
  );

  @override
  void dispose() {
    _nameController.dispose();
    _specialtyController.dispose();
    _photoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.barber == null ? 'Tambah barber' : 'Ubah barber'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama barber',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Nama barber wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _specialtyController,
                  decoration: const InputDecoration(
                    labelText: 'Spesialisasi',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Spesialisasi wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _photoController,
                  decoration: const InputDecoration(
                    labelText: 'URL/path foto (opsional)',
                    border: OutlineInputBorder(),
                  ),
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
              _BarberInput(
                name: _nameController.text,
                specialty: _specialtyController.text,
                photo: _photoController.text,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
