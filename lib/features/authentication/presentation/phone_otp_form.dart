import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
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
  ConsumerState<PhoneOtpForm> createState() => _PhoneOtpFormState();
}

class _PhoneOtpFormState extends ConsumerState<PhoneOtpForm> {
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

  @override
  Widget build(BuildContext context) {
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
            if (challenge == null) ...[
              const Text(
                'We’ll send an SMS code to verify your mobile number.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _mobile,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  prefixText: '+91  ',
                  hintText: '10-digit mobile number',
                ),
                validator: (value) => normalizeIndianPhone(value ?? '') == null
                    ? 'Enter a valid 10-digit Indian mobile number'
                    : null,
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                _registrationField('Your name', _name, min: 1),
                _registrationField('Organization name', _organization, min: 2),
              ],
              if (_canSuggestPhone)
                TextButton.icon(
                  onPressed: _busy || _requestingHint
                      ? null
                      : _suggestPhoneNumber,
                  icon: const Icon(Icons.sim_card_outlined),
                  label: const Text('Use a number from this device'),
                ),
              if (_phoneHintMessage case final message?) Text(message),
              const SizedBox(height: 12),
            ] else ...[
              Text('Code sent to +91 ${challenge.maskedMobile}'),
              TextButton(
                onPressed: _busy ? null : _changeNumber,
                child: const Text('Change mobile number'),
              ),
              TextFormField(
                controller: _code,
                enabled: !_busy && expirySeconds > 0,
                autofocus: expirySeconds > 0,
                autofillHints: const [AutofillHints.oneTimeCode],
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                enableSuggestions: false,
                autocorrect: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(
                  labelText: '4-digit code',
                  prefixIcon: Icon(Icons.sms_outlined),
                ),
                validator: (value) =>
                    (value?.length ?? 0) == 4 ? null : 'Enter the 4-digit code',
                onFieldSubmitted: (_) => _verifyCode(),
              ),
              const SizedBox(height: 8),
              Text(
                expirySeconds > 0
                    ? 'Expires in $minutes:$seconds'
                    : 'Code expired',
              ),
              const SizedBox(height: 12),
            ],
            if (_error case final message?) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (challenge == null)
              FilledButton(
                onPressed: _busy || _requestingHint || resendSeconds > 0
                    ? null
                    : () => _requestCode(resend: false),
                child: Text(
                  _busy
                      ? 'Sending code…'
                      : resendSeconds > 0
                      ? 'Try again in ${resendSeconds}s'
                      : 'Send code',
                ),
              )
            else ...[
              FilledButton(
                onPressed: _busy || expirySeconds == 0 || verifySeconds > 0
                    ? null
                    : _verifyCode,
                child: Text(
                  _busy
                      ? 'Please wait…'
                      : verifySeconds > 0
                      ? 'Try again in ${verifySeconds}s'
                      : _register
                      ? 'Verify and create account'
                      : 'Verify and sign in',
                ),
              ),
              TextButton(
                onPressed: _busy || resendSeconds > 0
                    ? null
                    : () => _requestCode(resend: true),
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
