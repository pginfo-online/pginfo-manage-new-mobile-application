import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di/providers.dart';
import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';

typedef Json = Map<String, dynamic>;

const listingCategories = <String, String>{
  'pg': 'PG & Co-living',
  'residential_rental': 'Flats',
  'commercial': 'Commercial',
};

const pgSubtypeOptions = <String>[
  'PG',
  'Co-living',
  'Hostel',
  'Working Men PG',
  'Working Women PG',
  'Student Accommodation',
];

const sharingTypeOptions = <String, String>{
  'single': 'Single',
  'double': 'Two Sharing',
  'triple': 'Three Sharing',
  'four': 'Four Sharing',
  'dormitory': 'Dormitory',
  'studio': 'Studio',
};

const genderOptions = <String, String>{
  'any': 'Unisex / Any',
  'male': 'Boys / Male',
  'female': 'Girls / Female',
};

const commonAmenities = <String>[
  'WiFi',
  'AC',
  'Hot Water',
  'Power Backup',
  'Refrigerator',
  'Laundry',
  'Parking',
  'RO Water',
  'Housekeeping',
  'CCTV',
  'Lift',
  'Gym',
  'Security Guard',
  'Microwave',
];

const popularIndianCities = <String>[
  'Bengaluru',
  'Pune',
  'Mumbai',
  'Delhi',
  'Hyderabad',
  'Chennai',
  'Kolkata',
  'Ahmedabad',
  'Jaipur',
  'Noida',
];

class ListingFilterState {
  const ListingFilterState({
    this.cityId,
    this.cityName,
    this.areaId,
    this.areaName,
    this.category,
    this.purpose,
    this.propertyType,
    this.sharingTypes = const [],
    this.gender,
    this.minPrice,
    this.maxPrice,
    this.amenities = const [],
    this.foodIncluded,
    this.sort = 'relevance',
    this.q,
    this.lat,
    this.lng,
    this.radiusKm = 10,
    this.nearbyLabel,
  });

  final String? cityId;
  final String? cityName;
  final String? areaId;
  final String? areaName;
  final String? category;
  final String? purpose;
  final String? propertyType;
  final List<String> sharingTypes;
  final String? gender;
  final double? minPrice;
  final double? maxPrice;
  final List<String> amenities;
  final bool? foodIncluded;
  final String sort;
  final String? q;
  final double? lat;
  final double? lng;
  final double radiusKm;
  final String? nearbyLabel;

  bool get isNearby => lat != null && lng != null;

  int get activeFilterCount {
    var count = 0;
    if (propertyType != null) count++;
    if (sharingTypes.isNotEmpty) count++;
    if (gender != null) count++;
    if (minPrice != null || maxPrice != null) count++;
    if (amenities.isNotEmpty) count++;
    if (foodIncluded == true) count++;
    return count;
  }

  ListingFilterState copyWith({
    String? cityId,
    bool clearCityId = false,
    String? cityName,
    bool clearCityName = false,
    String? areaId,
    bool clearAreaId = false,
    String? areaName,
    bool clearAreaName = false,
    String? category,
    bool clearCategory = false,
    String? purpose,
    bool clearPurpose = false,
    String? propertyType,
    bool clearPropertyType = false,
    List<String>? sharingTypes,
    String? gender,
    bool clearGender = false,
    double? minPrice,
    bool clearMinPrice = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    List<String>? amenities,
    bool? foodIncluded,
    bool clearFoodIncluded = false,
    String? sort,
    String? q,
    bool clearQ = false,
    double? lat,
    double? lng,
    bool clearGeo = false,
    double? radiusKm,
    String? nearbyLabel,
  }) => ListingFilterState(
    cityId: clearCityId ? null : (cityId ?? this.cityId),
    cityName: clearCityName ? null : (cityName ?? this.cityName),
    areaId: clearAreaId ? null : (areaId ?? this.areaId),
    areaName: clearAreaName ? null : (areaName ?? this.areaName),
    category: clearCategory ? null : (category ?? this.category),
    purpose: clearPurpose ? null : (purpose ?? this.purpose),
    propertyType: clearPropertyType ? null : (propertyType ?? this.propertyType),
    sharingTypes: sharingTypes ?? this.sharingTypes,
    gender: clearGender ? null : (gender ?? this.gender),
    minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
    maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
    amenities: amenities ?? this.amenities,
    foodIncluded: clearFoodIncluded ? null : (foodIncluded ?? this.foodIncluded),
    sort: sort ?? this.sort,
    q: clearQ ? null : (q ?? this.q),
    lat: clearGeo ? null : (lat ?? this.lat),
    lng: clearGeo ? null : (lng ?? this.lng),
    radiusKm: radiusKm ?? this.radiusKm,
    nearbyLabel: clearGeo ? null : (nearbyLabel ?? this.nearbyLabel),
  );

  ListingFilterState resetSheetFilters() => ListingFilterState(
    cityId: cityId,
    cityName: cityName,
    areaId: areaId,
    areaName: areaName,
    category: category,
    purpose: purpose,
    sort: sort,
    q: q,
    lat: lat,
    lng: lng,
    radiusKm: radiusKm,
    nearbyLabel: nearbyLabel,
  );

