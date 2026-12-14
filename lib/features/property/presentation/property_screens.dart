import 'package:mobile/shared/components/pg_toast.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/screen_swipe.dart';
import '../../../shared/models/models.dart';

class PropertyScreen extends ConsumerStatefulWidget {
  const PropertyScreen({super.key});
  @override
  ConsumerState<PropertyScreen> createState() => _PropertyState();
}

class _PropertyState extends ConsumerState<PropertyScreen> {
  String search = '';
  @override
  Widget build(BuildContext context) {
    final propertyId = ref.watch(selectedPropertyProvider);
    final roomValue = ref.watch(roomsProvider);
    final filters = ref.watch(roomFilterProvider);
    return Scaffold(
      appBar: const PgHeader(title: 'Rooms', showLogo: true),
      floatingActionButton: propertyId == null
          ? null
          : FloatingActionButton(
              onPressed: () => context.push('/rooms/new'),
              child: const Icon(Icons.add),
            ),
      body: propertyId == null
          ? Center(
              child: FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go to Home to select a property'),
              ),
            )
          : RefreshIndicator(
              color: PgTheme.brand,
              onRefresh: () async {
                await Future.wait([
                  ref.read(roomsProvider.notifier).refresh(),
                  ref.refresh(propertiesProvider.future),
                ]);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  SearchField(
                    hint: 'Search rooms',
                    onChanged: (v) => setState(() => search = v),
                    trailing: IconButton(
                      onPressed: () => context.push('/rooms/filter'),
                      icon: const Icon(Icons.tune),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          label: 'View analytics dashboard',
                          value: 'Insights',
                          icon: Icons.auto_graph,
                          onTap: () => context.push('/analytics'),
                        ),
                      ),
                      Expanded(
                        child: PgAsync(
                          value: roomValue,
                          retry: () => ref.invalidate(roomsProvider),
                          data: (rooms) => MetricCard(
                            label: 'Total rooms',
                            value: '${rooms.length}',
                            icon: Icons.meeting_room_outlined,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PgAsync(
                    value: roomValue,
                    retry: () => ref.invalidate(roomsProvider),
                    data: (rooms) {
                      const sharingOptions = {
                        'SINGLE',
                        'DOUBLE',
                        'TRIPLE',
                        'FOUR_SHARING',
                        'FIVE_SHARING',
                        'SIX_SHARING',
                      };
                      const statusOptions = {
                        'AVAILABLE',
                        'OCCUPIED',
                        'PARTIALLY_OCCUPIED',
                        'UNDER_MAINTENANCE',
                      };
                      const genderOptions = {'MALE', 'FEMALE', 'UNISEX'};
                      const vacancyOptions = {
                        'VACANT_BEDS',
                        'NO_VACANCY',
                        'PUBLISHED',
                      };
                      final sharing = filters.intersection(sharingOptions);
                      final statuses = filters.intersection(statusOptions);
                      final genders = filters.intersection(genderOptions);
                      final vacancy = filters.intersection(vacancyOptions);
                      final visible = rooms
                          .where(
                            (r) =>
                                r.roomNumber.toLowerCase().contains(
                                  search.toLowerCase(),
                                ) &&
                                (sharing.isEmpty ||
                                    sharing.contains(r.sharingType)) &&
                                (statuses.isEmpty ||
                                    statuses.contains(r.status)) &&
                                (genders.isEmpty ||
                                    genders.contains(r.gender)) &&
                                (vacancy.isEmpty ||
                                    (vacancy.contains('VACANT_BEDS') &&
                                        r.beds.any(
                                          (bed) => bed.status == 'AVAILABLE',
                                        )) ||
                                    (vacancy.contains('NO_VACANCY') &&
                                        r.beds.isNotEmpty &&
                                        r.beds.every(
                                          (bed) => bed.status != 'AVAILABLE',
                                        )) ||
                                    (vacancy.contains('PUBLISHED') &&
                                        r.isPublished)),
                          )
                          .toList();
                      if (visible.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: Text(
                              'No rooms match your search or filters',
                            ),
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${visible.length} rooms',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (final room in visible) _RoomCard(room),
                          if (ref.read(roomsProvider.notifier).hasMore)
                            Center(
                              child: TextButton(
                                onPressed: () =>
                                    ref.read(roomsProvider.notifier).loadMore(),
                                child: const Text('Load more rooms'),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard(this.room);
  final Room room;
  @override
  Widget build(BuildContext context) {
    final occupied = room.beds.where((b) => b.status == 'OCCUPIED').length;
    return PgCard(
      onTap: () => context.push('/rooms/${room.id}'),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: room.images.isEmpty
                      ? ColoredBox(
                          color: PgTheme.subtleHeaderBg(context),
                          child: const Icon(
                            Icons.bed_outlined,
                            color: Color(0xff2563eb),
                          ),
                        )
                      : Image.network(
                          room.images.first,
                          cacheWidth: 240,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: PgTheme.subtleHeaderBg(context),
                            child: const Icon(
                              Icons.bed_outlined,
                              color: Color(0xff2563eb),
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
                      'Room ${room.roomNumber}',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${rupees(room.rentAmount)}/bed • ${room.sharingType.replaceAll('_', ' ')}',
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              Text('$occupied occupied'),
              const SizedBox(width: 16),
              Text(
                room.isDisabledForRent
                    ? 'Rent disabled'
                    : '${room.beds.where(room.canAssignBed).length} vacant',
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: room.canAssignTenant
                    ? () => context.push('/tenants/new?roomId=${room.id}')
                    : null,
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Add tenant'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PropertySelectScreen extends ConsumerStatefulWidget {
  const PropertySelectScreen({super.key});

  @override
  ConsumerState<PropertySelectScreen> createState() => _PropertySelectState();
}

class _PropertySelectState extends ConsumerState<PropertySelectScreen> {
  String query = '';
  int page = 1;
  Timer? searchTimer;
  bool selecting = false;

  @override
  void dispose() {
    searchTimer?.cancel();
    super.dispose();
  }

  void search(String text) {
    searchTimer?.cancel();
    searchTimer = Timer(const Duration(milliseconds: 275), () {
      final term = text.trim();
      if (term != query) {
        setState(() {
          query = term;
          page = 1;
        });
      }
    });
  }

  void close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Future<void> select(String? id) async {
    if (selecting) return;
    setState(() => selecting = true);
    try {
      await ref.read(selectedPropertyProvider.notifier).select(id);
      if (!mounted) return;
      ref.read(roomFilterProvider.notifier).clear();
      ref.read(roomSearchProvider.notifier).set('');
      ref.read(roomFloorProvider.notifier).set(null);
      close();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => selecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = propertyPickerProvider((search: query, page: page));
    final selected = ref.watch(selectedPropertyProvider);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const PgHeader(title: 'Select property'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: selecting ? null : () => context.push('/properties/new'),
        icon: const Icon(Icons.add),
        label: const Text('New property'),
      ),
      body: ScreenSwipe(
        onLeft: () async {
          if (!selecting) close();
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Material(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your properties',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: scheme.onPrimaryContainer),
                          ),
                          const SizedBox(height: 12),
                          SearchField(
                            hint: 'Search by name or city',
                            onChanged: search,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PgCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      selected: selected == null,
                      leading: const Icon(Icons.domain_outlined),
                      title: const Text('All properties'),
                      trailing: selected == null
                          ? const Icon(Icons.check_circle)
                          : null,
                      onTap: selecting ? null : () => select(null),
                    ),
                  ),
                ),
                Expanded(
                  child: PgAsync(
                    value: ref.watch(provider),
                    retry: () => ref.invalidate(provider),
                    placeholder: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (var i = 0; i < 4; i++)
                          const PgCard(child: PgSkeleton(height: 52)),
                      ],
                    ),
                    data: (results) {
                      final items = results.items;
                      if (items.isEmpty && page == 1) {
                        return Center(
                          child: Text(
                            query.isEmpty
                                ? 'Add your first property to get started.'
                                : 'No properties match your search.',
                          ),
                        );
                      }
                      return ListView.builder(
                        key: ValueKey((query, page)),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: items.length + 1,
                        itemBuilder: (context, index) {
                          if (index == items.length) {
                            if (page == 1 && !results.hasMore) {
                              return const SizedBox.shrink();
                            }
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton(
                                  onPressed: page > 1 && !selecting
                                      ? () => setState(() => page--)
                                      : null,
                                  child: const Text('Previous'),
                                ),
                                Text('Page $page'),
                                TextButton(
                                  onPressed: results.hasMore && !selecting
                                      ? () => setState(() => page++)
                                      : null,
                                  child: const Text('Next'),
                                ),
                              ],
                            );
                          }
                          final property = items[index];
                          final active = property.id == selected;
                          return PgCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              selected: active,
                              selectedTileColor: scheme.primaryContainer,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              enabled: !selecting,
                              leading: CircleAvatar(
                                backgroundColor: scheme.primaryContainer,
                                foregroundColor: scheme.onPrimaryContainer,
                                child: const Icon(Icons.apartment_outlined),
                              ),
                              title: Text(property.name),
                              subtitle: Text(
                                [
                                  property.type.replaceAll('_', ' '),
                                  if (property.city?.isNotEmpty == true)
                                    property.city!,
                                ].join(' · '),
                              ),
                              trailing: Icon(
                                active
                                    ? Icons.check_circle
                                    : Icons.chevron_right,
                              ),
                              onTap: () => select(property.id),
                            ),
                          );
                        },
                      );
                    },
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

class PropertyFormScreen extends ConsumerStatefulWidget {
  const PropertyFormScreen({super.key});
  @override
  ConsumerState<PropertyFormScreen> createState() => _PropertyFormState();
}

class _PropertyFormState extends ConsumerState<PropertyFormScreen> {
  final form = GlobalKey<FormState>();
  final fields = {
    for (final key in [
      'name',
      'ownerName',
      'addressLine1',
      'city',
      'state',
      'pincode',
      'contactPhone',
      'contactEmail',
    ])
      key: TextEditingController(),
  };
  String type = 'PG';
  bool busy = false;
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      final body = <String, dynamic>{
        'type': type,
        for (final key in fields.keys)
          if (fields[key]!.text.trim().isNotEmpty)
            key: fields[key]!.text.trim(),
      };
      final property = await ref
          .read(operationsViewModelProvider)
          .createProperty(body);
      if (!mounted) return;
      ref.invalidate(propertiesProvider);
      ref.invalidate(propertyPickerProvider);
      ref.invalidate(roomsProvider);
      ref.invalidate(dashboardProvider);
      try {
        await ref.read(selectedPropertyProvider.notifier).select(property.id);
      } catch (_) {
        if (!mounted) return;
        context.go('/home');
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.success, content: Text('Property added. Select it from Home.')),
        );
        return;
      }
      if (mounted) context.go('/property');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locations =
        ref.watch(propertyLocationsProvider).asData?.value ??
        const <String, List<String>>{};
    return Scaffold(
      appBar: const PgHeader(title: 'Add property'),
      body: Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgField(
                'Property name',
                controller: fields['name'],
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Enter at least 2 characters'
                    : null,
              ),
              PgField(
                'Owner name',
                controller: fields['ownerName'],
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Enter at least 2 characters'
                    : null,
              ),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Property type'),
                items:
                    [
                          'PG',
                          'HOSTEL',
                          'CO_LIVING',
                          'FLAT',
                          'APARTMENT',
                          'RK',
                          'OTHER',
                        ]
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(v.replaceAll('_', ' ')),
                          ),
                        )
                        .toList(),
                onChanged: (v) => setState(() => type = v!),
              ),
              const SizedBox(height: 12),
              PgField(
                'Address',
                controller: fields['addressLine1'],
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Enter at least 3 characters'
                    : null,
              ),
              ValueListenableBuilder(
                valueListenable: fields['state']!,
                builder: (context, state, _) {
                  final region = locations.keys
                      .where(
                        (key) =>
                            key.toLowerCase() ==
                            state.text.trim().toLowerCase(),
                      )
                      .firstOrNull;
                  return Column(
                    children: [
                      _PropertyLocationField(
                        label: 'State or union territory',
                        controller: fields['state']!,
                        options: locations.keys.toList(),
                        enabled: !busy,
                      ),
                      _PropertyLocationField(
                        label: 'City',
                        controller: fields['city']!,
                        options: region == null
                            ? (locations.values
                                  .expand((cities) => cities)
                                  .toList()
                                ..sort())
                            : locations[region]!,
                        enabled: !busy,
                      ),
                    ],
                  );
                },
              ),
              PgField(
                'Pincode',
                controller: fields['pincode'],
                keyboardType: TextInputType.number,
                validator: (v) =>
                    RegExp(r'^[1-9][0-9]{5}$').hasMatch((v ?? '').trim())
                    ? null
                    : 'Enter a 6-digit pincode',
              ),
              PgField(
                'Contact phone',
                controller: fields['contactPhone'],
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? null
                    : mobileValidator(v.trim()),
              ),
              PgField(
                'Contact email',
                controller: fields['contactEmail'],
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return null;
                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)
                      ? null
                      : 'Enter a valid email address';
                },
              ),
              FilledButton(
                onPressed: busy ? null : save,
                child: Text(busy ? 'Saving…' : 'Add property'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PropertyLocationField extends StatelessWidget {
  const _PropertyLocationField({
    required this.label,
    required this.controller,
    required this.options,
    required this.enabled,
  });

  final String label;
  final TextEditingController controller;
  final List<String> options;
  final bool enabled;

  Future<void> pick(BuildContext context) async {
    var search = '';
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final matching = options
              .where((name) => name.toLowerCase().contains(search))
              .toList();
          return SafeArea(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .47,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SearchField(
                        hint: 'Search ${label.toLowerCase()}',
                        onChanged: (value) => setSheetState(
                          () => search = value.trim().toLowerCase(),
                        ),
                      ),
                    ),
                    Expanded(
                      child: matching.isEmpty
                          ? const Center(
                              child: Text(
                                'No matches. You can enter a place directly.',
                              ),
                            )
                          : ListView.builder(
                              itemCount: matching.length,
                              itemBuilder: (context, index) => ListTile(
                                title: Text(matching[index]),
                                onTap: () =>
                                    Navigator.pop(context, matching[index]),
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
    if (context.mounted && value != null) controller.text = value;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      enabled: enabled,
      controller: controller,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: options.isEmpty
            ? null
            : IconButton(
                tooltip: 'Choose ${label.toLowerCase()}',
                onPressed: enabled ? () => pick(context) : null,
                icon: const Icon(Icons.expand_more),
              ),
      ),
      validator: (value) => (value?.trim().length ?? 0) < 2
          ? 'Enter ${label.toLowerCase()}'
          : null,
    ),
  );
}

class RoomFilterScreen extends ConsumerStatefulWidget {
  const RoomFilterScreen({super.key});
  @override
  ConsumerState<RoomFilterScreen> createState() => _RoomFilterState();
}

class _RoomFilterState extends ConsumerState<RoomFilterScreen> {
  String search = '';
  late final Set<String> selected;
  late final TextEditingController floor;

  @override
  void initState() {
    super.initState();
    selected = {...ref.read(roomFilterProvider)};
    floor = TextEditingController(text: ref.read(roomFloorProvider));
  }

  @override
  void dispose() {
    floor.dispose();
    super.dispose();
  }

  void toggle(String option) {
    setState(() {
      if (selected.remove(option)) return;
      if (option == 'VACANT_BEDS') selected.remove('NO_VACANCY');
      if (option == 'NO_VACANCY') selected.remove('VACANT_BEDS');
      if (option == 'PUBLISHED') selected.remove('UNPUBLISHED');
      if (option == 'UNPUBLISHED') selected.remove('PUBLISHED');
      selected.add(option);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PgHeader(title: 'Room filter'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchField(
              hint: 'Search filters',
              onChanged: (v) => setState(() => search = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: floor,
                    maxLength: 30,
                    decoration: const InputDecoration(
                      labelText: 'Floor',
                      hintText: '0 for ground, or Basement',
                    ),
                  ),
                ),
                for (final entry in roomFilterGroups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      entry.key,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  for (final option in entry.value)
                    if (option.toLowerCase().contains(search.toLowerCase()))
                      CheckboxListTile(
                        title: Text(option.replaceAll('_', ' ')),
                        value: selected.contains(option),
                        onChanged: (_) => toggle(option),
                      ),
                ],
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        selected.clear();
                        floor.clear();
                      }),
                      child: const Text('Clear all'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        ref.read(roomFilterProvider.notifier).set(selected);
                        final value = floor.text.trim();
                        ref
                            .read(roomFloorProvider.notifier)
                            .set(value.isEmpty ? null : value);
                        context.pop();
                      },
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RoomFormScreen extends ConsumerStatefulWidget {
  const RoomFormScreen({super.key});
  @override
  ConsumerState<RoomFormScreen> createState() => _RoomFormState();
}

class _RoomFormState extends ConsumerState<RoomFormScreen> {
  final form = GlobalKey<FormState>();
  final number = TextEditingController(),
      floor = TextEditingController(),
      rent = TextEditingController(),
      beds = TextEditingController(text: '1'),
      amenities = TextEditingController(),
      description = TextEditingController();
  String sharing = 'SINGLE';
  String gender = 'UNISEX';
  bool busy = false;
  @override
  void dispose() {
    number.dispose();
    floor.dispose();
    rent.dispose();
    beds.dispose();
    amenities.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final id = ref.read(selectedPropertyProvider);
    if (id == null) return;
    setState(() => busy = true);
    try {
      await ref.read(operationsViewModelProvider).createRoom(id, {
        'roomNumber': number.text.trim(),
        'floor': floor.text.trim().isEmpty ? '0' : floor.text.trim(),
        'sharingType': sharing,
        'rentAmount': parseRupees(rent.text),
        'initialBedCount': int.parse(beds.text),
        'gender': gender,
        'amenities': amenities.text
            .split(',')
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList(),
        if (description.text.trim().isNotEmpty)
          'description': description.text.trim(),
      });
      ref.invalidate(roomsProvider);
      if (mounted) {
        ref.invalidate(dashboardProvider);
        showSuccess(context, 'Room added');
        context.pop();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const PgHeader(title: 'Add room'),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PgField('Room number', controller: number, validator: requiredText),
          PgField('Floor', controller: floor),
          DropdownButtonFormField<String>(
            initialValue: sharing,
            decoration: const InputDecoration(labelText: 'Sharing type'),
            items:
                [
                      'SINGLE',
                      'DOUBLE',
                      'TRIPLE',
                      'FOUR_SHARING',
                      'FIVE_SHARING',
                      'SIX_SHARING',
                    ]
                    .map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(v.replaceAll('_', ' ')),
                      ),
                    )
                    .toList(),
            onChanged: (v) => setState(() => sharing = v!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: gender,
            decoration: const InputDecoration(labelText: 'Gender preference'),
            items: ['UNISEX', 'MALE', 'FEMALE']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) => setState(() => gender = value!),
          ),
          const SizedBox(height: 12),
          PgField(
            'Monthly rent per bed (₹)',
            controller: rent,
            keyboardType: TextInputType.number,
            validator: (v) =>
                (tryParseRupees(v) ?? 0) > 0 ? null : 'Enter a positive amount',
          ),
          PgField(
            'Number of beds',
            controller: beds,
            keyboardType: TextInputType.number,
            validator: (v) =>
                (int.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter bed count',
          ),
          PgField('Amenities (comma separated)', controller: amenities),
          PgField('Description', controller: description, maxLines: 3),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Saving…' : 'Add room'),
          ),
        ],
      ),
    ),
  );
}

class RoomDetailScreen extends ConsumerWidget {
  const RoomDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => PgAsync(
    value: ref.watch(roomProvider(id)),
    retry: () => ref.invalidate(roomProvider(id)),
    data: (room) => DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Room ${room.roomNumber}'),
              if (room.property != null)
                Text(
                  room.property!.name,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Colors.white.withValues(alpha: 0.85),
                  ),
                ),
            ],
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Tenants'),
              Tab(text: 'Details'),
              Tab(text: 'Activity'),
            ],
            isScrollable: true,
          ),
        ),
        body: TabBarView(
          children: [
            Consumer(
              builder: (context, ref, _) {
                final provider = pagedListProvider(
                  PagedQuery(
                    path: '/residents',
                    filterName: 'roomId',
                    filterValue: id,
                  ),
                );
                return PgAsync(
                  value: ref.watch(provider),
                  retry: () => ref.invalidate(provider),
                  data: (items) {
                    final tenants = items.map(Resident.fromJson);
                    return ListView(
                      children: [
                        for (final person in tenants)
                          ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                            title: Text(
                              '${person.firstName} ${person.lastName ?? ''}',
                            ),
                            subtitle: Text(rupees(person.monthlyRent)),
                            onTap: () => context.push('/tenants/${person.id}'),
                          ),
                        if (tenants.isEmpty)
                          const ListTile(
                            title: Text('No tenants in this room'),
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
                            child: const Text('Load more tenants'),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MetricCard(
                  label: 'Monthly rent',
                  value: rupees(room.rentAmount),
                ),
                ListTile(
                  title: Text(
                    'Sharing: ${room.sharingType.replaceAll('_', ' ')}',
                  ),
                ),
                ListTile(title: Text('Status: ${room.status}')),
                for (final bed in room.beds)
                  ListTile(
                    leading: const Icon(Icons.bed_outlined),
                    title: Text('Bed ${bed.bedNumber}'),
                    subtitle: Text(bed.status),
                  ),
              ],
            ),
            _RoomActivity(id),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: room.canAssignTenant
              ? () => context.push('/tenants/new?roomId=${room.id}')
              : null,
          icon: const Icon(Icons.person_add),
          label: const Text('Add tenant'),
        ),
      ),
    ),
  );
}

class _RoomActivity extends ConsumerWidget {
  const _RoomActivity(this.roomId);
  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PgAsync(
    value: ref.watch(activityProvider((entityType: 'Room', entityId: roomId))),
    data: (events) {
      if (events.isEmpty) {
        return const Center(child: Text('No activity recorded yet'));
      }
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: events.length,
        itemBuilder: (context, index) {
          final event = events[index];
          return PgCard(
            child: ListTile(
              leading: const Icon(Icons.history),
              title: Text('${event['action']}'.replaceAll('.', ' ')),
              subtitle: Text('${event['createdAt']}'),
            ),
          );
        },
      );
    },
  );
}
