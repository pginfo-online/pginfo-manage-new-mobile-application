import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../features/authentication/otp_challenge.dart';
import '../../shared/models/models.dart';

typedef LocalSession = ({
  String scope,
  String panel,
  String? organizationId,
  String? propertyId,
});

final sessionProvider = FutureProvider<LocalSession?>((ref) async {
  ref.watch(sessionRevisionProvider);
  final storage = ref.watch(storageProvider);
  final token = await storage.read(key: 'accessToken');
  final claims = readAccessTokenClaims(token);
  final user = claims?['sub'];
  if (user is! String || user.isEmpty) return null;
  final exp = claims?['exp'];
  if (exp is num &&
      DateTime.now().millisecondsSinceEpoch >= exp.toInt() * 1000) {
    final refreshToken = await storage.read(key: 'refreshToken');
    if (refreshToken == null || refreshToken.isEmpty) return null;
  }
  final org = claims?['orgId'];
  final organizationId = org is String ? org : null;
  final scope = 'selectedProperty:$user:${organizationId ?? ''}';
  final preferences = await Future.wait([
    storage.read(key: scope),
    storage.read(key: 'panel:$scope'),
  ]);
  return (
    panel: preferences[1] == '/explore' ? '/explore' : '/home',
    scope: scope,
    organizationId: organizationId,
    propertyId: preferences[0],
  );
});
final selectedPropertyProvider = NotifierProvider<SelectedProperty, String?>(
  SelectedProperty.new,
);
final roomSearchProvider = NotifierProvider<RoomSearch, String>(RoomSearch.new);
final roomFloorProvider = NotifierProvider<RoomFloor, String?>(RoomFloor.new);

const roomFilterGroups = {
  'Sharing type': [
    'SINGLE',
    'DOUBLE',
    'TRIPLE',
    'FOUR_SHARING',
    'FIVE_SHARING',
    'SIX_SHARING',
    'SEVEN_SHARING',
    'EIGHT_SHARING',
    'NINE_SHARING',
    'TEN_SHARING',
  ],
  'Room status': [
    'AVAILABLE',
    'OCCUPIED',
    'PARTIALLY_OCCUPIED',
    'UNDER_MAINTENANCE',
  ],
  'Vacancy': ['VACANT_BEDS', 'NO_VACANCY'],
  'Listing visibility': ['PUBLISHED', 'UNPUBLISHED'],
  'Gender': ['MALE', 'FEMALE', 'UNISEX'],
};

final roomFilterProvider = NotifierProvider<RoomFilter, Set<String>>(
  RoomFilter.new,
);

class RoomFilter extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void set(Set<String> filters) => state = Set.unmodifiable(filters);
  void clear() => state = const {};
}

class RoomSearch extends Notifier<String> {
  @override
  String build() => '';
  void set(String value) => state = value.trim();
}

class RoomFloor extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? value) => state = value;
}

final selectedOrganizationProvider =
    NotifierProvider<SelectedOrganization, String?>(SelectedOrganization.new);

class SelectedOrganization extends Notifier<String?> {
  @override
  String? build() => ref.watch(sessionProvider).value?.organizationId;
  void select(String? id) => state = id;
}

class SelectedProperty extends Notifier<String?> {
  Future<void> _writes = Future.value();

  @override
  String? build() {
    ref.watch(sessionProvider.select((value) => value.value?.scope));
    return ref.read(sessionProvider).value?.propertyId;
  }

  Future<void> select(String? id) {
    final scope = ref.read(sessionProvider).value?.scope;
    if (scope == null) return Future.value();
    final storage = ref.read(storageProvider);
    final write = _writes.then(
      (_) => id == null
          ? storage.delete(key: scope)
          : storage.write(key: scope, value: id),
    );
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write.then((_) {
      if (ref.read(sessionProvider).value?.scope == scope) state = id;
    });
  }
}

class AuthRepository {
  AuthRepository(this.api);
  final ApiClient api;
  Future<OtpChallenge> requestOtp(
    String mobile,
    OtpPurpose purpose, {
    bool resend = false,
  }) async {
    final result = await api.post(
      resend ? '/auth/otp/resend' : '/auth/otp/send',
      {'mobile': mobile, 'purpose': purpose.apiValue},
    );
    return OtpChallenge.fromResponse(result, mobile, purpose);
  }

