import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

class OwnerBarbershopsScreen extends StatefulWidget {
  const OwnerBarbershopsScreen({required this.authService, super.key});

  final AuthService authService;

  @override
  State<OwnerBarbershopsScreen> createState() => _OwnerBarbershopsScreenState();
}

class _OwnerBarbershopsScreenState extends State<OwnerBarbershopsScreen> {
  late Future<List<OwnerBarbershop>> _barbershopsFuture;
  String? _actionError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _barbershopsFuture = widget.authService.fetchOwnerBarbershops();
  }

  void _reload() {
    setState(() {
      _barbershopsFuture = widget.authService.fetchOwnerBarbershops();
      _actionError = null;
    });
  }

  Future<void> _addBarbershop() async {
    final input = await _showBarbershopForm(context);
    if (input == null || !mounted) return;
    setState(() {
      _isSaving = true;
      _actionError = null;
    });
    try {
      await widget.authService.createOwnerBarbershop(
        name: input.name,
        description: input.description,
        city: input.city,
        province: input.province,
        openTime: input.openTime,
        closeTime: input.closeTime,
      );
      if (mounted) _reload();
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _actionError =
              'Barbershop gagal ditambahkan: '
              '${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _editBarbershop(OwnerBarbershop shop) async {
    final input = await _showBarbershopForm(context, shop: shop);
    if (input == null || !mounted) return;
    setState(() {
      _isSaving = true;
      _actionError = null;
    });
    try {
      await widget.authService.updateOwnerBarbershop(
        id: shop.id,
        name: input.name,
        description: input.description,
        city: input.city,
        province: input.province,
        openTime: input.openTime,
        closeTime: input.closeTime,
      );
      if (mounted) _reload();
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _actionError =
              'Barbershop gagal diperbarui: '
              '${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteBarbershop(OwnerBarbershop shop) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus barbershop?'),
        content: Text(
          '“${shop.name}” akan dinonaktifkan dari daftar usaha Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isSaving = true;
      _actionError = null;
    });
    try {
      await widget.authService.deleteOwnerBarbershop(shop.id);
      if (mounted) _reload();
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _actionError =
              'Barbershop gagal dihapus: '
              '${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Kelola Barbershop'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _reload,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSaving ? null : _addBarbershop,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<OwnerBarbershop>>(
          future: _barbershopsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _EmptyState(
                icon: Icons.cloud_off_outlined,
                message: 'Data barbershop gagal dimuat.\n${snapshot.error}',
                action: TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Coba lagi'),
                ),
              );
            }

            final shops = snapshot.data ?? const <OwnerBarbershop>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (_actionError != null) _ErrorBanner(message: _actionError!),
                if (_isSaving) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                ],
                if (shops.isEmpty)
                  _EmptyState(
                    icon: Icons.storefront_outlined,
                    message:
                        'Belum ada barbershop. Tambahkan usaha pertama '
                        'untuk mulai mengelolanya.',
                    action: FilledButton.icon(
                      onPressed: _isSaving ? null : _addBarbershop,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah barbershop'),
                    ),
                  )
                else
                  ...shops.map(
                    (shop) => _BarbershopCard(
                      shop: shop,
                      onEdit: _isSaving ? null : () => _editBarbershop(shop),
                      onDelete: _isSaving
                          ? null
                          : () => _deleteBarbershop(shop),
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

class _BarbershopCard extends StatelessWidget {
  const _BarbershopCard({
    required this.shop,
    required this.onEdit,
    required this.onDelete,
  });

  final OwnerBarbershop shop;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final address = [
      shop.city,
      shop.province,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront_outlined, color: AppColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    shop.name,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  enabled: onEdit != null && onDelete != null,
                  onSelected: (action) {
                    if (action == 'edit') onEdit?.call();
                    if (action == 'delete') onDelete?.call();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ],
            ),
            if (shop.description != null &&
                shop.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(shop.description!),
            ],
            if (address.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(address, style: const TextStyle(color: AppColors.mutedText)),
            ],
            if (shop.openTime != null || shop.closeTime != null) ...[
              const SizedBox(height: 6),
              Text(
                'Jam usaha: ${shop.openTime ?? '-'}–${shop.closeTime ?? '-'}',
                style: const TextStyle(color: AppColors.mutedText),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 52, color: AppColors.accent),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: Color(0xFF9B1C1C))),
    );
  }
}

Future<_BarbershopInput?> _showBarbershopForm(
  BuildContext context, {
  OwnerBarbershop? shop,
}) {
  return showDialog<_BarbershopInput>(
    context: context,
    builder: (context) => _BarbershopForm(shop: shop),
  );
}

class _BarbershopForm extends StatefulWidget {
  const _BarbershopForm({this.shop});

  final OwnerBarbershop? shop;

  @override
  State<_BarbershopForm> createState() => _BarbershopFormState();
}

class _BarbershopFormState extends State<_BarbershopForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.shop?.name);
  late final _descriptionController = TextEditingController(
    text: widget.shop?.description,
  );
  late final _cityController = TextEditingController(text: widget.shop?.city);
  late final _provinceController = TextEditingController(
    text: widget.shop?.province,
  );
  late final _openController = TextEditingController(
    text: _timeValue(widget.shop?.openTime) ?? '09:00',
  );
  late final _closeController = TextEditingController(
    text: _timeValue(widget.shop?.closeTime) ?? '18:00',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _cityController.dispose();
    _provinceController.dispose();
    _openController.dispose();
    _closeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.shop == null ? 'Tambah barbershop' : 'Ubah barbershop',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_nameController, 'Nama barbershop'),
                _field(
                  _descriptionController,
                  'Deskripsi (opsional)',
                  required: false,
                  maxLines: 2,
                ),
                _field(_cityController, 'Kota'),
                _field(_provinceController, 'Provinsi'),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _openController,
                        'Buka (HH:mm)',
                        keyboardType: TextInputType.datetime,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        _closeController,
                        'Tutup (HH:mm)',
                        keyboardType: TextInputType.datetime,
                      ),
                    ),
                  ],
                ),
                const Text(
                  'Jam mengikuti format 24 jam, misalnya 09:00.',
                  style: TextStyle(color: AppColors.mutedText, fontSize: 12),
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
              _BarbershopInput(
                name: _nameController.text,
                description: _descriptionController.text,
                city: _cityController.text,
                province: _provinceController.text,
                openTime: _openController.text,
                closeTime: _closeController.text,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (required && (value == null || value.trim().isEmpty)) {
            return '$label wajib diisi.';
          }
          if (keyboardType == TextInputType.datetime &&
              value != null &&
              !RegExp(r'^\d{2}:\d{2}$').hasMatch(value.trim())) {
            return 'Gunakan format HH:mm.';
          }
          return null;
        },
      ),
    );
  }
}

class _BarbershopInput {
  const _BarbershopInput({
    required this.name,
    required this.description,
    required this.city,
    required this.province,
    required this.openTime,
    required this.closeTime,
  });

  final String name;
  final String description;
  final String city;
  final String province;
  final String openTime;
  final String closeTime;
}

String? _timeValue(String? value) {
  if (value == null || value.length < 5) return null;
  return value.substring(0, 5);
}
