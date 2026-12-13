class Barbershop {
  const Barbershop({
    required this.id,
    required this.name,
    required this.description,
    required this.photo,
    required this.openTime,
    required this.closeTime,
    required this.city,
    required this.province,
  });

  factory Barbershop.fromJson(Map<String, dynamic> json) {
    final location = json['location'];
    if (location != null && location is! Map<String, dynamic>) {
      throw const FormatException(
        'Lokasi barbershop memiliki format tidak valid.',
      );
    }

    return Barbershop(
      id: _requiredInt(json, 'go_barbershop_id'),
      name: _requiredString(json, 'barbershop_name'),
      description: _optionalString(json, 'description'),
      photo: _optionalString(json, 'photo'),
      openTime: _requiredString(json, 'open_time'),
      closeTime: _requiredString(json, 'close_time'),
      city: location == null ? null : _optionalString(location, 'city'),
      province: location == null ? null : _optionalString(location, 'province'),
    );
  }

  final int id;
  final String name;
  final String? description;
  final String? photo;
  final String openTime;
  final String closeTime;
  final String? city;
  final String? province;

  String get locationLabel => [
    city,
    province,
  ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
}

class CatalogService {
  const CatalogService({
    required this.id,
    required this.name,
    required this.photo,
    required this.price,
    required this.duration,
    required this.isAvailable,
  });

  factory CatalogService.fromJson(Map<String, dynamic> json) {
    final price = json['price'];
    if (price is! num && price is! String) {
      throw const FormatException('Harga layanan memiliki format tidak valid.');
    }
    final parsedPrice = num.tryParse(price.toString());
    if (parsedPrice == null) {
      throw const FormatException('Harga layanan memiliki format tidak valid.');
    }

    final availability = json['is_available'];
    if (availability is! bool) {
      throw const FormatException(
        'Status ketersediaan layanan memiliki format tidak valid.',
      );
    }

    return CatalogService(
      id: _requiredInt(json, 'service_id'),
      name: _requiredString(json, 'service_name'),
      photo: _optionalString(json, 'photo'),
      price: parsedPrice.toDouble(),
      duration: _requiredInt(json, 'duration'),
      isAvailable: availability,
    );
  }

  final int id;
  final String name;
  final String? photo;
  final double price;
  final int duration;
  final bool isAvailable;
}

class Barber {
  const Barber({
    required this.id,
    required this.name,
    required this.specialty,
    required this.photo,
  });

  factory Barber.fromJson(Map<String, dynamic> json) {
    return Barber(
      id: _requiredInt(json, 'barber_id'),
      name: _requiredString(json, 'barber_name'),
      specialty: _requiredString(json, 'specialty'),
      photo: _optionalString(json, 'photo'),
    );
  }

  final int id;
  final String name;
  final String specialty;
  final String? photo;
}

class ScheduleAvailability {
  const ScheduleAvailability({
    required this.date,
    required this.day,
    required this.intervals,
  });

  factory ScheduleAvailability.fromJson(Map<String, dynamic> json) {
    final intervals = json['intervals'];
    if (intervals is! List) {
      throw const FormatException(
        'Rentang jadwal memiliki format tidak valid.',
      );
    }

    return ScheduleAvailability(
      date: _requiredString(json, 'date'),
      day: _requiredString(json, 'day'),
      intervals: intervals
          .map(
            (interval) => ScheduleInterval.fromJson(
              _requiredObject(interval, 'interval'),
            ),
          )
          .toList(growable: false),
    );
  }

  final String date;
  final String day;
  final List<ScheduleInterval> intervals;
}

class ScheduleInterval {
  const ScheduleInterval({required this.startTime, required this.endTime});

  factory ScheduleInterval.fromJson(Map<String, dynamic> json) {
    return ScheduleInterval(
      startTime: _requiredString(json, 'start_time'),
      endTime: _requiredString(json, 'end_time'),
    );
  }

  final String startTime;
  final String endTime;
}

Map<String, dynamic> _requiredObject(Object? value, String field) {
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

  throw FormatException('$field memiliki format tidak valid.');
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
