import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../core/network/api_client.dart';
import '../otp_challenge.dart';

class PhoneOtpForm extends ConsumerStatefulWidget {
  const PhoneOtpForm({
    super.key,
    required this.purpose,
    required this.onBusyChanged,
    required this.onAuthenticated,
  });

  final OtpPurpose purpose;
  final ValueChanged<bool> onBusyChanged;
  final Future<void> Function() onAuthenticated;

  @override
  ConsumerState<PhoneOtpForm> createState() => PhoneOtpFormState();
}

class PhoneOtpFormState extends ConsumerState<PhoneOtpForm> {
  static const _phoneHint = MethodChannel(
    'com.pginfo.onlinee/phone_number_hint',
  );

  static const _sms = MethodChannel('com.pginfo.onlinee/sms_retriever');
  static int _nextListenerId = 0;
  int? _listenerId;
  String? _detectedCode;
  bool _sending = false;

  final _form = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _organization = TextEditingController();

  Timer? _timer;
  OtpChallenge? _challenge;
  DateTime? _expiresAt;
  DateTime? _resendAt;
  DateTime? _verifyAt;
  String? _error;
  String? _phoneHintMessage;
  bool _busy = false;
  bool _requestingHint = false;

  bool get _register => widget.purpose == OtpPurpose.register;
  bool get _canSuggestPhone =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _hasCountdown => [
    _expiresAt,
    _resendAt,
    _verifyAt,
  ].any((deadline) => _remaining(deadline) > 0);

  /// Allows the parent [LoginScreen] back button to step back from OTP entry
  /// to the mobile number step cleanly.
  bool handleBack() {
    if (_challenge != null) {
      _changeNumber();
      return true;
    }
    return false;
  }

  int _remaining(DateTime? deadline) {
    final milliseconds =
        deadline?.difference(DateTime.now()).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
  }

  @override
  void initState() {
    super.initState();
    if (_canSuggestPhone) _sms.setMethodCallHandler(_onSms);
  }

