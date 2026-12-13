class AvailableSlot {
  const AvailableSlot({required this.startTime, required this.endTime});

  factory AvailableSlot.fromJson(Map<String, dynamic> json) {
    return AvailableSlot(
      startTime: _bookingString(json, 'start_time'),
      endTime: _bookingString(json, 'end_time'),
    );
  }

  final String startTime;
  final String endTime;
}

class BookingAvailability {
  const BookingAvailability({
    required this.barbershopId,
    required this.barberId,
    required this.serviceId,
    required this.date,
    required this.durationMinutes,
    required this.slots,
  });

  factory BookingAvailability.fromJson(Map<String, dynamic> json) {
    final slots = json['slots'];
    if (slots is! List) {
      throw const FormatException('Daftar slot booking tidak valid.');
    }

    return BookingAvailability(
      barbershopId: _bookingInt(json, 'barbershop_id'),
      barberId: _bookingInt(json, 'barber_id'),
      serviceId: _bookingInt(json, 'service_id'),
      date: _bookingString(json, 'date'),
      durationMinutes: _bookingInt(json, 'duration_minutes'),
      slots: slots
          .map((slot) => AvailableSlot.fromJson(_bookingObject(slot, 'slot')))
          .toList(growable: false),
    );
  }

  final int barbershopId;
  final int barberId;
  final int serviceId;
  final String date;
  final int durationMinutes;
  final List<AvailableSlot> slots;
}

class BookingReceipt {
  const BookingReceipt({
    required this.bookingId,
    required this.barbershopId,
    required this.barbershopName,
    required this.barberId,
    required this.barberName,
    required this.serviceId,
    required this.serviceName,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.statusToken,
    this.customerName,
    this.customerWhatsApp,
    this.servicePrice,
    this.serviceDuration,
  });

  factory BookingReceipt.fromApiJson(
    Map<String, dynamic> json, {
    required String barbershopName,
    required String barberName,
    required String serviceName,
    double? servicePrice,
    int? serviceDuration,
  }) {
    return BookingReceipt(
      bookingId: _bookingInt(json, 'booking_id'),
      barbershopId: _bookingInt(json, 'barbershop_id'),
      barbershopName: barbershopName,
      barberId: _bookingInt(json, 'barber_id'),
      barberName: barberName,
      serviceId: _bookingInt(json, 'service_id'),
      serviceName: serviceName,
      date: _bookingString(json, 'date'),
      startTime: _bookingString(json, 'start_time'),
      endTime: _bookingEndTime(json, durationMinutes: serviceDuration),
      status: _bookingString(json, 'status'),
      statusToken: _bookingString(json, 'status_token'),
      customerName: _optionalBookingString(json, 'customer_name'),
      customerWhatsApp: _optionalBookingString(json, 'customer_whatsapp'),
      servicePrice: servicePrice,
      serviceDuration: serviceDuration,
    );
  }

  factory BookingReceipt.fromJson(Map<String, dynamic> json) {
    return BookingReceipt(
      bookingId: _bookingInt(json, 'booking_id'),
      barbershopId: _bookingInt(json, 'barbershop_id'),
      barbershopName: _bookingString(json, 'barbershop_name'),
      barberId: _bookingInt(json, 'barber_id'),
      barberName: _bookingString(json, 'barber_name'),
      serviceId: _bookingInt(json, 'service_id'),
      serviceName: _bookingString(json, 'service_name'),
      date: _bookingString(json, 'date'),
      startTime: _bookingString(json, 'start_time'),
      endTime: _bookingString(json, 'end_time'),
      status: _bookingString(json, 'status'),
      statusToken: _bookingString(json, 'status_token'),
      customerName: _optionalBookingString(json, 'customer_name'),
      customerWhatsApp: _optionalBookingString(json, 'customer_whatsapp'),
      servicePrice: _optionalBookingDouble(json, 'service_price'),
      serviceDuration: _optionalBookingInt(json, 'service_duration'),
    );
  }

  final int bookingId;
  final int barbershopId;
  final String barbershopName;
  final int barberId;
  final String barberName;
  final int serviceId;
  final String serviceName;
  final String date;
  final String startTime;
  final String endTime;
  final String status;
  final String statusToken;
  final String? customerName;
  final String? customerWhatsApp;
  final double? servicePrice;
  final int? serviceDuration;

