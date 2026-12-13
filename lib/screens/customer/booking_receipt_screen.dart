import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/screens/customer/booking_history_screen.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';

class BookingReceiptScreen extends StatefulWidget {
  const BookingReceiptScreen({
    required this.receipt,
    required this.apiService,
    required this.bookingHistoryStore,
    this.isConfirmation = false,
    this.historySaveError,
    super.key,
  });

  final BookingReceipt receipt;
  final ApiService apiService;
  final BookingHistoryStore bookingHistoryStore;
  final bool isConfirmation;
  final String? historySaveError;

  @override
  State<BookingReceiptScreen> createState() => _BookingReceiptScreenState();
}

class _BookingReceiptScreenState extends State<BookingReceiptScreen> {
  late BookingReceipt _receipt = widget.receipt;
  bool _isRefreshing = false;
  bool _showStatusToken = false;
  String? _refreshError;

  Future<void> _refreshStatus() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _refreshError = null;
    });

    try {
      final status = await widget.apiService.fetchBookingStatus(
        bookingId: _receipt.bookingId,
        statusToken: _receipt.statusToken,
      );
      final refreshedReceipt = _receipt.withStatus(status);
      try {
        await widget.bookingHistoryStore.upsert(refreshedReceipt);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _receipt = refreshedReceipt;
        _isRefreshing = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isRefreshing = false;
        _refreshError = 'Status reservasi gagal diperbarui: ${error.message}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isRefreshing = false;
        _refreshError = 'Status reservasi gagal diperbarui: $error';
      });
    }
  }

  Future<void> _copyToken() async {
    await Clipboard.setData(ClipboardData(text: _receipt.statusToken));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Token status reservasi disalin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isConfirmation
        ? 'Konfirmasi Reservasi'
        : 'Detail Reservasi';
    final date = _displayDate(_receipt.date);
    final isCancelled = _receipt.status == 'cancelled';
    final bannerColor = isCancelled
        ? const Color(0xFFFFF1F0)
        : const Color(0xFFFFF8E8);
    final bannerIcon = isCancelled
        ? Icons.cancel_rounded
        : Icons.check_circle_rounded;
    final bannerIconColor = isCancelled
        ? const Color(0xFF9B1C1C)
        : const Color(0xFF2E7D32);
    final headlineText = widget.isConfirmation
        ? 'Reservasi berhasil dibuat'
        : isCancelled
        ? 'Reservasi Dibatalkan'
        : 'Reservasi GoBarber';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          IconButton(
            tooltip: 'Perbarui status',
            onPressed: _isRefreshing ? null : _refreshStatus,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  color: bannerColor,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(bannerIcon, color: bannerIconColor, size: 52),
                        const SizedBox(height: 10),
                        Text(
                          headlineText,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Simpan nomor booking dan token status ini untuk '
                          'memeriksa status reservasi.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '#${_receipt.bookingId}',
                          key: const Key('booking-receipt-id'),
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _BookingStatusLabel(status: _receipt.status),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rincian Reservasi',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 10),
                        _ReceiptRow(
                          label: 'Barbershop',
                          value: _receipt.barbershopName,
                        ),
                        _ReceiptRow(
                          label: 'Layanan',
                          value: _receipt.serviceName,
                        ),
                        if (_receipt.serviceDuration != null)
                          _ReceiptRow(
                            label: 'Durasi',
                            value: '${_receipt.serviceDuration} menit',
                          ),
                        if (_receipt.servicePrice != null)
                          _ReceiptRow(
                            label: 'Harga Layanan',
                            value: _formatRupiah(_receipt.servicePrice!),
                          ),
                        _ReceiptRow(
                          label: 'Barber',
                          value: _receipt.barberName,
                        ),
                        _ReceiptRow(label: 'Tanggal', value: date),
                        _ReceiptRow(
                          label: 'Jam',
                          value: '${_receipt.startTime}–${_receipt.endTime}',
                        ),
                        _ReceiptRow(
                          label: 'Nama Customer',
                          value: _receipt.customerName ?? 'Tidak tersedia',
                        ),
                        _ReceiptRow(
                          label: 'WhatsApp',
                          value: _receipt.customerWhatsApp ?? 'Tidak tersedia',
                        ),
                        _ReceiptRow(
                          label: 'Status',
                          value: _statusLabel(_receipt.status),
                        ),
                        const _ReceiptRow(
                          label: 'Pembayaran',
                          value: 'Informasi pembayaran belum tersedia',
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _MessageCard(
                  message:
                      'Pembayaran digital (QRIS) belum tersedia pada aplikasi '
                      'mobile. Status reservasi mengikuti konfirmasi langsung '
                      'dari pihak barbershop.',
                  color: const Color(0xFFFFF7E6),
                  textColor: const Color(0xFF8A5B00),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.key_rounded,
                              size: 18,
                              color: AppColors.accent,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Token Status Reservasi',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: _showStatusToken
                                  ? 'Sembunyikan token'
                                  : 'Tampilkan token',
                              onPressed: () => setState(
                                () => _showStatusToken = !_showStatusToken,
                              ),
                              icon: Icon(
                                _showStatusToken
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Salin token',
                              onPressed: _copyToken,
                              icon: const Icon(Icons.copy_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _showStatusToken
                              ? _receipt.statusToken
                              : _maskToken(_receipt.statusToken),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_refreshError != null) ...[
                  const SizedBox(height: 12),
                  _MessageCard(
                    message: _refreshError!,
                    color: const Color(0xFFFFF1F0),
                    textColor: const Color(0xFF9B1C1C),
                  ),
                ],
                if (widget.historySaveError != null) ...[
                  const SizedBox(height: 12),
                  _MessageCard(
                    message:
                        'Reservasi berhasil, tetapi riwayat perangkat '
                        'gagal disimpan: ${widget.historySaveError}',
                    color: const Color(0xFFFFF1F0),
                    textColor: const Color(0xFF9B1C1C),
                  ),
                ],
                if (_isRefreshing) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _isRefreshing ? null : _refreshStatus,
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Periksa status terbaru'),
                ),
                if (widget.isConfirmation) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (context) => BookingHistoryScreen(
                          apiService: widget.apiService,
                          bookingHistoryStore: widget.bookingHistoryStore,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Lihat riwayat booking'),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    if (widget.isConfirmation) {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
                  child: Text(
                    widget.isConfirmation ? 'Kembali ke beranda' : 'Kembali',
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

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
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
      padding: EdgeInsets.only(top: 12, bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.mutedText),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.color,
    required this.textColor,
  });

  final String message;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: TextStyle(color: textColor, fontSize: 12)),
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
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

String _maskToken(String token) {
  if (token.length <= 12) return '••••••••';
  return '${token.substring(0, 6)}••••••••••••••••${token.substring(token.length - 6)}';
}

String _formatRupiah(double price) {
  final amount = price.round().toString();
  final formatted = amount.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );

  return 'Rp$formatted';
}
