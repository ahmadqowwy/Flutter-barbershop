import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/models/owner_management_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_management_widgets.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

class OwnerServicesScreen extends StatefulWidget {
  const OwnerServicesScreen({
    required this.authService,
    this.onSessionExpired,
    super.key,
  });

  final AuthService authService;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerServicesScreen> createState() => _OwnerServicesScreenState();
}

class _OwnerServicesScreenState extends State<OwnerServicesScreen> {
  late Future<({List<OwnerBarbershop> shops, List<OwnerServiceItem> services})>
  _future;
  int? _selectedShopId;
  bool _isSaving = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<({List<OwnerBarbershop> shops, List<OwnerServiceItem> services})>
  _load() async {
    try {
      final shops = await widget.authService.fetchOwnerBarbershops();
      final shopId = _selectedShopId ?? (shops.isEmpty ? null : shops.first.id);
      if (shopId == null) {
        return (shops: shops, services: const <OwnerServiceItem>[]);
      }
      final services = await widget.authService.fetchOwnerServices(shopId);
      return (shops: shops, services: services);
    } on ApiException catch (error) {
      _notifySessionExpired(error);
      rethrow;
    }
  }

  void _notifySessionExpired(ApiException error) {
    if ((error.statusCode == 401 || error.statusCode == 403) &&
        widget.onSessionExpired != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onSessionExpired!(
            'Sesi Owner telah berakhir. Silakan login kembali.',
          );
        }
      });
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
      _notifySessionExpired(error);
      if (mounted) {
        setState(() => _actionError = '$failureLabel: ${error.message}');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addService(int shopId) async {
    final input = await _showServiceForm(context);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.createOwnerService(
        barbershopId: shopId,
        name: input.name,
        price: input.price,
        duration: input.duration,
        description: input.description,
        photo: input.photo,
        isAvailable: input.isAvailable,
      );
    }, 'Layanan gagal ditambahkan');
  }

  Future<void> _editService(int shopId, OwnerServiceItem service) async {
    final input = await _showServiceForm(context, service: service);
    if (input == null || !mounted) return;
    await _runMutation(() async {
      await widget.authService.updateOwnerService(
        barbershopId: shopId,
        serviceId: service.id,
        name: input.name,
        price: input.price,
        duration: input.duration,
        description: input.description,
        photo: input.photo,
        isAvailable: input.isAvailable,
      );
    }, 'Layanan gagal diperbarui');
  }

  Future<void> _deleteService(int shopId, OwnerServiceItem service) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus layanan?',
      message:
          '“${service.name}” akan dihapus dari barbershop ini. '
          'Reservasi yang terkait juga akan ikut terhapus.',
      confirmLabel: 'Hapus',
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      () => widget.authService.deleteOwnerService(
        barbershopId: shopId,
        serviceId: service.id,
      ),
      'Layanan gagal dihapus',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Kelola Layanan'),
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
              ({List<OwnerBarbershop> shops, List<OwnerServiceItem> services})
            >(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return OwnerEmptyState(
                    icon: Icons.cloud_off_outlined,
                    message: 'Data layanan gagal dimuat.\n${snapshot.error}',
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
                    const SizedBox(height: 16),
                    if (data.services.isEmpty)
                      OwnerEmptyState(
                        icon: Icons.content_cut_rounded,
                        message:
                            'Belum ada layanan di ${shop.name}. '
                            'Tambahkan layanan pertama untuk barbershop ini.',
                        action: FilledButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _addService(shop.id),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Tambah layanan'),
                        ),
                      )
                    else
                      ...data.services.map(
                        (service) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: Icon(
                              service.isAvailable
                                  ? Icons.content_cut_rounded
                                  : Icons.block_rounded,
                              color: AppColors.accent,
                            ),
                            title: Text(
                              service.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                formatRupiah(service.price),
                                '${service.duration} menit',
                                if (service.description != null &&
                                    service.description!.trim().isNotEmpty)
                                  service.description!.trim(),
                                service.isAvailable ? 'Aktif' : 'Nonaktif',
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              enabled: !_isSaving,
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _editService(shop.id, service);
                                } else if (action == 'delete') {
                                  _deleteService(shop.id, service);
                                }
                              },
                              itemBuilder: (context) => const [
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
            ({List<OwnerBarbershop> shops, List<OwnerServiceItem> services})
          >(
            future: _future,
            builder: (context, snapshot) {
              final shops = snapshot.data?.shops ?? const <OwnerBarbershop>[];
              if (shops.isEmpty) {
                return const SizedBox.shrink();
              }
              final shopId = _selectedShopId ?? shops.first.id;
              return FloatingActionButton.extended(
                onPressed: _isSaving ? null : () => _addService(shopId),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah layanan'),
              );
            },
          ),
    );
  }
}

class _ServiceInput {
  const _ServiceInput({
    required this.name,
    required this.price,
    required this.duration,
    required this.description,
    required this.photo,
    required this.isAvailable,
  });

  final String name;
  final double price;
  final int duration;
  final String? description;
  final String? photo;
  final bool isAvailable;
}

Future<_ServiceInput?> _showServiceForm(
  BuildContext context, {
  OwnerServiceItem? service,
}) {
  return showDialog<_ServiceInput>(
    context: context,
    builder: (context) => _ServiceForm(service: service),
  );
}

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({this.service});

  final OwnerServiceItem? service;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.service?.name,
  );
  late final _priceController = TextEditingController(
    text: widget.service == null
        ? ''
        : widget.service!.price.round().toString(),
  );
  late final _durationController = TextEditingController(
    text: widget.service?.duration.toString() ?? '30',
  );
  late final _descriptionController = TextEditingController(
    text: widget.service?.description,
  );
  late final _photoController = TextEditingController(
    text: widget.service?.photo,
  );
  late bool _isAvailable = widget.service?.isAvailable ?? true;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    _photoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.service == null ? 'Tambah layanan' : 'Ubah layanan'),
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
                    labelText: 'Nama layanan',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Nama layanan wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Harga (Rp)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = num.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed < 0) {
                      return 'Harga harus berupa angka 0 atau lebih.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Durasi (menit)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = int.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed < 1) {
                      return 'Durasi minimal 1 menit.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _photoController,
                  decoration: const InputDecoration(
                    labelText: 'URL/path foto (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Layanan aktif'),
                  value: _isAvailable,
                  onChanged: (value) => setState(() => _isAvailable = value),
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
              _ServiceInput(
                name: _nameController.text,
                price: num.parse(_priceController.text.trim()).toDouble(),
                duration: int.parse(_durationController.text.trim()),
                description: _descriptionController.text,
                photo: _photoController.text,
                isAvailable: _isAvailable,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
