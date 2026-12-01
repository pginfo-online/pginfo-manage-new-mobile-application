import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../../shared/models/models.dart';
import 'property_screens.dart';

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
    final rooms = ref.watch(roomsProvider);
    final properties =
        ref.watch(propertiesProvider).asData?.value ?? <Property>[];
    final property = properties.where((p) => p.id == propertyId).firstOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: const PgHeader(
          showProperty: true,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Room'),
              Tab(text: 'Listing'),
              Tab(text: 'Complaint'),
              Tab(text: 'Food'),
            ],
          ),
        ),
        floatingActionButton: propertyId == null
            ? null
            : FloatingActionButton(
                backgroundColor: PgTheme.blue,
                foregroundColor: Colors.white,
                onPressed: () => context.push('/rooms/new'),
                child: const Icon(Icons.add),
              ),
        body: propertyId == null
            ? Center(
                child: FilledButton(
                  onPressed: () => context.push('/properties/select'),
                  child: const Text('Select a property'),
                ),
              )
            : TabBarView(
                children: [
                  _roomTab(propertyId, property, rooms),
                  _listingTab(propertyId),
                  _complaintTab(propertyId),
                  Center(
                    child: Text(
                      'No food service data is available for this property.',
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _roomTab(
    String propertyId,
    Property? property,
    AsyncValue<List<Room>> roomValue,
  ) {
    final floor = ref.watch(roomFloorProvider);
    final filters = ref.watch(roomFilterProvider);
    final rooms = roomValue.asData?.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final visible =
        rooms
            ?.where(
              (room) =>
                  (!filters.contains('VACANT_BEDS') ||
                      room.beds.any(room.canAssignBed)) &&
                  (!filters.contains('NO_VACANCY') ||
                      !room.beds.any(room.canAssignBed)) &&
                  (!filters.contains('PUBLISHED') || room.isPublished) &&
                  (!filters.any(
                        (f) => const [
                          'AVAILABLE',
                          'OCCUPIED',
                          'PARTIALLY_OCCUPIED',
                          'UNDER_MAINTENANCE',
                        ].contains(f),
                      ) ||
                      filters.contains(room.status)) &&
                  (!filters.contains('MALE') &&
                          !filters.contains('FEMALE') &&
                          !filters.contains('UNISEX') ||
                      filters.contains(room.gender)) &&
                  (!filters.any(
                        (f) =>
                            f.endsWith('_SHARING') ||
                            ['SINGLE', 'DOUBLE', 'TRIPLE'].contains(f),
                      ) ||
                      filters.contains(room.sharingType)),
            )
            .toList() ??
        <Room>[];

    return RefreshIndicator(
      color: PgTheme.blue,
      onRefresh: () async {
        await Future.wait([
          ref.read(roomsProvider.notifier).refresh(),
          ref.refresh(propertiesProvider.future),
        ]);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                onChanged: (value) {
                  searchTimer?.cancel();
                  searchTimer = Timer(const Duration(milliseconds: 300), () {
                    if (mounted) {
                      ref.read(roomSearchProvider.notifier).set(value);
                    }
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search Rooms',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Filter rooms',
                    onPressed: () => context.push('/rooms/filter'),
                    icon: const Icon(Icons.filter_list),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: const Text('Total Rooms'),
              subtitle: Text(property == null ? '…' : '${property.roomCount}'),
              trailing: IconButton(
                tooltip: 'View Analytics Dashboard',
                icon: const Icon(Icons.insights_outlined),
                onPressed: () => context.push('/analytics'),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: const Text('Room'),
                    selected: floor == null,
                    onSelected: (_) =>
                        ref.read(roomFloorProvider.notifier).set(null),
                  ),
                  for (final choice in const [
                    ('Ground', '0'),
                    ('1st', '1'),
                    ('2nd', '2'),
                    ('3rd', '3'),
                    ('Basement', 'Basement'),
                  ]) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(choice.$1),
                      selected: floor == choice.$2,
                      onSelected: (_) =>
                          ref.read(roomFloorProvider.notifier).set(choice.$2),
                    ),
                  ],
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
          if (rooms != null && visible.isEmpty)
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
            itemCount: visible.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: RoomDashboardCard(
                key: ValueKey(visible[index].id),
                room: visible[index],
              ),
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

  Widget _listingTab(String propertyId) => Consumer(
    builder: (context, ref, _) {
      final provider = pagedListProvider(publishedRoomsQuery(propertyId));
      return PgAsync(
        value: ref.watch(provider),
        retry: () => ref.invalidate(provider),
        placeholder: const SingleChildScrollView(child: PropertyRoomSkeleton()),
        data: (items) => ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            if (index < items.length) {
              final room = Room.fromJson(items[index]);
              return Padding(
                key: ValueKey(room.id),
                padding: const EdgeInsets.only(bottom: 12),
                child: RoomDashboardCard(room: room),
              );
            }
            if (items.isEmpty) {
              return const Center(child: Text('No rooms are published.'));
            }
            if (!ref.read(provider.notifier).hasMore) {
              return const SizedBox.shrink();
            }
            return TextButton(
              onPressed: () async {
                try {
                  await ref.read(provider.notifier).loadMore();
                } catch (error) {
                  if (context.mounted) showError(context, error);
                }
              },
              child: const Text('Load more rooms'),
            );
          },
        ),
      );
    },
  );

  Widget _complaintTab(String id) => Consumer(
    builder: (context, ref, _) {
      final provider = pagedListProvider(
        PagedQuery(path: '/complaints', propertyId: id),
      );
      return PgAsync(
        value: ref.watch(provider),
        placeholder: const Column(
          children: [
            PgCard(child: PgSkeleton(height: 52)),
            PgCard(child: PgSkeleton(height: 52)),
          ],
        ),
        retry: () => ref.invalidate(provider),
        data: (items) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (items.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No complaints for this property.'),
                ),
              ),
            for (final item in items)
              Card(
                color: PgTheme.cardBg(context),
                child: ListTile(
                  onTap: () =>
                      context.push('/action/complaint?id=${item['id']}'),
                  title: Text('${item['description'] ?? 'Complaint'}'),
                  subtitle: Text('${item['status'] ?? ''}'),
                ),
              ),
            if (ref.read(provider.notifier).hasMore)
              TextButton(
                onPressed: () async {
                  try {
                    await ref.read(provider.notifier).loadMore();
                  } catch (error) {
                    if (context.mounted) showError(context, error);
                  }
                },
                child: const Text('Load more complaints'),
              ),
          ],
        ),
      );
    },
  );
}

class RoomDashboardCard extends ConsumerStatefulWidget {
  const RoomDashboardCard({super.key, required this.room});
  final Room room;
  @override
  ConsumerState<RoomDashboardCard> createState() => _RoomDashboardCardState();
}

class _RoomDashboardCardState extends ConsumerState<RoomDashboardCard>
    with SingleTickerProviderStateMixin {
  static const actionWidth = 165.0;
  late final slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  void settle(bool reveal) {
    final target = reveal ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      slide.value = target;
    } else {
      slide.animateTo(target, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    slide.dispose();
    super.dispose();
  }

  bool busy = false;

  Future<void> action({
    bool delete = false,
    bool? disabled,
    bool? published,
  }) async {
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
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => busy = true);
    final room = widget.room;
    final path = '/rooms/${room.id}';
    final container = ProviderScope.containerOf(context);
    final repository = container.read(operationsViewModelProvider);
    final propertyId = container.read(selectedPropertyProvider);
    settle(false);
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
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final vacant = room.beds.where(room.canAssignBed).length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = PgTheme.cardBg(context);
    final secondaryBg = PgTheme.secondaryBg(context);
    final headerBg = PgTheme.subtleHeaderBg(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                color: isDark
                    ? const Color(0xff161926)
                    : const Color(0xfff3f4f8),
                width: actionWidth,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => context.push('/rooms/${room.id}/edit'),
                      child: const Text('Edit Room'),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => action(disabled: !room.isDisabledForRent),
                      child: Text(
                        room.isDisabledForRent
                            ? 'Enable for Rent'
                            : 'Disable for Rent',
                      ),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => action(published: !room.isPublished),
                      child: Text(room.isPublished ? 'Unpublish' : 'Publish'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => action(delete: true),
                      child: const Text(
                        'Delete Room',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: slide,
            builder: (context, child) => Transform.translate(
              offset: Offset(-actionWidth * slide.value, 0),
              child: child,
            ),
            child: GestureDetector(
              onHorizontalDragStart: (_) => slide.stop(),
              onHorizontalDragUpdate: (details) {
                slide.value = (slide.value - details.delta.dx / actionWidth)
                    .clamp(0.0, 1.0);
              },
              onHorizontalDragCancel: () => settle(slide.value >= .5),
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                settle(
                  velocity.abs() >= 250 ? velocity < 0 : slide.value >= .5,
                );
              },
              child: Material(
                color: cardBg,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => showRoomDetailsSheet(context, room.id),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: room.images.isEmpty
                                    ? ColoredBox(
                                        color: headerBg,
                                        child: const Icon(
                                          Icons.bed_outlined,
                                          color: PgTheme.blue,
                                        ),
                                      )
                                    : Image.network(
                                        room.images.first,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => ColoredBox(
                                          color: headerBg,
                                          child: const Icon(
                                            Icons.bed_outlined,
                                            color: PgTheme.blue,
                                          ),
                                        ),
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
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${rupees(room.rentAmount)}/bed · ${room.unitType} · ${room.sharingType.replaceAll('_', ' ')}',
                                    maxLines: 2,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white70
                                          : const Color(0xff4b5563),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.more_vert,
                                color: PgTheme.blue,
                              ),
                              onPressed: () => settle(slide.value < .5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          for (final bed in room.beds.take(5))
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                onTap: () => showRoomDetailsSheet(
                                  context,
                                  room.id,
                                  selectedBedId: bed.id,
                                ),
                                child: Container(
                                  width: 34,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: room.canAssignBed(bed)
                                        ? PgTheme.availableBedBg(context)
                                        : PgTheme.occupiedBedBg(context),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Icon(
                                    Icons.bed,
                                    size: 20,
                                    color: room.canAssignBed(bed)
                                        ? PgTheme.availableBedFg(context)
                                        : PgTheme.occupiedBedFg(context),
                                  ),
                                ),
                              ),
                            ),
                          const Spacer(),
                          IconButton.filled(
                            tooltip: 'Add tenant',
                            onPressed: room.canAssignTenant
                                ? () => context.push(
                                    '/tenants/new?roomId=${room.id}',
                                  )
                                : null,
                            icon: const Icon(Icons.person_add_alt_1),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      color: secondaryBg,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Chip(
                            label: Text(
                              '$vacant bed${vacant == 1 ? '' : 's'} vacant',
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (room.isDisabledForRent)
                            const Chip(label: Text('Rent disabled')),
                          const Spacer(),
                          InkWell(
                            onTap: () => showRoomDetailsSheet(context, room.id),
                            child: const Icon(Icons.chevron_right),
                          ),
                        ],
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
                                      child: const Icon(
                                        Icons.bed,
                                        size: 50,
                                        color: PgTheme.blue,
                                      ),
                                    )
                                  : Image.network(
                                      room.images.first,
                                      fit: BoxFit.cover,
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
                                  style: const TextStyle(
                                    color: PgTheme.blue,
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
