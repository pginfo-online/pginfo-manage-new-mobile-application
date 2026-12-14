import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../shared/components/common.dart';
import '../../shared/components/screen_swipe.dart';
import 'listings_models.dart';
import '../support/support_widgets.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  Future<void> _openSearch({String? initialCategory, String? query}) async {
    final city = ref.read(selectedExploreCityProvider);
    if (query != null && query.trim().isNotEmpty) {
      context.push(
        '/explore/properties',
        extra: ListingFilterState(
          cityId: city?['id'] as String?,
          cityName: city?['name'] as String?,
          category: initialCategory,
          q: query.trim(),
        ),
      );
      return;
    }
    await context.push(
      '/explore/search',
      extra: {'city': ?city, 'category': ?initialCategory},
    );
  }

  Future<void> _pickCity() async {
    final selected = await context.push<Json>('/explore/city');
    if (!mounted || selected == null) return;
    ref
        .read(selectedExploreCityProvider.notifier)
        .select(selected.isEmpty ? null : selected);
  }

  void _openProperties(ListingFilterState filter) {
    context.push('/explore/properties', extra: filter);
  }

  Future<void> _openPgManagement() async {
    await context.push('/home', extra: ScreenSwipeDirection.left);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final selectedCity = ref.watch(selectedExploreCityProvider);
    final selectedCityId = selectedCity?['id'] as String?;
    final summaryAsync = ref.watch(exploreSummaryProvider(selectedCityId));

    final summaryCity =
        summaryAsync.value?['selectedCity'] as Json? ?? selectedCity;
    final activeCityName = summaryCity?['name'] as String? ?? 'All Cities';
    final activeCityId = summaryCity?['id'] as String?;

    return Scaffold(
      backgroundColor: PgTheme.secondaryBg(context),
      body: Column(
        children: [
          _ExploreHeader(
            activeCityName: activeCityName,
            onCityTap: _pickCity,
            onManageTap: _openPgManagement,
          ),
          Expanded(
            child: ScreenSwipe(
              onLeft: _openPgManagement,
              child: RefreshIndicator(
                onRefresh: () async {
                  try {
                    ref.invalidate(exploreSummaryProvider(selectedCityId));
                    await ref.read(
                      exploreSummaryProvider(selectedCityId).future,
                    );
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        pgToast(ToastKind.error,
                          content: Text('Could not refresh explore listings'),
                        ),
                      );
                    }
                  }
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    _ExploreHeroSection(
                      activeCityName: activeCityName,
                      onCityTap: _pickCity,
                      onSearchTap: () => _openSearch(),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _CategoryHighlightCard(
                              label: 'PGs',
                              subtitle: 'Shared stays',
                              icon: Icons.bedroom_child_outlined,
                              bgColor: dark
                                  ? scheme.surfaceContainer
                                  : const Color(0xfffcf2df),
                              accentColor: dark
                                  ? PgTheme.darkGoldAccent
                                  : const Color(0xffb47b09),
                              onTap: () => _openProperties(
                                ListingFilterState(
                                  cityId: activeCityId,
                                  cityName: summaryCity?['name'] as String?,
                                  category: 'pg',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CategoryHighlightCard(
                              label: 'FLATS',
                              subtitle: 'Rent a home',
                              icon: Icons.apartment_outlined,
                              bgColor: dark
                                  ? scheme.surfaceContainer
                                  : const Color(0xffeaf6fd),
                              accentColor: dark
                                  ? PgTheme.darkTealAccent
                                  : const Color(0xff0284c7),
                              onTap: () => _openProperties(
                                ListingFilterState(
                                  cityId: activeCityId,
                                  cityName: summaryCity?['name'] as String?,
                                  category: 'residential_rental',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CategoryHighlightCard(
                              label: 'SPACES',
                              subtitle: 'Commercial',
                              icon: Icons.storefront_outlined,
                              bgColor: dark
                                  ? scheme.surfaceContainer
                                  : const Color(0xfff8eaf5),
                              accentColor: scheme.primary,
                              onTap: () => _openProperties(
                                ListingFilterState(
                                  cityId: activeCityId,
                                  cityName: summaryCity?['name'] as String?,
                                  category: 'commercial',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _BuffetSpotlightCard(
                        onTap: () => context.go('/explore/buffets'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _BrowseByLocalitySection(
                        activeCityName: activeCityName,
                        summaryAsync: summaryAsync,
                        onChangeCity: _pickCity,
                        onRetry: () => ref.invalidate(
                          exploreSummaryProvider(selectedCityId),
                        ),
                        onSelectLocality: (loc) => _openProperties(
                          ListingFilterState(
                            cityId: loc['cityId'] as String? ?? activeCityId,
                            cityName:
                                loc['cityName'] as String? ??
                                (summaryCity?['name'] as String?),
                            areaId: loc['id'] as String?,
                            areaName: loc['name'] as String?,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (summaryAsync.value?['featuredProperties']
                        case final List featured when featured.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              summaryCity?['name'] != null
                                  ? 'Featured in $activeCityName'
                                  : 'Featured Properties',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextButton(
                              onPressed: () => _openProperties(
                                ListingFilterState(
                                  cityId: activeCityId,
                                  cityName: summaryCity?['name'] as String?,
                                ),
                              ),
                              child: const Text('View all'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 234,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: featured.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final item = featured[i] as Json;
                            return _FeaturedPropertyMiniCard(
                              row: item,
                              onTap: () => context.push(
                                '/explore/property/${item['_id']}',
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _PgManagementPromoSection(
                        onOpenManagement: _openPgManagement,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExploreHeader extends StatelessWidget {
  const _ExploreHeader({
    required this.activeCityName,
    required this.onCityTap,
    required this.onManageTap,
  });

  final String activeCityName;
  final VoidCallback onCityTap;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final headerBg = dark ? PgTheme.darkHeader : PgTheme.brand;
    final fg = dark ? scheme.onSurface : Colors.white;
    final compact = MediaQuery.sizeOf(context).width < 380;

    return Container(
      color: headerBg,
      child: SafeArea(
        bottom: false,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: compact
              ? const EdgeInsets.fromLTRB(10, 6, 10, 6)
              : const EdgeInsets.fromLTRB(16, 6, 12, 6),
          decoration: BoxDecoration(
            border: dark
                ? Border(
                    bottom: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.55),
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              PgLogo(size: compact ? 32 : 38),
              SizedBox(width: compact ? 6 : 10),
              Expanded(
                child: InkWell(
                  onTap: onCityTap,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PgInfo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            color: fg,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: fg.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                activeCityName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: fg.withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: fg.withValues(alpha: 0.85),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 96 : 132),
                child: SupportHeaderAction(foreground: fg),
              ),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 84 : 108),
                child: PgPanelSwitchButton(
                  label: 'Manage',
                  onPressed: onManageTap,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreHeroSection extends StatefulWidget {
  const _ExploreHeroSection({
    required this.activeCityName,
    required this.onCityTap,
    required this.onSearchTap,
  });

  final String activeCityName;
  final VoidCallback onCityTap;
  final VoidCallback onSearchTap;

  @override
  State<_ExploreHeroSection> createState() => _ExploreHeroSectionState();
}

class _ExploreHeroSectionState extends State<_ExploreHeroSection> {
  final _searchPressed = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _searchPressed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bgColor = PgTheme.secondaryBg(context);
    final heroAsset = dark
        ? 'assets/images/explore-hero-dark.jpg'
        : 'assets/images/explore-hero-light.jpg';
    final deviceWidth = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (deviceWidth * dpr).round().clamp(640, 1800);

    return SizedBox(
      height: 224,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            heroAsset,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: cacheWidth,
            semanticLabel: 'Modern furnished PG room interior',
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.35, 0.72, 0.94, 1.0],
                colors: [
                  Colors.black.withValues(alpha: dark ? 0.3 : 0.12),
                  Colors.transparent,
                  Colors.black.withValues(alpha: dark ? 0.58 : 0.4),
                  Colors.black.withValues(alpha: dark ? 0.76 : 0.48),
                  bgColor,
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: RepaintBoundary(
              child: ValueListenableBuilder<bool>(
                valueListenable: _searchPressed,
                builder: (_, pressed, child) => AnimatedScale(
                  scale: pressed ? 0.985 : 1.0,
                  duration: const Duration(milliseconds: 130),
                  curve: Curves.easeOutCubic,
                  child: child,
                ),
                child: Material(
                  color: dark
                      ? PgTheme.darkCard.withValues(alpha: 0.96)
                      : Colors.white.withValues(alpha: 0.96),
                  elevation: dark ? 4 : 8,
                  shadowColor: Colors.black.withValues(alpha: 0.28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(32),
                    side: BorderSide(
                      color: dark
                          ? scheme.outlineVariant.withValues(alpha: 0.85)
                          : Colors.white,
                      width: 1.2,
                    ),
                  ),
                  child: SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        InkWell(
                          onTap: widget.onCityTap,
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(32),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on,
                                  size: 18,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 5),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 92,
                                  ),
                                  child: Text(
                                    widget.activeCityName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 24,
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                        Expanded(
                          child: Tooltip(
                            message: 'Search properties',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (_) => _searchPressed.value = true,
                              onTapCancel: () => _searchPressed.value = false,
                              onTapUp: (_) {
                                _searchPressed.value = false;
                                widget.onSearchTap();
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: 12,
                                  right: 6,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Locality, landmark, PG...',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: scheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.arrow_forward_rounded,
                                        color: scheme.onPrimary,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
        ],
      ),
    );
  }
}

class _BuffetSpotlightCard extends StatelessWidget {
  const _BuffetSpotlightCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: dark ? PgTheme.darkCard : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark
              ? PgTheme.darkOutlineVariant
              : scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: dark
                      ? PgTheme.darkSurfaceContainer
                      : scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.restaurant_menu_rounded,
                  color: dark ? PgTheme.darkGoldAccent : scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Buffets & Dining',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: PgTheme.availableBedBg(context),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'NEW',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: PgTheme.availableBedFg(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Browse unlimited hotel buffets, curated menus & partner venues',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryHighlightCard extends StatelessWidget {
  const _CategoryHighlightCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: dark
            ? const BorderSide(color: PgTheme.darkOutlineVariant)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accentColor,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  Icon(Icons.north_east, size: 16, color: accentColor),
                ],
              ),
              const SizedBox(height: 16),
              Icon(icon, size: 28, color: accentColor.withValues(alpha: 0.9)),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrowseByLocalitySection extends StatelessWidget {
  const _BrowseByLocalitySection({
    required this.activeCityName,
    required this.summaryAsync,
    required this.onChangeCity,
    required this.onRetry,
    required this.onSelectLocality,
  });

  final String activeCityName;
  final AsyncValue<Json> summaryAsync;
  final VoidCallback onChangeCity;
  final VoidCallback onRetry;
  final void Function(Json locality) onSelectLocality;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                      children: [
                        const TextSpan(text: 'Browse by '),
                        TextSpan(
                          text: 'Locality',
                          style: TextStyle(color: scheme.primary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Popular neighbourhoods in $activeCityName.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onChangeCity,
              icon: const Icon(Icons.swap_horiz, size: 16),
              label: Text(activeCityName),
            ),
          ],
        ),
        const SizedBox(height: 12),
        summaryAsync.when(
          loading: () => SizedBox(
            height: 166,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PgShimmerBox(width: 176, height: 118, radius: 14),
                  SizedBox(height: 8),
                  PgShimmerBox(width: 120, height: 16, radius: 6),
                ],
              ),
            ),
          ),
          error: (_, _) => Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Could not load localities right now.'),
                ),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
          data: (data) {
            final localities = (data['popularLocalities'] as List? ?? [])
                .cast<Json>();
            if (localities.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'No highlighted localities in $activeCityName yet.',
                      ),
                    ),
                    TextButton(
                      onPressed: onChangeCity,
                      child: const Text('Switch city'),
                    ),
                  ],
                ),
              );
            }
            return SizedBox(
              height: 172,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: localities.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final loc = localities[i];
                  final imgUrl = loc['imageUrl'] as String?;
                  final count = loc['propertyCount'] as num? ?? 0;
                  return SizedBox(
                    width: 178,
                    child: Material(
                      color: PgTheme.cardBg(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: dark
                            ? const BorderSide(
                                color: PgTheme.darkOutlineVariant,
                              )
                            : BorderSide.none,
                      ),
                      elevation: dark ? 0 : 1,
                      shadowColor: Colors.black12,
                      child: InkWell(
                        onTap: () => onSelectLocality(loc),
                        borderRadius: BorderRadius.circular(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(16),
                              ),
                              child: Stack(
                                children: [
                                  SizedBox(
                                    height: 112,
                                    width: double.infinity,
                                    child:
                                        imgUrl != null &&
                                            imgUrl.startsWith('https://')
                                        ? Image.network(
                                            imgUrl,
                                            fit: BoxFit.cover,
                                            cacheWidth: 420,
                                            errorBuilder: (_, _, _) =>
                                                _LocalityPlaceholder(
                                                  name:
                                                      loc['name'] as String? ??
                                                      '',
                                                ),
                                          )
                                        : _LocalityPlaceholder(
                                            name: loc['name'] as String? ?? '',
                                          ),
                                  ),
                                  Positioned(
                                    right: 8,
                                    top: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.72,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '$count+ stays',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Text(
                                loc['name'] as String? ?? 'Locality',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _LocalityPlaceholder extends StatelessWidget {
  const _LocalityPlaceholder({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primaryContainer,
            scheme.primary.withValues(alpha: 0.18),
          ],
        ),
      ),
      child: Center(
        child: Icon(Icons.location_city, size: 36, color: scheme.primary),
      ),
    );
  }
}

class _FeaturedPropertyMiniCard extends StatelessWidget {
  const _FeaturedPropertyMiniCard({required this.row, required this.onTap});

  final Json row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final photos = (row['photos'] as List? ?? []).whereType<Map>().toList();
    final thumb =
        photos.firstOrNull?['thumbnailUrl'] as String? ??
        photos.firstOrNull?['url'] as String?;
    final price = row['pricing']?['expectedPrice'] as num? ?? 0;

    return SizedBox(
      width: 224,
      child: Material(
        color: PgTheme.cardBg(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: dark
              ? const BorderSide(color: PgTheme.darkOutlineVariant)
              : BorderSide.none,
        ),
        elevation: dark ? 0 : 1,
        shadowColor: Colors.black12,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: SizedBox(
                  height: 118,
                  width: double.infinity,
                  child: thumb != null && thumb.startsWith('https://')
                      ? Image.network(
                          thumb,
                          fit: BoxFit.cover,
                          cacheWidth: 480,
                          errorBuilder: (_, _, _) => Container(
                            color: scheme.surfaceContainerHighest,
                            child: const Icon(Icons.apartment, size: 36),
                          ),
                        )
                      : Container(
                          color: scheme.surfaceContainerHighest,
                          child: const Icon(Icons.apartment, size: 36),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['title'] as String? ?? 'Property',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatLocationLabel(row),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      price > 0
                          ? 'Starts at ${formatInr(price)}/mo'
                          : 'Contact for price',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PgManagementPromoSection extends StatelessWidget {
  const _PgManagementPromoSection({required this.onOpenManagement});

  final VoidCallback onOpenManagement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    const features = [
      (
        Icons.grid_view_rounded,
        'Visual Room & Bed Map',
        'Track occupancy, vacant beds & sharing types in real time.',
      ),
      (
        Icons.receipt_long_rounded,
        'Automated Rent & Dues',
        'Generate monthly bills, GST invoices & WhatsApp payment links.',
      ),
      (
        Icons.verified_user_outlined,
        'Digital Tenant KYC & Ledgers',
        'Complete move-in onboarding, documents & security deposits.',
      ),
      (
        Icons.analytics_outlined,
        'Expenses, Staff & P&L',
        'Monitor collections, payouts & property profitability at a glance.',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [PgTheme.darkCard, PgTheme.darkSurfaceLow]
              : const [Color(0xfffaeffa), Color(0xfff1e4f1)],
        ),
        border: Border.all(
          color: dark
              ? PgTheme.darkOutlineVariant
              : scheme.primary.withValues(alpha: 0.22),
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'FOR PG & HOSTEL OWNERS',
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Icon(Icons.swipe_left, size: 16, color: scheme.primary),
                  const SizedBox(width: 4),
                  Text(
                    'Swipe left to open',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Run Your PG Business on Autopilot',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Trusted by 200+ active PG owners to automate rent collection, occupancy & tenant management.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          for (final item in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: dark ? PgTheme.darkSurfaceContainer : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.$1, size: 20, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$2,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          item.$3,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onOpenManagement,
              icon: const Icon(Icons.apartment_rounded),
              label: const Text('Open PG Management Workspace'),
            ),
          ),
        ],
      ),
    );
  }
}