  Map<String, dynamic> toQuery({int page = 1, int limit = 20}) => {
    'page': page,
    'limit': limit,
    'sort': sort,
    if (cityId != null) 'cityId': cityId,
    if (cityId == null && cityName != null) 'city': cityName,
    if (areaId != null) 'areaId': areaId,
    if (areaId == null && areaName != null) 'area': areaName,
    if (category != null) 'category': category,
    if (purpose != null) 'purpose': purpose,
    if (propertyType != null) 'propertyType': propertyType,
    if (sharingTypes.isNotEmpty) 'sharingType': sharingTypes.join(','),
    if (gender != null) 'gender': gender,
    if (minPrice != null) 'minPrice': minPrice!.round(),
    if (maxPrice != null) 'maxPrice': maxPrice!.round(),
    if (amenities.isNotEmpty) 'amenities': amenities.join(','),
    if (foodIncluded == true) 'foodIncluded': 'true',
    if (q != null && q!.trim().isNotEmpty) 'q': q!.trim(),
    if (lat != null && lng != null) ...{
      'lat': lat,
      'lng': lng,
      'radiusKm': radiusKm,
    },
  };
}

class SelectedExploreCity extends Notifier<Json?> {
  @override
  Json? build() => null;

  void select(Json? city) => state = city;
}

final selectedExploreCityProvider =
    NotifierProvider<SelectedExploreCity, Json?>(SelectedExploreCity.new);

final exploreSummaryProvider = FutureProvider.autoDispose
    .family<Json, String?>((ref, cityId) async {
      final response = await ref
          .watch(apiClientProvider)
          .get(
            '/listings/explore/summary',
            query: {'cityId': ?cityId},
          );
      return response as Json;
    });

final cityAreasProvider = FutureProvider.autoDispose.family<List<Json>, String>((
  ref,
  cityId,
) async {
  final page =
      await ref.watch(apiClientProvider).get('/listings/cities/$cityId/areas')
          as Json;
  return (page['items'] as List).cast<Json>();
});

final listingsAccountStatusProvider = FutureProvider.autoDispose<Json?>((
  ref,
) async {
  final session = ref.watch(sessionProvider).value;
  if (session == null) return null;
  return await ref.watch(apiClientProvider).get('/listings/account/status')
      as Json;
});

class RecentLocalitiesNotifier extends AsyncNotifier<List<Json>> {
  static const _storageKey = 'recentSearchedLocalities';

  @override
  Future<List<Json>> build() async {
    final raw = await ref.watch(storageProvider).read(key: _storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> add(Json locality) async {
    final current = state.value ?? [];
    final areaName = (locality['area'] ?? locality['name'] ?? '').toString();
    if (areaName.isEmpty) return;
    final cityName = (locality['city'] ?? '').toString();
    final updated = [
      locality,
      ...current.where(
        (item) =>
            (item['area'] ?? item['name'] ?? '').toString().toLowerCase() !=
                areaName.toLowerCase() ||
            (item['city'] ?? '').toString().toLowerCase() !=
                cityName.toLowerCase(),
      ),
    ].take(8).toList();
    state = AsyncData(updated);
    await ref
        .read(storageProvider)
        .write(key: _storageKey, value: jsonEncode(updated));
  }
}

final recentLocalitiesProvider =
    AsyncNotifierProvider<RecentLocalitiesNotifier, List<Json>>(
      RecentLocalitiesNotifier.new,
    );

String formatLocationLabel(Json row) => [
  row['area'],
  row['city'],
].whereType<String>().where((s) => s.isNotEmpty).join(', ');

String formatInr(num value) {
  final n = value.round();
  final s = n.toString();
  if (s.length <= 3) return '₹$s';
  final last3 = s.substring(s.length - 3);
  final rest = s.substring(0, s.length - 3);
  final buf = StringBuffer();
  for (var i = 0; i < rest.length; i++) {
    final posFromRight = rest.length - i;
    buf.write(rest[i]);
    if (posFromRight > 1 && posFromRight % 2 == 1) buf.write(',');
  }
  return '₹$buf,$last3';
}

String formatGenderBadge(String? gender) => switch (gender?.toLowerCase()) {
  'male' => 'BOYS',
  'female' => 'GIRLS',
  _ => 'UNISEX',
};

/// Smooth animated shimmer box respecting reduced-motion settings.
class PgShimmerBox extends StatefulWidget {
  const PgShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<PgShimmerBox> createState() => _PgShimmerBoxState();
}

class _PgShimmerBoxState extends State<PgShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = PgTheme.skeletonBase(context);
    final highlight = PgTheme.skeletonHighlight(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      return ExcludeSemantics(
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      );
    }
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) {
          final stop = _controller.value;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(-1.4 + 2.8 * stop, 0),
                end: Alignment(-0.2 + 2.8 * stop, 0),
                colors: [base, highlight, base],
              ),
            ),
          );
        },
      ),
    );
  }
}

class PropertyCardSkeleton extends StatelessWidget {
  const PropertyCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          PgShimmerBox(height: 184, radius: 14),
          SizedBox(height: 12),
          PgShimmerBox(width: 210, height: 18, radius: 8),
          SizedBox(height: 8),
          PgShimmerBox(width: 150, height: 14, radius: 6),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PgShimmerBox(width: 110, height: 22, radius: 8),
              PgShimmerBox(width: 96, height: 32, radius: 10),
            ],
          ),
        ],
      ),
    ),
  );
}
