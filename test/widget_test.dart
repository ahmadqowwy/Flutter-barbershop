import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobarber_mobile/app.dart';
import 'package:gobarber_mobile/models/booking_models.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('shows the customer home screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Haircut'), findsOneWidget);
    expect(find.text('Shaving'), findsOneWidget);
    expect(find.text('Hair Styling'), findsOneWidget);
    expect(find.text('Hair Treatment'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Booking'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('Profil navigation opens Owner authentication', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: AuthService(
          tokenStore: _MemoryOwnerTokenStore(),
          client: MockClient(
            (_) async => _jsonResponse({
              'success': false,
              'message': 'Unexpected auth request.',
            }),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Akun Owner'), findsOneWidget);
    expect(find.text('Login Owner'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters barbershops by search query', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Classic Corner');
    await tester.pumpAndSettle();

    expect(find.text('Classic Corner Barber'), findsOneWidget);
    expect(find.text('The Gentlemen’s Cut'), findsNothing);
    expect(find.text('Northside Barbers'), findsNothing);
  });

  testWidgets('shows database services, barber, and schedule in shop details', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    expect(find.text('Potong Rambut Database'), findsOneWidget);
    expect(find.text('Rp75.000'), findsOneWidget);
    expect(find.text('Barber Database · Haircut'), findsOneWidget);

    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pumpAndSettle();

    expect(find.text('09:00–12:00'), findsOneWidget);
    expect(find.text('13:00–18:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer creates a booking and sees its pending receipt', (
    WidgetTester tester,
  ) async {
    final historyStore = _FixedListBookingHistoryStore();
    var bookingRequestCount = 0;
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(
          onBookingRequest: () => bookingRequestCount++,
        ),
        authService: _guestAuthService(),
        bookingHistoryStore: historyStore,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Potong Rambut Database'));
    await tester.tap(find.text('Potong Rambut Database'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('09:00–09:45'));
    await tester.tap(find.text('09:00–09:45'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('customer-name-field')));
    await tester.enterText(
      find.byKey(const Key('customer-name-field')),
      'Pelanggan Test',
    );
    await tester.enterText(
      find.byKey(const Key('customer-whatsapp-field')),
      '081234567890',
    );
    await tester.ensureVisible(find.text('Tinjau & konfirmasi'));
    await tester.tap(find.text('Tinjau & konfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi booking').last);
    await tester.pumpAndSettle();

    expect(find.text('Reservasi berhasil dibuat'), findsOneWidget);
    expect(find.text('#7001'), findsOneWidget);
    expect(find.text('Menunggu konfirmasi'), findsNWidgets(2));
    expect(find.text('Pelanggan Test'), findsOneWidget);
    expect(find.text('6281234567890'), findsOneWidget);
    expect(find.text('Rp75.000'), findsOneWidget);
    expect(find.text('45 menit'), findsOneWidget);
    expect(bookingRequestCount, 1);
    expect(historyStore.bookings.single.bookingId, 7001);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refreshes availability when the active shift rejects a slot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(shiftRejected: true),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Potong Rambut Database'));
    await tester.tap(find.text('Potong Rambut Database'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('09:00–09:45'));
    await tester.tap(find.text('09:00–09:45'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('customer-name-field')));
    await tester.enterText(
      find.byKey(const Key('customer-name-field')),
      'Pelanggan Test',
    );
    await tester.enterText(
      find.byKey(const Key('customer-whatsapp-field')),
      '081234567890',
    );
    await tester.ensureVisible(find.text('Tinjau & konfirmasi'));
    await tester.tap(find.text('Tinjau & konfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi booking').last);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Jadwal barber berubah atau slot tidak lagi tersedia. '
        'Muat ulang dan pilih slot aktif dari daftar.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('conflicting booking prompts customer to choose another slot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(bookingConflict: true),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Potong Rambut Database'));
    await tester.tap(find.text('Potong Rambut Database'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('09:00–09:45'));
    await tester.tap(find.text('09:00–09:45'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('customer-name-field')));
    await tester.enterText(
      find.byKey(const Key('customer-name-field')),
      'Pelanggan Test',
    );
    await tester.enterText(
      find.byKey(const Key('customer-whatsapp-field')),
      '081234567890',
    );
    await tester.ensureVisible(find.text('Tinjau & konfirmasi'));
    await tester.tap(find.text('Tinjau & konfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi booking').last);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Slot baru saja dipesan pelanggan lain. Pilih slot yang tersedia.',
      ),
      findsOneWidget,
    );
    expect(find.text('Booking berhasil'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reloads the schedule when a different barber is selected', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pumpAndSettle();
    expect(find.text('09:00–12:00'), findsOneWidget);

    await tester.ensureVisible(find.text('Barber Afternoon · Haircut'));
    await tester.tap(find.text('Barber Afternoon · Haircut'));
    await tester.pumpAndSettle();

    expect(find.text('14:00–17:00'), findsOneWidget);
    expect(find.text('09:00–12:00'), findsNothing);
  });

  testWidgets('ignores a late response from the previously selected barber', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(staggerScheduleResponses: true),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pump();

    await tester.ensureVisible(find.text('Barber Afternoon · Haircut'));
    await tester.tap(find.text('Barber Afternoon · Haircut'));
    await tester.pumpAndSettle();

    expect(find.text('14:00–17:00'), findsOneWidget);
    expect(find.text('09:00–12:00'), findsNothing);
  });

  testWidgets('shows loading, empty, and error states for schedule requests', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(scheduleDelay: true),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Barber Database · Haircut'));
    await tester.tap(find.text('Barber Database · Haircut'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Barber No Schedule · Haircut'));
    await tester.tap(find.text('Barber No Schedule · Haircut'));
    await tester.pumpAndSettle();
    expect(
      find.text('Jadwal kerja belum tersedia pada tanggal ini.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Barber Error · Haircut'));
    await tester.tap(find.text('Barber Error · Haircut'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('ApiException(500): Jadwal gagal dimuat.'),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  test('requests the selected date in ISO calendar format', () async {
    late Uri requestUri;
    final apiService = ApiService(
      baseUrl: 'https://api.example.test/api',
      client: MockClient((request) async {
        requestUri = request.url;

        return _jsonResponse({
          'success': true,
          'message': 'Jadwal barber berhasil diambil.',
          'data': {'date': '2026-12-07', 'day': 'Senin', 'intervals': []},
        });
      }),
    );

    final schedule = await apiService.fetchSchedule(
      barbershopId: 2,
      barberId: 9,
      date: DateTime(2026, 12, 7, 23, 59),
    );

    expect(requestUri.path, '/api/barbershops/2/barbers/9/schedule');
    expect(requestUri.queryParameters['date'], '2026-12-07');
    expect(schedule.day, 'Senin');
  });

  test(
    'requests reservable slots for the selected service and barber',
    () async {
      late Uri requestUri;
      final apiService = ApiService(
        baseUrl: 'https://api.example.test/api',
        client: MockClient((request) async {
          requestUri = request.url;
          return _jsonResponse({
            'success': true,
            'data': {
              'barbershop_id': 2,
              'barber_id': 9,
              'service_id': 5,
              'date': '2026-12-07',
              'duration_minutes': 30,
              'slots': [
                {'start_time': '09:00', 'end_time': '09:30'},
              ],
            },
          });
        }),
      );

      final availability = await apiService.fetchAvailability(
        barbershopId: 2,
        barberId: 9,
        serviceId: 5,
        date: DateTime(2026, 12, 7),
      );

      expect(requestUri.path, '/api/barbershops/2/barbers/9/availability');
      expect(requestUri.queryParameters, {
        'date': '2026-12-07',
        'service_id': '5',
      });
      expect(availability.slots.single.startTime, '09:00');
      expect(availability.durationMinutes, 30);
    },
  );

  test('booking API sends guest fields without customer_id', () async {
    Map<String, dynamic>? sentBody;
    late Uri requestUri;
    final apiService = ApiService(
      baseUrl: 'https://api.example.test/api',
      client: MockClient((request) async {
        requestUri = request.url;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;

        return _jsonResponse({
          'success': true,
          'data': {
            'booking_id': 7001,
            'barbershop_id': 2,
            'barber_id': 9,
            'service_id': 5,
            'date': '2026-12-07',
            'start_time': '09:00',
            'end_time': '09:30',
            'status': 'pending',
            'status_token': List.filled(64, 'a').join(),
          },
        }, statusCode: 201);
      }),
    );

    final receipt = await apiService.createBooking(
      barbershopId: 2,
      barbershopName: 'Classic Corner Barber',
      serviceId: 5,
      serviceName: 'Potong Rambut',
      barberId: 9,
      barberName: 'Barber Test',
      date: DateTime(2026, 12, 7),
      startTime: '09:00',
      customerName: 'Pelanggan',
      customerWhatsApp: '081234567890',
    );

    expect(requestUri.path, '/api/barbershops/2/bookings');
    expect(sentBody, {
      'service_id': 5,
      'barber_id': 9,
      'date': '2026-12-07',
      'start_time': '09:00',
      'customer_name': 'Pelanggan',
      'customer_whatsapp': '081234567890',
    });
    expect(sentBody, isNot(contains('customer_id')));
    expect(receipt.bookingId, 7001);
    expect(receipt.status, 'pending');
    expect(receipt.statusToken, List.filled(64, 'a').join());
  });

  test('booking API exposes validation errors from Laravel', () async {
    final apiService = ApiService(
      client: MockClient(
        (_) async => _jsonResponse({
          'success': false,
          'message': 'The given data was invalid.',
          'errors': {
            'customer_whatsapp': ['Nomor WhatsApp tidak valid.'],
          },
        }, statusCode: 422),
      ),
    );

    await expectLater(
      apiService.createBooking(
        barbershopId: 2,
        barbershopName: 'Classic Corner Barber',
        serviceId: 5,
        serviceName: 'Potong Rambut',
        barberId: 9,
        barberName: 'Barber Test',
        date: DateTime(2026, 12, 7),
        startTime: '09:00',
        customerName: 'Pelanggan',
        customerWhatsApp: 'not-a-phone',
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 422)
            .having(
              (error) => error.validationErrors['customer_whatsapp'],
              'validationErrors',
              ['Nomor WhatsApp tidak valid.'],
            ),
      ),
    );
  });

  test('booking status request authenticates with its secure token', () async {
    const statusToken =
        'a0b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5'
        'a0b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5';
    late http.Request capturedRequest;
    final apiService = ApiService(
      client: MockClient((request) async {
        capturedRequest = request;
        return _jsonResponse({
          'success': true,
          'data': {
            'booking_id': 7001,
            'barbershop_id': 2,
            'barber_id': 9,
            'service_id': 5,
            'date': '2026-12-07',
            'start_time': '09:00',
            'end_time': '09:30',
            'status': 'confirmed',
          },
        });
      }),
    );

    final bookingStatus = await apiService.fetchBookingStatus(
      bookingId: 7001,
      statusToken: statusToken,
    );

    expect(capturedRequest.url.path, '/api/v1/bookings/7001/status');
    expect(capturedRequest.headers['authorization'], 'Bearer $statusToken');
    expect(bookingStatus.status, 'confirmed');
  });

  testWidgets('booking history refreshes the latest backend status', (
    WidgetTester tester,
  ) async {
    final historyStore = _MemoryBookingHistoryStore(
      bookings: [_bookingReceipt()],
    );
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(statusConfirmed: true),
        authService: _guestAuthService(),
        bookingHistoryStore: historyStore,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    expect(find.text('Riwayat Booking'), findsOneWidget);
    expect(find.text('Booking #7001'), findsOneWidget);
    expect(find.text('Dikonfirmasi'), findsOneWidget);
    expect(historyStore.bookings.single.status, 'confirmed');
    await tester.tap(find.text('Booking #7001'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Reservasi'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Periksa status terbaru'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Periksa status terbaru'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('booking history token lookup checks status securely', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(statusConfirmed: true),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cek status dengan token'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('lookup-booking-id-field')),
      '7001',
    );
    await tester.enterText(
      find.byKey(const Key('lookup-status-token-field')),
      List.filled(64, 'a').join(),
    );
    await tester.tap(find.text('Periksa'));
    await tester.pumpAndSettle();

    expect(find.text('Booking #7001'), findsOneWidget);
    expect(find.text('Dikonfirmasi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restored Owner session opens dashboard with API-backed empty state',
    (WidgetTester tester) async {
      final tokenStore = _MemoryOwnerTokenStore(token: 'gateway-jwt');
      final historyStore = _MemoryBookingHistoryStore(
        bookings: [_bookingReceipt()],
      );
      final authService = AuthService(
        tokenStore: tokenStore,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            expect(request.headers['authorization'], 'Bearer gateway-jwt');
            return _jsonResponse(_ownerMeResponse());
          }
          if (request.url.path.endsWith('/owner/barbershops')) {
            expect(request.headers['authorization'], 'Bearer gateway-jwt');
            return _jsonResponse({'success': true, 'data': []});
          }
          if (request.url.path.endsWith('/auth/logout')) {
            expect(request.headers['authorization'], 'Bearer gateway-jwt');
            return _jsonResponse({
              'success': true,
              'message': 'Logout berhasil.',
            });
          }
          fail('Unexpected Owner endpoint: ${request.url.path}');
        }),
      );
      await tester.pumpWidget(
        GoBarberApp(
          apiService: _createApiService(),
          authService: authService,
          bookingHistoryStore: historyStore,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dashboard Owner'), findsOneWidget);
      expect(find.text('Owner Test'), findsOneWidget);
      expect(find.text('owner@example.test'), findsOneWidget);
      expect(find.textContaining('belum memiliki barbershop'), findsOneWidget);

      await tester.tap(find.text('Kelola Barbershop'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Belum ada barbershop.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kelola Layanan'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Belum ada barbershop. Tambahkan barbershop'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(tokenStore.token, isNull);
      expect(find.text('Login Owner'), findsOneWidget);
      expect(historyStore.bookings.single.bookingId, 7001);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Owner login opens Dashboard Owner with barbershop summary', (
    WidgetTester tester,
  ) async {
    final tokenStore = _MemoryOwnerTokenStore();
    final authService = AuthService(
      tokenStore: tokenStore,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return _jsonResponse({
            'success': true,
            'message': 'Login berhasil.',
            'data': {
              'access_token': 'gateway-jwt',
              'token_type': 'Bearer',
              'expires_in': 900,
              'user': {
                'user_id': 17,
                'email': 'owner@example.test',
                'role': 'owner',
              },
              'owner': {
                'owner_id': 9,
                'nama_owners': 'Owner Test',
                'phone': '0800000000',
              },
            },
          });
        }
        if (request.url.path.endsWith('/auth/me')) {
          return _jsonResponse(_ownerMeResponse());
        }
        if (request.url.path.endsWith('/owner/barbershops')) {
          return _jsonResponse({
            'success': true,
            'data': [_barbershop(11, 'Barber Milik Owner', 'Banyuwangi')],
          });
        }
        fail('Unexpected endpoint: ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: authService,
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('owner-email-field')),
      'owner@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('owner-password-field')),
      'secret-pass',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Owner'), findsOneWidget);
    expect(find.text('Owner Test'), findsOneWidget);
    expect(find.text('owner@example.test'), findsOneWidget);
    expect(find.text('Barber Milik Owner'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner manages services from the dashboard menu', (
    WidgetTester tester,
  ) async {
    final services = <Map<String, dynamic>>[
      {
        'service_id': 3,
        'go_barbershop_id': 11,
        'service_name': 'Cukur Klasik',
        'photo': null,
        'price': '50000.00',
        'duration': 30,
        'description': null,
        'is_available': true,
      },
    ];
    final authService = AuthService(
      tokenStore: _MemoryOwnerTokenStore(token: 'gateway-jwt'),
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/me')) {
          return _jsonResponse(_ownerMeResponse());
        }
        if (path.endsWith('/owner/barbershops')) {
          return _jsonResponse({
            'success': true,
            'data': [_barbershop(11, 'Barber Milik Owner', 'Banyuwangi')],
          });
        }
        if (path.endsWith('/owner/barbershops/11/services')) {
          if (request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = {
              'service_id': 99,
              'go_barbershop_id': 11,
              'service_name': body['service_name'],
              'photo': body['photo'],
              'price': body['price'],
              'duration': body['duration'],
              'description': body['description'],
              'is_available': body['is_available'],
            };
            services.add(created);
            return _jsonResponse({
              'success': true,
              'data': created,
            }, statusCode: 201);
          }
          return _jsonResponse({'success': true, 'data': services});
        }
        fail('Unexpected endpoint: ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: authService,
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Kelola Layanan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Kelola Layanan'));
    await tester.pumpAndSettle();

    expect(find.text('Kelola Layanan'), findsWidgets);
    expect(find.text('Cukur Klasik'), findsOneWidget);
    expect(find.textContaining('Rp50.000'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(FloatingActionButton, 'Tambah layanan'),
    );
    await tester.pumpAndSettle();

    final formFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(formFields.at(0), 'Cukur Premium');
    await tester.enterText(formFields.at(1), '75000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Cukur Premium'), findsOneWidget);
    expect(find.textContaining('Rp75.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner views a booking and confirms its status', (
    WidgetTester tester,
  ) async {
    var bookingStatus = 'pending';

    Map<String, dynamic> bookingJson() => {
      'booking_id': 7001,
      'barbershop_id': 11,
      'barbershop_name': 'Barber Milik Owner',
      'customer_name': 'Pelanggan Test',
      'customer_whatsapp': '6281234567890',
      'service_id': 3,
      'service_name': 'Potong Rambut Database',
      'service_price': '75000.00',
      'barber_id': 5,
      'barber_name': 'Barber Database',
      'date': '2026-12-20',
      'start_time': '09:00',
      'end_time': '09:45',
      'status': bookingStatus,
      'allowed_transitions': switch (bookingStatus) {
        'pending' => ['confirmed', 'cancelled'],
        'confirmed' => ['completed', 'cancelled'],
        _ => <String>[],
      },
    };

    final authService = AuthService(
      tokenStore: _MemoryOwnerTokenStore(token: 'gateway-jwt'),
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/me')) {
          return _jsonResponse(_ownerMeResponse());
        }
        if (path.endsWith('/owner/barbershops')) {
          return _jsonResponse({
            'success': true,
            'data': [_barbershop(11, 'Barber Milik Owner', 'Banyuwangi')],
          });
        }
        if (path.endsWith('/owner/bookings/7001/status') &&
            request.method == 'PATCH') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          bookingStatus = body['status'] as String;
          return _jsonResponse({'success': true, 'data': bookingJson()});
        }
        if (path.endsWith('/owner/bookings/7001')) {
          return _jsonResponse({'success': true, 'data': bookingJson()});
        }
        if (path.endsWith('/owner/bookings')) {
          return _jsonResponse({
            'success': true,
            'data': [bookingJson()],
          });
        }
        fail('Unexpected endpoint: ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: authService,
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Kelola Reservasi'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Kelola Reservasi'));
    await tester.pumpAndSettle();

    expect(find.text('Pelanggan Test · #7001'), findsOneWidget);

    await tester.tap(find.text('Pelanggan Test · #7001'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Reservasi'), findsOneWidget);
    expect(find.textContaining('Menunggu konfirmasi'), findsWidgets);

    await tester.tap(find.text('Jadikan Dikonfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ubah status'));
    await tester.pumpAndSettle();

    expect(bookingStatus, 'confirmed');
    expect(find.text('Jadikan Dikonfirmasi'), findsNothing);
    expect(find.text('Jadikan Selesai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin login is denied and cannot enter Dashboard Owner', (
    WidgetTester tester,
  ) async {
    final tokenStore = _MemoryOwnerTokenStore();
    final authService = AuthService(
      tokenStore: tokenStore,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return _jsonResponse({
            'success': false,
            'message': 'Akun ini tidak memiliki akses Owner.',
          }, statusCode: 403);
        }
        fail('Unexpected endpoint: ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: authService,
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('owner-email-field')),
      'admin@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('owner-password-field')),
      'secret-pass',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Owner'), findsNothing);
    expect(find.text('Akun ini tidak memiliki akses Owner.'), findsOneWidget);
    expect(tokenStore.token, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a narrow phone viewport without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Haircut'), findsOneWidget);
  });

  testWidgets('fits the barbershop detail screen in a narrow viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GoBarberApp(
        apiService: _createApiService(),
        authService: _guestAuthService(),
        bookingHistoryStore: _MemoryBookingHistoryStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Detail →').first);
    await tester.tap(find.text('Detail →').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  test(
    'catalog network failures identify the endpoint and CORS possibility',
    () async {
      final apiService = ApiService(
        baseUrl: 'http://192.168.1.64:8010/api',
        client: MockClient((request) async {
          throw http.ClientException('Failed to fetch', request.url);
        }),
      );

      await expectLater(
        apiService.fetchBarbershops(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', isNull)
              .having(
                (error) => error.endpoint,
                'endpoint',
                'http://192.168.1.64:8010/api/barbershops',
              )
              .having(
                (error) => error.toString(),
                'safe diagnostic',
                allOf(
                  contains('network/ClientException'),
                  contains('CORS'),
                  isNot(contains('Failed to fetch')),
                ),
              ),
        ),
      );
    },
  );

  test('catalog parsing failures identify the endpoint', () async {
    final apiService = ApiService(
      baseUrl: 'http://192.168.1.64:8010/api',
      client: MockClient(
        (request) async => _jsonResponse({
          'success': true,
          'data': [
            {
              'go_barbershop_id': 1,
              'barbershop_name': 'Fixture Shop',
              'open_time': 0,
              'close_time': '20:00',
              'location': null,
            },
          ],
        }),
      ),
    );

    await expectLater(
      apiService.fetchBarbershops(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', isNull)
            .having(
              (error) => error.endpoint,
              'endpoint',
              'http://192.168.1.64:8010/api/barbershops',
            )
            .having(
              (error) => error.failureType,
              'failureType',
              'JSON parsing',
            ),
      ),
    );
  });
}

ApiService _createApiService({
  bool scheduleDelay = false,
  bool staggerScheduleResponses = false,
  bool bookingConflict = false,
  bool shiftRejected = false,
  bool statusConfirmed = false,
  VoidCallback? onBookingRequest,
}) {
  return ApiService(
    client: MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/barbershops')) {
        return _jsonResponse({
          'success': true,
          'data': [
            _barbershop(1, 'The Gentlemen’s Cut', 'Kemang'),
            _barbershop(2, 'Classic Corner Barber', 'Menteng'),
            _barbershop(3, 'Northside Barbers', 'Senopati'),
          ],
        });
      }

      if (path.endsWith('/services')) {
        return _jsonResponse({
          'success': true,
          'message': 'Daftar layanan berhasil diambil.',
          'data': [
            {
              'service_id': 4,
              'service_name': 'Potong Rambut Database',
              'photo': null,
              'price': '75000.00',
              'duration': 45,
              'is_available': true,
            },
          ],
        });
      }

      if (path.endsWith('/barbers')) {
        return _jsonResponse({
          'success': true,
          'message': 'Daftar barber berhasil diambil.',
          'data': [
            {
              'barber_id': 7,
              'barber_name': 'Barber Database',
              'specialty': 'Haircut',
              'photo': null,
            },
            {
              'barber_id': 8,
              'barber_name': 'Barber Afternoon',
              'specialty': 'Haircut',
              'photo': null,
            },
            {
              'barber_id': 9,
              'barber_name': 'Barber No Schedule',
              'specialty': 'Haircut',
              'photo': null,
            },
            {
              'barber_id': 10,
              'barber_name': 'Barber Error',
              'specialty': 'Haircut',
              'photo': null,
            },
          ],
        });
      }

      if (path.endsWith('/availability')) {
        final barbershopIndex = request.url.pathSegments.indexOf('barbershops');
        final barberIndex = request.url.pathSegments.indexOf('barbers');

        return _jsonResponse({
          'success': true,
          'message': 'Slot reservasi berhasil diambil.',
          'data': {
            'barbershop_id': int.parse(
              request.url.pathSegments[barbershopIndex + 1],
            ),
            'barber_id': int.parse(request.url.pathSegments[barberIndex + 1]),
            'service_id': int.parse(request.url.queryParameters['service_id']!),
            'date': request.url.queryParameters['date'],
            'duration_minutes': 45,
            'slots': [
              {'start_time': '09:00', 'end_time': '09:45'},
            ],
          },
        });
      }

      if (path.endsWith('/bookings') && request.method == 'POST') {
        onBookingRequest?.call();
        if (bookingConflict) {
          return _jsonResponse({
            'success': false,
            'message': 'Slot reservasi sudah diambil.',
            'data': null,
          }, statusCode: 409);
        }
        if (shiftRejected) {
          return _jsonResponse({
            'success': false,
            'message': 'The given data was invalid.',
            'errors': {
              'start_time': ['Slot tidak sesuai dengan shift aktif barber.'],
            },
            'data': null,
          }, statusCode: 422);
        }

        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse({
          'success': true,
          'message': 'Reservasi berhasil dibuat.',
          'data': {
            'booking_id': 7001,
            'barbershop_id': int.parse(
              request.url.pathSegments[request.url.pathSegments.indexOf(
                    'barbershops',
                  ) +
                  1],
            ),
            'barber_id': body['barber_id'],
            'service_id': body['service_id'],
            'date': body['date'],
            'start_time': body['start_time'],
            'end_time': '09:45',
            'status': 'pending',
            'status_token': List.filled(64, 'a').join(),
            'customer_name': body['customer_name'],
            'customer_whatsapp': '6281234567890',
          },
        }, statusCode: 201);
      }

      if (path.endsWith('/status')) {
        final bookingId = int.parse(
          request.url.pathSegments[request.url.pathSegments.length - 2],
        );
        return _jsonResponse({
          'success': true,
          'message': 'Status booking berhasil diambil.',
          'data': {
            'booking_id': bookingId,
            'barbershop_id': 2,
            'barber_id': 9,
            'service_id': 5,
            'date': '2026-12-07',
            'start_time': '09:00',
            'end_time': '09:30',
            'status': statusConfirmed ? 'confirmed' : 'pending',
          },
        });
      }

      if (path.endsWith('/schedule')) {
        final barberIndex = request.url.pathSegments.indexOf('barbers');
        final barberId = request.url.pathSegments[barberIndex + 1];

        final response = barberId == '10'
            ? _jsonResponse({
                'success': false,
                'message': 'Jadwal gagal dimuat.',
              }, statusCode: 500)
            : _jsonResponse({
                'success': true,
                'message': 'Jadwal barber berhasil diambil.',
                'data': {
                  'date': request.url.queryParameters['date'],
                  'day': 'Senin',
                  'intervals': switch (barberId) {
                    '7' => [
                      {'start_time': '09:00:00', 'end_time': '12:00:00'},
                      {'start_time': '13:00:00', 'end_time': '18:00:00'},
                    ],
                    '8' => [
                      {'start_time': '14:00:00', 'end_time': '17:00:00'},
                    ],
                    _ => [],
                  },
                },
              });

        final Duration? delay = staggerScheduleResponses
            ? Duration(milliseconds: barberId == '7' ? 300 : 100)
            : scheduleDelay
            ? const Duration(milliseconds: 100)
            : null;

        return delay == null ? response : Future.delayed(delay, () => response);
      }

      return _jsonResponse({'message': 'Not found'}, statusCode: 404);
    }),
  );
}

Map<String, dynamic> _barbershop(int id, String name, String city) {
  return {
    'go_barbershop_id': id,
    'barbershop_name': name,
    'description': 'Barbershop dari API.',
    'photo': null,
    'open_time': '09:00:00',
    'close_time': '18:00:00',
    'location': {'city': city, 'province': 'Jakarta'},
  };
}

BookingReceipt _bookingReceipt() {
  return BookingReceipt(
    bookingId: 7001,
    barbershopId: 2,
    barbershopName: 'Classic Corner Barber',
    barberId: 9,
    barberName: 'Barber Test',
    serviceId: 5,
    serviceName: 'Potong Rambut',
    date: '2026-12-07',
    startTime: '09:00',
    endTime: '09:30',
    status: 'pending',
    statusToken: List.filled(64, 'a').join(),
    customerName: 'Pelanggan Test',
    customerWhatsApp: '6281234567890',
  );
}

class _MemoryBookingHistoryStore implements BookingHistoryStore {
  _MemoryBookingHistoryStore({List<BookingReceipt> bookings = const []})
    : bookings = List.of(bookings);

  List<BookingReceipt> bookings;

  @override
  Future<List<BookingReceipt>> readAll() async => List.of(bookings);

  @override
  Future<void> writeAll(List<BookingReceipt> values) async {
    bookings = List.of(values);
  }
}

class _FixedListBookingHistoryStore implements BookingHistoryStore {
  List<BookingReceipt> bookings = const [];

  @override
  Future<List<BookingReceipt>> readAll() async =>
      List<BookingReceipt>.unmodifiable(bookings);

  @override
  Future<void> writeAll(List<BookingReceipt> values) async {
    bookings = List<BookingReceipt>.unmodifiable(values);
  }
}

AuthService _guestAuthService() {
  return AuthService(
    tokenStore: _MemoryOwnerTokenStore(),
    client: MockClient(
      (_) async => _jsonResponse({
        'success': false,
        'message': 'Unexpected auth request.',
      }),
    ),
  );
}

class _MemoryOwnerTokenStore implements OwnerTokenStore {
  _MemoryOwnerTokenStore({this.token});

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

Map<String, dynamic> _ownerMeResponse() {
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
