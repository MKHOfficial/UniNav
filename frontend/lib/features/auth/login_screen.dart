import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../core/auth_store.dart';
import '../../theme/app_colors.dart';
import 'google_sign_in_button.dart';

const _googleWebClientId = String.fromEnvironment(
  'UNINAV_GOOGLE_CLIENT_ID',
  defaultValue: '816710765050-gap19uo0iuldo3hh7pjkv6ni2kr05lv1.apps.googleusercontent.com',
);
final _supportedEmailPattern = RegExp(
  r'^[^@\s]+@(?:gmail\.com|uog\.edu\.pk)$',
  caseSensitive: false,
);

class LoginScreen extends StatefulWidget {
  final Future<void> Function(AuthUser user) onAuthenticated;
  final String? notice;

  const LoginScreen({super.key, required this.onAuthenticated, this.notice});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isRegistering = false;
  bool _hidePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  String? _googleIdToken;
  String? _googleEmail;
  String? _googleNotice;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleSubscription;
  static Future<void>? _googleInitialization;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    unawaited(_googleSubscription?.cancel());
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      final googleSignIn = GoogleSignIn.instance;
      _googleInitialization ??= googleSignIn.initialize(
        clientId: kIsWeb ? _googleWebClientId : null,
        serverClientId: !kIsWeb ? _googleWebClientId : null,
      );
      await _googleInitialization;
      if (!mounted) return;
      _listenForGoogleAuthentication(googleSignIn);
    } catch (error) {
      _googleInitialization = null;
      if (mounted) {
        setState(() {
          _errorMessage = 'Google Sign-In could not be initialized: $error';
        });
      }
    }
  }

  void _listenForGoogleAuthentication(GoogleSignIn googleSignIn) {
    if (_googleSubscription != null) return;
    _googleSubscription = googleSignIn.authenticationEvents.listen(
      _handleGoogleAuthenticationEvent,
      onError: _handleGoogleSignInError,
    );
  }

  Future<void> _startGoogleSignIn() async {
    try {
      final googleSignIn = GoogleSignIn.instance;
      await _initializeGoogleSignIn();
      if (!mounted || _googleSubscription == null) return;
      if (!googleSignIn.supportsAuthenticate()) {
        _handleGoogleSignInError(
          StateError('Google Sign-In is unavailable on this device.'),
        );
        return;
      }
      await googleSignIn.authenticate();
    } catch (error) {
      _handleGoogleSignInError(error);
    }
  }

  Future<void> _handleGoogleAuthenticationEvent(
    GoogleSignInAuthenticationEvent event,
  ) async {
    if (event is GoogleSignInAuthenticationEventSignOut) {
      if (mounted) {
        setState(() {
          _googleIdToken = null;
          _googleEmail = null;
          _googleNotice = null;
        });
      }
      return;
    }
    if (event is! GoogleSignInAuthenticationEventSignIn) return;

    final user = event.user;
    final idToken = user.authentication.idToken;
    final email = user.email.trim().toLowerCase();
    if (idToken == null || !_supportedEmailPattern.hasMatch(email)) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Use a Google account with a Gmail or @uog.edu.pk address.';
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _googleIdToken = idToken;
        _googleEmail = email;
        _emailController.text = email;
        if (_nameController.text.trim().isEmpty) {
          _nameController.text = user.displayName ?? '';
        }
        _googleNotice = 'Google account selected: $email';
        _errorMessage = null;
      });
    }

    if (!_isRegistering) await _signInWithGoogle(idToken);
  }

  void _handleGoogleSignInError(Object error) {
    if (!mounted) return;
    setState(() {
      _errorMessage = 'Google Sign-In failed: $error';
    });
  }

  Future<void> _signInWithGoogle(String idToken) async {
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final response = await Api.post('/api/auth/google', {
        'google_id_token': idToken,
      }, authenticated: false);
      final session = AuthSession.fromJson(response);
      await AuthStore.instance.saveAccessToken(session.accessToken);
      await widget.onAuthenticated(session.user);
    } catch (error) {
      if (error is ApiException &&
          error.statusCode == 404 &&
          error.detail is Map) {
        final detail = error.detail! as Map;
        if (detail['code'] == 'google_registration_required') {
          if (mounted) {
            setState(() {
              _isRegistering = true;
              _googleIdToken = idToken;
              _googleEmail = detail['email'] as String?;
              _emailController.text = _googleEmail ?? '';
              if (_nameController.text.trim().isEmpty) {
                _nameController.text = detail['name'] as String? ?? '';
              }
              _googleNotice = 'Google verified your email. Add your mobile number and password to finish.';
            });
          }
          return;
        }
      }
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: canvas,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildBrand(),
                const SizedBox(height: 26),
                _buildFormCard(),
                const SizedBox(height: 16),
                _buildAccountNotice(),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildBrand() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [navy, Color(0xFF1F5FC8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Colors.white,
                size: 27,
              ),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UniNav',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'CAMPUS WAYFINDER',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'Your campus,\nyour way.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 27,
            height: 1.13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          children: [
            Icon(Icons.location_on_outlined, color: Colors.white70, size: 17),
            SizedBox(width: 5),
            Expanded(
              child: Text(
                'University of Gujrat · Hafiz Hayat Campus',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _buildFormCard() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: navy.withValues(alpha: .07),
          blurRadius: 26,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isRegistering ? 'Create your account' : 'Welcome back',
            style: const TextStyle(
              color: ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _isRegistering
                ? 'A few details and you are ready to explore.'
                : 'Sign in to continue to your campus map.',
            style: const TextStyle(color: muted, fontSize: 13),
          ),
          if (widget.notice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: paleBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.notice!,
                style: const TextStyle(color: ink, fontSize: 12, height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (_isRegistering) ...[
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: _decoration(
                label: 'Full name',
                hint: 'Enter your name',
                icon: Icons.person_outline_rounded,
              ),
              validator: (value) {
                if (value == null || value.trim().length < 2) {
                  return 'Enter your name (at least 2 characters).';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textCapitalization: TextCapitalization.none,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            onChanged: (value) {
              if (_googleEmail != null &&
                  value.trim().toLowerCase() != _googleEmail) {
                setState(() {
                  _googleIdToken = null;
                  _googleEmail = null;
                  _googleNotice = null;
                });
              }
            },
            decoration: _decoration(
              label: 'Email address',
              hint: 'name@gmail.com or rollnumber@uog.edu.pk',
              icon: Icons.email_outlined,
            ),
            validator: (value) {
              final email = value?.trim().toLowerCase() ?? '';
              if (!_supportedEmailPattern.hasMatch(email)) {
                return 'Use Gmail or a @uog.edu.pk address.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          if (_isRegistering) ...[
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: _decoration(
                label: 'Mobile number',
                hint: '03XX XXXXXXX or +923XX XXXXXXX',
                icon: Icons.phone_android_rounded,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter your mobile number.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _passwordController,
            obscureText: _hidePassword,
            textInputAction: TextInputAction.done,
            autofillHints: _isRegistering
                ? const [AutofillHints.newPassword]
                : const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            decoration:
                _decoration(
                  label: 'Password',
                  hint: _isRegistering
                      ? 'At least 8 characters'
                      : 'Your password',
                  icon: Icons.lock_outline_rounded,
                ).copyWith(
                  suffixIcon: IconButton(
                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(
                      _hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter your password.';
              }
              if (_isRegistering && value.length < 8) {
                return 'Use at least 8 characters.';
              }
              return null;
            },
          ),
          if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) ...[
            const SizedBox(height: 16),
            Center(
              child: buildGoogleSignInButton(
                onPressed: () => unawaited(_startGoogleSignIn()),
                disabled: _submitting,
              ),
            ),
            if (_googleNotice != null) ...[
              const SizedBox(height: 8),
              Text(
                _googleNotice!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: blue, fontSize: 12),
              ),
            ],
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEEEE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: Color(0xFF9D2B2B),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _isRegistering ? 'Create account' : 'Sign in',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _isRegistering ? 'Already have an account?' : 'New to UniNav?',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                        _isRegistering = !_isRegistering;
                        _errorMessage = null;
                      }),
                child: Text(_isRegistering ? 'Sign in' : 'Create account'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _buildAccountNotice() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: paleBlue,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: blue, size: 19),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'Sign in with Google using Gmail or your UOG email. New Google '
            'accounts can sign in directly; this does not confirm UOG '
            'enrollment.',
            style: TextStyle(color: ink, fontSize: 11, height: 1.45),
          ),
        ),
      ],
    ),
  );

  InputDecoration _decoration({
    required String label,
    required String hint,
    required IconData icon,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: Icon(icon, color: muted, size: 20),
    filled: true,
    fillColor: canvas,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE7ECF3)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: blue, width: 1.5),
    ),
  );

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    final registering = _isRegistering;
    final email = _emailController.text.trim().toLowerCase();
    if (registering && (_googleIdToken == null || _googleEmail != email)) {
      setState(() {
        _errorMessage = 'Verify this email address with Google to register.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final response = await Api.post(
        registering ? '/api/auth/register' : '/api/auth/login',
        {
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          if (registering) ...{
            'name': _nameController.text.trim(),
            'phone_number': _phoneController.text.trim(),
            'google_id_token': _googleIdToken!,
          },
        },
        authenticated: false,
      );
      final session = AuthSession.fromJson(response);
      await AuthStore.instance.saveAccessToken(session.accessToken);
      await widget.onAuthenticated(session.user);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
