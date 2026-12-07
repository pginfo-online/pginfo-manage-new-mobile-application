import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class BuffetsScreen extends ConsumerStatefulWidget {
  const BuffetsScreen({super.key});

  @override
  ConsumerState<BuffetsScreen> createState() => _BuffetsScreenState();
}

class _BuffetsScreenState extends ConsumerState<BuffetsScreen> {
  String? _foodType;
  String? _mealType;
  String _search = '';
  bool _showSearch = false;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final selectedCity = ref.watch(selectedExploreCityProvider);
    final cityName = selectedCity?['name'] as String?;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: PgTheme.secondaryBg(context),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Buffets & Dining'),
              if (cityName != null && cityName.isNotEmpty)
                Text(
                  cityName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: dark
                        ? scheme.onSurfaceVariant
                        : Colors.white.withValues(alpha: 0.85),
                  ),
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _showSearch ? 'Close search' : 'Search dining',
              onPressed: () {
                setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) {
                    _searchCtrl.clear();
                    _search = '';
                  }
                });
              },
              icon: Icon(
                _showSearch ? Icons.close_rounded : Icons.search_rounded,
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Buffets'),
              Tab(text: 'Menus'),
              Tab(text: 'Hotels'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search buffet, dish, hotel or area...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _search = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (val) => setState(() => _search = val.trim()),
                ),
              ),
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                children: [
                  _FilterPill(
                    label: 'All',
                    selected: _foodType == null && _mealType == null,
                    onTap: () => setState(() {
                      _foodType = null;
                      _mealType = null;
                    }),
                  ),
                  _FilterPill(
                    label: 'Pure Veg',
                    selected: _foodType == 'veg',
                    onTap: () => setState(() {
                      _foodType = _foodType == 'veg' ? null : 'veg';
                    }),
                  ),
                  _FilterPill(
                    label: 'Non-Veg',
                    selected: _foodType == 'non-veg',
                    onTap: () => setState(() {
                      _foodType = _foodType == 'non-veg' ? null : 'non-veg';
                    }),
                  ),
                  _FilterPill(
                    label: 'Breakfast',
                    selected: _mealType == 'breakfast',
                    onTap: () => setState(() {
                      _mealType = _mealType == 'breakfast' ? null : 'breakfast';
                    }),
                  ),
                  _FilterPill(
                    label: 'Lunch',
                    selected: _mealType == 'lunch',
                    onTap: () => setState(() {
                      _mealType = _mealType == 'lunch' ? null : 'lunch';
                    }),
                  ),
                  _FilterPill(
                    label: 'Dinner',
                    selected: _mealType == 'dinner',
                    onTap: () => setState(() {
                      _mealType = _mealType == 'dinner' ? null : 'dinner';
                    }),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _DiningDirectoryTab(
                    kind: 'buffets',
                    city: cityName,
                    foodType: _foodType,
                    mealType: _mealType,
                    query: _search,
                  ),
                  _DiningDirectoryTab(
                    kind: 'menus',
                    city: cityName,
                    foodType: _foodType,
                    mealType: _mealType,
                    query: _search,
                  ),
                  _DiningDirectoryTab(
                    kind: 'hotels',
                    city: cityName,
                    foodType: _foodType,
                    mealType: null,
                    query: _search,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    ),
  );
}

class _DiningDirectoryTab extends ConsumerStatefulWidget {
  const _DiningDirectoryTab({
    required this.kind,
    required this.city,
    required this.foodType,
    required this.mealType,
    required this.query,
  });

  final String kind;
  final String? city;
  final String? foodType;
  final String? mealType;
  final String query;

  @override
  ConsumerState<_DiningDirectoryTab> createState() =>
      _DiningDirectoryTabState();
}

