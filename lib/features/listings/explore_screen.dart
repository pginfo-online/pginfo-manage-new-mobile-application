import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../shared/components/common.dart';
import '../../shared/components/screen_swipe.dart';
import 'listings_models.dart';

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
      extra: {
        'city': ?city,
        'category': ?initialCategory,
      },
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
    final activeCityName = summaryCity?['name'] as String? ?? 'Pune';
    final activeCityId = summaryCity?['id'] as String?;

    return Scaffold(
      backgroundColor: dark ? PgTheme.darkCanvas : Colors.white,
      body: SafeArea(
        bottom: false,
        child: ScreenSwipe(
          onLeft: _openPgManagement,
          child: Column(
            children: [
              _ExploreHeader(
                activeCityName: activeCityName,
                onSearchTap: () => _openSearch(),
                onSearchSubmit: (q) => _openSearch(query: q),
                onManageTap: _openPgManagement,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(exploreSummaryProvider(selectedCityId));
                    await ref.read(
                      exploreSummaryProvider(selectedCityId).future,
                    );
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 28),
                    children: [
                      // Full-bleed Hero section matching ref-2 with theme-aware imagery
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
                                subtitle: '20K+ stays',
                                icon: Icons.bedroom_child_outlined,
                                bgColor: dark
                                    ? const Color(0xff191815)
                                    : const Color(0xfffcf2df),
                                accentColor: dark
                                    ? const Color(0xfff59e0b)
                                    : const Color(0xffc98a18),
                                onTap: () => _openProperties(
                                  ListingFilterState(
                                    cityId: activeCityId,
                                    cityName: activeCityName,
                                    category: 'pg',
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CategoryHighlightCard(
                                label: 'FLATS',
                                subtitle: 'Zero hassle',
                                icon: Icons.apartment_outlined,
                                bgColor: dark
                                    ? const Color(0xff141920)
                                    : const Color(0xffeaf6fd),
                                accentColor: dark
                                    ? const Color(0xff38bdf8)
                                    : const Color(0xff0284c7),
                                onTap: () => _openProperties(
                                  ListingFilterState(
                                    cityId: activeCityId,
                                    cityName: activeCityName,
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
                                    ? const Color(0xff141c1b)
                                    : const Color(0xfff8eaf5),
                                accentColor: dark
                                    ? PgTheme.darkTealAccent
                                    : scheme.primary,
                                onTap: () => _openProperties(
                                  ListingFilterState(
                                    cityId: activeCityId,
                                    cityName: activeCityName,
                                    category: 'commercial',
                                  ),
                                ),
                              ),
                            ),
                          ],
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
                              cityId:
                                  loc['cityId'] as String? ?? activeCityId,
                              cityName:
                                  loc['cityName'] as String? ?? activeCityName,
                              areaId: loc['id'] as String?,
                              areaName: loc['name'] as String?,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (summaryAsync.value?['featuredProperties']
                          case final List featured
                          when featured.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Featured in $activeCityName',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextButton(
                                onPressed: () => _openProperties(
                                  ListingFilterState(
                                    cityId: activeCityId,
                                    cityName: activeCityName,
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
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreHeader extends StatefulWidget {
  const _ExploreHeader({
    required this.activeCityName,
    required this.onSearchTap,
    required this.onSearchSubmit,
    required this.onManageTap,
  });

  final String activeCityName;
  final VoidCallback onSearchTap;
  final ValueChanged<String> onSearchSubmit;
  final VoidCallback onManageTap;

  @override
  State<_ExploreHeader> createState() => _ExploreHeaderState();
}

class _ExploreHeaderState extends State<_ExploreHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _expandCurve = CurvedAnimation(
    parent: _expandController,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic,
  );
  final _queryController = TextEditingController();
  final _focusNode = FocusNode();
  bool _expanded = false;

  @override
  void dispose() {
    _expandController.dispose();
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _toggleSearch(bool expand) {
    if (_expanded == expand) return;
    setState(() => _expanded = expand);
    if (expand) {
      _expandController.forward();
      _focusNode.requestFocus();
    } else {
      _focusNode.unfocus();
      _queryController.clear();
      _expandController.reverse();
    }
  }

  void _submit() {
    final q = _queryController.text.trim();
    if (q.isEmpty) {
      widget.onSearchTap();
      return;
    }
    _toggleSearch(false);
    widget.onSearchSubmit(q);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final teal = PgTheme.tealAccent(context);

    return Container(
      height: 60,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(
        color: dark ? PgTheme.darkHeader : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: dark ? 0.65 : 0.45),
          ),
        ),
      ),
      child: RepaintBoundary(
        child: Row(
          children: [
            const PgLogo(size: 36),
            // Brand wordmark collapses smoothly as the search bar expands horizontally.
            AnimatedBuilder(
              animation: _expandCurve,
              builder: (_, child) {
                final factor = (1.0 - _expandCurve.value * 1.4).clamp(0.0, 1.0);
                return ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: factor,
                    child: Opacity(opacity: factor, child: child),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PG',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      'Info',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        color: teal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => AnimatedBuilder(
                  animation: _expandCurve,
                  builder: (_, _) {
                    final t = _expandCurve.value;
                    final collapsedWidth = 42.0;
                    final targetWidth = constraints.maxWidth.clamp(
                      collapsedWidth,
                      520.0,
                    );
                    final width =
                        collapsedWidth + (targetWidth - collapsedWidth) * t;
                    return Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: width,
                        height: 40,
                        decoration: BoxDecoration(
                          color: dark
                              ? PgTheme.darkSurfaceContainer
                              : scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: t > 0.1
                                ? teal.withValues(alpha: 0.65)
                                : scheme.outlineVariant.withValues(alpha: 0.6),
                          ),
                        ),
                        child: t > 0.35
                            ? ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.centerLeft,
                                  minWidth: targetWidth,
                                  maxWidth: targetWidth,
                                  child: Row(
                                    children: [
                                      const SizedBox(width: 10),
                                      Icon(
                                        Icons.search_rounded,
                                        size: 18,
                                        color: teal,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: TextField(
                                          controller: _queryController,
                                          focusNode: _focusNode,
                                          textInputAction: TextInputAction.search,
                                          onSubmitted: (_) => _submit(),
                                          style: theme.textTheme.bodyMedium,
                                          decoration: InputDecoration(
                                            hintText:
                                                'Search ${widget.activeCityName}...',
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                            isDense: true,
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Close search',
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 34,
                                          minHeight: 34,
                                        ),
                                        icon: const Icon(Icons.close, size: 17),
                                        onPressed: () => _toggleSearch(false),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Tooltip(
                                message: 'Search properties',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(22),
                                  onTap: () => _toggleSearch(true),
                                  child: Center(
                                    child: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: widget.onManageTap,
              style: FilledButton.styleFrom(
                backgroundColor: dark
                    ? PgTheme.darkSurfaceHigh
                    : scheme.primaryContainer,
                foregroundColor: dark ? Colors.white : scheme.onPrimaryContainer,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 38),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.dashboard_customize_outlined, size: 16),
              label: const Text('Manage'),
            ),
          ],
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
  static const _hints = [
    'Locality, landmark, PG...',
    'Hinjewadi, Baner, Wakad...',
    'Girls PG, Boys PG, Co-living...',
  ];

  Timer? _hintTimer;
  final _hintIndex = ValueNotifier<int>(0);
  final _searchPressed = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _hintTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _hintIndex.value = (_hintIndex.value + 1) % _hints.length;
      }
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _hintIndex.dispose();
    _searchPressed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final teal = PgTheme.tealAccent(context);
    final bgColor = dark ? PgTheme.darkCanvas : Colors.white;
    final heroAsset = dark
        ? 'assets/images/explore-hero-dark.jpg'
        : 'assets/images/explore-hero-light.jpg';
    final deviceWidth = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (deviceWidth * dpr).round().clamp(640, 1800);

    return SizedBox(
      height: 300,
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
          // Subtle readability gradient fading smoothly into the page canvas
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.35, 0.72, 0.94, 1.0],
                colors: [
                  Colors.black.withValues(alpha: dark ? 0.25 : 0.08),
                  Colors.transparent,
                  Colors.black.withValues(alpha: dark ? 0.56 : 0.38),
                  Colors.black.withValues(alpha: dark ? 0.72 : 0.45),
                  bgColor,
                ],
              ),
            ),
          ),
          // Floating search area & trust badges positioned above the hero image (ref-2)
          Positioned(
            left: 16,
            right: 16,
            bottom: 22,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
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
                          ? const Color(0xe816161b)
                          : Colors.white.withValues(alpha: 0.96),
                      elevation: 10,
                      shadowColor: Colors.black.withValues(alpha: 0.28),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(32),
                        side: BorderSide(
                          color: dark
                              ? Colors.white.withValues(alpha: 0.14)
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
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  10,
                                  10,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.location_on,
                                      size: 18,
                                      color: teal,
                                    ),
                                    const SizedBox(width: 5),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 88,
                                      ),
                                      child: Text(
                                        widget.activeCityName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: dark
                                                  ? Colors.white
                                                  : const Color(0xff1e1e24),
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.keyboard_arrow_down,
                                      size: 18,
                                      color: dark
                                          ? PgTheme.darkTextSecondary
                                          : const Color(0xff5a5a66),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 24,
                              color: (dark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.12),
                            ),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (_) => _searchPressed.value = true,
                                onTapCancel: () =>
                                    _searchPressed.value = false,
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
                                        color: dark
                                            ? PgTheme.darkTextSecondary
                                            : const Color(0xff5a5a66),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ValueListenableBuilder<int>(
                                          valueListenable: _hintIndex,
                                          builder: (_, idx, _) =>
                                              AnimatedSwitcher(
                                                duration: const Duration(
                                                  milliseconds: 300,
                                                ),
                                                transitionBuilder:
                                                    (child, anim) =>
                                                        FadeTransition(
                                                          opacity: anim,
                                                          child: child,
                                                        ),
                                                child: Align(
                                                  key: ValueKey(idx),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    _hints[idx],
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          color: dark
                                                              ? PgTheme
                                                                    .darkTextSecondary
                                                              : const Color(
                                                                  0xff5f6368,
                                                                ),
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ),
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: teal,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.arrow_forward_rounded,
                                          color: Colors.white,
                                          size: 20,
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
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Trust badges matching ref-2
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: Color(0xff34d399),
                      ),
                      const SizedBox(width: 6),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          children: [
                            TextSpan(text: 'Verified PGs '),
                            TextSpan(
                              text: 'Under ₹4,999',
                              style: TextStyle(color: Color(0xff5eead4)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        width: 1,
                        height: 13,
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                      const Icon(
                        Icons.apartment_rounded,
                        size: 16,
                        color: Color(0xff5eead4),
                      ),
                      const SizedBox(width: 6),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          children: [
                            TextSpan(
                              text: '30,000+ ',
                              style: TextStyle(color: Color(0xff5eead4)),
                            ),
                            TextSpan(text: 'PGs Listed'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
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
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                      letterSpacing: 0.4,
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
    final highlightColor = dark ? PgTheme.darkTealAccent : scheme.primary;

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
                          style: TextStyle(color: highlightColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'We are also present in these locations in $activeCityName.',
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
            final localities =
                (data['popularLocalities'] as List? ?? []).cast<Json>();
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
                      color: dark ? PgTheme.darkCard : Colors.white,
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
                                    child: imgUrl != null &&
                                            imgUrl.startsWith('https://')
                                        ? Image.network(
                                            imgUrl,
                                            fit: BoxFit.cover,
                                            cacheWidth: 420,
                                            errorBuilder: (_, _, _) =>
                                                _LocalityPlaceholder(
                                              name: loc['name'] as String? ?? '',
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
    final thumb = photos.firstOrNull?['thumbnailUrl'] as String? ??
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
                        color: dark ? PgTheme.darkTealAccent : scheme.primary,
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
    final accent = dark ? PgTheme.darkTealAccent : scheme.primary;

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
              ? const [Color(0xff17171c), Color(0xff101014)]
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
                  color: dark ? Colors.white : scheme.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'FOR PG & HOSTEL OWNERS',
                  style: TextStyle(
                    color: dark ? PgTheme.darkCanvas : scheme.onPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Icon(Icons.swipe_left, size: 16, color: accent),
                  const SizedBox(width: 4),
                  Text(
                    'Swipe left to open',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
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
                    child: Icon(item.$1, size: 20, color: accent),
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
