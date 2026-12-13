import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/theme/app_theme.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/screens/customer/home_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_auth_screen.dart';
import 'package:gobarber_mobile/screens/owner/owner_dashboard_screen.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';

class GoBarberApp extends StatefulWidget {
  const GoBarberApp({
    super.key,
    this.apiService = const ApiService(),
    this.authService = const AuthService(),
    this.bookingHistoryStore = const SecureBookingHistoryStore(),
  });

  final ApiService apiService;
  final AuthService authService;
  final BookingHistoryStore bookingHistoryStore;

  @override
  State<GoBarberApp> createState() => _GoBarberAppState();
}

class _GoBarberAppState extends State<GoBarberApp> {
  OwnerSession? _ownerSession;
  ApiException? _restoreError;
  bool _isRestoringSession = true;
  bool _continueAsCustomer = false;
  bool _showOwnerLogin = false;

  @override
  void initState() {
    super.initState();
    _restoreOwnerSession();
  }

  Future<void> _restoreOwnerSession() async {
    setState(() {
      _isRestoringSession = true;
      _restoreError = null;
      _continueAsCustomer = false;
    });
    try {
      final session = await widget.authService.restoreSession();
      if (!mounted) return;
      setState(() {
        _ownerSession = session;
        _isRestoringSession = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _ownerSession = null;
        _restoreError = error;
        _isRestoringSession = false;
      });
    }
  }

  void _handleOwnerAuthenticated(OwnerSession session) {
    setState(() {
      _ownerSession = session;
      _restoreError = null;
      _continueAsCustomer = false;
      _showOwnerLogin = false;
    });
  }

  void _handleOwnerLogout() {
    setState(() {
      _ownerSession = null;
      _restoreError = null;
      _continueAsCustomer = false;
      _showOwnerLogin = true;
    });
  }

  void _handleOwnerSessionExpired(String message) {
    setState(() {
      _ownerSession = null;
      _restoreError = ApiException(message, 401);
      _continueAsCustomer = false;
      _showOwnerLogin = true;
    });
  }

  void _continueGuest() {
    setState(() {
      _continueAsCustomer = true;
      _showOwnerLogin = false;
      _restoreError = null;
    });
  }

  void _showLogin() {
    setState(() {
      _showOwnerLogin = true;
      _continueAsCustomer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoBarber Mobil',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _buildEntryScreen(),
    );
  }

  Widget _buildEntryScreen() {
    if (_isRestoringSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final session = _ownerSession;
    if (session != null) {
      return OwnerDashboardScreen(
        session: session,
        authService: widget.authService,
        onLogout: _handleOwnerLogout,
        onSessionUpdated: _handleOwnerAuthenticated,
        onSessionExpired: _handleOwnerSessionExpired,
      );
    }

    final restoreError = _restoreError;
    if (_showOwnerLogin && !_continueAsCustomer) {
      return OwnerAuthScreen(
        authService: widget.authService,
        onAuthenticated: _handleOwnerAuthenticated,
        onContinueAsCustomer: _continueGuest,
        checkExistingSession: false,
        initialErrorMessage: restoreError?.message,
      );
    }

    if (restoreError != null && !_continueAsCustomer) {
      if (restoreError.statusCode == 401 || restoreError.statusCode == 403) {
        return OwnerAuthScreen(
          authService: widget.authService,
          onAuthenticated: _handleOwnerAuthenticated,
          onContinueAsCustomer: _continueGuest,
          checkExistingSession: false,
          initialErrorMessage:
              'Sesi Owner tidak valid atau telah berakhir. Silakan login lagi.',
        );
      }
      return _SessionRecoveryScreen(
        error: restoreError,
        onRetry: _restoreOwnerSession,
        onContinueAsCustomer: _continueGuest,
        onOwnerLogin: _showLogin,
      );
    }

    return HomeScreen(
      apiService: widget.apiService,
      authService: widget.authService,
      bookingHistoryStore: widget.bookingHistoryStore,
      onOwnerAuthenticated: _handleOwnerAuthenticated,
    );
  }
}

class _SessionRecoveryScreen extends StatelessWidget {
  const _SessionRecoveryScreen({
    required this.error,
    required this.onRetry,
    required this.onContinueAsCustomer,
    required this.onOwnerLogin,
  });

  final ApiException error;
  final VoidCallback onRetry;
  final VoidCallback onContinueAsCustomer;
  final VoidCallback onOwnerLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 52,
                    color: Color(0xFF9B1C1C),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sesi Owner belum dapat divalidasi',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(error.message, textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                  TextButton(
                    onPressed: onOwnerLogin,
                    child: const Text('Buka login Owner'),
                  ),
                  OutlinedButton(
                    onPressed: onContinueAsCustomer,
                    child: const Text('Lanjut sebagai Customer'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