class _DiningDirectoryTabState extends ConsumerState<_DiningDirectoryTab>
    with AutomaticKeepAliveClientMixin {
  final _rows = <Map<String, dynamic>>[];
  String? _next;
  bool _busy = false;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  @override
  void didUpdateWidget(covariant _DiningDirectoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city != widget.city ||
        oldWidget.foodType != widget.foodType ||
        oldWidget.mealType != widget.mealType ||
        oldWidget.query != widget.query) {
      _load(refresh: true);
    }
  }

  Future<void> _load({bool refresh = false}) async {
    if (_busy && !refresh) return;
    setState(() {
      _busy = true;
      _failed = false;
      if (refresh) _next = null;
    });
    try {
      final result = await ref
          .read(apiClientProvider)
          .get(
            '/listings/dining/${widget.kind}',
            query: {
              if (!refresh && _next != null) 'after': _next,
              if (widget.city != null && widget.city!.isNotEmpty)
                'city': widget.city,
              if (widget.foodType != null) 'foodType': widget.foodType,
              if (widget.mealType != null) 'type': widget.mealType,
              if (widget.query.isNotEmpty) 'q': widget.query,
            },
          );
      final items = (result['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        if (refresh) _rows.clear();
        _rows.addAll(items);
        _next = result['next'] as String?;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;

    if (_busy && _rows.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) =>
            const PgShimmerBox(width: double.infinity, height: 184, radius: 18),
      );
    }

    if (_failed && _rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 42, color: scheme.outline),
              const SizedBox(height: 10),
              const Text('Unable to load dining directory right now.'),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => _load(refresh: true),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_rows.isEmpty) {
      final (icon, title, subtitle) = switch (widget.kind) {
        'menus' => (
          Icons.menu_book_outlined,
          'No published menus yet',
          'Partner hotels will publish dish menus and food photos here.',
        ),
        'hotels' => (
          Icons.apartment_outlined,
          'No partner hotels found',
          'Try clearing filters or switching cities.',
        ),
        _ => (
          Icons.restaurant_menu_outlined,
          'No upcoming buffets',
          'Check back soon or try adjusting your meal and city filters.',
        ),
      };
      return RefreshIndicator(
        onRefresh: () => _load(refresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 48),
            Icon(icon, size: 52, color: scheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _rows.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          if (index == _rows.length) {
            if (_busy) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_failed || _next != null) {
              return Center(
                child: TextButton(
                  onPressed: () => _load(),
                  child: Text(_failed ? 'Unable to load. Retry' : 'Show more'),
                ),
              );
            }
            return const SizedBox.shrink();
          }

          final row = _rows[index];
          return switch (widget.kind) {
            'hotels' => _HotelCard(
              row: row,
              onTap: () => context.push('/explore/hotels/${row['_id']}'),
            ),
            'menus' => _MenuShowcaseCard(
              row: row,
              onTap: () =>
                  context.push('/explore/buffets/${row['buffetId']}'),
            ),
            _ => _BuffetCard(
              row: row,
              onTap: () => context.push('/explore/buffets/${row['_id']}'),
            ),
          };
        },
      ),
    );
  }
}

