import 'dart:convert';

import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/models/catalog_models.dart';
import 'package:http/http.dart' as http;

class ApiService {
  const ApiService({
    this.client,
    this.baseUrl = const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:3000/api/v1',
    ),
  });

  final http.Client? client;
  final String baseUrl;

  String? resolveImageUrl(String? photo) {
    if (photo == null || photo.trim().isEmpty) {
      return null;
    }

    final photoUri = Uri.tryParse(photo);
    if (photoUri?.hasScheme ?? false) {
      return photo;
    }

    final storagePath = photo.startsWith('/')
        ? photo
        : '/storage/${photo.replaceFirst(RegExp(r'^/+'), '')}';

    return Uri.parse(baseUrl).resolve('/').resolve(storagePath).toString();
  }

  Future<List<Barbershop>> fetchBarbershops() async {
    return _getList('barbershops', Barbershop.fromJson);
  }

  Future<List<CatalogService>> fetchServices(int barbershopId) async {
    return _getList(
      'barbershops/$barbershopId/services',
      CatalogService.fromJson,
    );
  }

  Future<List<Barber>> fetchBarbers(int barbershopId) async {
    return _getList('barbershops/$barbershopId/barbers', Barber.fromJson);
  }

  Future<ScheduleAvailability> fetchSchedule({
    required int barbershopId,
    required int barberId,
    required DateTime date,
  }) async {
    final response = await _getJson(
      'barbershops/$barbershopId/barbers/$barberId/schedule',
      queryParameters: {'date': _dateValue(date)},
    );

    return _parseData(
      'barbershops/$barbershopId/barbers/$barberId/schedule',
      response,
      ScheduleAvailability.fromJson,
    );
  }

  Future<BookingAvailability> fetchAvailability({
    required int barbershopId,
    required int barberId,
    required int serviceId,
    required DateTime date,
  }) async {
    final response = await _getJson(
      'barbershops/$barbershopId/barbers/$barberId/availability',
      queryParameters: {
        'date': _dateValue(date),
        'service_id': serviceId.toString(),
      },
    );

    return _parseData(
      'barbershops/$barbershopId/barbers/$barberId/availability',
      response,
      BookingAvailability.fromJson,
    );
  }

  Future<BookingReceipt> createBooking({
    required int barbershopId,
    required String barbershopName,
    required int serviceId,
    required String serviceName,
    required int barberId,
    required String barberName,
    required DateTime date,
    required String startTime,
    required String customerName,
    required String customerWhatsApp,
    double? servicePrice,
    int? serviceDuration,
  }) async {
    final response = await _postJson(
      'barbershops/$barbershopId/bookings',
      body: {
        'service_id': serviceId,
        'barber_id': barberId,
        'date': _dateValue(date),
        'start_time': startTime,
        'customer_name': customerName.trim(),
        'customer_whatsapp': customerWhatsApp.trim(),
      },
    );
    final receiptData = _asObject(response['data'], 'data');

    return BookingReceipt.fromApiJson(
      receiptData,
      barbershopName: barbershopName,
      barberName: barberName,
      serviceName: serviceName,
      servicePrice: servicePrice,
      serviceDuration: serviceDuration,
    );
  }

  Future<BookingStatus> fetchBookingStatus({
    required int bookingId,
    required String statusToken,
  }) async {
    final response = await _getJson(
      'bookings/$bookingId/status',
      headers: {'Authorization': 'Bearer $statusToken'},
    );

    return BookingStatus.fromJson(_asObject(response['data'], 'data'));
  }

  Future<List<T>> _getList<T>(
    String path,
    T Function(Map<String, dynamic>) parser,
  ) async {
    final response = await _getJson(path);
    final data = response['data'];
    if (data is! List) {
      throw ApiException(
        'Daftar katalog memiliki format JSON tidak valid.',
        null,
        endpoint: _diagnosticEndpoint(_uri(path)),
        failureType: 'JSON parsing',
      );
    }

    try {
      return data
          .map((item) => parser(_asObject(item, 'data item')))
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(
        error.message.toString(),
        null,
        endpoint: _diagnosticEndpoint(_uri(path)),
        failureType: 'JSON parsing',
      );
    }
  }

  T _parseData<T>(
    String path,
    Map<String, dynamic> response,
    T Function(Map<String, dynamic>) parser,
  ) {
    try {
      return parser(_asObject(response['data'], 'data'));
    } on FormatException catch (error) {
      throw ApiException(
        error.message.toString(),
        null,
        endpoint: _diagnosticEndpoint(_uri(path)),
        failureType: 'JSON parsing',
      );
    }
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String> headers = const {},
  }) async {
    final uri = _uri(path, queryParameters: queryParameters);
    final requestHeaders = {'Accept': 'application/json', ...headers};
    final requestClient = client;
    final http.Response response;
    try {
      response = requestClient == null
          ? await http.get(uri, headers: requestHeaders)
          : await requestClient.get(uri, headers: requestHeaders);
    } on http.ClientException catch (error) {
      throw ApiException(
        'Koneksi API gagal. Di browser, penyebabnya dapat berupa CORS, '
        'jaringan, atau server tidak terjangkau.',
        null,
        endpoint: _diagnosticEndpoint(uri),
        failureType: 'network/${error.runtimeType}',
      );
    }

    return _decodeResponse(
      response,
      method: 'GET',
      endpoint: _diagnosticEndpoint(uri),
    );
  }

  Future<Map<String, dynamic>> _postJson(
    String path, {
    required Map<String, Object?> body,
  }) async {
    final uri = _uri(path);
    const headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    final encodedBody = jsonEncode(body);
    final requestClient = client;
    final http.Response response;
    try {
      response = requestClient == null
          ? await http.post(uri, headers: headers, body: encodedBody)
          : await requestClient.post(uri, headers: headers, body: encodedBody);
    } on http.ClientException catch (error) {
      throw ApiException(
        'Koneksi API gagal. Di browser, penyebabnya dapat berupa CORS, '
        'jaringan, atau server tidak terjangkau.',
        null,
        endpoint: _diagnosticEndpoint(uri),
        failureType: 'network/${error.runtimeType}',
      );
    }

    return _decodeResponse(
      response,
      method: 'POST',
      endpoint: _diagnosticEndpoint(uri),
    );
  }

  Uri _uri(String path, {Map<String, String>? queryParameters}) {
    final baseUri = Uri.parse(baseUrl);
    final basePath = baseUri.path.replaceFirst(RegExp(r'/+$'), '');
    return baseUri.replace(
      path: '$basePath/$path',
      queryParameters: queryParameters,
    );
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response, {
    required String method,
    required String endpoint,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Server mengirim respons yang bukan JSON.',
        response.statusCode,
        endpoint: '$method $endpoint',
        failureType: 'invalid JSON',
      );
    }
    final Map<String, dynamic> payload;
    try {
      payload = _asObject(decoded, 'respons API');
    } on FormatException catch (error) {
      throw ApiException(
        error.message.toString(),
        response.statusCode,
        endpoint: '$method $endpoint',
        failureType: 'JSON parsing',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload['message'];
      throw ApiException(
        message is String ? message : 'Permintaan API gagal.',
        response.statusCode,
        endpoint: '$method $endpoint',
        failureType: 'HTTP',
        validationErrors: _validationErrors(payload['errors']),
      );
    }

    if (payload['success'] != true) {
      throw ApiException(
        'Server tidak menyatakan permintaan berhasil.',
        response.statusCode,
        endpoint: '$method $endpoint',
        failureType: 'API response',
      );
    }

    return payload;
  }

  String _dateValue(DateTime date) {
    return [
      date.year.toString().padLeft(4, '0'),
      date.month.toString().padLeft(2, '0'),
      date.day.toString().padLeft(2, '0'),
    ].join('-');
  }

  String _diagnosticEndpoint(Uri uri) {
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
    ).toString();
  }
}

Map<String, dynamic> _asObject(Object? value, String field) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  throw FormatException('$field memiliki format tidak valid.');
}

class ApiException implements Exception {
  const ApiException(
    this.message,
    this.statusCode, {
    this.endpoint,
    this.failureType,
    this.validationErrors = const {},
  });

  final String message;
  final int? statusCode;
  final String? endpoint;
  final String? failureType;
  final Map<String, List<String>> validationErrors;

  @override
  String toString() {
    final diagnostics = [?failureType, ?endpoint].join('; ');
    final status = statusCode?.toString() ?? 'unknown';
    return 'ApiException($status): $message'
        '${diagnostics.isEmpty ? '' : ' [$diagnostics]'}';
  }
}

Map<String, List<String>> _validationErrors(Object? value) {
  if (value is! Map) {
    return const {};
  }

  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value is List)
        entry.key as String: [
          for (final message in entry.value)
            if (message is String) message,
        ],
  };
}
