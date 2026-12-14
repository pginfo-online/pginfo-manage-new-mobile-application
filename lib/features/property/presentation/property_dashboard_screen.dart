import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/tab_scaffold.dart';
import '../../../shared/models/models.dart';
import 'property_food_menu.dart';

class PropertyDashboardScreen extends ConsumerStatefulWidget {
  const PropertyDashboardScreen({super.key});
  @override
  ConsumerState<PropertyDashboardScreen> createState() =>
      _PropertyDashboardState();
}

class _PropertyDashboardState extends ConsumerState<PropertyDashboardScreen> {
  Timer? searchTimer;
  @override
  void dispose() {
    searchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final propertyId = ref.watch(selectedPropertyProvider);
    ref.listen(selectedPropertyProvider, (_, _) => searchTimer?.cancel());
    final rooms = ref.watch(roomsProvider);
    final properties =
        ref.watch(propertiesProvider).asData?.value ?? <Property>[];
    final property = properties.where((p) => p.id == propertyId).firstOrNull;
    const empty = _ChooseProperty();
    return PgTabScaffold(
      title: 'Property',
      labels: const ['Rooms', 'Complaints', 'Food'],
      children: [
        if (propertyId == null)
          empty
        else
          Scaffold(
            key: ValueKey(propertyId),
            floatingActionButton: PgAddButton(
              label: 'Add room',
              onPressed: () => context.push('/rooms/new'),
            ),
            body: _roomTab(propertyId, property, rooms),
          ),
        if (propertyId == null)
          empty
        else
          _ComplaintsTab(key: ValueKey(propertyId), propertyId: propertyId),
        if (propertyId == null)
          empty
        else
          PropertyFoodMenu(key: ValueKey(propertyId), propertyId: propertyId),
      ],
    );
  }

  Widget _roomTab(
    String propertyId,
    Property? property,
    AsyncValue<List<Room>> roomValue,
  ) {
    final floor = ref.watch(roomFloorProvider);
    final rooms = roomValue.asData?.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      color: Theme.of(context).colorScheme.primary,
      onRefresh: () async {
        await Future.wait([
          ref.read(roomsProvider.notifier).refresh(),
          ref.refresh(propertiesProvider.future),
        ]);
      },
      child: CustomScrollView(
        key: PageStorageKey('rooms:$propertyId'),
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: SearchField(
                hint: 'Search rooms',
                maxLength: 100,
                onChanged: (value) {
                  searchTimer?.cancel();
                  searchTimer = Timer(const Duration(milliseconds: 300), () {
                    if (mounted) {
                      ref.read(roomSearchProvider.notifier).set(value);
                    }
                  });
                },
                trailing: PgFilterButton(
                  label: 'Filter rooms',
                  active:
                      ref.watch(roomFilterProvider).isNotEmpty || floor != null,
                  onPressed: () => context.push('/rooms/filter'),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      property == null
                          ? 'Total Rooms'
                          : 'Total Rooms · ${property.roomCount}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'View Analytics Dashboard',
                    icon: const Icon(Icons.insights_outlined),
                    onPressed: () => context.push('/analytics'),
                  ),
                ],
              ),
            ),
          ),
          if (rooms == null && roomValue.isLoading)
            const SliverToBoxAdapter(child: PropertyRoomSkeleton()),
          if (rooms == null && roomValue.hasError)
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        'Failed to load rooms',
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () =>
                            ref.read(roomsProvider.notifier).refresh(),
                        child: const Text('Retry loading rooms'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (rooms != null && rooms.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No rooms match your search or filters.',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ),
              ),
            ),
          SliverList.builder(
            itemCount: rooms?.length ?? 0,
            itemBuilder: (context, index) => Padding(
              key: ValueKey(rooms![index].id),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: RoomDashboardCard(room: rooms[index]),
            ),
          ),
          if (ref.read(roomsProvider.notifier).hasMore && rooms != null)
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: TextButton(
                    onPressed: () async {
                      try {
                        await ref.read(roomsProvider.notifier).loadMore();
                      } catch (error) {
                        if (mounted) showError(context, error);
                      }
                    },
                    child: const Text('Load more rooms'),
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _ChooseProperty extends StatelessWidget {
  const _ChooseProperty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.apartment_outlined, size: 36),
          const SizedBox(height: 12),
          const Text('Choose a property on Home to manage it.'),
          TextButton(
            onPressed: () => context.go('/home'),
            child: const Text('Go to Home'),
          ),
        ],
      ),
    ),
  );
}

class _ComplaintsTab extends ConsumerStatefulWidget {
  const _ComplaintsTab({super.key, required this.propertyId});
  final String propertyId;

