import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/screen_swipe.dart' show ScreenSwipeDirection;
import '../../../core/design_system/theme.dart';
import '../../support/support_widgets.dart';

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
    final compact = MediaQuery.sizeOf(context).width < 380;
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
                padding: compact
                    ? const EdgeInsets.fromLTRB(10, 6, 10, 14)
                    : const EdgeInsets.fromLTRB(16, 6, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PgLogo(size: compact ? 32 : 38),
                        SizedBox(width: compact ? 4 : 8),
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
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: compact ? 90 : 132,
                          ),
                          child: const SupportHeaderAction(),
                        ),
                        const SizedBox(width: 2),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: compact ? 62 : 88,
                          ),
                          child: Tooltip(
                            message: 'Explore listings',
                            child: PgPanelSwitchButton(
                              label: 'User',
                              onPressed: () => _openExplore(context),
                            ),
                          ),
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