  Future<void> loginWithOtp(String mobile, String otp) =>
      _authenticate('/auth/otp/login', {'mobile': mobile, 'otp': otp});

  Future<void> registerWithOtp({
    required String mobile,
    required String otp,
    required String firstName,
    String? lastName,
    String? organizationName,
  }) => _authenticate('/auth/otp/register', {
    'mobile': mobile,
    'otp': otp,
    'firstName': firstName,
    'lastName': ?lastName,
    'organizationName': ?organizationName,
  });

  Future<void> _authenticate(String path, Map<String, dynamic> data) async {
    final result = await api.post(path, data);
    final tokens = result is Map<String, dynamic> ? result['tokens'] : null;
    if (tokens is! Map<String, dynamic> ||
        tokens['accessToken'] is! String ||
        (tokens['accessToken'] as String).isEmpty ||
        tokens['refreshToken'] is! String ||
        (tokens['refreshToken'] as String).isEmpty) {
      throw const ApiFailure('Unable to start your session. Try again.', null);
    }
    await api.saveTokens(tokens);
  }

  Future<void> logout() async {
    final refresh = await api.storage.read(key: 'refreshToken');
    await api.clearTokens();
    if (refresh != null) {
      unawaited(
        api
            .post('/auth/logout', {'refreshToken': refresh})
            .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
    }
  }
}

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

class PgRepository {
  PgRepository(this.api);
  final ApiClient api;
  Future<List<Map<String, dynamic>>> organizations() async =>
      pageData(await api.get('/organizations'), (e) => e);
  Future<void> switchOrganization(String id) async {
    final result = Map<String, dynamic>.from(
      await api.post('/organizations/$id/switch', {}) as Map,
    );
    final accessToken = result['accessToken'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const ApiFailure('Unable to switch organization. Try again.', null);
    }
    await api.saveTokens({'accessToken': accessToken});
  }

  Future<List<Property>> properties() async {
    const limit = 100;
    final items = <String, Property>{};
    for (var page = 1; ; page++) {
      final response = await api.get(
        '/properties',
        query: {'page': page, 'limit': limit, 'view': 'selector'},
      );
      final batch = pageData(response, Property.fromJson);
      for (final property in batch) {
        items[property.id] = property;
      }
      if (batch.length < limit ||
          (response is Map && response['meta']?['hasMore'] == false)) {
        return items.values.toList();
      }
    }
  }

  Future<({List<Property> items, bool hasMore})> propertyPicker(
    String search,
    int page,
    CancelToken cancelToken,
  ) async {
    final result = await api.get(
      '/properties',
      query: {'page': page, 'limit': 20, 'search': search, 'view': 'selector'},
      cancelToken: cancelToken,
    );
    return (
      items: pageData(result, Property.fromJson),
      hasMore: result is Map && result['meta']?['hasMore'] == true,
    );
  }

  Future<Map<String, List<String>>> propertyLocations() async {
    final data = await api.get('/properties/locations') as Map<String, dynamic>;
    return data.map(
      (state, cities) => MapEntry(state, List<String>.from(cities as List)),
    );
  }

