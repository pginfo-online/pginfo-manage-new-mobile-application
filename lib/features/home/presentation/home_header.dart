import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/screen_swipe.dart' show ScreenSwipeDirection;
import '../../../core/design_system/theme.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, required this.contentWidth});
  final double contentWidth;

  void _openExplore(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/explore', extra: ScreenSwipeDirection.right);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedPropertyProvider);
    final selection = selected == null
        ? 'All properties'
        : ref.watch(dashboardPropertyNameProvider(selected)).value ??
              'Select property';
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: PgTheme.headerGradient(context),
          border: dark
              ? const Border(
                  bottom: BorderSide(color: PgTheme.darkOutlineVariant),
                )
              : null,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(24),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: contentWidth + 32),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const PgLogo(size: 38),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => context.push('/properties/select'),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    selection,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(Icons.expand_more, size: 20),
                              ],
                            ),
                          ),
                        ),
                        if (MediaQuery.sizeOf(context).width < 360 ||
                            MediaQuery.textScalerOf(context).scale(14) > 23)
                          IconButton(
                            tooltip: 'Explore listings',
                            color: Colors.white,
                            icon: const Icon(Icons.travel_explore_rounded),
                            onPressed: () => _openExplore(context),
                          )
                        else
                          Tooltip(
                            message: 'Explore listings',
                            child: FilledButton.tonalIcon(
                              onPressed: () => _openExplore(context),
                              style: FilledButton.styleFrom(
                                backgroundColor: dark
                                    ? Theme.of(context)
                                          .colorScheme
                                          .primaryContainer
                                    : Colors.white.withValues(alpha: 0.18),
                                foregroundColor: dark
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: const Size(0, 38),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              icon: const Icon(
                                Icons.travel_explore_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'User',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        const SizedBox(width: 2),
                        IconButton(
                          color: Colors.white,
                          tooltip: 'Profile and settings',
                          onPressed: () => context.push('/profile'),
                          icon: const Icon(Icons.person_outline),
                        ),
                        IconButton(
                          color: Colors.white,
                          tooltip: 'Notifications',
                          onPressed: () =>
                              context.push('/action/notifications'),
                          icon: const Icon(Icons.notifications_none_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: const Color(0x1fffffff),
                          side: const BorderSide(color: Color(0x66ffffff)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          minimumSize: const Size(48, 50),
                        ),
                        onPressed: () => context.push('/search'),
                        child: const Row(
                          children: [
                            Icon(Icons.search_rounded, size: 22),
                            SizedBox(width: 10),
                            Expanded(child: Text('Search anything')),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