  @override
  ConsumerState<_ComplaintsTab> createState() => _ComplaintsTabState();
}

class _ComplaintsTabState extends ConsumerState<_ComplaintsTab> {
  Timer? _debounce;
  String _search = '';
  Map<String, String> _filters = {};

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _filter() async {
    final values = await openPgFilters(
      context,
      title: 'Filter complaints',
      values: _filters,
      groups: const {
        'status': (
          title: 'Status',
          options: {
            'RECEIVED': 'Received',
            'VERIFIED': 'Verified',
            'NEED_MORE_TIME': 'Needs more time',
            'TEAM_WORKING': 'In progress',
            'PENDING': 'Pending',
            'RESOLVED': 'Resolved',
          },
        ),
        'urgency': (
          title: 'Urgency',
          options: {
            'LOW': 'Low',
            'MEDIUM': 'Medium',
            'HIGH': 'High',
            'CRITICAL': 'Critical',
          },
        ),
      },
    );
    if (mounted && values != null) setState(() => _filters = values);
  }

  @override
  Widget build(BuildContext context) {
    final query = PagedQuery(
      path: '/complaints',
      propertyId: widget.propertyId,
      search: _search,
      status: _filters['status'],
      filterName: 'urgency',
      filterValue: _filters['urgency'],
    );
    final provider = pagedListProvider(query);
    final state = ref.watch(provider);
    final items = state.value;
    return RefreshIndicator(
      onRefresh: () async {
        await ref.refresh(provider.future).then<void>((_) {});
      },
      child: CustomScrollView(
        key: const PageStorageKey('property-complaints'),
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: SearchField(
                hint: 'Search complaints',
                trailing: PgFilterButton(
                  label: 'Filter complaints',
                  active: _filters.isNotEmpty,
                  onPressed: _filter,
                ),
                onChanged: (value) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 300), () {
                    if (mounted) setState(() => _search = value.trim());
                  });
                },
              ),
            ),
          ),
          if (items == null)
            SliverToBoxAdapter(
              child: PgAsync(
                value: state,
                placeholder: const Padding(
                  padding: EdgeInsets.all(16),
                  child: PgSkeleton(height: 60),
                ),
                retry: () => ref.invalidate(provider),
                data: (_) => const SizedBox.shrink(),
              ),
            )
          else if (items.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No complaints found')),
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return PgCard(
                    key: ValueKey(item['id']),
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      onTap: () =>
                          context.push('/action/complaint?id=${item['id']}'),
                      title: Text(
                        '${item['title'] ?? item['description'] ?? 'Complaint'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          item['status'],
                          item['urgency'],
                        ].whereType<String>().map(_roomLabel).join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  );
                },
              ),
            ),
            if (ref.read(provider.notifier).hasMore)
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () async {
                    try {
                      await ref.read(provider.notifier).loadMore();
                    } catch (error) {
                      if (context.mounted) showError(context, error);
                    }
                  },
                  child: const Text('Load more complaints'),
                ),
              ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }
}

String _roomLabel(String word) => word
    .split('_')
    .map(
      (part) => part.isEmpty
          ? part
          : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
    )
    .join(' ');

class RoomDashboardCard extends ConsumerStatefulWidget {
  const RoomDashboardCard({super.key, required this.room});
  final Room room;
  @override
  ConsumerState<RoomDashboardCard> createState() => _RoomDashboardCardState();
}

enum _RoomAction { addTenant, edit, rent, publish, delete }

class _RoomDashboardCardState extends ConsumerState<RoomDashboardCard> {
  bool busy = false;

