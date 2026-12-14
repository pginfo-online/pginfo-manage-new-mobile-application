import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:share_plus/share_plus.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../money/money_data.dart' show moneyAmount;

class RentalRewind extends ConsumerWidget {
  const RentalRewind({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = homeReportProvider(HomeReport.lastMonth);
    final scope = ref.watch(selectedPropertyProvider);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Theme(
                data: ThemeData.dark(),
                child: PgAsync(
                  value: ref.watch(report),
                  retry: () => ref.invalidate(report),
                  data: (v) => _Stories(key: ValueKey(scope), values: v),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 8,
              child: IconButton(
                tooltip: 'Close rewind',
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stories extends ConsumerStatefulWidget {
  const _Stories({super.key, required this.values});
  final Map<String, dynamic> values;
  @override
  ConsumerState<_Stories> createState() => _Playback();
}

class _Playback extends ConsumerState<_Stories>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 7))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) move(1);
        });
  int index = 0;
  bool held = false, paused = false, away = false, manual = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    manual =
        MediaQuery.accessibleNavigationOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    away = state != AppLifecycleState.resumed;
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    progress.dispose();
    super.dispose();
  }

  void sync() {
    if (held || paused || away || manual || index == 0 || index >= 6) {
      progress.stop();
    } else if (!progress.isAnimating) {
      progress.forward();
    }
  }

  void move(int step) {
    if (index + step > 7) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      index = (index + step).clamp(0, 7);
      held = false;
      if (index == 0) paused = false;
    });
    progress.reset();
    sync();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.values;
    final month = DateFormat(
      'MMMM yyyy',
      'en_US',
    ).format(DateTime.parse(v['from'] as String));
    final titles = [
      'RENTAL',
      'Rent Collected',
      'Pending Dues',
      'Total Tenants',
      'YOU SCALED.',
      'Rooms to Grow',
      'Your month, itemised.',
      'Thank you for building with us.',
    ];
    final amounts = [
      'REWIND',
      moneyAmount(v['rent'] as num),
      moneyAmount(v['dues'] as num),
      '${v["tenants"]}',
      '+${v["rooms"]} rooms   +${v["beds"]} beds',
      '',
      '',
      '',
    ];
    final colors = [
      Colors.indigo,
      Colors.green,
      Colors.deepOrange,
      Colors.teal,
      Colors.indigo,
      Colors.cyan,
      Colors.blueGrey,
      Colors.blue,
    ];
    final color = colors[index];
    final overview = homeReportProvider(HomeReport.overview);
    final rows = {
      'Collections': moneyAmount(v['collected'] as num),
      'Rent collected': amounts[1],
      'Pending dues': amounts[2],
      'Expenses': moneyAmount(v['expenses'] as num),
      'Total tenants': amounts[3],
      'Rooms added': v['rooms'],
      'Beds added': v['beds'],
    };
    Widget button(String label, VoidCallback fn) => FilledButton(
      onPressed: fn,
      style: FilledButton.styleFrom(
        backgroundColor: index == 0 ? Colors.amber : Colors.white,
        foregroundColor: Colors.black,
        minimumSize: const Size(200, 50),
      ),
      child: Text(label),
    );
    return AnimatedContainer(
      duration: Duration(milliseconds: manual ? 0 : 340),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.bottomCenter,
          radius: 1.3,
          colors: [color.shade800, Colors.black],
        ),
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: progress,
            builder: (_, _) => Row(
              children: [
                for (int i = 0; i < 8; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        color: Colors.white,
                        backgroundColor: Colors.white30,
                        value: i < index
                            ? 1
                            : i > index
                            ? 0
                            : index == 0 || index >= 6 || manual
                            ? 1
                            : progress.value,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 56),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous story',
                  onPressed: index == 0 ? null : () => move(-1),
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                ),
                Text(
                  '${index + 1} / 8',
                  style: const TextStyle(color: Colors.white),
                ),
                IconButton(
                  tooltip: 'Next story',
                  onPressed: () => move(1),
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                ),
                const Spacer(),
                if (!manual && index > 0 && index < 6)
                  IconButton(
                    tooltip: paused ? 'Resume' : 'Pause',
                    onPressed: () {
                      setState(() => paused = !paused);
                      sync();
                    },
                    icon: Icon(
                      paused ? Icons.play_arrow : Icons.pause,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (e) => move(
                e.localPosition.dx < MediaQuery.sizeOf(context).width * .32
                    ? -1
                    : 1,
              ),
              onLongPressStart: (_) {
                held = true;
                sync();
              },
              onLongPressEnd: (_) {
                held = false;
                sync();
              },
              onLongPressCancel: () {
                held = false;
                sync();
              },
              onHorizontalDragEnd: (e) {
                if (e.primaryVelocity!.abs() > 180) {
                  move(e.primaryVelocity! < 0 ? 1 : -1);
                }
              },
              onVerticalDragEnd: (e) {
                if ((e.primaryVelocity ?? 0) > 350) Navigator.pop(context);
              },
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  key: ValueKey(index),
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: box.maxHeight,
                      minWidth: box.maxWidth,
                    ),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: manual ? 0 : 450),
                      curve: Curves.easeOutCubic,
                      builder: (_, t, child) => Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 32 * (1 - t)),
                          child: child,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: DefaultTextStyle(
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                          ),
                          textAlign: TextAlign.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 18,
                            children: [
                              Text(
                                'PGINFO    /    ${month.toUpperCase()}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2,
                                  fontSize: 12,
                                ),
                              ),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  titles[index],
                                  style: TextStyle(
                                    fontSize: index == 0 ? 48 : 32,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                    letterSpacing: -1,
                                  ),
                                ),
                              ),
                              if (index < 5)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    amounts[index],
                                    style: TextStyle(
                                      color: index == 0
                                          ? Colors.blue.shade300
                                          : Colors.white,
                                      fontSize: 76,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -2,
                                    ),
                                  ),
                                ),
                              if (index == 0)
                                Text(
                                  month,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 34,
                                  ),
                                ),
                              if (index == 2)
                                const Text(
                                  'Outstanding balance on last month’s bills',
                                ),
                              if (index == 3)
                                const Text(
                                  'Tenants who stayed during the month',
                                ),
                              if (index == 4)
                                const Text('Added to your portfolio'),
                              if (index == 5)
                                PgAsync(
                                  value: ref.watch(overview),
                                  retry: () => ref.invalidate(overview),
                                  data: (data) {
                                    final o = data['occupancyBreakdown'];
                                    return Text(
                                      '${o["units"]["vacant"]} vacant rooms\n${o["beds"]["vacant"]} available beds\nLive availability',
                                      style: const TextStyle(fontSize: 24),
                                    );
                                  },
                                ),
                              if (index < 6)
                                SizedBox(
                                  height: box.maxHeight * .32,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _Architecture(color, index),
                                  ),
                                ),
                              if (index == 6 || index == 7)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: const Color(0xfffffaf0),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: DefaultTextStyle(
                                    style: TextStyle(
                                      fontFamily: index == 6
                                          ? 'monospace'
                                          : null,
                                      color: Colors.black87,
                                      fontSize: 15,
                                      height: 1.6,
                                    ),
                                    child: Column(
                                      children: index == 6
                                          ? [
                                              const Text(
                                                'MONTHLY RECEIPT',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              Text(month),
                                              const Divider(
                                                color: Colors.black38,
                                              ),
                                              for (final e in rows.entries)
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(e.key),
                                                    ),
                                                    Flexible(
                                                      child: Text(
                                                        '${e.value}',
                                                        textAlign:
                                                            TextAlign.end,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              const Divider(
                                                color: Colors.black38,
                                              ),
                                              const SizedBox(
                                                height: 32,
                                                width: double.infinity,
                                                child: CustomPaint(
                                                  painter: _ReceiptStripe(),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Transform.rotate(
                                                angle: -.045,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    border: Border.all(
                                                      color: Colors.teal,
                                                      width: 2,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                  ),
                                                  child: const Text(
                                                    'PGINFO • RENTAL REWIND',
                                                    style: TextStyle(
                                                      color: Colors.teal,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                            ]
                                          : [
                                              const Text(
                                                'Dear PG owner,\n\nEvery room you manage is a place someone calls home. Thank you for trusting us with the work behind it.\n\nHere’s to the month ahead!\n\nThe PgInfo team',
                                                textAlign: TextAlign.center,
                                              ),
                                              const SizedBox(height: 12),
                                              const SizedBox(
                                                height: 104,
                                                width: double.infinity,
                                                child: CustomPaint(
                                                  painter: _Envelope(),
                                                ),
                                              ),
                                            ],
                                    ),
                                  ),
                                ),
                              if (index == 0)
                                button('◀◀  Start my Rewind', () => move(1)),
                              if (index == 6) ...[
                                button(
                                  'Share receipt',
                                  () => SharePlus.instance.share(
                                    ShareParams(
                                      text: [
                                        'PgInfo · $month',
                                        for (final e in rows.entries)
                                          '${e.key} — ${e.value}',
                                      ].join('\n'),
                                    ),
                                  ),
                                ),
                                button('Continue', () => move(1)),
                              ],
                              if (index == 7) ...[
                                button(
                                  'Close my Rewind',
                                  () => Navigator.pop(context),
                                ),
                                button('Replay', () => move(-7)),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Architecture extends CustomPainter {
  const _Architecture(this.color, this.page);
  final MaterialColor color;
  final int page;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * .5);
    final scale = (size.shortestSide / 220);
    canvas.scale(scale);
    void polygon(List<Offset> points, Color c) =>
        canvas.drawPath(Path()..addPolygon(points, true), Paint()..color = c);
    canvas.drawOval(
      const Rect.fromLTWH(-115, 50, 230, 53),
      Paint()
        ..color = Colors.black38
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    if (page == 1 || page == 2) {
      for (final (x, y) in [(-44.0, 30.0), (34.0, -28.0)]) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-.32);
        canvas.scale(.82, 1);
        canvas.drawCircle(
          const Offset(8, 5),
          54,
          Paint()..color = color.shade800,
        );
        canvas.drawCircle(
          Offset.zero,
          54,
          Paint()
            ..shader = LinearGradient(colors: [color.shade100, color.shade500])
                .createShader(const Rect.fromLTWH(-54, -54, 108, 108)),
        );
        canvas.drawCircle(
          Offset.zero,
          46,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white54,
        );
        final glyph = TextPainter(
          text: const TextSpan(
            text: '₹',
            style: TextStyle(
              color: Colors.white,
              fontSize: 60,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
        canvas.restore();
      }
      return;
    }
    polygon(const [
      Offset(-118, 53),
      Offset(0, 18),
      Offset(118, 53),
      Offset(0, 98),
    ], color.shade100);
    void tower(double x, double y, int floors) {
      canvas.save();
      canvas.translate(x, y);
      final h = floors * 24.0;
      polygon([
        Offset(-35, -h),
        Offset(0, -h - 14),
        Offset(35, -h),
        Offset(0, -h + 14),
      ], Colors.white);
      for (final side in [-1, 1]) {
        canvas.save();
        canvas.transform(
          (Matrix4.identity()
                ..setEntry(0, 0, side.toDouble())
                ..setEntry(1, 0, -.4))
              .storage,
        );
        canvas.drawRect(
          Rect.fromLTWH(0, -h + 14, 35, h),
          Paint()..color = side == 1 ? color.shade600 : color.shade200,
        );
        for (int i = 0; i < floors; i++) {
          for (int j = 0; j < 3; j++) {
            canvas.drawRect(
              Rect.fromLTWH(4 + 10.0 * j, 19 - h + 24 * i, 6, 12),
              Paint()
                ..color = (i + j + page) % 4 == 0
                    ? Colors.amber.shade100
                    : color.shade900,
            );
          }
        }
        canvas.restore();
      }
      canvas.restore();
    }

    tower(0, 38, 5);
    if (page != 0) {
      tower(-58, 54, 3);
      tower(56, 55, 4);
    } else {
      tower(0, 62, 6);
    }
  }

  @override
  bool shouldRepaint(_Architecture old) => old.page != page;
}

class _Envelope extends CustomPainter {
  const _Envelope();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final back = Path()
      ..moveTo(0, 0)
      ..lineTo(w * .5, h * .62)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff93d8ff), Color(0xff3387db)],
        ).createShader(Offset.zero & size),
    );
    final flap = Path()
      ..moveTo(0, h)
      ..lineTo(w * .38, h * .46)
      ..lineTo(w * .62, h * .46)
      ..lineTo(w, h)
      ..close();
    canvas.drawShadow(flap, Colors.black, 6, false);
    canvas.drawPath(
      flap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffe4f5ff), Color(0xff74bffa)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_Envelope old) => false;
}

class _ReceiptStripe extends CustomPainter {
  const _ReceiptStripe();
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = Colors.black87;
    for (double x = 0; x < size.width - 4;) {
      final width = 1 + (x.toInt() * 13 % 5).toDouble();
      canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), ink);
      x += width + 1 + (x.toInt() % 3);
    }
  }

  @override
  bool shouldRepaint(_ReceiptStripe old) => false;
}
