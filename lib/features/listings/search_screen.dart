import 'package:mobile/shared/components/pg_toast.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class ExploreSearchScreen extends ConsumerStatefulWidget {
  const ExploreSearchScreen({super.key, this.initialExtra});

  final Object? initialExtra;

  @override
  ConsumerState<ExploreSearchScreen> createState() =>
      _ExploreSearchScreenState();
}

class _ExploreSearchScreenState extends ConsumerState<ExploreSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  Json? _selectedCity;
  String _selectedCategory = 'pg';
  List<Json> _suggestions = [];
  List<Json> _cities = [];
  bool _loadingSuggestions = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final extra = widget.initialExtra;
    if (extra is Map<String, dynamic>) {
      if (extra['city'] is Map<String, dynamic>) {
        _selectedCity = extra['city'] as Map<String, dynamic>;
      }
      if (extra['category'] is String) {
        _selectedCategory = extra['category'] as String;
      }
    }
    _selectedCity ??= ref.read(selectedExploreCityProvider);
    _loadCities();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .get('/listings/cities', query: {'limit': 30}) as Json;
      if (!mounted) return;
      final items = (res['items'] as List).cast<Json>();
      setState(() {
        _cities = items;
        _selectedCity ??=
            items.where((c) => c['name'] == 'Pune').firstOrNull ??
                items.firstOrNull;
      });
    } catch (_) {
      // Popular static chips remain available if city prefetch fails
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _suggestions = [];
        _loadingSuggestions = false;
      });
      return;
    }
    setState(() => _loadingSuggestions = true);
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final res = await ref.read(apiClientProvider).get(
          '/listings/properties/suggestions',
          query: {
            'q': q,
            if (_selectedCity?['id'] != null) 'cityId': _selectedCity!['id'],
            if (_selectedCity?['name'] != null) 'city': _selectedCity!['name'],
            'category': _selectedCategory,
          },
        ) as Json;
        if (!mounted || _controller.text.trim() != q) return;
        setState(() {
          _suggestions = (res['items'] as List).cast<Json>();
          _loadingSuggestions = false;
        });
      } catch (_) {
        if (mounted) setState(() => _loadingSuggestions = false);
      }
    });
  }

  Future<void> _pickCityModal() async {
    final picked = await context.push<Json>('/explore/city');
    if (!mounted || picked == null) return;
    setState(() {
      _selectedCity = picked.isEmpty ? null : picked;
    });
    if (_selectedCity != null) {
      ref.read(selectedExploreCityProvider.notifier).select(_selectedCity);
    }
    if (_controller.text.trim().length >= 2) {
      _onQueryChanged(_controller.text);
    }
  }

  Future<void> _searchNearby() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            pgToast(ToastKind.warning,
              content: Text('Please turn on GPS / Location Services first'),
            ),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            pgToast(ToastKind.warning,
              content: Text('Location permission is needed for nearby search'),
            ),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      String label = 'Current Location';
      try {
        final rev = await ref.read(apiClientProvider).get(
          '/listings/location/reverse',
          query: {'lat': pos.latitude, 'lng': pos.longitude},
        ) as Json;
        final loc = rev['location'] as Json?;
        final area = loc?['area'] as String?;
        final city = loc?['city'] as String?;
        final parts = [area, city].whereType<String>().where((s) => s.isNotEmpty).toList();
        if (parts.isNotEmpty) label = parts.join(', ');
      } catch (_) {}

      if (!mounted) return;
      context.pushReplacement(
        '/explore/properties',
        extra: ListingFilterState(
          category: _selectedCategory,
          lat: pos.latitude,
          lng: pos.longitude,
          radiusKm: 10,
          sort: 'distance',
          nearbyLabel: label,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error,
            content: Text('Could not fetch your GPS location. Try searching by city.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _selectSuggestion(Json item) async {
    final type = item['type'] as String? ?? '';
    if (type == 'property') {
      context.push('/explore/property/${item['id']}');
      return;
    }

    if (type == 'locality') {
      await ref.read(recentLocalitiesProvider.notifier).add({
        'id': item['areaId'] ?? item['id'],
        'area': item['area'] ?? item['title'],
        'cityId': item['cityId'] ?? _selectedCity?['id'],
        'city': item['city'] ?? _selectedCity?['name'],
      });
      if (!mounted) return;
      context.pushReplacement(
        '/explore/properties',
        extra: ListingFilterState(
          cityId: item['cityId'] as String? ?? _selectedCity?['id'] as String?,
          cityName: item['city'] as String? ?? _selectedCity?['name'] as String?,
          areaId: item['areaId'] as String? ?? item['id'] as String?,
          areaName: item['area'] as String? ?? item['title'] as String?,
          category: _selectedCategory,
        ),
      );
      return;
    }

    if (type == 'city') {
      context.pushReplacement(
        '/explore/properties',
        extra: ListingFilterState(
          cityId: item['cityId'] as String? ?? item['id'] as String?,
          cityName: item['city'] as String? ?? item['title'] as String?,
          category: _selectedCategory,
        ),
      );
      return;
    }

    if (type == 'place' && item['placeId'] is String) {
      try {
        final geo = await ref.read(apiClientProvider).get(
          '/listings/location/geocode',
          query: {'placeId': item['placeId']},
        ) as Json;
        final loc = geo['location'] as Json?;
        if (loc != null && loc['lat'] is num && loc['lng'] is num && mounted) {
          context.pushReplacement(
            '/explore/properties',
            extra: ListingFilterState(
              category: _selectedCategory,
              lat: (loc['lat'] as num).toDouble(),
              lng: (loc['lng'] as num).toDouble(),
              radiusKm: 8,
              sort: 'distance',
              nearbyLabel: item['title'] as String?,
            ),
          );
          return;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    _submitKeyword(item['title'] as String? ?? _controller.text);
  }

  void _submitKeyword(String raw) {
    final q = raw.trim();
    if (q.isEmpty) {
      context.pushReplacement(
        '/explore/properties',
        extra: ListingFilterState(
          cityId: _selectedCity?['id'] as String?,
          cityName: _selectedCity?['name'] as String?,
          category: _selectedCategory,
        ),
      );
      return;
    }
    context.pushReplacement(
      '/explore/properties',
      extra: ListingFilterState(
        cityId: _selectedCity?['id'] as String?,
        cityName: _selectedCity?['name'] as String?,
        category: _selectedCategory,
        q: q,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cityId = _selectedCity?['id'] as String?;
    final cityName = _selectedCity?['name'] as String? ?? 'All Cities';
    final recentLocalities = ref.watch(recentLocalitiesProvider).value ?? [];
    final areasAsync =
        cityId != null ? ref.watch(cityAreasProvider(cityId)) : null;

    return Scaffold(
      backgroundColor: PgTheme.secondaryBg(context),
      body: Column(
        children: [
          // Branded top header matching ref-2.jpeg: City + PG/Flat/Commercial pills + Close X
          Container(
            color: dark ? PgTheme.darkHeader : PgTheme.brand,
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 10,
              16,
              22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // City selector at top of search screen
                    InkWell(
                      onTap: _pickCityModal,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              cityName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close search',
                      onPressed: () => context.pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // PG / Flat / Commercial segmented pill selector (ref-2)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Row(
                    children: [
                      for (final entry in const [
                        ('pg', 'PG / Hostel'),
                        ('residential_rental', 'Flats'),
                        ('commercial', 'Commercial'),
                      ])
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _selectedCategory = entry.$1);
                              if (_controller.text.trim().length >= 2) {
                                _onQueryChanged(_controller.text);
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedCategory == entry.$1
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                entry.$2,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: _selectedCategory == entry.$1
                                      ? (dark ? PgTheme.darkCanvas : PgTheme.brand)
                                      : Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Overlapping Search Input Box + Nearby target icon (ref-2)
          Transform.translate(
            offset: const Offset(0, -14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: PgTheme.cardBg(context),
                elevation: 4,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(14),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onQueryChanged,
                  onSubmitted: _submitKeyword,
                  decoration: InputDecoration(
                    hintText: 'Try - $cityName, Hinjewadi, Koramangala...',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_controller.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _controller.clear();
                              _onQueryChanged('');
                            },
                          ),
                        IconButton(
                          tooltip: 'Search nearby properties',
                          onPressed: _locating ? null : _searchNearby,
                          icon: _locating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(Icons.my_location, color: scheme.primary),
                        ),
                      ],
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _controller.text.trim().length >= 2
                ? _buildSuggestionsList(scheme, theme)
                : _buildDiscoveryBody(
                    theme,
                    scheme,
                    cityName,
                    recentLocalities,
                    areasAsync,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsList(ColorScheme scheme, ThemeData theme) {
    if (_loadingSuggestions) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (_, _) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: PgShimmerBox(height: 54, radius: 12),
        ),
      );
    }

    if (_suggestions.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            leading: Icon(Icons.search, color: scheme.primary),
            title: Text('Search "${_controller.text.trim()}"'),
            subtitle: Text(
              'Search all ${listingCategories[_selectedCategory] ?? 'properties'}',
            ),
            onTap: () => _submitKeyword(_controller.text),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: _suggestions.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        if (i == _suggestions.length) {
          return ListTile(
            leading: Icon(Icons.search, color: scheme.primary),
            title: Text('See all results for "${_controller.text.trim()}"'),
            onTap: () => _submitKeyword(_controller.text),
          );
        }
        final item = _suggestions[i];
        final type = item['type'] as String? ?? 'property';
        final icon = switch (type) {
          'locality' => Icons.place_outlined,
          'city' => Icons.location_city_outlined,
          'place' => Icons.map_outlined,
          _ => Icons.home_work_outlined,
        };
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: scheme.primaryContainer.withValues(alpha: 0.6),
            child: Icon(icon, color: scheme.primary, size: 20),
          ),
          title: Text(
            item['title'] as String? ?? '',
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(item['subtitle'] as String? ?? ''),
          trailing: type == 'property' && item['price'] is num
              ? Text(
                  formatInr(item['price'] as num),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : const Icon(Icons.north_west, size: 16),
          onTap: () => _selectSuggestion(item),
        );
      },
    );
  }

  Widget _buildDiscoveryBody(
    ThemeData theme,
    ColorScheme scheme,
    String cityName,
    List<Json> recentLocalities,
    AsyncValue<List<Json>>? areasAsync,
  ) {
    final cityChips = _cities.isNotEmpty
        ? _cities.take(10).toList()
        : popularIndianCities.map((name) => <String, dynamic>{'name': name}).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        // Nearby quick banner card
        Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.near_me_outlined, color: scheme.primary),
            ),
            title: const Text('Find properties near me'),
            subtitle: const Text('Uses GPS to show PGs & flats closest to you'),
            trailing: _locating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _locating ? null : _searchNearby,
          ),
        ),
        // Recently searched localities (ref-2)
        if (recentLocalities.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recently Searched Localities',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final loc in recentLocalities)
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: Text(
                            [loc['area'], loc['city']]
                                .whereType<String>()
                                .where((s) => s.isNotEmpty)
                                .join(', '),
                          ),
                          onPressed: () {
                            context.pushReplacement(
                              '/explore/properties',
                              extra: ListingFilterState(
                                cityId: loc['cityId'] as String?,
                                cityName: loc['city'] as String?,
                                areaId: loc['id'] as String?,
                                areaName: loc['area'] as String?,
                                category: _selectedCategory,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        // Top localities in selected city
        if (areasAsync != null)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Popular Localities in $cityName',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  areasAsync.when(
                    loading: () => const Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PgShimmerBox(width: 110, height: 34, radius: 18),
                        PgShimmerBox(width: 128, height: 34, radius: 18),
                        PgShimmerBox(width: 96, height: 34, radius: 18),
                      ],
                    ),
                    error: (_, _) => const Text('Could not load localities'),
                    data: (areas) => areas.isEmpty
                        ? Text('No active localities in $cityName yet')
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final a in areas.take(10))
                                ActionChip(
                                  avatar: const Icon(Icons.add, size: 16),
                                  label: Text(a['name'] as String),
                                  onPressed: () async {
                                    await ref
                                        .read(recentLocalitiesProvider.notifier)
                                        .add({
                                          'id': a['id'],
                                          'area': a['name'],
                                          'cityId': _selectedCity?['id'],
                                          'city': cityName,
                                        });
                                    if (!mounted) return;
                                    context.pushReplacement(
                                      '/explore/properties',
                                      extra: ListingFilterState(
                                        cityId: _selectedCity?['id'] as String?,
                                        cityName: cityName,
                                        areaId: a['id'] as String?,
                                        areaName: a['name'] as String?,
                                        category: _selectedCategory,
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        // Popular cities in India (ref-2)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Popular cities in India',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in cityChips)
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: Text(c['name'] as String),
                        onPressed: () {
                          if (c['id'] != null) {
                            ref
                                .read(selectedExploreCityProvider.notifier)
                                .select(c);
                          }
                          context.pushReplacement(
                            '/explore/properties',
                            extra: ListingFilterState(
                              cityId: c['id'] as String?,
                              cityName: c['name'] as String,
                              category: _selectedCategory,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CitySearchScreen extends ConsumerStatefulWidget {
  const CitySearchScreen({
    super.key,
    this.includeEmpty = false,
    this.allowAllCities = true,
  });

  final bool includeEmpty;
  final bool allowAllCities;

  @override
  ConsumerState<CitySearchScreen> createState() => _CitySearchScreenState();
}

class _CitySearchScreenState extends ConsumerState<CitySearchScreen> {
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final citiesAsync = ref.watch(
      _citiesProvider((query: _query, includeEmpty: widget.includeEmpty)),
    );
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Select city')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              maxLength: 100,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Search city',
                hintText: 'Pune, Bengaluru, Mumbai...',
                counterText: '',
              ),
              onChanged: _onChanged,
              onSubmitted: (s) => setState(() => _query = s.trim()),
            ),
          ),
          if (widget.allowAllCities) ...[
            ListTile(
              leading: Icon(Icons.public, color: scheme.primary),
              title: const Text('All cities across India'),
              onTap: () => context.pop(<String, dynamic>{}),
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: citiesAsync.when(
              loading: () => ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 6,
                itemBuilder: (_, _) => const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: PgShimmerBox(height: 52, radius: 12),
                ),
              ),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(
                    _citiesProvider((
                      query: _query,
                      includeEmpty: widget.includeEmpty,
                    )),
                  ),
                  child: const Text('Could not load cities · Retry'),
                ),
              ),
              data: (rows) => rows.isEmpty
                  ? const Center(child: Text('No matching cities found'))
                  : ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final city = rows[i];
                        final count = city['propertyCount'] as num? ?? 0;
                        return ListTile(
                          leading: Icon(
                            Icons.location_city_outlined,
                            color: scheme.primary,
                          ),
                          title: Text(city['name'] as String),
                          subtitle: Text(
                            [
                              if ((city['state'] as String? ?? '').isNotEmpty)
                                city['state'] as String,
                              if (count > 0) '$count properties',
                            ].join(' · '),
                          ),
                          onTap: () => context.pop(city),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

final _citiesProvider = FutureProvider.autoDispose
    .family<List<Json>, ({String query, bool includeEmpty})>((
      ref,
      params,
    ) async {
      final page = await ref
          .watch(apiClientProvider)
          .get(
            '/listings/cities',
            query: {
              'q': params.query,
              if (params.includeEmpty) 'includeEmpty': 'true',
              'limit': 60,
            },
          ) as Json;
      return (page['items'] as List).cast<Json>();
    });
