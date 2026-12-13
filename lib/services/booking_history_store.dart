import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/services/web_storage.dart';

abstract interface class BookingHistoryStore {
  Future<List<BookingReceipt>> readAll();

  Future<void> writeAll(List<BookingReceipt> bookings);
}

class SecureBookingHistoryStore implements BookingHistoryStore {
  const SecureBookingHistoryStore({
    this.storage = const FlutterSecureStorage(),
  });

  static const _historyKey = 'gobarber.customer.booking_history.v1';
  static String? _webMemoryFallback;

  final FlutterSecureStorage storage;

  @override
  Future<List<BookingReceipt>> readAll() async {
    final String? encoded;
    if (kIsWeb) {
      encoded = readLocalStorage(_historyKey) ?? _webMemoryFallback;
    } else {
      encoded = await storage.read(key: _historyKey);
    }

    if (encoded == null || encoded.isEmpty) {
      return const [];
    }

    final decoded = jsonDecode(encoded);
    if (decoded is! List) {
      throw const FormatException('Riwayat booking tersimpan tidak valid.');
    }

    return decoded
        .map((entry) => BookingReceipt.fromJson(_storedBooking(entry)))
        .toList(growable: false);
  }

  @override
  Future<void> writeAll(List<BookingReceipt> bookings) async {
    final encoded = jsonEncode(
      bookings.map((booking) => booking.toJson()).toList(),
    );
    if (kIsWeb) {
      _webMemoryFallback = encoded;
      writeLocalStorage(_historyKey, encoded);
      return;
    }

    await storage.write(key: _historyKey, value: encoded);
  }
}

extension BookingHistoryStoreOperations on BookingHistoryStore {
  Future<void> upsert(BookingReceipt booking) async {
    final bookings = List<BookingReceipt>.of(await readAll());
    bookings.removeWhere((saved) => saved.bookingId == booking.bookingId);
    bookings.insert(0, booking);
    await writeAll(bookings);
  }
}

Map<String, dynamic> _storedBooking(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  throw const FormatException('Data booking tersimpan tidak valid.');
}
