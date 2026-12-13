class OwnerServiceItem {
  const OwnerServiceItem({
    required this.id,
    required this.barbershopId,
    required this.name,
    required this.photo,
    required this.price,
    required this.duration,
    required this.description,
    required this.isAvailable,
  });

  factory OwnerServiceItem.fromJson(Map<String, dynamic> json) {
    final price = num.tryParse('${json['price']}');
    if (price == null) {
      throw const FormatException('Harga layanan memiliki format tidak valid.');
    }

    return OwnerServiceItem(
      id: _requiredInt(json, 'service_id'),
      barbershopId: _requiredInt(json, 'go_barbershop_id'),
      name: _requiredString(json, 'service_name'),
      photo: _optionalString(json, 'photo'),
      price: price.toDouble(),
      duration: _requiredInt(json, 'duration'),
      description: _optionalString(json, 'description'),
      isAvailable: json['is_available'] == true,
    );
  }

  final int id;
  final int barbershopId;
  final String name;
  final String? photo;
  final double price;
  final int duration;
  final String? description;
  final bool isAvailable;
}

class OwnerBarberItem {
  const OwnerBarberItem({
    required this.id,
    required this.barbershopId,
    required this.name,
    required this.specialty,
    required this.photo,
  });

  factory OwnerBarberItem.fromJson(Map<String, dynamic> json) {
    return OwnerBarberItem(
      id: _requiredInt(json, 'barber_id'),
      barbershopId: _requiredInt(json, 'go_barbershop_id'),
      name: _requiredString(json, 'barber_name'),
      specialty: _optionalString(json, 'specialty') ?? '',
      photo: _optionalString(json, 'photo'),
    );
  }

  final int id;
  final int barbershopId;
  final String name;
  final String specialty;
  final String? photo;
}

class OwnerBarberScheduleItem {
  const OwnerBarberScheduleItem({
    required this.id,
    required this.barberId,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.status,
  });

  factory OwnerBarberScheduleItem.fromJson(Map<String, dynamic> json) {
    return OwnerBarberScheduleItem(
      id: _requiredInt(json, 'barber_schedule_id'),
      barberId: _requiredInt(json, 'barber_id'),
      day: _requiredString(json, 'day'),
      startTime: _requiredString(json, 'start_time'),
      endTime: _requiredString(json, 'end_time'),
      status: json['status'] == true,
    );
  }

  final int id;
  final int barberId;
  final String day;
  final String startTime;
  final String endTime;
  final bool status;
}

class OwnerBooking {
  const OwnerBooking({
    required this.bookingId,
    required this.barbershopId,
    required this.date,
    required this.startTime,
    required this.status,
    required this.allowedTransitions,
    this.barbershopName,
    this.customerName,
    this.customerWhatsApp,
    this.serviceId,
    this.serviceName,
    this.servicePrice,
    this.barberId,
    this.barberName,
    this.endTime,
  });

  factory OwnerBooking.fromJson(Map<String, dynamic> json) {
    final transitions = json['allowed_transitions'];
    return OwnerBooking(
      bookingId: _requiredInt(json, 'booking_id'),
      barbershopId: _requiredInt(json, 'barbershop_id'),
      barbershopName: _optionalString(json, 'barbershop_name'),
      customerName: _optionalString(json, 'customer_name'),
      customerWhatsApp: _optionalString(json, 'customer_whatsapp'),
      serviceId: _optionalInt(json, 'service_id'),
      serviceName: _optionalString(json, 'service_name'),
      servicePrice: json['service_price'] == null
          ? null
          : num.tryParse('${json['service_price']}')?.toDouble(),
      barberId: _optionalInt(json, 'barber_id'),
      barberName: _optionalString(json, 'barber_name'),
      date: _requiredString(json, 'date'),
      startTime: _requiredString(json, 'start_time'),
      endTime: _optionalString(json, 'end_time'),
      status: _requiredString(json, 'status'),
      allowedTransitions: transitions is List
          ? [
              for (final entry in transitions)
                if (entry is String) entry,
            ]
          : const [],
    );
  }

  final int bookingId;
  final int barbershopId;
  final String? barbershopName;
  final String? customerName;
  final String? customerWhatsApp;
  final int? serviceId;
  final String? serviceName;
  final double? servicePrice;
  final int? barberId;
  final String? barberName;
  final String date;
  final String startTime;
  final String? endTime;
  final String status;
  final List<String> allowedTransitions;
}

Map<String, dynamic> requiredOwnerObject(Object? value, String field) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}

int _requiredInt(Map<String, dynamic> json, String field) {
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

int? _optionalInt(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse('$value'.trim());
}

String _requiredString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is String) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}

String? _optionalString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}