  Future<({List<Property> items, bool hasMore})> dashboardProperties(
    String search,
    int page,
  ) async {
    final result = Map<String, dynamic>.from(
      await api.get(
        '/dashboard/properties',
        query: {'search': search, 'page': page},
      ) as Map,
    );
    return (
      items: (result['items'] as List)
          .map(
            (item) => Property.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      hasMore: result['hasMore'] as bool,
    );
  }

  Future<String> dashboardPropertyName(String id) async {
    final result = Map<String, dynamic>.from(
      await api.get('/dashboard/properties/$id') as Map,
    );
    return result['name'] as String;
  }

  Future<Property> createProperty(Map<String, dynamic> body) async =>
      Property.fromJson(
        Map<String, dynamic>.from(await api.post('/properties', body) as Map),
      );
  Future<List<Room>> rooms(
    String propertyId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String? floor,
    Set<String> filters = const {},
  }) async {
    final sharing = roomFilterGroups['Sharing type']!
        .where(filters.contains)
        .join(',');
    final statuses = roomFilterGroups['Room status']!
        .where(filters.contains)
        .join(',');
    final genders = roomFilterGroups['Gender']!
        .where(filters.contains)
        .join(',');
    final vacancy = filters.contains('VACANT_BEDS')
        ? 'VACANT'
        : filters.contains('NO_VACANCY')
        ? 'NO_ASSIGNABLE_BEDS'
        : null;
    return pageData(
      await api.get(
        '/properties/$propertyId/rooms-page',
        query: {
          'page': page,
          'limit': limit,
          if (search.isNotEmpty) ...{'search': search, 'inventory': 'true'},
          'floor': ?floor,
          if (sharing.isNotEmpty) 'sharingTypes': sharing,
          if (statuses.isNotEmpty) 'statuses': statuses,
          if (genders.isNotEmpty) 'genders': genders,
          if (filters.contains('PUBLISHED')) 'published': 'true',
          if (filters.contains('UNPUBLISHED')) 'published': 'false',
          'vacancy': ?vacancy,
        },
      ),
      Room.fromJson,
    );
  }

  Future<Room> room(String id) async => Room.fromJson(
    Map<String, dynamic>.from(await api.get('/rooms/$id') as Map),
  );
  Future<Room> createRoom(String propertyId, Map<String, dynamic> body) async {
    final res = await api.post('/properties/$propertyId/rooms', body);
    return Room.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<List<Resident>> residents({
    String? propertyId,
    String? search,
    int page = 1,
  }) async => pageData(
    await api.get(
      '/residents',
      query: {
        'propertyId': ?propertyId,
        if (search != null && search.isNotEmpty) 'search': search,
        'page': page,
      },
    ),
    Resident.fromJson,
  );
  Future<Resident> resident(String id) async => Resident.fromJson(
    Map<String, dynamic>.from(await api.get('/residents/$id') as Map),
  );
  Future<Map<String, dynamic>> residentDetails(String id) async =>
      Map<String, dynamic>.from(await api.get('/residents/$id') as Map);
  Future<Map<String, dynamic>> expense(String id) async =>
      Map<String, dynamic>.from(await api.get('/expenses/$id') as Map);
  Future<Map<String, dynamic>> lead(String id) async =>
      Map<String, dynamic>.from(await api.get('/leads/$id') as Map);
  Future<Map<String, dynamic>> leadStats(String? propertyId) async =>
      Map<String, dynamic>.from(
        await api.get('/leads/stats', query: {'propertyId': ?propertyId})
            as Map,
      );
  Future<Map<String, dynamic>> staff(String id) async =>
      Map<String, dynamic>.from(await api.get('/staff/$id') as Map);
  Future<Map<String, dynamic>> complaint(String id) async =>
      Map<String, dynamic>.from(await api.get('/complaints/$id') as Map);
  Future<Map<String, dynamic>> receipt(String id) async =>
      Map<String, dynamic>.from(await api.get('/payments/$id/receipt') as Map);
  Future<String> report(String type, {String? propertyId}) async =>
      (await api.get(
        '/reports/$type/csv',
        query: {'propertyId': ?propertyId},
      )).toString();
  Future<List<Map<String, dynamic>>> activity(
    String entityType,
    String entityId,
  ) => list(
    '/dashboard/activity',
    query: {'entityType': entityType, 'entityId': entityId, 'limit': 100},
  );
  Future<void> createResident(Map<String, dynamic> body) async =>
      api.post('/residents', body);
  Future<void> updateResident(String id, Map<String, dynamic> body) async =>
      api.patch('/residents/$id', body);
  Future<Map<String, dynamic>> todayCollection(
    String? propertyId,
    CancelToken cancelToken,
  ) async => Map<String, dynamic>.from(
    await api.get(
      '/dashboard/today-collection',
      query: {'propertyId': ?propertyId},
      cancelToken: cancelToken,
    ) as Map,
  );

  Future<Map<String, dynamic>> dashboard(
    String? propertyId, {
    int? month,
    int? year,
    bool fy = false,
  }) async => Map<String, dynamic>.from(
    await api.get(
      '/dashboard/metrics',
      query: {
        'propertyId': ?propertyId,
        'month': ?month,
        'year': ?year,
        if (fy) 'fy': 'true',
      },
    ) as Map,
  );
  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, dynamic>? query,
  }) async => pageData(await api.get(path, query: query), (e) => e);
  Future<dynamic> create(String path, Map<String, dynamic> body) async =>
      api.post(path, body);
  Future<String> upload({
    required String filePath,
    required String filename,
    required String purpose,
  }) async {
    final response = await api.upload(
      '/uploads',
      filePath: filePath,
      filename: filename,
      purpose: purpose,
    );
    return (response as Map<String, dynamic>)['url'] as String;
  }

