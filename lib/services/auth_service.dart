import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/models/owner_management_models.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/web_storage.dart';
import 'package:http/http.dart' as http;

abstract interface class OwnerTokenStore {
  Future<String?> read();

  Future<void> write(String token);

  Future<void> delete();
}

class PlatformOwnerTokenStore implements OwnerTokenStore {
  const PlatformOwnerTokenStore({this.storage = const FlutterSecureStorage()});

  static const _tokenKey = 'gobarber.owner.access_token.v1';
  static String? _webToken;

  final FlutterSecureStorage storage;

  @override
  Future<String?> read() {
    if (kIsWeb) {
      final stored = readSessionStorage(_tokenKey);
      if (stored != null && stored.isNotEmpty) {
        _webToken = stored;
        return Future.value(stored);
      }
      return Future.value(_webToken);
    }
    return storage.read(key: _tokenKey);
  }

  @override
  Future<void> write(String token) {
    if (kIsWeb) {
      _webToken = token;
      writeSessionStorage(_tokenKey, token);
      return Future<void>.value();
    }
    return storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<void> delete() {
    if (kIsWeb) {
      _webToken = null;
      removeSessionStorage(_tokenKey);
      return Future<void>.value();
    }
    return storage.delete(key: _tokenKey);
  }
}

class AuthService {
  const AuthService({
    this.client,
    this.baseUrl = const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:3000/api/v1',
    ),
    this.tokenStore = const PlatformOwnerTokenStore(),
  });

  final http.Client? client;
  final String baseUrl;
  final OwnerTokenStore tokenStore;

  Future<OwnerSession> registerOwner({
    required String email,
    required String password,
  }) {
    return _authenticate('register', {
      'email': email.trim(),
      'password': password,
    });
  }

  Future<OwnerSession> loginOwner({
    required String email,
    required String password,
  }) {
    return _authenticate('login', {
      'email': email.trim(),
      'password': password,
    });
  }

