import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/components/common.dart';
import '../otp_challenge.dart';

class PhoneOtpForm extends ConsumerStatefulWidget {
  const PhoneOtpForm({
    super.key,
    required this.onBusyChanged,
    required this.onAuthenticated,
  });

  final ValueChanged<bool> onBusyChanged;
  final Future<void> Function(String? panel) onAuthenticated;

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
  String? _requestedMobile;
  bool _sending = false;

  final _form = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _name = TextEditingController();
  final _tick = ValueNotifier<int>(0);

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  String? _newMobile;
  String? _panel;

  Timer? _timer;
  OtpChallenge? _challenge;
  DateTime? _expiresAt;
  DateTime? _resendAt;
  DateTime? _verifyAt;
  String? _error;
  String? _phoneHintMessage;
  bool _busy = false;
  bool _requestingHint = false;

  bool get _register =>
      _newMobile != null && _newMobile == normalizeIndianPhone(_mobile.text);
  bool get _canSuggestPhone =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _hasCountdown => [
    _expiresAt,
    _resendAt,
    _verifyAt,
  ].any((deadline) => _remaining(deadline) > 0);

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
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _showLegalSheet('Terms of Service');
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _showLegalSheet('Privacy Policy');
    if (_canSuggestPhone) _sms.setMethodCallHandler(_onSms);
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
      // Keyboard autofill and manual entry remain available.
    } on MissingPluginException {
      // Google Play services may be unavailable.
    } on TimeoutException {
      // Slow device service must not block OTP requests.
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
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _tick.dispose();
    _mobile.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _name.dispose();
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
      _tick.value++;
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
      // Manual field and platform autofill remain available.
    } on MissingPluginException {
      // Device lacks phone-number hint service.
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
    if (number != null && _mobile.text == number) _onNumberChanged(number);
  }

  Future<void> _requestCode({required bool resend}) async {
    if (_busy || _remaining(_resendAt) > 0) return;
    if (!resend && _form.currentState?.validate() != true) return;
    final mobile = resend
        ? _challenge?.mobile
        : normalizeIndianPhone(_mobile.text);
    if (mobile == null) return;
    if (_register && _panel == null) {
      setState(() => _error = 'Choose how you want to use PgInfo.');
      return;
    }
    FocusScope.of(context).unfocus();
    _requestedMobile = mobile;

    await _runRequest(() async {
      _sending = true;
      _detectedCode = null;
      late final OtpChallenge challenge;
      try {
        _stopSmsListener();
        await _startSmsListener();
        if (!mounted) return;
        challenge = await ref
            .read(authRepositoryProvider)
            .requestOtp(
              mobile,
              _register ? OtpPurpose.register : OtpPurpose.login,
              resend: resend,
            );
      } on ApiFailure catch (failure) {
        _stopSmsListener();
        final isUnregistered =
            failure.status == 404 &&
            (failure.code == 'USER_NOT_FOUND' ||
                RegExp(
                  r'^(account|user)\b.*not found',
                  caseSensitive: false,
                ).hasMatch(failure.message));
        if (mounted && _register && failure.status == 409) {
          setState(() {
            _newMobile = null;
            _panel = null;
            _challenge = null;
            _code.clear();
            _expiresAt = null;
            _resendAt = null;
            _verifyAt = null;
            _error = 'This number already has an account. Continue to sign in.';
          });
          return;
        }
        if (mounted && !resend && !_register && isUnregistered) {
          setState(() {
            _newMobile = mobile;
            _panel = null;
          });
          return;
        }
        rethrow;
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
      if (_detectedCode == null && challenge.expiresIn > Duration.zero) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _codeFocus.requestFocus();
        });
      }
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
        );
      } else {
        await auth.loginWithOtp(challenge.mobile, code);
      }
      if (mounted) {
        TextInput.finishAutofillContext(shouldSave: false);
        await widget.onAuthenticated(_register ? _panel : null);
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

  void _onNumberChanged(String value) {
    final mobile = normalizeIndianPhone(value);
    if (mobile != _requestedMobile && _resendAt != null && _challenge == null) {
      setState(() {
        _resendAt = null;
        _error = null;
      });
      _updateCountdown();
    } else if (_newMobile != null || _error != null) {
      setState(() => _error = null);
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
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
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
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(
                            alpha: dark ? 0.55 : 0.7,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: challenge == null
                              ? const PgLogo(size: 46)
                              : Icon(
                                  Icons.sms_outlined,
                                  size: 30,
                                  color: scheme.primary,
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      challenge == null
                          ? (_register
                                ? 'Welcome to PgInfo'
                                : 'Enter your personal number')
                          : 'Verify your number',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (challenge == null)
                      Text(
                        _register
                            ? 'Add your name and choose where to start.'
                            : 'So we can get you in PgInfo',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 15,
                        ),
                      )
                    else
                      Center(
                        child: InkWell(
                          onTap: _busy ? null : _changeNumber,
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: dark
                                  ? PgTheme.darkSurfaceContainer
                                  : scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.65,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Sent to +91 ${challenge.maskedMobile}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 32),
                    if (challenge == null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: dark ? PgTheme.darkCard : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(
                              alpha: dark ? 0.75 : 0.85,
                            ),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: dark
                                    ? PgTheme.darkSurfaceContainer
                                    : scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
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
                            const SizedBox(width: 12),
                            Expanded(
                              child: Semantics(
                                label: 'Mobile number',
                                child: TextFormField(
                                  key: const ValueKey('otp-mobile-field'),
                                  controller: _mobile,
                                  enabled: !_busy,
                                  onChanged: _onNumberChanged,
                                  autofocus: true,
                                  keyboardType: TextInputType.phone,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[+\d().\s-]'),
                                    ),
                                    LengthLimitingTextInputFormatter(32),
                                  ],
                                  cursorColor: scheme.primary,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                    color: scheme.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    filled: false,
                                    hintText: '9876543210',
                                    hintStyle: theme.textTheme.titleLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1.5,
                                          color: scheme.onSurfaceVariant
                                              .withValues(alpha: 0.45),
                                        ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    errorBorder: InputBorder.none,
                                    focusedErrorBorder: InputBorder.none,
                                    disabledBorder: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                  ),
                                  validator: (value) =>
                                      normalizeIndianPhone(value ?? '') == null
                                      ? 'Enter a valid 10-digit mobile number'
                                      : null,
                                  onFieldSubmitted: (_) =>
                                      _requestCode(resend: false),
                                ),
                              ),
                            ),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _mobile,
                              builder: (_, val, _) => val.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear number',
                                      onPressed: _busy
                                          ? null
                                          : () {
                                              _mobile.clear();
                                              _onNumberChanged('');
                                            },
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                      if (_register) ...[
                        const SizedBox(height: 22),
                        _registrationField('Full name', _name, min: 1),
                        const SizedBox(height: 4),
                        Text(
                          'How will you use PgInfo?',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _RoleOptionCard(
                                icon: Icons.explore_outlined,
                                title: 'Finder',
                                subtitle: 'Browse stays & buffets',
                                selected: _panel == '/explore',
                                onTap: _busy
                                    ? null
                                    : () => setState(() => _panel = '/explore'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _RoleOptionCard(
                                icon: Icons.apartment_rounded,
                                title: 'Manager',
                                subtitle: 'Manage PG & rent',
                                selected: _panel == '/home',
                                onTap: _busy
                                    ? null
                                    : () => setState(() => _panel = '/home'),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_canSuggestPhone) ...[
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _busy || _requestingHint
                                ? null
                                : _suggestPhoneNumber,
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.primary,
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
                      _OtpPinField(
                        controller: _code,
                        focusNode: _codeFocus,
                        enabled: !_busy,
                        onCompleted: () {
                          if (!_busy && _remaining(_expiresAt) > 0) {
                            unawaited(_verifyCode());
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      ValueListenableBuilder<int>(
                        valueListenable: _tick,
                        builder: (_, _, _) {
                          final expirySeconds = _remaining(_expiresAt);
                          final minutes = (expirySeconds ~/ 60).toString();
                          final seconds = (expirySeconds % 60)
                              .toString()
                              .padLeft(2, '0');
                          return Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    expirySeconds > 0
                                        ? Icons.schedule_rounded
                                        : Icons.error_outline_rounded,
                                    size: 16,
                                    color: expirySeconds > 0
                                        ? scheme.onSurfaceVariant
                                        : scheme.error,
                                  ),
                                  const SizedBox(width: 6),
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
                                ],
                              ),
                              TextButton(
                                onPressed: _busy ? null : _changeNumber,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                ),
                                child: const Text('Change number'),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (_error case final message?) ...[
                      const SizedBox(height: 14),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer.withValues(
                              alpha: dark ? 0.6 : 0.85,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: scheme.error.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                                color: dark
                                    ? scheme.onErrorContainer
                                    : scheme.error,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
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
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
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
                      recognizer: _termsRecognizer,
                    ),
                    const TextSpan(text: ' & '),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: TextStyle(
                        color: scheme.onSurface,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w600,
                      ),
                      recognizer: _privacyRecognizer,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<int>(
              valueListenable: _tick,
              builder: (_, _, _) {
                final resendSeconds = _remaining(_resendAt);
                final expirySeconds = _remaining(_expiresAt);
                final verifySeconds = _remaining(_verifyAt);

                if (challenge == null) {
                  return FilledButton(
                    onPressed: _busy || _requestingHint || resendSeconds > 0
                        ? null
                        : () => _requestCode(resend: false),
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      disabledBackgroundColor: scheme.primary.withValues(
                        alpha: 0.35,
                      ),
                      disabledForegroundColor: scheme.onPrimary.withValues(
                        alpha: 0.7,
                      ),
                      minimumSize: const Size(double.infinity, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _busy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onPrimary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Sending code…',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            resendSeconds > 0
                                ? 'Try again in ${resendSeconds}s'
                                : 'Get me in',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed:
                          _busy || expirySeconds == 0 || verifySeconds > 0
                          ? null
                          : _verifyCode,
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        disabledBackgroundColor: scheme.primary.withValues(
                          alpha: 0.35,
                        ),
                        disabledForegroundColor: scheme.onPrimary.withValues(
                          alpha: 0.7,
                        ),
                        minimumSize: const Size(double.infinity, 54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _busy
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  'Verifying…',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              verifySeconds > 0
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
                );
              },
            ),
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
    padding: const EdgeInsets.only(bottom: 14),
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

class _RoleOptionCard extends StatelessWidget {
  const _RoleOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: dark ? 0.65 : 0.7)
          : (dark ? PgTheme.darkCard : Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4-cell visual PIN code input backed by a single accessible [TextFormField]
/// so SMS autofill, paste, keyboard backspace, and TalkBack all work seamlessly.
class _OtpPinField extends StatefulWidget {
  const _OtpPinField({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onCompleted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onCompleted;

  @override
  State<_OtpPinField> createState() => _OtpPinFieldState();
}

class _OtpPinFieldState extends State<_OtpPinField> {
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller.text;
    widget.controller.addListener(_onTextChanged);
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    widget.focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    if (text != _lastText) {
      _lastText = text;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final value = widget.controller.text;
    final hasFocus = widget.focusNode.hasFocus;

    return Semantics(
      label: '4-digit verification code',
      child: GestureDetector(
        onTap: widget.enabled ? () => widget.focusNode.requestFocus() : null,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(4, (index) {
                final filled = index < value.length;
                final active =
                    hasFocus &&
                    (index == value.length ||
                        (value.length == 4 && index == 3));
                final char = filled ? value[index] : '';
                return Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    height: 64,
                    margin: EdgeInsets.only(right: index < 3 ? 12 : 0),
                    decoration: BoxDecoration(
                      color: dark
                          ? (filled
                                ? PgTheme.darkSurfaceContainer
                                : PgTheme.darkCard)
                          : (filled
                                ? scheme.primaryContainer.withValues(
                                    alpha: 0.25,
                                  )
                                : Colors.white),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: active
                            ? scheme.primary
                            : filled
                            ? scheme.primary.withValues(alpha: 0.55)
                            : scheme.outlineVariant,
                        width: active ? 2 : 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: filled
                        ? Text(
                            char,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          )
                        : Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active
                                  ? scheme.primary.withValues(alpha: 0.55)
                                  : scheme.outlineVariant.withValues(
                                      alpha: 0.7,
                                    ),
                            ),
                          ),
                  ),
                );
              }),
            ),
            // Transparent interactive TextFormField over the boxes for native
            // keyboard, paste, SMS autofill, and form validation.
            Opacity(
              opacity: 0.01,
              child: TextFormField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                enabled: widget.enabled,
                autofocus: true,
                autofillHints: const [AutofillHints.oneTimeCode],
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                enableSuggestions: false,
                autocorrect: false,
                showCursor: false,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  labelText: '4-digit code',
                  contentPadding: EdgeInsets.symmetric(vertical: 20),
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                validator: (v) =>
                    (v?.length ?? 0) == 4 ? null : 'Enter the 4-digit code',
                onFieldSubmitted: (_) => widget.onCompleted(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