  Future<void> update(String path, Map<String, dynamic> body) async =>
      api.patch(path, body);
  Future<void> delete(String path) async => api.delete(path);
}

final repositoryProvider = Provider(
  (ref) => PgRepository(ref.watch(apiClientProvider)),
);

/// Presentation-facing command/query coordinator.
///
/// Screens depend on this ViewModel instead of reaching into the data-layer
/// repository. Feature-specific notifiers remain responsible for paginated
/// list state; this coordinator owns one-shot form and detail operations.
class PgOperationsViewModel {
  PgOperationsViewModel(this._repository);

  final PgRepository _repository;

  Future<void> switchOrganization(String id) =>
      _repository.switchOrganization(id);
  Future<Property> createProperty(Map<String, dynamic> body) =>
      _repository.createProperty(body);
  Future<Room> createRoom(String propertyId, Map<String, dynamic> body) =>
      _repository.createRoom(propertyId, body);
  Future<Resident> resident(String id) => _repository.resident(id);
  Future<Map<String, dynamic>> residentDetails(String id) =>
      _repository.residentDetails(id);
  Future<Map<String, dynamic>> expense(String id) => _repository.expense(id);
  Future<Map<String, dynamic>> lead(String id) => _repository.lead(id);
  Future<Map<String, dynamic>> staff(String id) => _repository.staff(id);
  Future<Map<String, dynamic>> complaint(String id) =>
      _repository.complaint(id);
  Future<Map<String, dynamic>> receipt(String id) => _repository.receipt(id);
  Future<String> report(String type) => _repository.report(type);
  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, dynamic>? query,
  }) => _repository.list(path, query: query);
  Future<dynamic> create(String path, Map<String, dynamic> body) =>
      _repository.create(path, body);
  Future<void> createResident(Map<String, dynamic> body) =>
      _repository.createResident(body);
  Future<void> updateResident(String id, Map<String, dynamic> body) =>
      _repository.updateResident(id, body);
  Future<String> upload({
    required String filePath,
    required String filename,
    required String purpose,
  }) => _repository.upload(
    filePath: filePath,
    filename: filename,
    purpose: purpose,
  );
  Future<void> update(String path, Map<String, dynamic> body) =>
      _repository.update(path, body);
  Future<void> delete(String path) => _repository.delete(path);
}

final operationsViewModelProvider = Provider(
  (ref) => PgOperationsViewModel(ref.watch(repositoryProvider)),
);
final propertiesProvider = FutureProvider<List<Property>>((ref) {
  ref.watch(sessionRevisionProvider);
  return ref.watch(repositoryProvider).properties();
});
final propertyPickerProvider = FutureProvider.autoDispose
    .family<
      ({List<Property> items, bool hasMore}),
      ({String search, int page})
    >((ref, query) {
      ref.watch(sessionProvider.select((session) => session.value?.scope));
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref
          .watch(repositoryProvider)
          .propertyPicker(query.search, query.page, cancel);
    });
final propertyLocationsProvider =
    FutureProvider.autoDispose<Map<String, List<String>>>((ref) async {
      final locations = await ref.watch(repositoryProvider).propertyLocations();
      if (ref.mounted) ref.keepAlive();
      return locations;
    });
final organizationsProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(repositoryProvider).organizations(),
);
final membersProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
      (ref, orgId) =>
          ref.watch(repositoryProvider).list('/organizations/$orgId/members'),
    );