  Future<OwnerSession?> restoreSession() async {
    final String? token;
    try {
      token = await tokenStore.read();
    } catch (_) {
      throw const ApiException(
        'Penyimpanan sesi Owner tidak dapat diakses.',
        null,
        failureType: 'secure storage',
      );
    }

    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await _request(
        'GET',
        'auth/me',
        headers: {'Authorization': 'Bearer $token'},
      );
      final account = OwnerAccount.fromMeData(
        _asObject(response['data'], 'data'),
      );
      if (account.role != 'owner') {
        throw ApiException(
          'Akun ini tidak memiliki akses Owner.',
          403,
          endpoint: 'GET ${_endpoint('auth/me')}',
          failureType: 'authorization',
        );
      }

      return OwnerSession(
        accessToken: token,
        tokenType: 'Bearer',
        account: account,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _deleteToken();
      }
      rethrow;
    } on FormatException catch (error) {
      throw ApiException(
        error.message.toString(),
        null,
        endpoint: _endpoint('auth/me'),
        failureType: 'JSON parsing',
      );
    }
  }

  Future<OwnerProfile> updateOwnerProfile({
    required String name,
    required String phone,
  }) async {
    final token = await _readToken();
    if (token == null) {
      throw const ApiException(
        'Login Owner diperlukan.',
        401,
        failureType: 'authentication',
      );
    }

    final response = await _request(
      'PUT',
      'auth/profile',
      headers: {'Authorization': 'Bearer $token'},
      body: {'nama_owners': name.trim(), 'phone': phone.trim()},
    );
    return OwnerProfile.fromJson(_asObject(response['data'], 'data'));
  }

  Future<List<OwnerBarbershop>> fetchOwnerBarbershops() async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/barbershops',
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = response['data'];
    if (data is! List) {
      throw ApiException(
        'Daftar barbershop Owner memiliki format JSON tidak valid.',
        null,
        endpoint: _endpoint('owner/barbershops'),
        failureType: 'JSON parsing',
      );
    }

    try {
      return data
          .map((item) => OwnerBarbershop.fromJson(_asObject(item, 'data item')))
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(
        error.message.toString(),
        null,
        endpoint: _endpoint('owner/barbershops'),
        failureType: 'JSON parsing',
      );
    }
  }

  Future<OwnerBarbershop> createOwnerBarbershop({
    required String name,
    required String description,
    required String city,
    required String province,
    required String openTime,
    required String closeTime,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'POST',
      'owner/barbershops',
      headers: {'Authorization': 'Bearer $token'},
      body: _barbershopBody(
        name: name,
        description: description,
        city: city,
        province: province,
        openTime: openTime,
        closeTime: closeTime,
      ),
    );
    return OwnerBarbershop.fromJson(_asObject(response['data'], 'data'));
  }

  Future<OwnerBarbershop> updateOwnerBarbershop({
    required int id,
    required String name,
    required String description,
    required String city,
    required String province,
    required String openTime,
    required String closeTime,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'PUT',
      'owner/barbershops/$id',
      headers: {'Authorization': 'Bearer $token'},
      body: _barbershopBody(
        name: name,
        description: description,
        city: city,
        province: province,
        openTime: openTime,
        closeTime: closeTime,
      ),
    );
    return OwnerBarbershop.fromJson(_asObject(response['data'], 'data'));
  }

  Future<void> deleteOwnerBarbershop(int id) async {
    final token = await _requireToken();
    await _request(
      'DELETE',
      'owner/barbershops/$id',
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<List<OwnerServiceItem>> fetchOwnerServices(int barbershopId) async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/barbershops/$barbershopId/services',
      headers: {'Authorization': 'Bearer $token'},
    );
    return _parseList(response, OwnerServiceItem.fromJson);
  }

  Future<OwnerServiceItem> createOwnerService({
    required int barbershopId,
    required String name,
    required double price,
    required int duration,
    String? description,
    String? photo,
    bool isAvailable = true,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'POST',
      'owner/barbershops/$barbershopId/services',
      headers: {'Authorization': 'Bearer $token'},
      body: _serviceBody(
        name: name,
        price: price,
        duration: duration,
        description: description,
        photo: photo,
        isAvailable: isAvailable,
      ),
    );
    return OwnerServiceItem.fromJson(_asObject(response['data'], 'data'));
  }

  Future<OwnerServiceItem> updateOwnerService({
    required int barbershopId,
    required int serviceId,
    required String name,
    required double price,
    required int duration,
    String? description,
    String? photo,
    bool isAvailable = true,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'PUT',
      'owner/barbershops/$barbershopId/services/$serviceId',
      headers: {'Authorization': 'Bearer $token'},
      body: _serviceBody(
        name: name,
        price: price,
        duration: duration,
        description: description,
        photo: photo,
        isAvailable: isAvailable,
      ),
    );
    return OwnerServiceItem.fromJson(_asObject(response['data'], 'data'));
  }

  Future<void> deleteOwnerService({
    required int barbershopId,
    required int serviceId,
  }) async {
    final token = await _requireToken();
    await _request(
      'DELETE',
      'owner/barbershops/$barbershopId/services/$serviceId',
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<List<OwnerBarberItem>> fetchOwnerBarbers(int barbershopId) async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/barbershops/$barbershopId/barbers',
      headers: {'Authorization': 'Bearer $token'},
    );
    return _parseList(response, OwnerBarberItem.fromJson);
  }

  Future<OwnerBarberItem> createOwnerBarber({
    required int barbershopId,
    required String name,
    required String specialty,
    String? photo,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'POST',
      'owner/barbershops/$barbershopId/barbers',
      headers: {'Authorization': 'Bearer $token'},
      body: _barberBody(name: name, specialty: specialty, photo: photo),
    );
    return OwnerBarberItem.fromJson(_asObject(response['data'], 'data'));
  }

  Future<OwnerBarberItem> updateOwnerBarber({
    required int barbershopId,
    required int barberId,
    required String name,
    required String specialty,
    String? photo,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'PUT',
      'owner/barbershops/$barbershopId/barbers/$barberId',
      headers: {'Authorization': 'Bearer $token'},
      body: _barberBody(name: name, specialty: specialty, photo: photo),
    );
    return OwnerBarberItem.fromJson(_asObject(response['data'], 'data'));
  }

  Future<void> deleteOwnerBarber({
    required int barbershopId,
    required int barberId,
  }) async {
    final token = await _requireToken();
    await _request(
      'DELETE',
      'owner/barbershops/$barbershopId/barbers/$barberId',
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<List<OwnerBarberScheduleItem>> fetchOwnerBarberSchedules({
    required int barbershopId,
    required int barberId,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/barbershops/$barbershopId/barbers/$barberId/schedules',
      headers: {'Authorization': 'Bearer $token'},
    );
    return _parseList(response, OwnerBarberScheduleItem.fromJson);
  }

  Future<OwnerBarberScheduleItem> createOwnerBarberSchedule({
    required int barbershopId,
    required int barberId,
    required String day,
    required String startTime,
    required String endTime,
    bool status = true,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'POST',
      'owner/barbershops/$barbershopId/barbers/$barberId/schedules',
      headers: {'Authorization': 'Bearer $token'},
      body: _scheduleBody(
        day: day,
        startTime: startTime,
        endTime: endTime,
        status: status,
      ),
    );
    return OwnerBarberScheduleItem.fromJson(
      _asObject(response['data'], 'data'),
    );
  }

  Future<OwnerBarberScheduleItem> updateOwnerBarberSchedule({
    required int barbershopId,
    required int barberId,
    required int scheduleId,
    required String day,
    required String startTime,
    required String endTime,
    bool status = true,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'PUT',
      'owner/barbershops/$barbershopId/barbers/$barberId/schedules/$scheduleId',
      headers: {'Authorization': 'Bearer $token'},
      body: _scheduleBody(
        day: day,
        startTime: startTime,
        endTime: endTime,
        status: status,
      ),
    );
    return OwnerBarberScheduleItem.fromJson(
      _asObject(response['data'], 'data'),
    );
  }

  Future<void> deleteOwnerBarberSchedule({
    required int barbershopId,
    required int barberId,
    required int scheduleId,
  }) async {
    final token = await _requireToken();
    await _request(
      'DELETE',
      'owner/barbershops/$barbershopId/barbers/$barberId/schedules/$scheduleId',
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<List<OwnerBooking>> fetchOwnerBookings({
    int? barbershopId,
    String? status,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/bookings',
      headers: {'Authorization': 'Bearer $token'},
      queryParameters: {
        if (barbershopId != null) 'barbershop_id': '$barbershopId',
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return _parseList(response, OwnerBooking.fromJson);
  }

  Future<OwnerBooking> fetchOwnerBooking(int bookingId) async {
    final token = await _requireToken();
    final response = await _request(
      'GET',
      'owner/bookings/$bookingId',
      headers: {'Authorization': 'Bearer $token'},
    );
    return OwnerBooking.fromJson(_asObject(response['data'], 'data'));
  }

  Future<OwnerBooking> updateOwnerBookingStatus({
    required int bookingId,
    required String status,
  }) async {
    final token = await _requireToken();
    final response = await _request(
      'PATCH',
      'owner/bookings/$bookingId/status',
      headers: {'Authorization': 'Bearer $token'},
      body: {'status': status},
    );
    return OwnerBooking.fromJson(_asObject(response['data'], 'data'));
  }

  List<T> _parseList<T>(
    Map<String, dynamic> response,
    T Function(Map<String, dynamic>) parser,
  ) {
    final data = response['data'];
    if (data is! List) {
      throw ApiException(
        'Daftar data Owner memiliki format JSON tidak valid.',
        null,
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
        failureType: 'JSON parsing',
      );
    }
  }

  Future<void> logoutOwner() async {
    final token = await _readToken();
    if (token == null) {
      return;
    }

    try {
      await _request(
        'POST',
        'auth/logout',
        headers: {'Authorization': 'Bearer $token'},
        body: const {},
      );
    } on ApiException catch (error) {
      await _deleteToken();
      if (error.statusCode == 401 || error.statusCode == 403) {
        return;
      }
      rethrow;
    }

    await _deleteToken();
  }

  Future<OwnerSession> _authenticate(
    String action,
    Map<String, Object?> body,
  ) async {
    final response = await _request('POST', 'auth/$action', body: body);
    final session = OwnerSession.fromAuthData(
      _asObject(response['data'], 'data'),
    );
    if (session.account.role != 'owner' || session.tokenType != 'Bearer') {
      throw ApiException(
        'Respons autentikasi Owner tidak valid.',
        null,
        endpoint: 'POST ${_endpoint('auth/$action')}',
        failureType: 'JSON parsing',
      );
    }

    try {
      await tokenStore.write(session.accessToken);
    } catch (_) {
      throw ApiException(
        'Login berhasil, tetapi token tidak dapat disimpan dengan aman.',
        null,
        endpoint: 'POST ${_endpoint('auth/$action')}',
        failureType: 'secure storage',
      );
    }

    return await restoreSession() ?? session;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Map<String, Object?>? body,
    Map<String, String>? queryParameters,
  }) async {
    final uri = _uri(path, queryParameters: queryParameters);
    final requestHeaders = {
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      ...headers,
    };
    final requestClient = client;
    final http.Response response;
    try {
      if (requestClient != null) {
        switch (method) {
          case 'GET':
            response = await requestClient.get(uri, headers: requestHeaders);
            break;
          case 'POST':
            response = await requestClient.post(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'PUT':
            response = await requestClient.put(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'PATCH':
            response = await requestClient.patch(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'DELETE':
            response = await requestClient.delete(uri, headers: requestHeaders);
            break;
          default:
            throw StateError('Unsupported HTTP method.');
        }
      } else {
        switch (method) {
          case 'GET':
            response = await http.get(uri, headers: requestHeaders);
            break;
          case 'POST':
            response = await http.post(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'PUT':
            response = await http.put(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'PATCH':
            response = await http.patch(
              uri,
              headers: requestHeaders,
              body: jsonEncode(body),
            );
            break;
          case 'DELETE':
            response = await http.delete(uri, headers: requestHeaders);
            break;
          default:
            throw StateError('Unsupported HTTP method.');
        }
      }
    } on http.ClientException {
      throw ApiException(
        'Koneksi API Gateway gagal.',
        null,
        endpoint: '$method ${_endpoint(path)}',
        failureType: 'network',
      );
    }

    return _decodeResponse(response, method: method, endpoint: _endpoint(path));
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

  Future<String?> _readToken() async {
    try {
      return await tokenStore.read();
    } catch (_) {
      throw const ApiException(
        'Penyimpanan sesi Owner tidak dapat diakses.',
        null,
        failureType: 'secure storage',
      );
    }
  }

  Future<String> _requireToken() async {
    final token = await _readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Login Owner diperlukan.',
        401,
        failureType: 'authentication',
      );
    }
    return token;
  }

  Future<void> _deleteToken() async {
    try {
      await tokenStore.delete();
    } catch (_) {
      throw const ApiException(
        'Sesi Owner tidak dapat dihapus dari penyimpanan perangkat.',
        null,
        failureType: 'secure storage',
      );
    }
  }

  Uri _uri(String path, {Map<String, String>? queryParameters}) {
    final baseUri = Uri.parse(baseUrl);
    final basePath = baseUri.path.replaceFirst(RegExp(r'/+$'), '');
    return baseUri.replace(
      path: '$basePath/$path',
      queryParameters: queryParameters,
    );
  }

  String _endpoint(String path) {
    final uri = _uri(path);
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
    ).toString();
  }
}

Map<String, Object?> _barbershopBody({
  required String name,
  required String description,
  required String city,
  required String province,
  required String openTime,
  required String closeTime,
}) {
  return {
    'barbershop_name': name.trim(),
    'description': description.trim(),
    'city': city.trim(),
    'province': province.trim(),
    'open_time': openTime.trim(),
    'close_time': closeTime.trim(),
  };
}

Map<String, Object?> _serviceBody({
  required String name,
  required double price,
  required int duration,
  String? description,
  String? photo,
  required bool isAvailable,
}) {
  return {
    'service_name': name.trim(),
    'price': price,
    'duration': duration,
    'description': description?.trim().isEmpty ?? true
        ? null
        : description!.trim(),
    'photo': photo?.trim().isEmpty ?? true ? null : photo!.trim(),
    'is_available': isAvailable,
  };
}

Map<String, Object?> _barberBody({
  required String name,
  required String specialty,
  String? photo,
}) {
  return {
    'barber_name': name.trim(),
    'specialty': specialty.trim(),
    'photo': photo?.trim().isEmpty ?? true ? null : photo!.trim(),
  };
}

Map<String, Object?> _scheduleBody({
  required String day,
  required String startTime,
  required String endTime,
  required bool status,
}) {
  return {
    'day': day,
    'start_time': startTime.trim(),
    'end_time': endTime.trim(),
    'status': status,
  };
}

Map<String, dynamic> _asObject(Object? value, String field) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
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
