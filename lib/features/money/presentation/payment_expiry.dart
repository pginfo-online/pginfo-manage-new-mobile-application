import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Recompute against the server deadline after a resume or a delayed tick.
class PaymentExpiry extends StatefulWidget {
  const PaymentExpiry({
    super.key,
    required this.deadline,
    required this.onExpired,
  });
  final DateTime deadline;
  final VoidCallback onExpired;
  @override
  State<PaymentExpiry> createState() => _PaymentExpiryState();
}

class _PaymentExpiryState extends State<PaymentExpiry>
    with WidgetsBindingObserver {
  Timer? timer;
  late Duration remaining;
  bool notified = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  @override
  void didUpdateWidget(PaymentExpiry old) {
    super.didUpdateWidget(old);
    if (old.deadline != widget.deadline) {
      notified = false;
      schedule();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(schedule);
    } else {
      timer?.cancel();
    }
  }

  void schedule() {
    timer?.cancel();
    remaining = widget.deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      if (!notified) {
        notified = true;
        final deadline = widget.deadline;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && deadline == widget.deadline) widget.onExpired();
        });
      }
      return;
    }
    timer = Timer(
      remaining < const Duration(seconds: 1)
          ? remaining
          : const Duration(seconds: 1),
      () => setState(schedule),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    String pad(int n) => n.toString().padLeft(2, '0');
    final end = DateFormat.yMMMd().add_jm().format(widget.deadline.toLocal());
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.timer_outlined),
      title: Text(
        seconds <= 0
            ? 'Payment link expired'
            : '${pad(seconds ~/ 3600)}:${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)} remaining',
      ),
      subtitle: Text('Expires $end'),
    );
  }
}
