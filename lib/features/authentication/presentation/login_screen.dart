import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import 'phone_otp_form.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.destination = '/home'});
  final String destination;

  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  bool _busy = false;
  final _formKey = GlobalKey<PhoneOtpFormState>();

  Future<void> _finishAuthentication(String? panel) async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    final isSupport = Uri.parse(widget.destination).path == '/explore/support';
    final destination = isSupport
        ? widget.destination
        : panel ?? widget.destination;
    ref.invalidate(sessionProvider);
    await ref.read(sessionProvider.future);
    router.go(destination);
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
    final bgColor = PgTheme.secondaryBg(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LoginBackdropPainter(
                    color: (dark ? scheme.primary : PgTheme.brand).withValues(
                      alpha: dark ? 0.045 : 0.035,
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
                                    ? PgTheme.darkSurfaceContainer
                                    : Colors.white,
                                shape: CircleBorder(
                                  side: BorderSide(
                                    color: scheme.outlineVariant.withValues(
                                      alpha: dark ? 0.65 : 0.45,
                                    ),
                                  ),
                                ),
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
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer.withValues(
                                  alpha: dark ? 0.45 : 0.65,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 14,
                                    color: scheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'OTP Secured',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                          child: PhoneOtpForm(
                            key: _formKey,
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

    final crown = Path()
      ..moveTo(size.width * 0.42, size.height * 0.14)
      ..lineTo(size.width * 0.45, size.height * 0.09)
      ..lineTo(size.width * 0.50, size.height * 0.125)
      ..lineTo(size.width * 0.55, size.height * 0.085)
      ..lineTo(size.width * 0.58, size.height * 0.14)
      ..close();
    canvas.drawPath(crown, stroke);

    final bolt = Path()
      ..moveTo(size.width * 0.86, size.height * 0.42)
      ..lineTo(size.width * 0.78, size.height * 0.50)
      ..lineTo(size.width * 0.84, size.height * 0.50)
      ..lineTo(size.width * 0.77, size.height * 0.59);
    canvas.drawPath(bolt, stroke);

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
