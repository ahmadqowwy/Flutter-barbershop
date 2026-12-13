import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_barbers_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_barbershops_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_bookings_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_services_screen.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({
    required this.session,
    required this.authService,
    required this.onLogout,
    this.onSessionUpdated,
    this.onSessionExpired,
    super.key,
  });

  final OwnerSession session;
  final AuthService authService;
  final VoidCallback onLogout;
  final ValueChanged<OwnerSession>? onSessionUpdated;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late OwnerSession _session = widget.session;
  late Future<List<OwnerBarbershop>> _barbershopsFuture;
  bool _isLoggingOut = false;
  String? _logoutError;

  @override
  void initState() {
    super.initState();
    _barbershopsFuture = _loadBarbershops();
  }

  @override
  void didUpdateWidget(covariant OwnerDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.session != oldWidget.session) {
      _session = widget.session;
    }
  }

  Future<List<OwnerBarbershop>> _loadBarbershops() async {
    try {
      return await widget.authService.fetchOwnerBarbershops();
    } on ApiException catch (error) {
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
      rethrow;
    }
  }

  Future<void> _reloadBarbershops() async {
    final future = _loadBarbershops();
    setState(() {
      _barbershopsFuture = future;
    });
    await future.catchError((_) => const <OwnerBarbershop>[]);
  }

  Future<void> _openManageBarbershops() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            OwnerBarbershopsScreen(authService: widget.authService),
      ),
    );
    if (mounted) {
      await _reloadBarbershops();
    }
  }

  Future<void> _logout() async {
    setState(() {
      _isLoggingOut = true;
      _logoutError = null;
    });
    try {
      await widget.authService.logoutOwner();
      if (mounted) widget.onLogout();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoggingOut = false;
        _logoutError =
            'Logout belum dapat dikonfirmasi server: ${error.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _session.account;
    final ownerName = account.name?.trim();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Dashboard Owner'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoggingOut ? null : _reloadBarbershops,
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton.icon(
            onPressed: _isLoggingOut ? null : _logout,
            icon: _isLoggingOut
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: RefreshIndicator(
              onRefresh: _reloadBarbershops,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  _OwnerProfileCard(
                    name: ownerName == null || ownerName.isEmpty
                        ? 'Owner GoBarber'
                        : ownerName,
                    email: account.email,
                    phone: account.phone,
                    ownerId: account.ownerId,
                    role: account.role,
                  ),
                  if (_logoutError != null) ...[
                    const SizedBox(height: 12),
                    _DashboardMessage(message: _logoutError!, isError: true),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'Ringkasan usaha',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<List<OwnerBarbershop>>(
                    future: _barbershopsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return _DashboardMessage(
                          message:
                              'Data barbershop gagal dimuat: '
                              '${snapshot.error}',
                          isError: true,
                          action: TextButton.icon(
                            onPressed: _reloadBarbershops,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Coba lagi'),
                          ),
                        );
                      }

                      final shops = snapshot.data ?? const <OwnerBarbershop>[];
                      if (shops.isEmpty) {
                        return _DashboardMessage(
                          message:
                              'Akun ini belum memiliki barbershop. '
                              'Tambahkan barbershop untuk mulai mengelola usaha.',
                          icon: Icons.storefront_outlined,
                          action: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: FilledButton.icon(
                              onPressed: _openManageBarbershops,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Tambah Barbershop'),
                            ),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          _SummaryCount(count: shops.length),
                          const SizedBox(height: 8),
                          ...shops.map(
                            (shop) => _ShopSummaryCard(
                              shop: shop,
                              onTap: _openManageBarbershops,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Menu pengelolaan',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ManagementTile(
                    icon: Icons.storefront_outlined,
                    title: 'Kelola Barbershop',
                    subtitle: 'Lihat, tambah, ubah, dan hapus barbershop',
                    onTap: _openManageBarbershops,
                  ),
                  _ManagementTile(
                    icon: Icons.content_cut_rounded,
                    title: 'Kelola Layanan',
                    subtitle: 'Tambah, ubah, dan hapus layanan & harga',
                    onTap: () => _openServices(context),
                  ),
                  _ManagementTile(
                    icon: Icons.person_pin_circle_outlined,
                    title: 'Kelola Barber',
                    subtitle: 'Tambah, ubah, dan hapus barber',
                    onTap: () => _openBarbers(context),
                  ),
                  _ManagementTile(
                    icon: Icons.schedule_rounded,
                    title: 'Kelola Jadwal Barber',
                    subtitle: 'Atur shift & jam kerja setiap barber',
                    onTap: () => _openBarbers(context),
                  ),
                  _ManagementTile(
                    icon: Icons.receipt_long_rounded,
                    title: 'Kelola Reservasi',
                    subtitle: 'Lihat reservasi dan ubah statusnya',
                    onTap: () => _openBookings(context),
                  ),
                  _ManagementTile(
                    icon: Icons.account_circle_outlined,
                    title: 'Profil Owner',
                    subtitle: 'Lihat dan perbarui informasi akun Owner',
                    onTap: () => _openOwnerProfile(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openServices(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => OwnerServicesScreen(
          authService: widget.authService,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
  }

  Future<void> _openBarbers(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => OwnerBarbersScreen(
          authService: widget.authService,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
  }

  Future<void> _openBookings(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => OwnerBookingsScreen(
          authService: widget.authService,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
  }

  Future<void> _openOwnerProfile(BuildContext context) async {
    final updatedSession = await Navigator.of(context).push<OwnerSession>(
      MaterialPageRoute(
        builder: (context) => _OwnerProfileScreen(
          session: _session,
          authService: widget.authService,
        ),
      ),
    );
    if (updatedSession != null && mounted) {
      setState(() => _session = updatedSession);
      widget.onSessionUpdated?.call(updatedSession);
    }
  }
}

class _OwnerProfileCard extends StatelessWidget {
  const _OwnerProfileCard({
    required this.name,
    required this.email,
    required this.phone,
    required this.ownerId,
    required this.role,
  });

  final String name;
  final String email;
  final String? phone;
  final int ownerId;
  final String role;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 26,
            backgroundColor: Color(0x33FFFFFF),
            foregroundColor: Colors.white,
            child: Icon(Icons.person_rounded, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Selamat datang, Owner',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x26D9F36A),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        role.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.lime,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(email, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 2),
                Text(
                  phone != null && phone!.isNotEmpty
                      ? '$phone · ID Owner #$ownerId'
                      : 'Telepon belum diisi · ID Owner #$ownerId',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCount extends StatelessWidget {
  const _SummaryCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: AppColors.greenTint,
          child: Icon(Icons.storefront_outlined, color: AppColors.accent),
        ),
        title: const Text('Jumlah barbershop'),
        subtitle: const Text('Barbershop aktif milik akun Anda'),
        trailing: Text(
          '$count',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _ShopSummaryCard extends StatelessWidget {
  const _ShopSummaryCard({required this.shop, required this.onTap});

  final OwnerBarbershop shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final address = [
      shop.city,
      shop.province,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
    final open = _shortTime(shop.openTime);
    final close = _shortTime(shop.closeTime);
    final subtitleParts = [
      if (address.isNotEmpty) address,
      if (open != null && close != null) 'Buka $open–$close',
      if (shop.description != null && shop.description!.trim().isNotEmpty)
        shop.description!.trim(),
    ];

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: const Icon(
          Icons.store_mall_directory_outlined,
          color: AppColors.accent,
        ),
        title: Text(
          shop.name,
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: subtitleParts.isEmpty ? null : Text(subtitleParts.join('\n')),
        isThreeLine: subtitleParts.length >= 3,
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.message,
    this.isError = false,
    this.icon,
    this.action,
  });

  final String message;
  final bool isError;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFF9B1C1C) : AppColors.mutedText;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 34, color: AppColors.accent),
              const SizedBox(height: 8),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _ManagementTile extends StatelessWidget {
  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: AppColors.accent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

class _OwnerProfileScreen extends StatefulWidget {
  const _OwnerProfileScreen({required this.session, required this.authService});

  final OwnerSession session;
  final AuthService authService;

  @override
  State<_OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends State<_OwnerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.session.account.name ?? '',
  );
  late final _phoneController = TextEditingController(
    text: widget.session.account.phone ?? '',
  );
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final updated = await widget.authService.updateOwnerProfile(
        name: _nameController.text,
        phone: _phoneController.text,
      );
      if (!mounted) return;
      final updatedSession = widget.session.withAccount(
        widget.session.account.withProfile(
          name: updated.name,
          phone: updated.phone,
        ),
      );
      Navigator.of(context).pop(updatedSession);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Profil gagal diperbarui: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.session.account;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Profil Owner'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.email_outlined),
                        title: const Text('Email'),
                        subtitle: Text(account.email),
                      ),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Role'),
                        subtitle: Text(account.role),
                      ),
                      ListTile(
                        leading: const Icon(Icons.numbers_rounded),
                        title: const Text('ID Owner'),
                        subtitle: Text('${account.ownerId}'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Perbarui Profil Owner',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama Owner',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Nama Owner wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Nomor telepon',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Nomor telepon wajib diisi.';
                              }
                              if (value.trim().length > 20) {
                                return 'Nomor telepon maksimal 20 karakter.';
                              }
                              return null;
                            },
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            _DashboardMessage(message: _error!, isError: true),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _isSaving ? null : _saveProfile,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              _isSaving ? 'Menyimpan...' : 'Simpan Profil',
                            ),
                          ),
                        ],
                      ),
                    ),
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

String? _shortTime(String? time) {
  if (time == null || time.isEmpty) return null;
  return time.length >= 5 ? time.substring(0, 5) : time;
}
