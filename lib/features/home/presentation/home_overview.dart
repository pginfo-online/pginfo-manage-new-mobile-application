import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../money/money_data.dart' show moneyAmount;

const _homeArtwork = 'assets/images/main.png';

class HomeOverview extends ConsumerWidget {
  const HomeOverview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(dashboardProvider);
    final scheme = Theme.of(context).colorScheme;
    final typography = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('home-overview'),
      color: PgTheme.cardBg(context),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compactColumn =
                constraints.maxWidth < 255 ||
                MediaQuery.textScalerOf(context).scale(16) > 28;
            final artWidth = (constraints.maxWidth * .39).clamp(88.0, 155.0);
            final summary = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: scheme.primary,
                  size: 23,
                ),
                const SizedBox(height: 8),
                Text("Today's collection", style: typography.titleSmall),
                const SizedBox(height: 4),
                metrics.when(
                  data: (data) {
                    final financial = data['financial'];
                    final amount = financial is Map
                        ? financial['todayCollectedPaise']
                        : null;
                    return amount is num && amount.isFinite
                        ? Text(
                            moneyAmount(amount),
                            style: typography.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          )
                        : Text(
                            'Total unavailable',
                            style: typography.bodySmall,
                          );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: PgSkeleton(width: 100, height: 23),
                  ),
                  error: (_, _) => TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => ref.invalidate(dashboardProvider),
                    child: const Text('Retry collection total'),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => context.push('/analytics'),
                  child: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: const [
                      Text('View insights'),
                      Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ),
                ),
              ],
            );
            final artwork = _HomeArtwork(width: artWidth);
            if (compactColumn) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: 8),
                  Center(child: artwork),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: summary),
                const SizedBox(width: 12),
                artwork,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HomeArtwork extends StatelessWidget {
  const _HomeArtwork({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 1058 / 1487,
        child: Material(
          color: dark ? PgTheme.darkSurfaceContainer : const Color(0xffe2eeed),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              child: SafeArea(
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Close preview',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Image.asset(
                          _homeArtwork,
                          fit: BoxFit.contain,
                          semanticLabel: 'PgInfo property management overview',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          child: Image.asset(
            _homeArtwork,
            fit: BoxFit.contain,
            semanticLabel: 'View PgInfo artwork',
            cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
          ),
        ),
      ),
    ),
  );
  }
}
