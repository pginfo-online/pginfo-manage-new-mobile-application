import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class PropertiesListScreen extends ConsumerStatefulWidget {
  const PropertiesListScreen({super.key, this.initialFilter});

  final ListingFilterState? initialFilter;

  @override
  ConsumerState<PropertiesListScreen> createState() =>
      _PropertiesListScreenState();
}

class _PropertiesListScreenState extends ConsumerState<PropertiesListScreen> {
  final _scrollController = ScrollController();
  late ListingFilterState _filter;
  List<Json> _items = [];
  int _page = 1;
  int _total = 0;
  bool _hasNext = false;
  bool _loadingInitial = true;
  bool _loadingMore = false;
  bool _mapView = false;
  String? _error;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter ?? const ListingFilterState();
    _scrollController.addListener(_onScroll);
    _fetchPage(reset: true);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _loadingInitial ||
        _loadingMore ||
        !_hasNext) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 360) {
      _fetchPage(reset: false);
    }
  }

  Future<void> _fetchPage({required bool reset}) async {
    final rev = reset ? ++_revision : _revision;
    if (reset) {
      setState(() {
        _loadingInitial = true;
        _loadingMore = false;
        _error = null;
        _page = 1;
        _items = [];
      });
    } else {
      setState(() {
        _loadingMore = true;
        _error = null;
      });
    }

    final targetPage = reset ? 1 : _page + 1;
    try {
      final res = await ref.read(apiClientProvider).get(
        '/listings/properties',
        query: _filter.toQuery(page: targetPage, limit: 15),
      ) as Json;

      if (!mounted || rev != _revision) return;
      final fetched = (res['items'] as List? ?? []).cast<Json>();
      final pagination = res['pagination'] as Json? ?? {};
      setState(() {
        _items = reset ? fetched : [..._items, ...fetched];
        _page = targetPage;
        _total = (pagination['total'] as num?)?.toInt() ?? _items.length;
        _hasNext = pagination['hasNext'] as bool? ?? false;
        _loadingInitial = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || rev != _revision) return;
      setState(() {
        _error = e is ApiFailure ? e.message : 'Could not load properties';
        _loadingInitial = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _openFilters() async {
    final next = await showModalBottomSheet<ListingFilterState>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _FiltersSheet(initial: _filter),
    );
    if (!mounted || next == null) return;
    _filter = next;
    await _fetchPage(reset: true);
  }

  Future<void> _openSort() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                'Sort by',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final option in [
              if (_filter.isNearby) ('distance', 'Distance: Nearest First'),
              ('relevance', 'Relevance (Recommended)'),
              ('price_asc', 'Price: Low to High'),
              ('price_desc', 'Price: High to Low'),
              ('newest', 'Newest First'),
            ])
              ListTile(
                title: Text(option.$2),
                trailing: _filter.sort == option.$1
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.pop(context, option.$1),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || selected == null || selected == _filter.sort) return;
    _filter = _filter.copyWith(sort: selected);
    await _fetchPage(reset: true);
  }

  String _headerSubtitle() {
    if (_filter.isNearby) {
      return 'Near ${_filter.nearbyLabel ?? 'Current Location'}';
    }
    return [
      if (_filter.areaName != null) _filter.areaName,
      if (_filter.cityName != null) _filter.cityName,
      if (_filter.q != null && _filter.q!.isNotEmpty) '"${_filter.q}"',
    ].whereType<String>().join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final subtitle = _headerSubtitle();

    return Scaffold(
      backgroundColor: dark ? PgTheme.darkHeader : PgTheme.brand,
      body: Column(
        children: [
          // Branded top header matching ref-3.jpeg
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 8, 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => context.pop(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Properties',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Search again',
                    icon: const Icon(Icons.search, color: Colors.white),
                    onPressed: () => context.push(
                      '/explore/search',
                      extra: {
                        if (_filter.category != null)
                          'category': _filter.category,
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Rounded white sheet body matching ref-3.jpeg
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: dark ? PgTheme.darkCanvas : PgTheme.canvas,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Count + Map View toggle row
                  Container(
                    color: dark ? PgTheme.darkCard : Colors.white,
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                    child: Row(
                      children: [
                        Text(
                          _loadingInitial
                              ? 'Searching properties...'
                              : '$_total ${_total == 1 ? 'property' : 'properties'}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () => setState(() => _mapView = !_mapView),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _mapView
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  _mapView ? 'List view' : 'Map view',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: _mapView
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  _mapView
                                      ? Icons.view_list_rounded
                                      : Icons.location_on,
                                  size: 16,
                                  color: _mapView
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_filter.activeFilterCount > 0 || _filter.sort != 'relevance')
                    _ActiveFilterStrip(
                      filter: _filter,
                      onReset: () {
                        _filter = _filter.resetSheetFilters().copyWith(
                          sort: _filter.isNearby ? 'distance' : 'relevance',
                        );
                        _fetchPage(reset: true);
                      },
                    ),
                  Expanded(
                    child: _mapView
                        ? _MapListOverlay(
                            items: _items,
                            onSelect: (id) =>
                                context.push('/explore/property/$id'),
                          )
                        : _buildListBody(theme, scheme),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      // Sticky bottom Filters | Sort by bar matching ref-3.jpeg
      bottomNavigationBar: Material(
        color: dark ? PgTheme.darkCard : Colors.white,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _openFilters,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.filter_alt_outlined,
                          size: 20,
                          color: _filter.activeFilterCount > 0
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _filter.activeFilterCount > 0
                              ? 'Filters (${_filter.activeFilterCount})'
                              : 'Filters',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _filter.activeFilterCount > 0
                                ? scheme.primary
                                : scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  indent: 14,
                  endIndent: 14,
                  color: scheme.outlineVariant,
                ),
                Expanded(
                  child: InkWell(
                    onTap: _openSort,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.tune,
                          size: 20,
                          color: _filter.sort != 'relevance'
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Sort by',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _filter.sort != 'relevance'
                                ? scheme.primary
                                : scheme.onSurface,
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
      ),
    );
  }

  Widget _buildListBody(ThemeData theme, ColorScheme scheme) {
    if (_loadingInitial) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (_, _) => const PropertyCardSkeleton(),
      );
    }

    if (_error != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 48, color: scheme.error),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _fetchPage(reset: true),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 54,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'No matching properties found',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Try adjusting your filters, price range or locality.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                  _filter = _filter.resetSheetFilters().copyWith(
                    clearCategory: true,
                  );
                  _fetchPage(reset: true);
                },
                child: const Text('Reset filters'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchPage(reset: true),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        itemCount: _items.length + (_loadingMore || _error != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _items.length) {
            if (_loadingMore) return const PropertyCardSkeleton();
            return Center(
              child: TextButton(
                onPressed: () => _fetchPage(reset: false),
                child: Text('$_error · Tap to retry'),
              ),
            );
          }
          final item = _items[index];
          return _PropertyFeedCard(
            row: item,
            onTap: () => context.push('/explore/property/${item['_id']}'),
          );
        },
      ),
    );
  }
}

class _ActiveFilterStrip extends StatelessWidget {
  const _ActiveFilterStrip({required this.filter, required this.onReset});

  final ListingFilterState filter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final labels = <String>[
      if (filter.propertyType != null) filter.propertyType!,
      if (filter.gender != null) genderOptions[filter.gender!] ?? filter.gender!,
      if (filter.sharingTypes.isNotEmpty)
        filter.sharingTypes
            .map((s) => sharingTypeOptions[s] ?? s)
            .join(', '),
      if (filter.minPrice != null || filter.maxPrice != null)
        '${formatInr(filter.minPrice ?? 0)} - ${filter.maxPrice != null ? formatInr(filter.maxPrice!) : 'Any'}',
      if (filter.amenities.isNotEmpty) '${filter.amenities.length} amenities',
      if (filter.sort == 'price_asc') 'Price: Low → High',
      if (filter.sort == 'price_desc') 'Price: High → Low',
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
      color: Theme.of(context).brightness == Brightness.dark
          ? PgTheme.darkCard
          : Colors.white,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final label in labels)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Chip(
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            TextButton(onPressed: onReset, child: const Text('Clear')),
          ],
        ),
      ),
    );
  }
}

class _PropertyFeedCard extends StatefulWidget {
  const _PropertyFeedCard({required this.row, required this.onTap});

  final Json row;
  final VoidCallback onTap;

  @override
  State<_PropertyFeedCard> createState() => _PropertyFeedCardState();
}

class _PropertyFeedCardState extends State<_PropertyFeedCard> {
  int _photoIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final row = widget.row;
    final photos = (row['photos'] as List? ?? [])
        .whereType<Map>()
        .map((p) => (p['thumbnailUrl'] ?? p['url']) as String?)
        .whereType<String>()
        .where((u) => u.startsWith('https://'))
        .toList();

    final title = row['title'] as String? ?? 'Property';
    final category = row['category'] as String? ?? 'pg';
    final subtype = row['propertyType'] as String? ?? 'PG';
    final gender = formatGenderBadge(row['gender'] as String?);
    final area = row['area'] as String? ?? '';
    final city = row['city'] as String? ?? '';
    final locLabel = [area, city].where((s) => s.isNotEmpty).join(', ');
    final price =
        (row['minRent'] as num?) ?? (row['pricing']?['expectedPrice'] as num?) ?? 0;
    final isVerified = row['isVerified'] == true;
    final distanceKm = row['distanceKm'] as num?;
    final amenities = (row['amenities'] as List? ?? []).whereType<String>().take(3);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Full-width image carousel with dots matching ref-3.jpeg
            SizedBox(
              height: 210,
              child: Stack(
                children: [
                  if (photos.isEmpty)
                    Container(
                      color: scheme.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.apartment_outlined,
                        size: 56,
                        color: scheme.primary,
                      ),
                    )
                  else
                    PageView.builder(
                      itemCount: photos.length,
                      onPageChanged: (i) => setState(() => _photoIndex = i),
                      itemBuilder: (_, i) => Image.network(
                        photos[i],
                        fit: BoxFit.cover,
                        width: double.infinity,
                        cacheWidth: 960,
                        errorBuilder: (_, _, _) => Container(
                          color: scheme.surfaceContainerHighest,
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image_outlined, size: 40),
                        ),
                      ),
                    ),
                  if (isVerified)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PgTheme.positive,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, size: 14, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Verified',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (distanceKm != null)
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${distanceKm.toStringAsFixed(1)} km away',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (photos.length > 1)
                    Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < photos.length.clamp(0, 6); i++)
                            Container(
                              width: i == _photoIndex ? 16 : 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              decoration: BoxDecoration(
                                color: i == _photoIndex
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      children: [
                        if (category == 'pg')
                          TextSpan(
                            text: '$gender ',
                            style: const TextStyle(
                              color: PgTheme.positive,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        TextSpan(
                          text: '$subtype${locLabel.isNotEmpty ? ' in $locLabel' : ''}',
                        ),
                      ],
                    ),
                  ),
                  if (amenities.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final a in amenities)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              a,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const Divider(height: 22),
                  Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Starts at',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            price > 0 ? '${formatInr(price)}/mo' : 'On Request',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Zero Brokerage',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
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

class _MapListOverlay extends StatelessWidget {
  const _MapListOverlay({required this.items, required this.onSelect});

  final List<Json> items;
  final void Function(String id) onSelect;

  Future<void> _openGoogleMaps(
    BuildContext context,
    double lat,
    double lng,
    String title,
  ) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error, content: Text('Could not open Google Maps')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error, content: Text('Could not open Google Maps')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final withCoords = items
        .where(
          (item) =>
              item['coordinates']?['lat'] is num &&
              item['coordinates']?['lng'] is num,
        )
        .toList();
    final scheme = Theme.of(context).colorScheme;
    if (withCoords.isEmpty) {
      return const Center(
        child: Text('No properties with map coordinates in current view'),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: withCoords.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = withCoords[i];
        final lat = (item['coordinates']['lat'] as num).toDouble();
        final lng = (item['coordinates']['lng'] as num).toDouble();
        final price = item['minRent'] as num? ?? item['pricing']?['expectedPrice'] as num? ?? 0;
        final dist = item['distanceKm'] as num?;

        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.location_on, color: scheme.primary),
            ),
            title: Text(
              item['title'] as String? ?? 'Property',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                formatLocationLabel(item),
                if (dist != null) '${dist.toStringAsFixed(1)} km',
                if (price > 0) formatInr(price),
              ].join(' · '),
            ),
            trailing: IconButton(
              tooltip: 'Open in Google Maps',
              icon: Icon(Icons.directions_outlined, color: scheme.primary),
              onPressed: () => _openGoogleMaps(
                context,
                lat,
                lng,
                item['title'] as String? ?? '',
              ),
            ),
            onTap: () => onSelect(item['_id'] as String),
          ),
        );
      },
    );
  }
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.initial});

  final ListingFilterState initial;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late String? _category = widget.initial.category;
  late String? _propertyType = widget.initial.propertyType;
  late List<String> _sharingTypes = [...widget.initial.sharingTypes];
  late String? _gender = widget.initial.gender;
  late double _minPrice = (widget.initial.minPrice ?? 2000).clamp(1000, 50000);
  late double _maxPrice = (widget.initial.maxPrice ?? 50000).clamp(1000, 50000);
  late bool _priceTouched =
      widget.initial.minPrice != null || widget.initial.maxPrice != null;
  late List<String> _amenities = [...widget.initial.amenities];
  late bool _foodIncluded = widget.initial.foodIncluded == true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Text(
                  'Filters',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() {
                    _propertyType = null;
                    _sharingTypes = [];
                    _gender = null;
                    _minPrice = 2000;
                    _maxPrice = 50000;
                    _priceTouched = false;
                    _amenities = [];
                    _foodIncluded = false;
                  }),
                  child: const Text('Reset all'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Category',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in {
                      '': 'All',
                      ...listingCategories,
                    }.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: (_category ?? '') == entry.key,
                        onSelected: (_) => setState(() {
                          _category = entry.key.isEmpty ? null : entry.key;
                          if (_category != 'pg' && _category != null) {
                            _propertyType = null;
                            _sharingTypes = [];
                            _gender = null;
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Property Type',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final subtype in pgSubtypeOptions)
                      ChoiceChip(
                        label: Text(subtype),
                        selected: _propertyType == subtype,
                        onSelected: (sel) => setState(
                          () => _propertyType = sel ? subtype : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Sharing Type',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in sharingTypeOptions.entries)
                      FilterChip(
                        label: Text(entry.value),
                        selected: _sharingTypes.contains(entry.key),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _sharingTypes.add(entry.key);
                          } else {
                            _sharingTypes.remove(entry.key);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Gender',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in genderOptions.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: _gender == entry.key,
                        onSelected: (sel) => setState(
                          () => _gender = sel ? entry.key : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Monthly Price Range',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatInr(_minPrice)} – ${_maxPrice >= 50000 ? '₹50,000+' : formatInr(_maxPrice)}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                RangeSlider(
                  min: 1000,
                  max: 50000,
                  divisions: 49,
                  values: RangeValues(_minPrice, _maxPrice),
                  onChanged: (values) => setState(() {
                    _minPrice = values.start;
                    _maxPrice = values.end;
                    _priceTouched = true;
                  }),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Food included in rent'),
                  value: _foodIncluded,
                  onChanged: (v) => setState(() => _foodIncluded = v),
                ),
                const SizedBox(height: 12),
                Text(
                  'Amenities',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in commonAmenities)
                      FilterChip(
                        label: Text(a),
                        selected: _amenities.contains(a),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _amenities.add(a);
                          } else {
                            _amenities.remove(a);
                          }
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    widget.initial.copyWith(
                      category: _category,
                      clearCategory: _category == null,
                      propertyType: _propertyType,
                      clearPropertyType: _propertyType == null,
                      sharingTypes: _sharingTypes,
                      gender: _gender,
                      clearGender: _gender == null,
                      minPrice: _priceTouched ? _minPrice : null,
                      clearMinPrice: !_priceTouched,
                      maxPrice:
                          _priceTouched && _maxPrice < 50000 ? _maxPrice : null,
                      clearMaxPrice: !_priceTouched || _maxPrice >= 50000,
                      amenities: _amenities,
                      foodIncluded: _foodIncluded ? true : null,
                      clearFoodIncluded: !_foodIncluded,
                    ),
                  );
                },
                child: const Text('Apply Filters'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
