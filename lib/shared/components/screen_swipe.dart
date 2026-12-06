import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum ScreenSwipeDirection { left, right }

/// Smooth, production-grade horizontal swipe shortcut around vertical content.
///
/// Tracks intentional horizontal drags at 60/120fps using a [ValueNotifier]
/// and [RepaintBoundary] without rebuilding the child subtree, ignores Android
/// system back-gesture edge zones, lets nested horizontal scrollables win the
/// gesture arena naturally, and springs back smoothly if cancelled.
class ScreenSwipe extends StatefulWidget {
  const ScreenSwipe({
    super.key,
    this.onLeft,
    this.onRight,
    this.onRightEdge,
    this.edgeOnlyRight = false,
    this.edgeTriggerWidth = 56.0,
    this.interactive = true,
    required this.child,
  });

  final Future<void> Function()? onLeft;
  final Future<void> Function()? onRight;
  final Future<void> Function()? onRightEdge;

  /// When true, [onRight] is triggered only when the drag starts near the left
  /// edge of the screen (just outside system gesture insets).
  final bool edgeOnlyRight;
  final double edgeTriggerWidth;
  final bool interactive;
  final Widget child;

  @override
  State<ScreenSwipe> createState() => _ScreenSwipeState();
}

class _ScreenSwipeState extends State<ScreenSwipe>
    with SingleTickerProviderStateMixin {
  final _visualOffset = ValueNotifier<double>(0);
  late final AnimationController _springController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Animation<double>? _springAnimation;

  double _distance = 0;
  double _startX = 0;
  double _leftInset = 0;
  bool _insideSystemGestureInsets = false;
  bool _isLeftEdgeStart = false;
  bool _rightAllowed = true;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _springController.addListener(() {
      final anim = _springAnimation;
      if (anim != null) {
        _visualOffset.value = anim.value;
      }
    });
  }

  @override
  void dispose() {
    _springController.dispose();
    _visualOffset.dispose();
    super.dispose();
  }

  void _springBack() {
    final current = _visualOffset.value;
    if (current == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _visualOffset.value = 0;
      return;
    }
    _springAnimation = Tween<double>(begin: current, end: 0).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeOutCubic),
    );
    _springController.forward(from: 0);
  }

  void _onDragStart(DragStartDetails details) {
    _springController.stop();
    _distance = 0;
    _startX = details.globalPosition.dx;
    final screen = MediaQuery.of(context);
    _leftInset = screen.systemGestureInsets.left;
    final rightInset = screen.systemGestureInsets.right;
    _insideSystemGestureInsets =
        _startX < _leftInset || _startX > screen.size.width - rightInset;
    _isLeftEdgeStart =
        _startX >= _leftInset && _startX <= _leftInset + widget.edgeTriggerWidth;
    _rightAllowed =
        (!widget.edgeOnlyRight && widget.onRight != null) ||
        (_isLeftEdgeStart &&
            (widget.onRightEdge != null || widget.onRight != null));
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_navigating || _insideSystemGestureInsets) return;
    final delta = details.primaryDelta ?? 0;
    _distance += delta;

    if (!widget.interactive || MediaQuery.disableAnimationsOf(context)) return;

    // Only show subtle damped visual feedback in directions that have handlers.
    final canMoveLeft = widget.onLeft != null && _distance < 0;
    final canMoveRight =
        widget.onRight != null && _rightAllowed && _distance > 0;
    if (canMoveLeft || canMoveRight) {
      // Logarithmic-like damping so the page feels responsive yet grounded.
      final clamped = (_distance * 0.24).clamp(-46.0, 46.0);
      _visualOffset.value = clamped;
    } else {
      _visualOffset.value = 0;
    }
  }

  Future<void> _finish(DragEndDetails details) async {
    final velocity = details.primaryVelocity ?? 0;
    final endedWithFling =
        _distance.abs() >= 24 &&
        velocity.abs() >= 420 &&
        _distance.sign == velocity.sign;
    final qualifiesDistance = _distance.abs() >= 64 || endedWithFling;

    if (_navigating ||
        _insideSystemGestureInsets ||
        !qualifiesDistance ||
        !mounted ||
        ModalRoute.isCurrentOf(context) == false) {
      _springBack();
      return;
    }

    final isLeftSwipe = _distance.isNegative;
    if (!isLeftSwipe && !_rightAllowed) {
      _springBack();
      return;
    }

    final open = isLeftSwipe
        ? widget.onLeft
        : (_isLeftEdgeStart && widget.onRightEdge != null
            ? widget.onRightEdge
            : widget.onRight);
    if (open == null) {
      _springBack();
      return;
    }

    _navigating = true;
    HapticFeedback.selectionClick();
    // Reset visual offset smoothly right as the route transition takes over.
    _visualOffset.value = 0;
    try {
      await open();
    } finally {
      _navigating = false;
      if (mounted) _visualOffset.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onLeft == null &&
        widget.onRight == null &&
        widget.onRightEdge == null) {
      return widget.child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.start,
      onHorizontalDragStart: _onDragStart,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragCancel: () {
        _distance = 0;
        _springBack();
      },
      onHorizontalDragEnd: _finish,
      child: RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: _visualOffset,
          builder: (_, offset, child) => offset == 0
              ? child!
              : Transform.translate(offset: Offset(offset, 0), child: child),
          child: widget.child,
        ),
      ),
    );
  }
}
