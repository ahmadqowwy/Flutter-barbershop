import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('login, restore, and logout use the gateway JWT only', () async {
    final tokenStore = _MemoryOwnerTokenStore();
    final requests = <http.Request>[];
    final service = AuthService(
      baseUrl: 'http://gateway.test/api/v1',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/login')) {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {
            'email': 'owner@example.test',
            'password': 'valid-password',
          });
          return _jsonResponse(_loginResponse());
        }
        if (request.url.path.endsWith('/auth/me')) {
          expect(request.headers['authorization'], 'Bearer gateway-jwt');
          return _jsonResponse(_meResponse());
        }
        if (request.url.path.endsWith('/auth/logout')) {
          expect(request.headers['authorization'], 'Bearer gateway-jwt');
          return _jsonResponse({
            'success': true,
            'message': 'Logout berhasil.',
          });
        }
        fail('Unexpected endpoint: ${request.url.path}');
      }),
    );

    final loggedIn = await service.loginOwner(
      email: ' owner@example.test ',
      password: 'valid-password',
    );
    expect(loggedIn.accessToken, 'gateway-jwt');
    expect(loggedIn.account.role, 'owner');
    expect(tokenStore.token, 'gateway-jwt');

    final restored = await service.restoreSession();
    expect(restored?.account.ownerId, 9);
    await service.logoutOwner();

    expect(tokenStore.token, isNull);
    expect(requests.map((request) => request.url.path), [
      '/api/v1/auth/login',
      '/api/v1/auth/me',
      '/api/v1/auth/me',
      '/api/v1/auth/logout',
    ]);
  });

  test(
    'registration uses the gateway register endpoint and stores access_token',
    () async {
      final tokenStore = _MemoryOwnerTokenStore();
      final requestPaths = <String>[];
      final service = AuthService(
        baseUrl: 'http://gateway.test/api/v1',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          requestPaths.add(request.url.path);
          return _jsonResponse(
            request.url.path.endsWith('/auth/me')
                ? _meResponse()
                : _loginResponse(),
          );
        }),
      );

      final session = await service.registerOwner(
        email: 'owner@example.test',
        password: 'valid-password',
      );

      expect(session, isA<OwnerSession>());
      expect(tokenStore.token, 'gateway-jwt');
      expect(requestPaths, ['/api/v1/auth/register', '/api/v1/auth/me']);
    },
  );

  test(
    'login rejects a response that exposes a Laravel Sanctum token',
    () async {
      final tokenStore = _MemoryOwnerTokenStore();
      final service = AuthService(
        baseUrl: 'http://gateway.test/api/v1',
        tokenStore: tokenStore,
        client: MockClient((_) async {
          final response = _loginResponse();
          response['data']['token'] = 'sanctum-token-must-not-reach-flutter';
          return _jsonResponse(response);
        }),
      );

      await expectLater(
        service.loginOwner(
          email: 'owner@example.test',
          password: 'valid-password',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(tokenStore.token, isNull);
    },
  );

  test(
    'failed login preserves the Laravel status and does not store a token',
    () async {
      final tokenStore = _MemoryOwnerTokenStore();
      final service = AuthService(
        baseUrl: 'http://gateway.test/api/v1',
        tokenStore: tokenStore,
        client: MockClient((_) async {
          return _jsonResponse({
            'success': false,
            'message': 'Email atau password tidak sesuai.',
          }, statusCode: 401);
        }),
      );

      await expectLater(
        service.loginOwner(
          email: 'owner@example.test',
          password: 'wrong-password',
        ),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having(
                (error) => error.message,
                'message',
                'Email atau password tidak sesuai.',
              ),
        ),
      );
      expect(tokenStore.token, isNull);
    },
  );

  test(
    'an expired or revoked gateway token is removed during session restore',
    () async {
      final tokenStore = _MemoryOwnerTokenStore()..token = 'expired-jwt';
      final service = AuthService(
        baseUrl: 'http://gateway.test/api/v1',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer expired-jwt');
          return _jsonResponse({
            'success': false,
            'message': 'Sesi tidak aktif.',
          }, statusCode: 401);
        }),
      );

      await expectLater(
        service.restoreSession(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(tokenStore.token, isNull);
    },
  );

  test(
    'owner barber, schedule, and booking endpoints use the gateway JWT',
    () async {
      final tokenStore = _MemoryOwnerTokenStore()..token = 'gateway-jwt';
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://gateway.test/api/v1',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          requests.add(request);
          expect(request.headers['authorization'], 'Bearer gateway-jwt');
          final path = request.url.path;
          if (path.endsWith('/barbers/5/schedules/11')) {
            return _jsonResponse({'success': true, 'data': null});
          }
          if (path.endsWith('/barbers/5/schedules')) {
            return _jsonResponse({
              'success': true,
              'data': {
                'barber_schedule_id': 11,
                'barber_id': 5,
                'day': 'Senin',
                'start_time': '09:00',
                'end_time': '17:00',
                'status': true,
              },
            }, statusCode: request.method == 'POST' ? 201 : 200);
          }
          if (path.endsWith('/barbers/5')) {
            return _jsonResponse({
              'success': true,
              'data': {
                'barber_id': 5,
                'go_barbershop_id': 11,
                'barber_name': 'Budi',
                'specialty': 'Fade',
                'photo': null,
              },
            });
          }
          if (path.endsWith('/owner/bookings/7001/status')) {
            return _jsonResponse({
              'success': true,
              'data': {
                'booking_id': 7001,
                'barbershop_id': 11,
                'date': '2026-12-20',
                'start_time': '09:00',
                'status': 'confirmed',
                'allowed_transitions': ['completed', 'cancelled'],
              },
            });
          }
          if (path.endsWith('/owner/bookings')) {
            return _jsonResponse({'success': true, 'data': []});
          }
          fail('Unexpected endpoint: ${request.url.path}');
        }),
      );

      final barber = await service.updateOwnerBarber(
        barbershopId: 11,
        barberId: 5,
        name: 'Budi',
        specialty: 'Fade',
      );
      expect(barber.name, 'Budi');

      final schedule = await service.createOwnerBarberSchedule(
        barbershopId: 11,
        barberId: 5,
        day: 'Senin',
        startTime: '09:00',
        endTime: '17:00',
      );
      expect(schedule.id, 11);

      await service.deleteOwnerBarberSchedule(
        barbershopId: 11,
        barberId: 5,
        scheduleId: 11,
      );

      final bookings = await service.fetchOwnerBookings(
        barbershopId: 11,
        status: 'pending',
      );
      expect(bookings, isEmpty);

      final updated = await service.updateOwnerBookingStatus(
        bookingId: 7001,
        status: 'confirmed',
      );
      expect(updated.status, 'confirmed');
      expect(updated.allowedTransitions, ['completed', 'cancelled']);

      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'PUT /api/v1/owner/barbershops/11/barbers/5',
        'POST /api/v1/owner/barbershops/11/barbers/5/schedules',
        'DELETE /api/v1/owner/barbershops/11/barbers/5/schedules/11',
        'GET /api/v1/owner/bookings',
        'PATCH /api/v1/owner/bookings/7001/status',
      ]);
      expect(requests[3].url.queryParameters, {
        'barbershop_id': '11',
        'status': 'pending',
      });
      expect(jsonDecode(requests[4].body), {'status': 'confirmed'});
    },
  );
}

class _MemoryOwnerTokenStore implements OwnerTokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async {
    token = value;
  }

  @override
  Future<void> delete() async {
    token = null;
  }
}

Map<String, dynamic> _loginResponse() {
  return {
    'success': true,
    'message': 'Login berhasil.',
    'data': {
      'access_token': 'gateway-jwt',
      'token_type': 'Bearer',
      'expires_in': 900,
      'user': {'user_id': 17, 'email': 'owner@example.test', 'role': 'owner'},
      'owner': {
        'owner_id': 9,
        'nama_owners': 'Owner Test',
        'phone': '0800000000',
      },
    },
  };
}

Map<String, dynamic> _meResponse() {
  return {
    'success': true,
    'data': {
      'user_id': 17,
      'email': 'owner@example.test',
      'role': 'owner',
      'owner': {
        'owner_id': 9,
        'nama_owners': 'Owner Test',
        'phone': '0800000000',
      },
    },
  };
}

http.Response _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: {'content-type': 'application/json'},
  );
}
