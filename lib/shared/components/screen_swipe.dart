import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

enum ScreenSwipeDirection { left, right }

/// A horizontal shortcut around vertical content. Nested horizontal scrollables
/// handle their own drags through Flutter's gesture arena.
class ScreenSwipe extends StatefulWidget {
  const ScreenSwipe({
    super.key,
    this.onLeft,
    this.onRight,
    required this.child,
  });

  final Future<void> Function()? onLeft;
  final Future<void> Function()? onRight;
  final Widget child;

  @override
  State<ScreenSwipe> createState() => _ScreenSwipeState();
}

class _ScreenSwipeState extends State<ScreenSwipe> {
  double _distance = 0;
  bool _insideSystemGestureInsets = false;
  bool _navigating = false;

  Future<void> _finish(DragEndDetails details) async {
    final velocity = details.primaryVelocity ?? 0;
    final endedWithFling =
        _distance.abs() >= 24 &&
        velocity.abs() >= 420 &&
        _distance.sign == velocity.sign;
    if (_navigating ||
        _insideSystemGestureInsets ||
        (_distance.abs() < 64 && !endedWithFling) ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    final open = _distance.isNegative ? widget.onLeft : widget.onRight;
    if (open == null) return;
    _navigating = true;
    try {
      await open();
    } finally {
      _navigating = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.onLeft == null && widget.onRight == null
      ? widget.child
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (details) {
            _distance = 0;
            final screen = MediaQuery.of(context);
            final x = details.globalPosition.dx;
            _insideSystemGestureInsets =
                x < screen.systemGestureInsets.left ||
                x > screen.size.width - screen.systemGestureInsets.right;
          },
          onHorizontalDragUpdate: (details) =>
              _distance += details.primaryDelta ?? 0,
          onHorizontalDragCancel: () => _distance = 0,
          onHorizontalDragEnd: _finish,
          child: widget.child,
        );
}