  Future<void> action({
    bool delete = false,
    bool? disabled,
    bool? published,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Delete room?'),
          content: const Text(
            'This archives the room. Active tenants must be moved first.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                'Delete',
                style: TextStyle(color: Theme.of(dialog).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true) {
        setState(() => busy = false);
        return;
      }
    }

    final room = widget.room;
    final path = '/rooms/${room.id}';
    final container = ProviderScope.containerOf(context);
    final repository = container.read(operationsViewModelProvider);
    final propertyId = container.read(selectedPropertyProvider);
    try {
      if (delete) {
        await repository.delete(path);
        container.invalidate(propertiesProvider);
      } else {
        await repository.update(path, {
          'isDisabledForRent': ?disabled,
          'isPublished': ?published,
        });
      }
      if (propertyId != null) {
        container.invalidate(
          pagedListProvider(publishedRoomsQuery(propertyId)),
        );
      }
      container.invalidate(roomsProvider);
      container.invalidate(roomProvider(room.id));
      container.invalidate(dashboardProvider);
      if (mounted) {
        showSuccess(context, delete ? 'Room archived' : disabled != null
          ? (disabled ? 'Room disabled for rent' : 'Room enabled for rent')
          : (published == true ? 'Room published' : 'Room unpublished'));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  void _run(_RoomAction item) {
    final room = widget.room;
    switch (item) {
      case _RoomAction.addTenant:
        context.push('/tenants/new?roomId=${room.id}');
      case _RoomAction.edit:
        context.push('/rooms/${room.id}/edit');
      case _RoomAction.rent:
        action(disabled: !room.isDisabledForRent);
      case _RoomAction.publish:
        action(published: !room.isPublished);
      case _RoomAction.delete:
        action(delete: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final availableBeds = room.beds.where(room.canAssignBed).length;
    final floor = room.floor.trim();
    final location = [
      if (floor.isNotEmpty)
        if (floor == '0')
          'Ground floor'
        else if (int.tryParse(floor) != null)
          'Floor $floor'
        else
          floor,
      if (room.unitType.toLowerCase() != 'room') room.unitType,
    ].join(' · ');
    final (availability, availabilityIcon) = switch (room.status) {
      'UNDER_MAINTENANCE' => ('Under maintenance', Icons.build_outlined),
      'ARCHIVED' => ('Archived', Icons.archive_outlined),
      _ when room.isDisabledForRent => ('Rent disabled', Icons.block),
      _ when room.beds.isEmpty => ('No beds configured', Icons.bed_outlined),
      _ when availableBeds == 0 => ('No beds available', Icons.bed_outlined),
      _ => (
        '$availableBeds of ${room.beds.length} ${room.beds.length == 1 ? 'bed' : 'beds'} available',
        Icons.check_circle_outline,
      ),
    };
    final availabilityFg = availableBeds > 0
        ? PgTheme.availableBedFg(context)
        : scheme.onSurfaceVariant;
    final availabilityBg = availableBeds > 0
        ? PgTheme.availableBedBg(context)
        : scheme.surfaceContainerHigh;
    final actions = {
      _RoomAction.addTenant: (Icons.person_add_alt_1_outlined, 'Add tenant'),
      _RoomAction.edit: (Icons.edit_outlined, 'Edit Room'),
      _RoomAction.rent: (
        Icons.bed_outlined,
        room.isDisabledForRent ? 'Enable for Rent' : 'Disable for Rent',
      ),
      _RoomAction.publish: (
        room.isPublished ? Icons.visibility_off_outlined : Icons.publish,
        room.isPublished ? 'Unpublish' : 'Publish',
      ),
      _RoomAction.delete: (Icons.delete_outline, 'Delete Room'),
    };
    final placeholder = ColoredBox(
      color: scheme.primaryContainer,
      child: Icon(
        Icons.bed_outlined,
        color: scheme.onPrimaryContainer,
        size: 26,
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: scheme.outlineVariant),
    );

    return Material(
      color: PgTheme.cardBg(context),
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: () => showRoomDetailsSheet(context, room.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.square(
                      dimension: 60,
                      child: room.images.isEmpty
                          ? placeholder
                          : Image.network(
                              room.images.first,
                              cacheWidth:
                                  (60 * MediaQuery.devicePixelRatioOf(context))
                                      .round(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.roomNumber,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            _roomLabel(room.sharingType),
                            if (location.isNotEmpty) location,
                          ].join(' · '),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_RoomAction>(
                    tooltip: 'Room actions',
                    enabled: !busy,
                    onSelected: _run,
                    itemBuilder: (_) => [
                      for (final item in actions.entries)
                        PopupMenuItem(
                          value: item.key,
                          enabled:
                              item.key != _RoomAction.addTenant ||
                              room.canAssignTenant,
                          child: Row(
                            children: [
                              Icon(
                                item.value.$1,
                                size: 20,
                                color: item.key == _RoomAction.delete
                                    ? scheme.error
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  item.value.$2,
                                  style: item.key == _RoomAction.delete
                                      ? TextStyle(color: scheme.error)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 24),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text.rich(
                    TextSpan(
                      text: rupees(room.rentAmount),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      children: [
                        TextSpan(
                          text: ' / bed',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: availabilityBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Icon(
                            availabilityIcon,
                            size: 16,
                            color: availabilityFg,
                          ),
                          Text(
                            availability,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: availabilityFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showRoomDetailsSheet(
  BuildContext context,
  String roomId, {
  String? selectedBedId,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (sheetContext) => SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Consumer(
          builder: (context, ref, _) {
            final value = ref.watch(roomProvider(roomId));
            return PgAsync(
              value: value,
              retry: () => ref.invalidate(roomProvider(roomId)),
              data: (room) => StatefulBuilder(
                builder: (context, setSheetState) => ListView(
                  children: [
                    Row(
                      children: [
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 86,
                              height: 86,
                              child: room.images.isEmpty
                                  ? ColoredBox(
                                      color: PgTheme.subtleHeaderBg(context),
                                      child: Icon(
                                        Icons.bed,
                                        size: 50,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    )
                                  : Image.network(
                                      room.images.first,
                                      cacheWidth: 280,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => ColoredBox(
                                        color: PgTheme.subtleHeaderBg(context),
                                        child: Icon(
                                          Icons.bed,
                                          size: 50,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  room.roomNumber,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${room.floor} Floor · ${room.unitType} · ${room.sharingType.replaceAll('_', ' ')}',
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  room.isDisabledForRent
                                      ? 'Rent disabled'
                                      : '${room.beds.where(room.canAssignBed).length} beds available',
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    const ListTile(title: Text('Occupancy Status')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Wrap(
                        spacing: 10,
                        children: [
                          for (final bed in room.beds)
                            ActionChip(
                              label: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bed,
                                    color: room.canAssignBed(bed)
                                        ? PgTheme.availableBedFg(context)
                                        : PgTheme.occupiedBedFg(context),
                                  ),
                                  Text(bed.bedNumber),
                                ],
                              ),
                              backgroundColor: room.canAssignBed(bed)
                                  ? PgTheme.availableBedBg(context)
                                  : PgTheme.occupiedBedBg(context),
                              onPressed: () =>
                                  setSheetState(() => selectedBedId = bed.id),
                            ),
                        ],
                      ),
                    ),
                    if (selectedBedId != null)
                      Builder(
                        builder: (context) {
                          final bed = room.beds
                              .where((b) => b.id == selectedBedId)
                              .firstOrNull;
                          if (bed == null) return const SizedBox();
                          final tenant = bed.residents.firstOrNull;
                          return Card(
                            margin: const EdgeInsets.all(16),
                            child: ListTile(
                              title: Text(
                                'Bed ${bed.bedNumber} · ${bed.status}',
                              ),
                              subtitle: Text(
                                tenant == null
                                    ? 'No tenant assigned'
                                    : '${tenant.firstName} ${tenant.lastName ?? ''}',
                              ),
                              trailing: TextButton(
                                onPressed:
                                    tenant == null && !room.canAssignBed(bed)
                                    ? null
                                    : () {
                                        Navigator.pop(sheetContext);
                                        context.push(
                                          tenant == null
                                              ? '/tenants/new?roomId=${room.id}&bedId=${bed.id}'
                                              : '/tenants/${tenant.id}',
                                        );
                                      },
                                child: Text(
                                  tenant == null ? 'Add Tenant' : 'View',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    const Divider(),
                    ListTile(
                      title: const Text('Facilities'),
                      subtitle: Text(
                        room.amenities.isEmpty
                            ? 'No facilities added.'
                            : room.amenities.join(', '),
                      ),
                    ),
                    ListTile(
                      title: const Text('Remarks'),
                      subtitle: Text(
                        room.remarks?.isNotEmpty == true
                            ? room.remarks!
                            : 'No remarks added.',
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                context.push('/rooms/${room.id}/edit');
                              },
                              child: const Text('Edit'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: !room.canAssignTenant
                                  ? null
                                  : () {
                                      Navigator.pop(sheetContext);
                                      context.push(
                                        '/tenants/new?roomId=${room.id}',
                                      );
                                    },
                              child: const Text('Add Tenant'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class PropertyRoomSkeleton extends StatefulWidget {
  const PropertyRoomSkeleton({super.key});
  @override
  State<PropertyRoomSkeleton> createState() => _PropertyRoomSkeletonState();
}

class _PropertyRoomSkeletonState extends State<PropertyRoomSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      animation.stop();
    } else if (!animation.isAnimating) {
      animation.repeat();
    }
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = PgTheme.skeletonBase(context);
    final highlightColor = PgTheme.skeletonHighlight(context);

    Widget block(double width, double height, {double radius = 8}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment(-1 + animation.value * 2, 0),
          end: Alignment(animation.value * 2, 0),
          colors: [baseColor, highlightColor, baseColor],
        ),
      ),
    );

    return Semantics(
      label: 'Loading rooms',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (var i = 0; i < 3; i++)
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    color: PgTheme.cardBg(context),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              block(60, 60, radius: 10),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  block(80, 20),
                                  const SizedBox(height: 10),
                                  block(170, 14),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (var n = 0; n < 4; n++) ...[
                                block(34, 40, radius: 6),
                                const SizedBox(width: 8),
                              ],
                              const Spacer(),
                              block(40, 40, radius: 20),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              block(110, 28, radius: 14),
                              const SizedBox(width: 8),
                              block(90, 28, radius: 14),
                            ],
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
}
