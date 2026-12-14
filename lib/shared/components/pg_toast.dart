import 'package:flutter/material.dart';

enum ToastKind { success, info, warning, error }

SnackBar pgToast(ToastKind kind, {required Widget content}) {
  final (icon, label, accent) = switch (kind) {
    ToastKind.success => (Icons.check_circle_rounded, 'Success', Colors.teal),
    ToastKind.info => (Icons.info_rounded, 'Information', Colors.blue),
    ToastKind.warning => (Icons.warning_rounded, 'Warning', Colors.orange),
    ToastKind.error => (Icons.error_rounded, 'Error', Colors.red),
  };
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    duration: Duration(seconds: kind == ToastKind.error ? 7 : 5),
    showCloseIcon: true,
    dismissDirection: DismissDirection.horizontal,
    elevation: 6,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    content: Builder(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final ink = scheme.brightness == Brightness.light
            ? accent.shade200
            : accent.shade800;
        return Row(
          children: [
            TweenAnimationBuilder<double>(
              duration: Duration(
                milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240,
              ),
              curve: Curves.easeOutBack,
              tween: Tween(begin: .6, end: 1),
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(icon, semanticLabel: label, color: ink),
            ),
            const SizedBox(width: 12),
            Expanded(child: content),
          ],
        );
      },
    ),
  );
}