  @override
  void didUpdateWidget(covariant PhoneOtpForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.purpose != widget.purpose) {
      _changeNumber();
    }
  }

  Future<void> _onSms(MethodCall call) async {
    if (!mounted || call.method != 'code') return;
    final result = call.arguments;
    if (result is! Map || _listenerId == null || result['id'] != _listenerId) {
      return;
    }
    final code = result['code'];
    if (code is! String || !RegExp(r'^\d{4}$').hasMatch(code)) return;
    if (_sending) {
      _detectedCode = code;
    } else if (!_busy &&
        _challenge != null &&
        _remaining(_expiresAt) > 0 &&
        _code.text.isEmpty) {
      _fillCode(code);
    }
  }

  void _fillCode(String code) {
    _code.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  Future<void> _startSmsListener() async {
    if (!_canSuggestPhone) return;
    final id = _listenerId = ++_nextListenerId;
    try {
      await _sms
          .invokeMethod<void>('start', id)
          .timeout(const Duration(seconds: 2));
    } on PlatformException {
      // The verification field also supports keyboard autofill and manual entry.
    } on MissingPluginException {
      // Google Play services may be unavailable.
    } on TimeoutException {
      // A slow device service must not prevent requesting a code.
    }
  }

  void _stopSmsListener() {
    final id = _listenerId;
    _listenerId = null;
    _detectedCode = null;
    if (id != null) {
      unawaited(_sms.invokeMethod<void>('stop', id).catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    if (_canSuggestPhone) _sms.setMethodCallHandler(null);
    _stopSmsListener();
    _timer?.cancel();
    _mobile.dispose();
    _code.dispose();
    _name.dispose();
    _organization.dispose();
    super.dispose();
  }

  void _updateCountdown() {
    _timer?.cancel();
    if (!_hasCountdown) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {});
      if (!_hasCountdown) timer.cancel();
    });
  }

  Future<void> _suggestPhoneNumber() async {
    if (_requestingHint || _busy) return;
    final previous = _mobile.text;
    setState(() {
      _requestingHint = true;
      _phoneHintMessage = null;
    });
    String? number;
    try {
      final hint = await _phoneHint.invokeMethod<String>('requestPhoneNumber');
      if (hint != null) number = normalizeIndianPhone(hint);
    } on PlatformException {
      // The manual field and platform autofill remain available.
    } on MissingPluginException {
      // Some Android devices do not have a phone-number hint service.
    }
    if (!mounted) return;
    setState(() {
      _requestingHint = false;
      if (_mobile.text != previous) return;
      if (number != null) {
        _mobile.value = TextEditingValue(
          text: number,
          selection: TextSelection.collapsed(offset: number.length),
        );
      } else if (_mobile.text.isEmpty) {
        _phoneHintMessage = 'Enter your mobile number to continue.';
      }
    });
  }

  Future<void> _requestCode({required bool resend}) async {
    if (_busy || _remaining(_resendAt) > 0) return;
    if (!resend && _form.currentState?.validate() != true) return;
    final mobile = resend
        ? _challenge?.mobile
        : normalizeIndianPhone(_mobile.text);
    if (mobile == null) return;
    FocusScope.of(context).unfocus();

    await _runRequest(() async {
      _sending = true;
      _detectedCode = null;
      late final OtpChallenge challenge;
      try {
        await _startSmsListener();
        if (!mounted) return;
        challenge = await ref
            .read(authRepositoryProvider)
            .requestOtp(mobile, widget.purpose, resend: resend);
      } catch (_) {
        _stopSmsListener();
        rethrow;
      } finally {
        _sending = false;
      }
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _challenge = challenge;
        _expiresAt = now.add(challenge.expiresIn);
        _resendAt = now.add(challenge.resendAfter);
        _verifyAt = null;
        _code.clear();
        final detectedCode = _detectedCode;
        if (detectedCode != null && challenge.expiresIn > Duration.zero) {
          _fillCode(detectedCode);
        }
      });
      _updateCountdown();
    });
  }

  Future<void> _verifyCode() async {
    final challenge = _challenge;
    if (_busy ||
        challenge == null ||
        _remaining(_verifyAt) > 0 ||
        _remaining(_expiresAt) == 0 ||
        _form.currentState?.validate() != true) {
      return;
    }
    final code = _code.text;
    FocusScope.of(context).unfocus();

    await _runRequest(() async {
      final auth = ref.read(authRepositoryProvider);
      if (_register) {
        final parts = _name.text.trim().split(RegExp(r'\s+'));
        await auth.registerWithOtp(
          mobile: challenge.mobile,
          otp: code,
          firstName: parts.first,
          lastName: parts.length > 1 ? parts.skip(1).join(' ') : null,
          organizationName: _organization.text.trim(),
        );
      } else {
        await auth.loginWithOtp(challenge.mobile, code);
      }
      if (mounted) {
        TextInput.finishAutofillContext(shouldSave: false);
        await widget.onAuthenticated();
      }
    }, verifying: true);
  }

  Future<void> _runRequest(
    Future<void> Function() request, {
    bool verifying = false,
  }) async {
    widget.onBusyChanged(true);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await request();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      final exhausted = failure.code == 'OTP_ATTEMPTS_EXCEEDED';
      final stale =
          exhausted ||
          failure.code == 'OTP_EXPIRED' ||
          failure.code == 'OTP_UNAVAILABLE' ||
          (failure.code == 'UNAUTHORIZED' &&
              failure.message.contains('request a new code'));
      setState(() {
        if (failure.status == 429 && !exhausted) {
          final retryAt = DateTime.now().add(
            failure.retryAfter ?? const Duration(seconds: 30),
          );
          if (verifying) {
            _verifyAt = retryAt;
          } else {
            final previous = _resendAt;
            if (previous == null || retryAt.isAfter(previous)) {
              _resendAt = retryAt;
            }
          }
        }
        if (verifying && (stale || failure.status == 401)) _code.clear();
        if (verifying && stale) _expiresAt = DateTime.now();
        _error = failure.status == 503 || failure.status == 502
            ? 'SMS verification is temporarily unavailable. Please try again.'
            : failure.status == 404
            ? 'No account uses this mobile number. Create an account to continue.'
            : failure.message;
      });
      _updateCountdown();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to complete verification. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged(false);
      }
    }
  }

  void _changeNumber() {
    _stopSmsListener();
    _timer?.cancel();
    TextInput.finishAutofillContext(shouldSave: false);
    setState(() {
      _challenge = null;
      _expiresAt = null;
      _resendAt = null;
      _verifyAt = null;
      _error = null;
      _code.clear();
    });
  }

  void _showLegalSheet(String title) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'By continuing on PgInfo, you agree to receive a one-time SMS verification code for secure authentication and to abide by PgInfo platform guidelines.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final challenge = _challenge;
    final expirySeconds = _remaining(_expiresAt);
    final resendSeconds = _remaining(_resendAt);
    final verifySeconds = _remaining(_verifyAt);
    final minutes = (expirySeconds ~/ 60).toString();
    final seconds = (expirySeconds % 60).toString().padLeft(2, '0');

    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      challenge == null
                          ? (_register
                              ? 'Create your workspace'
                              : 'Enter your personal number')
                          : 'Enter verification code',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      challenge == null
                          ? (_register
                              ? 'Set up your PG workspace with mobile OTP'
                              : 'So we can get you in PgInfo')
                          : 'Code sent to +91 ${challenge.maskedMobile}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 40),
                    if (challenge == null) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: dark
                                  ? const Color(0xff1c1c21)
                                  : scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                              border: dark
                                  ? Border.all(
                                      color: PgTheme.darkOutlineVariant,
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '+91',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Semantics(
                              label: 'Mobile number',
                              child: TextFormField(
                                key: const ValueKey('otp-mobile-field'),
                                controller: _mobile,
                                enabled: !_busy,
                                autofocus: true,
                                keyboardType: TextInputType.phone,
                                autofillHints: const [
                                  AutofillHints.telephoneNumber,
                                ],
                                cursorColor: dark
                                    ? const Color(0xffff9f43)
                                    : scheme.primary,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: scheme.onSurface,
                                ),
                                decoration: InputDecoration(
                                  filled: false,
                                  hintText: '9876543210',
                                  hintStyle: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.4,
                                        color: scheme.onSurfaceVariant
                                            .withValues(alpha: 0.4),
                                      ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  errorBorder: InputBorder.none,
                                  focusedErrorBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                validator: (value) =>
                                    normalizeIndianPhone(value ?? '') == null
                                    ? 'Enter a valid 10-digit Indian mobile number'
                                    : null,
                                onFieldSubmitted: (_) =>
                                    _requestCode(resend: false),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_register) ...[
                        const SizedBox(height: 24),
                        _registrationField('Your name', _name, min: 1),
                        _registrationField(
                          'Organization name',
                          _organization,
                          min: 2,
                        ),
                      ],
                      if (_canSuggestPhone) ...[
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _busy || _requestingHint
                                ? null
                                : _suggestPhoneNumber,
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.onSurfaceVariant,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.sim_card_outlined, size: 18),
                            label: const Text('Use a number from this device'),
                          ),
                        ),
                      ],
                      if (_phoneHintMessage case final message?)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            message,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                    ] else ...[
                      TextFormField(
                        controller: _code,
                        enabled: !_busy && expirySeconds > 0,
                        autofocus: expirySeconds > 0,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        textAlign: TextAlign.center,
                        enableSuggestions: false,
                        autocorrect: false,
                        cursorColor: dark
                            ? const Color(0xffff9f43)
                            : scheme.primary,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 12,
                          color: scheme.onSurface,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: InputDecoration(
                          labelText: '4-digit code',
                          filled: true,
                          fillColor: dark
                              ? const Color(0xff16161a)
                              : Colors.white,
                          hintText: '• • • •',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: scheme.outlineVariant,
                            ),
                          ),
                        ),
                        validator: (value) => (value?.length ?? 0) == 4
                            ? null
                            : 'Enter the 4-digit code',
                        onFieldSubmitted: (_) => _verifyCode(),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            expirySeconds > 0
                                ? 'Expires in $minutes:$seconds'
                                : 'Code expired',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: expirySeconds > 0
                                  ? scheme.onSurfaceVariant
                                  : scheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextButton(
                            onPressed: _busy ? null : _changeNumber,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            child: const Text('Change number'),
                          ),
                        ],
                      ),
                    ],
                    if (_error case final message?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer.withValues(
                              alpha: dark ? 0.55 : 0.75,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: dark
                                  ? scheme.onErrorContainer
                                  : scheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Bottom legal disclaimer + full-width pill CTA button matching ref-1
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                  children: [
                    const TextSpan(text: 'By continuing, you agree to our '),
                    TextSpan(
                      text: 'Terms',
                      style: TextStyle(
                        color: scheme.onSurface,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w600,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => _showLegalSheet('Terms of Service'),
                    ),
                    const TextSpan(text: ' & '),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: TextStyle(
                        color: scheme.onSurface,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w600,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => _showLegalSheet('Privacy Policy'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (challenge == null)
              FilledButton(
                onPressed: _busy || _requestingHint || resendSeconds > 0
                    ? null
                    : () => _requestCode(resend: false),
                style: FilledButton.styleFrom(
                  backgroundColor: dark ? Colors.white : PgTheme.brand,
                  foregroundColor: dark ? PgTheme.darkCanvas : Colors.white,
                  disabledBackgroundColor: dark
                      ? Colors.white.withValues(alpha: 0.3)
                      : null,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  _busy
                      ? 'Sending code…'
                      : resendSeconds > 0
                      ? 'Try again in ${resendSeconds}s'
                      : 'Get me in',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else ...[
              FilledButton(
                onPressed: _busy || expirySeconds == 0 || verifySeconds > 0
                    ? null
                    : _verifyCode,
                style: FilledButton.styleFrom(
                  backgroundColor: dark ? Colors.white : PgTheme.brand,
                  foregroundColor: dark ? PgTheme.darkCanvas : Colors.white,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  _busy
                      ? 'Please wait…'
                      : verifySeconds > 0
                      ? 'Try again in ${verifySeconds}s'
                      : _register
                      ? 'Verify and create account'
                      : 'Verify and sign in',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _busy || resendSeconds > 0
                    ? null
                    : () => _requestCode(resend: true),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: Text(
                  resendSeconds > 0
                      ? 'Resend in ${resendSeconds}s'
                      : 'Resend code',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _registrationField(
    String label,
    TextEditingController controller, {
    required int min,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final length = value?.trim().length ?? 0;
        if (length < min) {
          return min == 1 ? 'Enter your name' : 'Enter at least 2 characters';
        }
        return length > 100 ? 'Enter 100 characters or fewer' : null;
      },
    ),
  );
}
