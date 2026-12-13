import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/screens/customer/booking_receipt_screen.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({
    required this.apiService,
    required this.bookingHistoryStore,
    super.key,
  });

  final ApiService apiService;
  final BookingHistoryStore bookingHistoryStore;

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  List<BookingReceipt> _bookings = const [];
  bool _isLoading = true;
  String? _refreshError;
  int _refreshRequestId = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final requestId = ++_refreshRequestId;
    setState(() {
      _isLoading = true;
      _refreshError = null;
    });

    try {
      final savedBookings = await widget.bookingHistoryStore.readAll();
      if (!mounted || requestId != _refreshRequestId) {
        return;
      }

      setState(() => _bookings = savedBookings);
      final refreshedBookings = <BookingReceipt>[];
      final failures = <String>[];

      for (final booking in savedBookings) {
        try {
          final status = await widget.apiService.fetchBookingStatus(
            bookingId: booking.bookingId,
            statusToken: booking.statusToken,
          );
          refreshedBookings.add(booking.withStatus(status));
        } on Exception catch (error) {
          refreshedBookings.add(booking);
          failures.add(_refreshFailure(booking, error));
        }
      }

      await widget.bookingHistoryStore.writeAll(refreshedBookings);
      if (!mounted || requestId != _refreshRequestId) {
        return;
      }

      setState(() {
        _bookings = refreshedBookings;
        _isLoading = false;
        _refreshError = failures.isEmpty ? null : failures.join('\n');
      });
    } catch (error) {
      if (!mounted || requestId != _refreshRequestId) {
        return;
      }

      setState(() {
        _isLoading = false;
        _refreshError = 'Riwayat booking gagal dimuat: $error';
      });
    }
  }

  Future<void> _openBookingDetail(BookingReceipt booking) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => BookingReceiptScreen(
          receipt: booking,
          apiService: widget.apiService,
          bookingHistoryStore: widget.bookingHistoryStore,
        ),
      ),
    );
    if (!mounted) return;
    try {
      final latest = await widget.bookingHistoryStore.readAll();
      if (mounted) {
        setState(() => _bookings = latest);
      }
    } catch (_) {}
  }

  Future<void> _deleteLocalBooking(BookingReceipt booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus riwayat lokal?'),
        content: Text(
          'Booking #${booking.bookingId} akan dihapus dari perangkat ini. '
          'Reservasi di server tidak ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final remaining = _bookings
        .where((saved) => saved.bookingId != booking.bookingId)
        .toList(growable: false);
    try {
      await widget.bookingHistoryStore.writeAll(remaining);
    } catch (error) {
      if (!mounted) return;
      setState(() => _refreshError = 'Riwayat lokal gagal dihapus: $error');
      return;
    }
    if (!mounted) return;
    setState(() => _bookings = remaining);
  }

  Future<void> _openTokenLookupDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _TokenStatusLookupDialog(apiService: widget.apiService),
    );
  }

  String _refreshFailure(BookingReceipt booking, Exception error) {
    if (error is ApiException && error.statusCode == 404) {
      return 'Booking #${booking.bookingId} tidak dapat diverifikasi.';
    }

    return 'Status booking #${booking.bookingId} gagal diperbarui: $error';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Riwayat Booking'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            tooltip: 'Cek status dengan token',
            onPressed: _openTokenLookupDialog,
            icon: const Icon(Icons.key_rounded),
          ),
          IconButton(
            tooltip: 'Perbarui status',
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: _bookings.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.55,
                    child: Center(
                      child: _isLoading
                          ? const CircularProgressIndicator()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 48,
                                  color: AppColors.accent,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Belum ada riwayat booking di perangkat ini.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton.icon(
                                  onPressed: _openTokenLookupDialog,
                                  icon: const Icon(Icons.key_rounded),
                                  label: const Text('Cek status dengan token'),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (_refreshError != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        _refreshError!,
                        style: const TextStyle(color: Color(0xFF9B1C1C)),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (_isLoading) const LinearProgressIndicator(minHeight: 2),
                  if (_refreshError != null) ...[
                    _RefreshError(message: _refreshError!),
                    const SizedBox(height: 12),
                  ],
                  ..._bookings.map(
                    (booking) => _BookingHistoryCard(
                      booking: booking,
                      onTap: () => _openBookingDetail(booking),
                      onDelete: () => _deleteLocalBooking(booking),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _openTokenLookupDialog,
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('Cek status booking lain dengan token'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TokenStatusLookupDialog extends StatefulWidget {
  const _TokenStatusLookupDialog({required this.apiService});

  final ApiService apiService;

  @override
  State<_TokenStatusLookupDialog> createState() =>
      _TokenStatusLookupDialogState();
}

class _TokenStatusLookupDialogState extends State<_TokenStatusLookupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _bookingIdController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _isChecking = false;
  String? _error;
  BookingStatus? _status;

  @override
  void dispose() {
    _bookingIdController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final bookingId = int.parse(_bookingIdController.text.trim());
    final token = _tokenController.text.trim();

    setState(() {
      _isChecking = true;
      _error = null;
      _status = null;
    });

    try {
      final status = await widget.apiService.fetchBookingStatus(
        bookingId: bookingId,
        statusToken: token,
      );
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _status = status;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _error = 'Status gagal diperiksa: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cek Status Reservasi'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Masukkan nomor booking dan token status yang diberikan '
                  'saat konfirmasi reservasi.',
                  style: TextStyle(fontSize: 12, color: AppColors.mutedText),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('lookup-booking-id-field'),
                  controller: _bookingIdController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Booking (contoh: 7001)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = int.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed < 1) {
                      return 'Masukkan nomor booking yang valid.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('lookup-status-token-field'),
                  controller: _tokenController,
                  decoration: const InputDecoration(
                    labelText: 'Token Status Reservasi',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Token status wajib diisi.';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _RefreshError(message: _error!),
                ],
                if (_status != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.greenTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Booking #${_status!.bookingId}',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            _BookingStatusLabel(status: _status!.status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Tanggal: ${_displayDate(_status!.date)}'),
                        Text(
                          'Jam: ${_status!.startTime}'
                          '${_status!.endTime != null ? '–${_status!.endTime}' : ''}',
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isChecking ? null : () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        FilledButton(
          onPressed: _isChecking ? null : _lookup,
          child: _isChecking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Periksa'),
        ),
      ],
    );
  }
}

class _BookingHistoryCard extends StatelessWidget {
  const _BookingHistoryCard({
    required this.booking,
    required this.onTap,
    this.onDelete,
  });

  final BookingReceipt booking;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Booking #${booking.bookingId}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _BookingStatusLabel(status: booking.status),
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'Hapus riwayat lokal',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: onDelete,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                booking.serviceName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text('Barber: ${booking.barberName}'),
              Text(booking.barbershopName),
              const SizedBox(height: 6),
              Text(
                '${_displayDate(booking.date)} · '
                '${booking.startTime}–${booking.endTime}',
                style: const TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Lihat detail →',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingStatusLabel extends StatelessWidget {
  const _BookingStatusLabel({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'pending' => const Color(0xFF8A5A00),
      'confirmed' => AppColors.accent,
      'completed' => const Color(0xFF245F9E),
      'cancelled' => const Color(0xFF9B1C1C),
      _ => AppColors.mutedText,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RefreshError extends StatelessWidget {
  const _RefreshError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: Color(0xFF9B1C1C))),
    );
  }
}

String _statusLabel(String status) {
  return switch (status) {
    'pending' => 'Menunggu konfirmasi',
    'confirmed' => 'Dikonfirmasi',
    'completed' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => 'Status: $status',
  };
}

String _displayDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) {
    return value;
  }

  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