final roomProvider = FutureProvider.family<Room, String>(
  (ref, id) => ref.watch(repositoryProvider).room(id),
);
final residentProvider = FutureProvider.family<Resident, String>(
  (ref, id) => ref.watch(repositoryProvider).resident(id),
);
final complaintProvider = FutureProvider.family<Map<String, dynamic>, String>(
  (ref, id) => ref.watch(repositoryProvider).complaint(id),
);
final receiptProvider = FutureProvider.family<Map<String, dynamic>, String>(
  (ref, id) => ref.watch(repositoryProvider).receipt(id),
);
final reportProvider = FutureProvider.family<String, String>(
  (ref, type) => ref.watch(repositoryProvider).report(type),
);
final optionsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
      (ref, path) => ref.watch(repositoryProvider).list(path),
    );
final activityProvider =
    FutureProvider.family<
      List<Map<String, dynamic>>,
      ({String entityType, String entityId})
    >(
      (ref, query) => ref
          .watch(repositoryProvider)
          .activity(query.entityType, query.entityId),
    );
final payoutAccountsProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(repositoryProvider).list('/payouts/accounts'),
);
final leadStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final property = ref.watch(selectedPropertyProvider);
  return ref.watch(repositoryProvider).leadStats(property);
});
final roomsProvider = AsyncNotifierProvider<RoomsViewModel, List<Room>>(
  RoomsViewModel.new,
);

class RoomsViewModel extends AsyncNotifier<List<Room>> {
  int generation = 0;
  int page = 1;
  bool hasMore = true;
  bool loadingMore = false;
  @override
  Future<List<Room>> build() async {
    final revision = ++generation;
    loadingMore = false;
    page = 1;
    final propertyId = ref.watch(selectedPropertyProvider);
    final search = ref.watch(roomSearchProvider);
    final floor = ref.watch(roomFloorProvider);
    final filters = ref.watch(roomFilterProvider);
    hasMore = false;
    if (propertyId == null) return [];
    final items = await ref
        .watch(repositoryProvider)
        .rooms(propertyId, search: search, floor: floor, filters: filters);
    if (generation == revision) hasMore = items.length == 20;
    return items;
  }

  Future<void> refresh() async {
    final revision = ++generation;
    loadingMore = false;
    final propertyId = ref.read(selectedPropertyProvider);
    final search = ref.read(roomSearchProvider);
    final floor = ref.read(roomFloorProvider);
    final filters = ref.read(roomFilterProvider);
    if (propertyId == null) return;
    try {
      final items = await ref
          .read(repositoryProvider)
          .rooms(
            propertyId,
            page: 1,
            search: search,
            floor: floor,
            filters: filters,
          );
      if (!ref.mounted || revision != generation) return;
      page = 1;
      hasMore = items.length == 20;
      state = AsyncData(items);
    } catch (e, st) {
      if (ref.mounted && revision == generation && state.asData == null) {
        state = AsyncError(e, st);
      }
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || state.asData == null) return;
    final propertyId = ref.read(selectedPropertyProvider);
    final search = ref.read(roomSearchProvider);
    final floor = ref.read(roomFloorProvider);
    final filters = ref.read(roomFilterProvider);
    if (propertyId == null) return;
    final revision = generation;
    loadingMore = true;
    try {
      final next = await ref
          .read(repositoryProvider)
          .rooms(
            propertyId,
            page: page + 1,
            search: search,
            floor: floor,
            filters: filters,
          );
      if (!ref.mounted ||
          revision != generation ||
          propertyId != ref.read(selectedPropertyProvider) ||
          search != ref.read(roomSearchProvider) ||
          floor != ref.read(roomFloorProvider) ||
          !identical(filters, ref.read(roomFilterProvider))) {
        return;
      }
      page++;
      hasMore = next.length == 20;
      final existing = state.asData!.value;
      final byId = {
        for (final room in [...existing, ...next]) room.id: room,
      };
      state = AsyncData(byId.values.toList());
    } finally {
      if (revision == generation) loadingMore = false;
    }
  }
}

