import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../otp_challenge.dart';
import 'phone_otp_form.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.destination = '/home'});
  final String destination;

  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  bool _register = false;
  bool _busy = false;
  final _formKey = GlobalKey<PhoneOtpFormState>();

  Future<void> _finishAuthentication() async {
    if (!mounted) return;
    ref.invalidate(sessionProvider);
    await ref.read(sessionProvider.future);
    if (mounted) context.go(widget.destination);
  }

  void _handleBack() {
    if (_busy) return;
    if (_formKey.currentState?.handleBack() == true) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/explore');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bgColor = dark ? PgTheme.darkCanvas : PgTheme.canvas;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            // Subtle architectural & phone watermark backdrop matching ref-1
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LoginBackdropPainter(
                    color: (dark ? Colors.white : PgTheme.brand).withValues(
                      alpha: dark ? 0.032 : 0.035,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Row(
                          children: [
                            Tooltip(
                              message: 'Go back',
                              child: Material(
                                color: dark
                                    ? const Color(0xff18181d)
                                    : Colors.white,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _busy ? null : _handleBack,
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Icon(
                                      Icons.arrow_back_rounded,
                                      color: scheme.onSurface,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(
                                          () => _register = !_register,
                                        ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: scheme.onSurfaceVariant,
                                    minimumSize: const Size(48, 48),
                                  ),
                                  child: Text(
                                    _register
                                        ? 'Already have an account? Sign in'
                                        : 'New to PgInfo? Create account',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                          child: PhoneOtpForm(
                            key: _formKey,
                            purpose: _register
                                ? OtpPurpose.register
                                : OtpPurpose.login,
                            onBusyChanged: (value) =>
                                setState(() => _busy = value),
                            onAuthenticated: _finishAuthentication,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Minimalist crown motif near top center (subtle nod to ref-1)
    final crown = Path()
      ..moveTo(size.width * 0.42, size.height * 0.14)
      ..lineTo(size.width * 0.45, size.height * 0.09)
      ..lineTo(size.width * 0.50, size.height * 0.125)
      ..lineTo(size.width * 0.55, size.height * 0.085)
      ..lineTo(size.width * 0.58, size.height * 0.14)
      ..close();
    canvas.drawPath(crown, stroke);

    // Subtle lightning bolt on right side
    final bolt = Path()
      ..moveTo(size.width * 0.86, size.height * 0.42)
      ..lineTo(size.width * 0.78, size.height * 0.50)
      ..lineTo(size.width * 0.84, size.height * 0.50)
      ..lineTo(size.width * 0.77, size.height * 0.59);
    canvas.drawPath(bolt, stroke);

    // Subtle loop doodle on left side
    final loop = Path()
      ..moveTo(-12, size.height * 0.46)
      ..cubicTo(
        size.width * 0.14,
        size.height * 0.40,
        size.width * 0.14,
        size.height * 0.53,
        size.width * 0.04,
        size.height * 0.51,
      );
    canvas.drawPath(loop, stroke);

    // Soft geometric home/building outline bottom right
    final house = Path()
      ..moveTo(size.width * 0.74, size.height * 0.74)
      ..lineTo(size.width * 0.86, size.height * 0.67)
      ..lineTo(size.width * 0.98, size.height * 0.74)
      ..lineTo(size.width * 0.98, size.height * 0.86)
      ..lineTo(size.width * 0.74, size.height * 0.86)
      ..close();
    canvas.drawPath(house, stroke);
  }

  @override
  bool shouldRepaint(_LoginBackdropPainter oldDelegate) =>
      oldDelegate.color != color;
}
