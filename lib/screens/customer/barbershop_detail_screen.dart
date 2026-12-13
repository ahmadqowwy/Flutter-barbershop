import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/models/catalog_models.dart';
import 'package:gobarber_mobile/screens/customer/booking_receipt_screen.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';

class BarbershopDetailScreen extends StatefulWidget {
  const BarbershopDetailScreen({
    required this.barbershop,
    required this.apiService,
    required this.bookingHistoryStore,
    super.key,
  });

  final Barbershop barbershop;
  final ApiService apiService;
  final BookingHistoryStore bookingHistoryStore;

  @override
  State<BarbershopDetailScreen> createState() => _BarbershopDetailScreenState();
}

class _BarbershopDetailScreenState extends State<BarbershopDetailScreen> {
  late Future<_ShopCatalog> _catalogFuture;
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  int? _selectedBarberId;
  int? _selectedServiceId;
  ScheduleAvailability? _schedule;
  Exception? _scheduleError;
  bool _isScheduleLoading = false;
  int _scheduleRequestId = 0;
  BookingAvailability? _availability;
  Exception? _availabilityError;
  AvailableSlot? _selectedSlot;
  bool _isAvailabilityLoading = false;
  int _availabilityRequestId = 0;
  bool _isBookingSubmitting = false;
  bool _bookingSubmitted = false;
  final _bookingFormKey = GlobalKey<FormState>();
  final _customerNameController = TextEditingController();
  final _customerWhatsAppController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _catalogFuture = _loadCatalog();
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerWhatsAppController.dispose();
    super.dispose();
  }

  Future<_ShopCatalog> _loadCatalog() async {
    final services = await widget.apiService.fetchServices(
      widget.barbershop.id,
    );
    final barbers = await widget.apiService.fetchBarbers(widget.barbershop.id);

    return _ShopCatalog(services: services, barbers: barbers);
  }

  Future<void> _loadSchedule(int barberId) async {
    final requestId = ++_scheduleRequestId;
    final date = _selectedDate;

    setState(() {
      _selectedBarberId = barberId;
      _schedule = null;
      _scheduleError = null;
      _isScheduleLoading = true;
      _selectedSlot = null;
      _availability = null;
      _availabilityError = null;
      _isAvailabilityLoading = _selectedServiceId != null;
    });

    if (_selectedServiceId != null) {
      unawaited(_loadAvailability());
    }

    try {
      final schedule = await widget.apiService.fetchSchedule(
        barbershopId: widget.barbershop.id,
        barberId: barberId,
        date: date,
      );

      if (!mounted || requestId != _scheduleRequestId) {
        return;
      }

      setState(() {
        _schedule = schedule;
        _isScheduleLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted || requestId != _scheduleRequestId) {
        return;
      }

      setState(() {
        _scheduleError = error;
        _isScheduleLoading = false;
      });
    }
  }

  void _selectService(int serviceId) {
    _availabilityRequestId++;
    setState(() {
      _selectedServiceId = serviceId;
      _availability = null;
      _availabilityError = null;
      _selectedSlot = null;
      _isAvailabilityLoading = false;
    });

    if (_selectedBarberId != null) {
      unawaited(_loadAvailability());
    }
  }

  Future<void> _loadAvailability() async {
    final serviceId = _selectedServiceId;
    final barberId = _selectedBarberId;

    if (serviceId == null || barberId == null) {
      setState(() {
        _availability = null;
        _availabilityError = null;
        _isAvailabilityLoading = false;
        _selectedSlot = null;
      });
      return;
    }

    final requestId = ++_availabilityRequestId;
    final date = _selectedDate;
    setState(() {
      _availability = null;
      _availabilityError = null;
      _isAvailabilityLoading = true;
      _selectedSlot = null;
    });

    try {
      final availability = await widget.apiService.fetchAvailability(
        barbershopId: widget.barbershop.id,
        barberId: barberId,
        serviceId: serviceId,
        date: date,
      );
      if (availability.barbershopId != widget.barbershop.id ||
          availability.barberId != barberId ||
          availability.serviceId != serviceId ||
          availability.date != _formatIsoDate(date)) {
        throw const FormatException(
          'Respons slot tidak sesuai dengan pilihan booking.',
        );
      }

      if (!mounted || requestId != _availabilityRequestId) {
        return;
      }

      setState(() {
        _availability = availability;
        _isAvailabilityLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted || requestId != _availabilityRequestId) {
        return;
      }

      setState(() {
        _availabilityError = error;
        _isAvailabilityLoading = false;
      });
    }
  }

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final lastDate = today.add(const Duration(days: 365));
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(today) ? today : _selectedDate,
      firstDate: today,
      lastDate: lastDate,
    );

    if (selectedDate == null || !mounted) {
      return;
    }

    final selectedBarberId = _selectedBarberId;
    setState(() {
      _selectedDate = selectedDate;
    });

    if (selectedBarberId != null) {
      await _loadSchedule(selectedBarberId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Barbershop'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
      ),
      body: SafeArea(
        child: FutureBuilder<_ShopCatalog>(
          future: _catalogFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return _CatalogError(
                message: snapshot.error.toString(),
                onRetry: () {
                  setState(() {
                    _catalogFuture = _loadCatalog();
                    _selectedBarberId = null;
                    _selectedServiceId = null;
                    _scheduleRequestId++;
                    _availabilityRequestId++;
                    _schedule = null;
                    _scheduleError = null;
                    _isScheduleLoading = false;
                    _availability = null;
                    _availabilityError = null;
                    _selectedSlot = null;
                    _isAvailabilityLoading = false;
                  });
                },
              );
            }

            final catalog = snapshot.data;
            if (catalog == null) {
              return const Center(child: Text('Data katalog tidak tersedia.'));
            }

            return _buildCatalog(context, catalog);
          },
        ),
      ),
    );
  }

  Widget _buildCatalog(BuildContext context, _ShopCatalog catalog) {
    CatalogService? selectedService;
    for (final service in catalog.services) {
      if (service.id == _selectedServiceId) {
        selectedService = service;
        break;
      }
    }
    Barber? selectedBarber;
    for (final barber in catalog.barbers) {
      if (barber.id == _selectedBarberId) {
        selectedBarber = barber;
        break;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BarbershopHeader(
                barbershop: widget.barbershop,
                photoUrl: widget.apiService.resolveImageUrl(
                  widget.barbershop.photo,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Layanan & Harga',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (catalog.services.isEmpty)
                const _EmptyCatalogMessage(
                  message: 'Belum ada layanan tersedia di barbershop ini.',
                )
              else
                ...catalog.services.map(
                  (service) => _ServiceCard(
                    service: service,
                    selected: _selectedServiceId == service.id,
                    onTap: service.isAvailable
                        ? () => _selectService(service.id)
                        : null,
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                'Pilih Barber',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (catalog.barbers.isEmpty)
                const _EmptyCatalogMessage(
                  message: 'Belum ada barber terdaftar di barbershop ini.',
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: catalog.barbers
                      .map(
                        (barber) => ChoiceChip(
                          label: Text('${barber.name} · ${barber.specialty}'),
                          selected: _selectedBarberId == barber.id,
                          onSelected: (_) => _loadSchedule(barber.id),
                          selectedColor: AppColors.greenTint,
                          side: BorderSide(
                            color: _selectedBarberId == barber.id
                                ? AppColors.accent
                                : AppColors.outline,
                          ),
                          labelStyle: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 24),
              Text(
                'Jadwal Barber',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _selectDate,
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(_formatDate(_selectedDate)),
              ),
              const SizedBox(height: 12),
              if (_selectedBarberId == null)
                const _EmptyCatalogMessage(
                  message: 'Pilih barber untuk melihat jadwal kerjanya.',
                )
              else if (_isScheduleLoading)
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_scheduleError != null)
                _CatalogError(
                  message: _scheduleError.toString(),
                  onRetry: () => _loadSchedule(_selectedBarberId!),
                )
              else if (_schedule == null || _schedule!.intervals.isEmpty)
                const _EmptyCatalogMessage(
                  message: 'Jadwal kerja belum tersedia pada tanggal ini.',
                )
              else
                _SchedulePanel(schedule: _schedule!),
              const SizedBox(height: 24),
              Text(
                'Slot Tersedia',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              _buildAvailabilityPanel(),
              if (_selectedSlot != null &&
                  selectedService != null &&
                  selectedBarber != null) ...[
                const SizedBox(height: 20),
                _buildBookingForm(selectedService, selectedBarber),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvailabilityPanel() {
    if (_selectedServiceId == null) {
      return const _EmptyCatalogMessage(
        message: 'Pilih satu layanan untuk melihat slot reservasi.',
      );
    }
    if (_selectedBarberId == null) {
      return const _EmptyCatalogMessage(
        message: 'Pilih barber untuk melihat slot reservasi.',
      );
    }
    if (_isAvailabilityLoading) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_availabilityError != null) {
      return _CatalogError(
        message: _availabilityError.toString(),
        onRetry: _loadAvailability,
      );
    }

    final slots = _availability?.slots ?? const <AvailableSlot>[];
    if (slots.isEmpty) {
      return const _EmptyCatalogMessage(
        message:
            'Tidak ada slot aktif pada tanggal ini. Shift mungkin nonaktif, '
            'slot sudah penuh, atau durasi layanan tidak muat.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Durasi layanan: ${_availability!.durationMinutes} menit',
          style: const TextStyle(
            color: AppColors.mutedText,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: slots
              .map(
                (slot) => ChoiceChip(
                  label: Text(
                    '${_formatTime(slot.startTime)}–'
                    '${_formatTime(slot.endTime)}',
                  ),
                  selected: _selectedSlot?.startTime == slot.startTime,
                  onSelected: (_) {
                    setState(() => _selectedSlot = slot);
                  },
                  selectedColor: AppColors.greenTint,
                  side: BorderSide(
                    color: _selectedSlot?.startTime == slot.startTime
                        ? AppColors.accent
                        : AppColors.outline,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildBookingForm(CatalogService service, Barber barber) {
    return Form(
      key: _bookingFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Data pelanggan',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const Key('customer-name-field'),
            controller: _customerNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama wajib diisi.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('customer-whatsapp-field'),
            controller: _customerWhatsAppController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Nomor WhatsApp',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Nomor WhatsApp wajib diisi.';
              }
              var digits = value.replaceAll(RegExp(r'\D'), '');
              if (digits.startsWith('0')) {
                digits = '62${digits.substring(1)}';
              }
              if (!RegExp(r'^62\d{8,13}$').hasMatch(digits)) {
                return 'Gunakan nomor WhatsApp Indonesia yang valid, '
                    'misalnya 081234567890.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Card(
            color: AppColors.lightBackground,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ringkasan booking',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('${widget.barbershop.name} · ${service.name}'),
                  Text('Barber: ${barber.name}'),
                  Text(
                    '${_formatDate(_selectedDate)} · '
                    '${_formatTime(_selectedSlot!.startTime)}–'
                    '${_formatTime(_selectedSlot!.endTime)}',
                  ),
                  Text(_formatRupiah(service.price)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isBookingSubmitting
                  ? null
                  : () => _submitBooking(service, barber),
              icon: _isBookingSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                _isBookingSubmitting ? 'Mengirim...' : 'Tinjau & konfirmasi',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitBooking(CatalogService service, Barber barber) async {
    if (_isBookingSubmitting || _bookingSubmitted) {
      return;
    }
    if (!(_bookingFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final slot = _selectedSlot;
    if (slot == null) {
      return;
    }

    final availability = _availability;
    if (availability == null ||
        availability.barbershopId != widget.barbershop.id ||
        availability.barberId != barber.id ||
        availability.serviceId != service.id ||
        availability.date != _formatIsoDate(_selectedDate) ||
        !availability.slots.any(
          (availableSlot) =>
              availableSlot.startTime == slot.startTime &&
              availableSlot.endTime == slot.endTime,
        )) {
      setState(() => _selectedSlot = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jadwal sudah berubah. Muat ulang slot dan pilih waktu yang tersedia.',
          ),
        ),
      );
      unawaited(_loadAvailability());
      return;
    }

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi booking'),
        content: Text(
          '${service.name} bersama ${barber.name} pada '
          '${_formatDate(_selectedDate)}, '
          '${_formatTime(slot.startTime)}–${_formatTime(slot.endTime)}. '
          'Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Konfirmasi booking'),
          ),
        ],
      ),
    );

    if (shouldSubmit != true || !mounted) {
      return;
    }

    // Tandai sejak sebelum POST pertama agar tidak ada request ganda,
    // termasuk double-tap selama animasi navigasi ke Receipt.
    _bookingSubmitted = true;
    setState(() => _isBookingSubmitting = true);
    try {
      final receipt = await widget.apiService.createBooking(
        barbershopId: widget.barbershop.id,
        barbershopName: widget.barbershop.name,
        serviceId: service.id,
        serviceName: service.name,
        barberId: barber.id,
        barberName: barber.name,
        date: _selectedDate,
        startTime: slot.startTime,
        customerName: _customerNameController.text,
        customerWhatsApp: _customerWhatsAppController.text,
        servicePrice: service.price,
        serviceDuration: service.duration,
      );

      String? historyError;
      try {
        await widget.bookingHistoryStore.upsert(receipt);
      } catch (error) {
        historyError = error.toString();
      }

      if (!mounted) {
        return;
      }

      // Jangan aktifkan kembali tombol sebelum navigasi selesai:
      // halaman ini sedang digantikan halaman Receipt.
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (context) => BookingReceiptScreen(
            receipt: receipt,
            apiService: widget.apiService,
            bookingHistoryStore: widget.bookingHistoryStore,
            isConfirmation: true,
            historySaveError: historyError,
          ),
        ),
      );
    } on ApiException catch (error) {
      // Server menyatakan kegagalan (validasi/konflik), booking tidak
      // tersimpan sehingga pelanggan boleh mencoba lagi.
      _bookingSubmitted = false;
      if (!mounted) {
        return;
      }

      final message = _apiErrorMessage(error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

      final selectedSlotRejected =
          error.statusCode == 422 &&
          error.validationErrors.containsKey('start_time');
      if (error.statusCode == 409 || selectedSlotRejected) {
        setState(() => _selectedSlot = null);
        await _loadAvailability();
      }
    } on FormatException catch (error) {
      // Respons tidak dapat diparsing setelah POST. Booking mungkin sudah
      // tersimpan di server, jadi jangan izinkan POST ulang dari layar ini
      // untuk menghindari reservasi ganda.
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Respons server tidak valid: ${error.message}. '
            'Periksa halaman Riwayat sebelum mencoba booking lagi.',
          ),
        ),
      );
    } catch (error) {
      _bookingSubmitted = false;
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Booking gagal dikirim: $error')));
    } finally {
      if (mounted && _isBookingSubmitting) {
        setState(() => _isBookingSubmitting = false);
      }
    }
  }

  String _apiErrorMessage(ApiException error) {
    if (error.statusCode == 409) {
      return 'Slot baru saja dipesan pelanggan lain. Pilih slot yang tersedia.';
    }
    if (error.statusCode == 422) {
      final startTimeErrors = error.validationErrors['start_time'];
      if (startTimeErrors != null && startTimeErrors.isNotEmpty) {
        return 'Jadwal barber berubah atau slot tidak lagi tersedia. '
            'Muat ulang dan pilih slot aktif dari daftar.';
      }

      String? firstMessage;
      for (final messages in error.validationErrors.values) {
        if (messages.isNotEmpty) {
          firstMessage = messages.first;
          break;
        }
      }

      return firstMessage ?? 'Data booking belum valid. Periksa kembali isian.';
    }

    return 'Booking gagal: ${error.message}';
  }
}

class _ShopCatalog {
  const _ShopCatalog({required this.services, required this.barbers});

  final List<CatalogService> services;
  final List<Barber> barbers;
}

class _BarbershopHeader extends StatelessWidget {
  const _BarbershopHeader({required this.barbershop, required this.photoUrl});

  final Barbershop barbershop;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            width: double.infinity,
            height: 210,
            child: kIsWeb || photoUrl == null
                ? const ColoredBox(
                    color: AppColors.greenTint,
                    child: Center(
                      child: Icon(
                        Icons.storefront_rounded,
                        color: AppColors.accent,
                        size: 58,
                      ),
                    ),
                  )
                : Image.network(
                    photoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const ColoredBox(
                          color: AppColors.greenTint,
                          child: Center(
                            child: Icon(
                              Icons.storefront_rounded,
                              color: AppColors.accent,
                              size: 58,
                            ),
                          ),
                        ),
                  ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          barbershop.name,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
        ),
        if (barbershop.locationLabel.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 17,
                color: AppColors.mutedText,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  barbershop.locationLabel,
                  style: const TextStyle(color: AppColors.mutedText),
                ),
              ),
            ],
          ),
        ],
        if (barbershop.description?.isNotEmpty ?? false) ...[
          const SizedBox(height: 10),
          Text(
            barbershop.description!,
            style: const TextStyle(color: AppColors.mutedText, height: 1.6),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          'Jam barbershop: ${_formatTime(barbershop.openTime)}–'
          '${_formatTime(barbershop.closeTime)}',
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.selected,
    required this.onTap,
  });

  final CatalogService service;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? AppColors.greenTint : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.content_cut_rounded,
                color: AppColors.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      service.isAvailable
                          ? '${service.duration} menit'
                          : 'Layanan tidak tersedia',
                      style: const TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _formatRupiah(service.price),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SchedulePanel extends StatelessWidget {
  const _SchedulePanel({required this.schedule});

  final ScheduleAvailability schedule;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          schedule.day,
          style: const TextStyle(
            color: AppColors.mutedText,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        ...schedule.intervals.map(
          (interval) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(
                Icons.schedule_rounded,
                color: AppColors.accent,
              ),
              title: Text(
                '${_formatTime(interval.startTime)}–'
                '${_formatTime(interval.endTime)}',
              ),
              subtitle: const Text('Rentang jadwal kerja'),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyCatalogMessage extends StatelessWidget {
  const _EmptyCatalogMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.mutedText)),
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gagal memuat data: $message',
            style: const TextStyle(color: Color(0xFF9B1C1C)),
          ),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

String _formatTime(String time) =>
    time.length >= 5 ? time.substring(0, 5) : time;

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String _formatIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _formatRupiah(double price) {
  final amount = price.round().toString();
  final formatted = amount.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );

  return 'Rp$formatted';
}