final residentsProvider =
    AsyncNotifierProvider<ResidentsViewModel, List<Resident>>(
      ResidentsViewModel.new,
    );

PagedQuery publishedRoomsQuery(String propertyId) => PagedQuery(
  path: '/properties/$propertyId/rooms-page',
  filterName: 'published',
  filterValue: 'true',
);

class PagedQuery {
  const PagedQuery({
    required this.path,
    this.propertyId,
    this.search = '',
    this.status,
    this.filterName,
    this.entityType,
    this.filterValue,
  });
  final String path;
  final String? propertyId;
  final String search;
  final String? status;
  final String? filterName;
  final String? entityType;
  final String? filterValue;

  @override
  bool operator ==(Object other) =>
      other is PagedQuery &&
      other.path == path &&
      other.propertyId == propertyId &&
      other.search == search &&
      other.status == status &&
      other.filterName == filterName &&
      other.entityType == entityType &&
      other.filterValue == filterValue;

  @override
  int get hashCode => Object.hash(
    path,
    propertyId,
    search,
    status,
    filterName,
    filterValue,
    entityType,
  );
}

class PagedListViewModel extends AsyncNotifier<List<Map<String, dynamic>>> {
  PagedListViewModel(this.query);
  final PagedQuery query;
  int page = 1;
  bool hasMore = true;
  bool loadingMore = false;
  Object request = Object();

  Map<String, dynamic> params(int requestedPage) => {
    'page': requestedPage,
    'limit': 20,
    'propertyId': ?query.propertyId,
    if (query.search.trim().isNotEmpty) 'search': query.search.trim(),
    'status': ?query.status,
    'entityType': ?query.entityType,
    if (query.filterName != null && query.filterValue != null)
      query.filterName!: query.filterValue,
  };

  @override
  Future<List<Map<String, dynamic>>> build() async {
    final generation = request = Object();
    loadingMore = false;
    page = 1;
    final items = await ref
        .watch(repositoryProvider)
        .list(query.path, query: params(page));
    if (ref.mounted && identical(request, generation)) {
      hasMore = items.length == 20;
    }
    return items;
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || state.asData == null) return;
    loadingMore = true;
    final generation = request;
    try {
      final next = await ref
          .read(repositoryProvider)
          .list(query.path, query: params(page + 1));
      if (!ref.mounted || !identical(request, generation)) return;
      page++;
      hasMore = next.length == 20;
      final existing = state.asData!.value;
      final merged = {
        for (final item in [...existing, ...next]) item['id'] ?? Object(): item,
      };
      state = AsyncData(merged.values.toList());
    } finally {
      if (identical(request, generation)) loadingMore = false;
    }
  }
}

final pagedListProvider = AsyncNotifierProvider.autoDispose
    .family<PagedListViewModel, List<Map<String, dynamic>>, PagedQuery>(
      PagedListViewModel.new,
    );

class ResidentsViewModel extends AsyncNotifier<List<Resident>> {
  int page = 1;
  bool hasMore = true;
  bool loadingMore = false;
  @override
  Future<List<Resident>> build() async {
    page = 1;
    final property = ref.watch(selectedPropertyProvider);
    final first = await ref
        .watch(repositoryProvider)
        .residents(propertyId: property, page: 1);
    hasMore = first.length == 20;
    return first;
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || state.asData == null) return;
    loadingMore = true;
    try {
      final property = ref.read(selectedPropertyProvider);
      final next = await ref
          .read(repositoryProvider)
          .residents(propertyId: property, page: page + 1);
      if (property != ref.read(selectedPropertyProvider)) return;
      page++;
      hasMore = next.length == 20;
      state = AsyncData([...state.asData!.value, ...next]);
    } finally {
      loadingMore = false;
    }
  }
}

final dashboardProvider = FutureProvider<Map<String, dynamic>>((ref) {
  ref.watch(sessionProvider.select((session) => session.value?.scope));
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  return ref
      .watch(repositoryProvider)
      .todayCollection(ref.watch(selectedPropertyProvider), cancel);
});
final dashboardPropertiesProvider = FutureProvider.autoDispose
    .family<
      ({List<Property> items, bool hasMore}),
      ({String search, int page})
    >(
      (ref, query) => ref
          .watch(repositoryProvider)
          .dashboardProperties(query.search, query.page),
    );