class _BuffetCard extends StatelessWidget {
  const _BuffetCard({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    final images = (row['images'] as List? ?? []).whereType<Map>().toList();
    final cover =
        images.where((m) => m['isMain'] == true).firstOrNull?['url']
            ?.toString() ??
        images.firstOrNull?['url']?.toString() ??
        row['hotelCoverImage']?['url']?.toString();
    final hotelLogo = row['hotelLogo']?['url']?.toString();

    final price = row['pricePerPerson'] as num? ?? 0;
    final originalPrice = row['originalPrice'] as num?;
    final hasDiscount = originalPrice != null && originalPrice > price;

    final maxCap = ((row['maxCapacity'] as num?) ?? 0).toInt();
    final reserved = ((row['reservedCount'] as num?) ?? 0).toInt();
    final seatsLeft = (maxCap - reserved).clamp(0, maxCap);

    final date = DateTime.tryParse(row['date']?.toString() ?? '');
    final mealType = (row['type']?.toString() ?? 'buffet').toUpperCase();
    final foodType = row['foodType']?.toString() ?? 'both';
    final hasMenu = row['hasMenu'] == true;

    return Material(
      color: PgTheme.cardBg(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark
              ? PgTheme.darkOutlineVariant
              : scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 158,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover != null && cover.startsWith('https://'))
                    Image.network(
                      cover,
                      cacheWidth: 720,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _CardFallbackBanner(
                        icon: Icons.restaurant_menu_rounded,
                      ),
                    )
                  else
                    const _CardFallbackBanner(
                      icon: Icons.restaurant_menu_rounded,
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.65),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            mealType,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        if (hasMenu) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'MENU READY',
                              style: TextStyle(
                                color: scheme.onPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 12,
                    right: 12,
                    child: Row(
                      children: [
                        if (hotelLogo != null &&
                            hotelLogo.startsWith('https://'))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CircleAvatar(
                              radius: 14,
                              backgroundImage: NetworkImage(hotelLogo),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            row['hotelName']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '₹$price',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              if (hasDiscount) ...[
                                const SizedBox(width: 5),
                                Text(
                                  '₹$originalPrice',
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    decoration: TextDecoration.lineThrough,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row['name']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FoodTagBadge(foodType: foodType),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [
                            row['area']?.toString(),
                            row['city']?.toString(),
                          ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (maxCap > 0)
                        Text(
                          '$seatsLeft seats left',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: seatsLeft > 0
                                ? PgTheme.availableBedFg(context)
                                : scheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        [
                          if (date != null)
                            MaterialLocalizations.of(context).formatShortDate(
                              date,
                            ),
                          '${row['startTime']} – ${row['endTime']}',
                        ].join(' · '),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'View details →',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuShowcaseCard extends StatelessWidget {
  const _MenuShowcaseCard({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final sections = (row['sections'] as List? ?? [])
        .whereType<Map>()
        .toList();
    final dishes = <Map>[];
    for (final sec in sections) {
      for (final item in (sec['items'] as List? ?? []).whereType<Map>()) {
        if (item['isAvailable'] != false) dishes.add(item);
      }
    }

    return Material(
      color: PgTheme.cardBg(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark
              ? PgTheme.darkOutlineVariant
              : scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['buffetName']?.toString() ?? 'Buffet Menu',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${row['hotelName'] ?? ''} · ${sections.length} courses · ${dishes.length} dishes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${row['pricePerPerson'] ?? 0}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              if (dishes.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 98,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: dishes.take(10).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final dish = dishes[i];
                      final imgUrl = dish['image'] is Map
                          ? dish['image']['url']?.toString()
                          : null;
                      return SizedBox(
                        width: 96,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 96,
                                height: 68,
                                child:
                                    imgUrl != null &&
                                        imgUrl.startsWith('https://')
                                    ? Image.network(
                                        imgUrl,
                                        cacheWidth: 240,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: scheme.surfaceContainerHigh,
                                          child: const Icon(
                                            Icons.restaurant,
                                            size: 22,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: scheme.surfaceContainerHigh,
                                        child: Icon(
                                          Icons.restaurant,
                                          size: 22,
                                          color: scheme.primary,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              dish['name']?.toString() ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HotelCard extends StatelessWidget {
  const _HotelCard({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cover = row['coverImage']?['url']?.toString();
    final logo = row['logo']?['url']?.toString();
    final rating = row['avgRating'] as num? ?? 0;

    return Material(
      color: PgTheme.cardBg(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark
              ? PgTheme.darkOutlineVariant
              : scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 136,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover != null && cover.startsWith('https://'))
                    Image.network(
                      cover,
                      cacheWidth: 720,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const _CardFallbackBanner(icon: Icons.apartment),
                    )
                  else
                    const _CardFallbackBanner(icon: Icons.apartment),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                  if (rating > 0)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: scheme.primaryContainer,
                    backgroundImage:
                        logo != null && logo.startsWith('https://')
                        ? NetworkImage(logo)
                        : null,
                    child: logo == null
                        ? Icon(Icons.apartment_rounded, color: scheme.primary)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['name']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if ((row['tagline']?.toString() ?? '').isNotEmpty)
                          Text(
                            row['tagline'].toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            row['area']?.toString(),
                            row['city']?.toString(),
                            if ((row['seatingCapacity'] as num? ?? 0) > 0)
                              '${row['seatingCapacity']} seats',
                          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodTagBadge extends StatelessWidget {
  const _FoodTagBadge({required this.foodType});
  final String foodType;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (foodType) {
      'veg' => (
        PgTheme.availableBedBg(context),
        PgTheme.availableBedFg(context),
        'VEG',
      ),
      'non-veg' => (
        PgTheme.occupiedBedBg(context),
        PgTheme.occupiedBedFg(context),
        'NON-VEG',
      ),
      _ => (PgTheme.infoBg(context), PgTheme.infoFg(context), 'BOTH'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _CardFallbackBanner extends StatelessWidget {
  const _CardFallbackBanner({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primaryContainer,
            scheme.primary.withValues(alpha: 0.25),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(icon, size: 42, color: scheme.primary),
      ),
    );
  }
}