  Map<String, dynamic> toJson() {
    return {
      'booking_id': bookingId,
      'barbershop_id': barbershopId,
      'barbershop_name': barbershopName,
      'barber_id': barberId,
      'barber_name': barberName,
      'service_id': serviceId,
      'service_name': serviceName,
      'date': date,
      'start_time': startTime,
      'end_time': endTime,
      'status': status,
      'status_token': statusToken,
      'customer_name': customerName,
      'customer_whatsapp': customerWhatsApp,
      if (servicePrice != null) 'service_price': servicePrice,
      if (serviceDuration != null) 'service_duration': serviceDuration,
    };
  }

  BookingReceipt withStatus(BookingStatus bookingStatus) {
    if (bookingStatus.bookingId != bookingId) {
      throw const FormatException(
        'Status yang diterima bukan milik booking ini.',
      );
    }

    return BookingReceipt(
      bookingId: bookingId,
      barbershopId: bookingStatus.barbershopId,
      barbershopName: barbershopName,
      barberId: bookingStatus.barberId,
      barberName: barberName,
      serviceId: bookingStatus.serviceId,
      serviceName: serviceName,
      date: bookingStatus.date,
      startTime: bookingStatus.startTime,
      endTime: bookingStatus.endTime ?? endTime,
      status: bookingStatus.status,
      statusToken: statusToken,
      customerName: customerName,
      customerWhatsApp: customerWhatsApp,
      servicePrice: servicePrice,
      serviceDuration: serviceDuration,
    );
  }
}

class BookingStatus {
  const BookingStatus({
    required this.bookingId,
    required this.barbershopId,
    required this.barberId,
    required this.serviceId,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
  });

  factory BookingStatus.fromJson(Map<String, dynamic> json) {
    final endTime = json['end_time'];
    if (endTime != null && endTime is! String) {
      throw const FormatException('Jam selesai booking tidak valid.');
    }

    return BookingStatus(
      bookingId: _bookingInt(json, 'booking_id'),
      barbershopId: _bookingInt(json, 'barbershop_id'),
      barberId: _bookingInt(json, 'barber_id'),
      serviceId: _bookingInt(json, 'service_id'),
      date: _bookingString(json, 'date'),
      startTime: _bookingString(json, 'start_time'),
      endTime: endTime as String?,
      status: _bookingString(json, 'status'),
    );
  }

  final int bookingId;
  final int barbershopId;
  final int barberId;
  final int serviceId;
  final String date;
  final String startTime;
  final String? endTime;
  final String status;
}

Map<String, dynamic> _bookingObject(Object? value, String field) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  throw FormatException('$field memiliki format tidak valid.');
}

int _bookingInt(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    final parsed = int.tryParse(value.trim());
    if (parsed != null) {
      return parsed;
    }
  }

  throw FormatException('$field memiliki format tidak valid.');
}

/// Jam selesai dari respons booking. Jika server tidak mengirimnya
/// (misalnya booking lama tanpa end_time), hitung dari durasi layanan
/// agar receipt tetap dapat ditampilkan alih-alih gagal parsing
/// setelah booking sebenarnya sudah tersimpan di server.
String _bookingEndTime(
  Map<String, dynamic> json, {
  required int? durationMinutes,
}) {
  final value = json['end_time'];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  if (value != null) {
    throw const FormatException('end_time memiliki format tidak valid.');
  }

  final startTime = _bookingString(json, 'start_time');
  if (durationMinutes == null) {
    return startTime;
  }

  final parts = startTime.split(':');
  if (parts.length < 2) {
    return startTime;
  }
  final startMinutes =
      (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  final endMinutes = startMinutes + durationMinutes;
  final hours = (endMinutes ~/ 60).toString().padLeft(2, '0');
  final minutes = (endMinutes % 60).toString().padLeft(2, '0');
  return '$hours:$minutes';
}

String _bookingString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is String) {
    return value;
  }

  throw FormatException('$field memiliki format tidak valid.');
}

String? _optionalBookingString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}

double? _optionalBookingDouble(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  throw FormatException('$field memiliki format tidak valid.');
}

int? _optionalBookingInt(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toInt();
  }
  throw FormatException('$field memiliki format tidak valid.');
}