final dashboardPropertyNameProvider = FutureProvider.autoDispose
    .family<String, String>(
      (ref, id) => ref.watch(repositoryProvider).dashboardPropertyName(id),
    );
final dashboardPeriodProvider = FutureProvider.autoDispose
    .family<
      Map<String, dynamic>,
      ({String? propertyId, int month, int year, bool fy})
    >(
      (ref, period) => ref
          .watch(repositoryProvider)
          .dashboard(
            period.propertyId,
            month: period.month,
            year: period.year,
            fy: period.fy,
          ),
    );
final globalSearchProvider = FutureProvider.autoDispose
    .family<Map<String, List<Map<String, dynamic>>>, String>((
      ref,
      query,
    ) async {
      final repo = ref.watch(repositoryProvider);
      final property = ref.watch(selectedPropertyProvider);
      final values = await Future.wait([
        repo
            .list(
              '/residents',
              query: {'search': query, 'propertyId': ?property},
            )
            .catchError((_) => <Map<String, dynamic>>[]),
        repo
            .list('/leads', query: {'search': query, 'propertyId': ?property})
            .catchError((_) => <Map<String, dynamic>>[]),
        repo
            .list(
              '/complaints',
              query: {'search': query, 'propertyId': ?property},
            )
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      final rooms = property == null ? <Room>[] : await repo.rooms(property);
      return {
        'Tenants': values[0],
        'Leads': values[1],
        'Complaints': values[2],
        'Rooms': rooms
            .where(
              (r) => r.roomNumber.toLowerCase().contains(query.toLowerCase()),
            )
            .map((r) => {'id': r.id, 'name': 'Room ${r.roomNumber}'})
            .toList(),
      };
    });
final tenantLedgerProvider = FutureProvider.autoDispose
    .family<Map<String, List<Map<String, dynamic>>>, String>((
      ref,
      residentId,
    ) async {
      final repo = ref.watch(repositoryProvider);
      Future<List<Map<String, dynamic>>> history(String path) async {
        final all = <Map<String, dynamic>>[];
        for (var page = 1; ; page++) {
          final items = await repo.list(
            path,
            query: {'residentId': residentId, 'page': page, 'limit': 100},
          );
          if (!ref.mounted) return all;
          all.addAll(items);
          if (items.length < 100) return all;
        }
      }

      final result = await Future.wait([
        history('/billing/records'),
        history('/payments'),
      ]);
      return {'dues': result[0], 'payments': result[1]};
    });

enum HomeReport { overview, today, month, lastMonth, year, lastYear, portfolio }

final homeReportProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, HomeReport>((ref, report) async {
      ref.watch(sessionProvider.select((s) => s.value?.scope));
      final id = report == HomeReport.portfolio
          ? null
          : ref.watch(selectedPropertyProvider);
      final token = CancelToken();
      ref.onDispose(token.cancel);
      // Follow the existing invalidation path used after payment and tenant edits.
      ref.watch(dashboardProvider.future);
      final overview =
          report == HomeReport.overview || report == HomeReport.portfolio;
      final data = Map<String, dynamic>.from(
        await ref
                .watch(apiClientProvider)
                .get(
                  overview ? '/dashboard/overview' : '/dashboard/period',
                  query: {
                    'propertyId': ?id,
                    if (!overview) 'range': report.name,
                  },
                  cancelToken: token,
                )
            as Map,
      );
      if (overview) {
        if (data['pendingTasks'] is! Map ||
            data['occupancyBreakdown'] is! Map ||
            data['occupancyBreakdown']['beds'] is! Map ||
            data['occupancyBreakdown']['units'] is! Map) {
          throw const FormatException('Overview unavailable');
        }
      } else if (data['from'] is! String ||
          ![
            'collected',
            'rent',
            'dues',
            'expenses',
            'deposits',
            if (report == HomeReport.lastMonth) ...['rooms', 'beds', 'tenants'],
          ].every((key) => data[key] is num)) {
        throw const FormatException('Financial report unavailable');
      }
      return data;
    });
