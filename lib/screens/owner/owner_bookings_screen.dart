import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/models/owner_management_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_management_widgets.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

const _statusFilters = ['', 'pending', 'confirmed', 'completed', 'cancelled'];

String ownerBookingStatusLabel(String status) {
  return switch (status) {
    'pending' => 'Menunggu konfirmasi',
    'confirmed' => 'Dikonfirmasi',
    'completed' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => 'Status: $status',
  };
}

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({
    required this.authService,
    this.onSessionExpired,
    super.key,
  });

  final AuthService authService;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerBookingsScreen> createState() => _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  late Future<({List<OwnerBarbershop> shops, List<OwnerBooking> bookings})>
  _future;
  String _statusFilter = '';
  int? _shopFilter;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<({List<OwnerBarbershop> shops, List<OwnerBooking> bookings})>
  _load() async {
    try {
      final shops = await widget.authService.fetchOwnerBarbershops();
      final bookings = await widget.authService.fetchOwnerBookings(
        barbershopId: _shopFilter,
        status: _statusFilter.isEmpty ? null : _statusFilter,
      );
      return (shops: shops, bookings: bookings);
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

  Future<void> _openDetail(OwnerBooking booking) async {
    final updated = await Navigator.of(context).push<OwnerBooking>(
      MaterialPageRoute(
        builder: (context) => OwnerBookingDetailScreen(
          authService: widget.authService,
          bookingId: booking.bookingId,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (updated != null && mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Kelola Reservasi'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child:
            FutureBuilder<
              ({List<OwnerBarbershop> shops, List<OwnerBooking> bookings})
            >(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return OwnerEmptyState(
                    icon: Icons.cloud_off_outlined,
                    message: 'Data reservasi gagal dimuat.\n${snapshot.error}',
                    action: TextButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba lagi'),
                    ),
                  );
                }

                final data = snapshot.data!;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    if (_actionError != null)
                      OwnerErrorBanner(message: _actionError!),
                    if (data.shops.isNotEmpty) ...[
                      DropdownButtonFormField<int?>(
                        initialValue: _shopFilter,
                        decoration: const InputDecoration(
                          labelText: 'Filter barbershop',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua barbershop'),
                          ),
                          for (final shop in data.shops)
                            DropdownMenuItem(
                              value: shop.id,
                              child: Text(shop.name),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _shopFilter = value;
                            _future = _load();
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final status in _statusFilters)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  status.isEmpty
                                      ? 'Semua'
                                      : ownerBookingStatusLabel(status),
                                ),
                                selected: _statusFilter == status,
                                onSelected: (_) {
                                  setState(() {
                                    _statusFilter = status;
                                    _future = _load();
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (data.bookings.isEmpty)
                      const OwnerEmptyState(
                        icon: Icons.receipt_long_outlined,
                        message:
                            'Tidak ada reservasi yang cocok dengan filter ini.',
                      )
                    else
                      ...data.bookings.map(
                        (booking) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            onTap: () => _openDetail(booking),
                            leading: const Icon(
                              Icons.receipt_long_rounded,
                              color: AppColors.accent,
                            ),
                            title: Text(
                              '${booking.customerName ?? 'Pelanggan'} · #${booking.bookingId}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (booking.barbershopName != null)
                                  booking.barbershopName!,
                                if (booking.serviceName != null)
                                  booking.serviceName!,
                                if (booking.barberName != null)
                                  'Barber: ${booking.barberName}',
                                '${booking.date} · ${booking.startTime}'
                                    '${booking.endTime != null ? '–${booking.endTime}' : ''}',
                                ownerBookingStatusLabel(booking.status),
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            trailing: const Icon(Icons.chevron_right_rounded),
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

class OwnerBookingDetailScreen extends StatefulWidget {
  const OwnerBookingDetailScreen({
    required this.authService,
    required this.bookingId,
    this.onSessionExpired,
    super.key,
  });

  final AuthService authService;
  final int bookingId;
  final ValueChanged<String>? onSessionExpired;

  @override
  State<OwnerBookingDetailScreen> createState() =>
      _OwnerBookingDetailScreenState();
}

class _OwnerBookingDetailScreenState extends State<OwnerBookingDetailScreen> {
  late Future<OwnerBooking> _future;
  bool _isUpdating = false;
  String? _actionError;
  OwnerBooking? _updatedBooking;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<OwnerBooking> _load() async {
    try {
      return await widget.authService.fetchOwnerBooking(widget.bookingId);
    } on ApiException catch (error) {
      notifySessionExpired(error, widget.onSessionExpired, mounted);
      rethrow;
    }
  }

  Future<void> _changeStatus(OwnerBooking booking, String newStatus) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Ubah status reservasi?',
      message:
          'Status booking #${booking.bookingId} akan diubah menjadi '
          '${ownerBookingStatusLabel(newStatus)}.',
      confirmLabel: 'Ubah status',
    );
    if (confirmed != true || !mounted || _isUpdating) return;

    setState(() {
      _isUpdating = true;
      _actionError = null;
    });
    try {
      final updated = await widget.authService.updateOwnerBookingStatus(
        bookingId: booking.bookingId,
        status: newStatus,
      );
      if (!mounted) return;
      setState(() {
        _updatedBooking = updated;
        _future = Future.value(updated);
        _isUpdating = false;
      });
    } on ApiException catch (error) {
      notifySessionExpired(error, widget.onSessionExpired, mounted);
      if (!mounted) return;
      final validation = error.validationErrors.values
          .expand((messages) => messages)
          .join(' ');
      setState(() {
        _isUpdating = false;
        _actionError =
            'Status gagal diperbarui: ${validation.isNotEmpty ? validation : error.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<OwnerBooking>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(_updatedBooking);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          title: const Text('Detail Reservasi'),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
        ),
        body: SafeArea(
          child: FutureBuilder<OwnerBooking>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return OwnerEmptyState(
                  icon: Icons.cloud_off_outlined,
                  message: 'Detail reservasi gagal dimuat.\n${snapshot.error}',
                );
              }

              final booking = snapshot.data!;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_actionError != null)
                    OwnerErrorBanner(message: _actionError!),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Booking #${booking.bookingId}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 12),
                          _DetailRow(
                            label: 'Barbershop',
                            value: booking.barbershopName ?? '-',
                          ),
                          _DetailRow(
                            label: 'Customer',
                            value: booking.customerName ?? '-',
                          ),
                          _DetailRow(
                            label: 'WhatsApp',
                            value: booking.customerWhatsApp ?? '-',
                          ),
                          _DetailRow(
                            label: 'Layanan',
                            value: booking.serviceName ?? '-',
                          ),
                          if (booking.servicePrice != null)
                            _DetailRow(
                              label: 'Harga layanan',
                              value: formatRupiah(booking.servicePrice!),
                            ),
                          _DetailRow(
                            label: 'Barber',
                            value: booking.barberName ?? '-',
                          ),
                          _DetailRow(label: 'Tanggal', value: booking.date),
                          _DetailRow(
                            label: 'Jam',
                            value:
                                '${booking.startTime}'
                                '${booking.endTime != null ? '–${booking.endTime}' : ''}',
                          ),
                          _DetailRow(
                            label: 'Status',
                            value: ownerBookingStatusLabel(booking.status),
                            isLast: true,
                          ),
                          const SizedBox(height: 12),
                          const _DetailRow(
                            label: 'Pembayaran',
                            value: 'Informasi pembayaran belum tersedia',
                            isLast: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ubah status',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (_isUpdating) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                  ],
                  if (booking.allowedTransitions.isEmpty)
                    const Text(
                      'Status reservasi ini sudah final dan tidak dapat diubah.',
                      style: TextStyle(color: AppColors.mutedText),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final target in booking.allowedTransitions)
                          FilledButton.tonal(
                            onPressed: _isUpdating
                                ? null
                                : () => _changeStatus(booking, target),
                            child: Text(
                              'Jadikan ${ownerBookingStatusLabel(target)}',
                            ),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.mutedText),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
