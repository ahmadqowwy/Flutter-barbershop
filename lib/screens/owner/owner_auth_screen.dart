import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/auth_service.dart';

class OwnerAuthScreen extends StatefulWidget {
  const OwnerAuthScreen({
    super.key,
    required this.authService,
    this.onAuthenticated,
    this.onContinueAsCustomer,
    this.initialErrorMessage,
    this.popOnAuthentication = false,
    this.checkExistingSession = true,
  });

  final AuthService authService;
  final ValueChanged<OwnerSession>? onAuthenticated;
  final VoidCallback? onContinueAsCustomer;
  final String? initialErrorMessage;
  final bool popOnAuthentication;
  final bool checkExistingSession;

  @override
  State<OwnerAuthScreen> createState() => _OwnerAuthScreenState();
}

class _OwnerAuthScreenState extends State<OwnerAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  OwnerSession? _session;
  String? _errorMessage;
  late bool _isBusy = widget.checkExistingSession;
  bool _isRegistering = false;

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialErrorMessage;
    if (widget.checkExistingSession) {
      _restoreSession();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    try {
      final session = await widget.authService.restoreSession();
      if (!mounted) return;
      setState(() {
        _session = session;
        _isBusy = false;
        _errorMessage = session == null ? widget.initialErrorMessage : null;
      });
      if (session != null && widget.onAuthenticated != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _completeAuthentication(session);
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final session = _isRegistering
          ? await widget.authService.registerOwner(
              email: _emailController.text,
              password: _passwordController.text,
            )
          : await widget.authService.loginOwner(
              email: _emailController.text,
              password: _passwordController.text,
            );

      if (_isRegistering) {
        try {
          final profile = await widget.authService.updateOwnerProfile(
            name: _nameController.text,
            phone: _phoneController.text,
          );
          final updatedSession = session.withAccount(
            session.account.withProfile(
              name: profile.name,
              phone: profile.phone,
            ),
          );
          if (!mounted) return;
          _completeAuthentication(updatedSession);
        } on ApiException {
          if (!mounted) return;
          _completeAuthentication(session);
        }
      } else {
        if (!mounted) return;
        _completeAuthentication(session);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = _firstValidationOrMessage(error);
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = 'Autentikasi gagal: $error';
      });
    }
  }

  void _completeAuthentication(OwnerSession session) {
    _passwordController.clear();
    _confirmPasswordController.clear();
    final onAuthenticated = widget.onAuthenticated;
    if (onAuthenticated != null) {
      if (widget.popOnAuthentication) {
        Navigator.of(context).pop();
      }
      onAuthenticated(session);
      return;
    }

    setState(() {
      _session = session;
      _isBusy = false;
    });
  }

  Future<void> _logout() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await widget.authService.logoutOwner();
      if (!mounted) return;
      setState(() {
        _session = null;
        _isBusy = false;
      });
      _passwordController.clear();
      _confirmPasswordController.clear();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Akun Owner'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.primary,
        actions: [
          if (widget.onContinueAsCustomer != null)
            TextButton(
              onPressed: _isBusy ? null : widget.onContinueAsCustomer,
              child: const Text('Beranda Customer'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child:
                  _isBusy &&
                      _session == null &&
                      _errorMessage == null &&
                      widget.checkExistingSession
                  ? const Center(child: CircularProgressIndicator())
                  : _session == null
                  ? _buildForm(context)
                  : _buildAccount(context, _session!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.greenTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.storefront_rounded, color: AppColors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isRegistering ? 'Daftar sebagai Owner' : 'Login Owner',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isRegistering
                            ? 'Buat akun Owner untuk mengelola barbershop di GoBarber.'
                            : 'Masuk untuk membuka Dashboard Owner barbershop Anda.',
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            _ErrorMessage(message: _errorMessage!),
          ],
          const SizedBox(height: 20),
          if (_isRegistering) ...[
            TextFormField(
              key: const Key('owner-name-field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Owner',
                border: OutlineInputBorder(),
              ),
              validator: (value) => _requiredField(value, 'Nama Owner'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('owner-phone-field'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor telepon',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final required = _requiredField(value, 'Nomor telepon');
                if (required != null) return required;
                if (value!.trim().length > 20) {
                  return 'Nomor telepon maksimal 20 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            key: const Key('owner-email-field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!email.contains('@') || email.startsWith('@')) {
                return 'Masukkan email yang valid.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('owner-password-field'),
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password wajib diisi.';
              }
              if (_isRegistering && value.length < 8) {
                return 'Password minimal 8 karakter.';
              }
              return null;
            },
          ),
          if (_isRegistering) ...[
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('owner-password-confirm-field'),
              controller: _confirmPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Konfirmasi password',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Konfirmasi password tidak sama.';
                }
                return null;
              },
            ),
          ],
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _isBusy ? null : _submit,
            child: _isBusy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_isRegistering ? 'Daftar Owner' : 'Login'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _isBusy
                ? null
                : () => setState(() {
                    _isRegistering = !_isRegistering;
                    _errorMessage = null;
                  }),
            child: Text(
              _isRegistering
                  ? 'Sudah punya akun? Login'
                  : 'Belum punya akun Owner? Daftar',
            ),
          ),
          if (widget.onContinueAsCustomer != null) ...[
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: _isBusy ? null : widget.onContinueAsCustomer,
              child: const Text('Masuk sebagai Customer (tanpa login)'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAccount(BuildContext context, OwnerSession session) {
    final name = session.account.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMessage != null) ...[
          _ErrorMessage(message: _errorMessage!),
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null || name.isEmpty ? 'Profil Owner' : name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(session.account.email),
                if (session.account.phone != null) ...[
                  const SizedBox(height: 4),
                  Text(session.account.phone!),
                ],
                const SizedBox(height: 12),
                Text('ID Owner: ${session.account.ownerId}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : _logout,
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }

  String? _requiredField(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi.';
    }
    return null;
  }

  String _firstValidationOrMessage(ApiException error) {
    for (final messages in error.validationErrors.values) {
      if (messages.isNotEmpty) {
        return messages.first;
      }
    }
    return error.message;
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        key: const Key('owner-auth-error'),
        style: const TextStyle(color: Color(0xFF9B1C1C)),
      ),
    );
  }
}
