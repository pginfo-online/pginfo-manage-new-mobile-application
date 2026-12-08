import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/tab_scaffold.dart';

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _meals = {'breakfast': 'Breakfast', 'lunch': 'Lunch', 'dinner': 'Dinner'};
typedef _MealSchedule = ({int version, List<Map<String, String>> days});

String _path(String id) => '/properties/$id/meal-schedule';

final _mealSchedule = FutureProvider.autoDispose.family<_MealSchedule, String>((
  ref,
  id,
) async {
  ref.watch(sessionProvider.select((session) => session.value?.scope));
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  final data =
      await ref.watch(apiClientProvider).get(_path(id), cancelToken: cancel)
          as Map;
  return (
    version: data['version'] as int,
    days: (data['days'] as List)
        .map((day) => Map<String, String>.from(day as Map))
        .toList(),
  );
});

final _canEdit = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(sessionProvider.select((session) => session.value?.scope));
  final token = await ref.watch(storageProvider).read(key: 'accessToken');
  return const {
    'OWNER',
    'ADMIN',
    'MANAGER',
  }.contains(readAccessTokenClaims(token)?['orgRole']);
});

class PropertyFoodMenu extends ConsumerStatefulWidget {
  const PropertyFoodMenu({super.key, required this.propertyId});
  final String propertyId;

  @override
  ConsumerState<PropertyFoodMenu> createState() => _PropertyFoodMenuState();
}

class _PropertyFoodMenuState extends ConsumerState<PropertyFoodMenu> {
  String _search = '';
  Map<String, String> _filters = {};

  Future<void> _filter() async {
    final values = await openPgFilters(
      context,
      title: 'Filter menu',
      values: _filters,
      groups: {
        'day': (title: 'Day', options: {for (final day in _days) day: day}),
        'meal': (title: 'Meal', options: _meals),
      },
    );
    if (mounted && values != null) setState(() => _filters = values);
  }

  Future<void> _edit(_MealSchedule schedule) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          _MenuEditor(propertyId: widget.propertyId, schedule: schedule),
    );
    if (mounted && saved == true) {
      ref.invalidate(_mealSchedule(widget.propertyId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _mealSchedule(widget.propertyId);
    final canEdit = ref.watch(_canEdit).asData?.value == true;
    final mealType = _filters['meal'];
    final dayFilter = _filters['day'];
    return RefreshIndicator(
      onRefresh: () async {
        await ref.refresh(provider.future).then<void>((_) {});
      },
      child: ListView(
        key: const PageStorageKey('property-food'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          SearchField(
            hint: 'Search meals or days',
            onChanged: (value) =>
                setState(() => _search = value.trim().toLowerCase()),
            trailing: PgFilterButton(
              label: 'Filter menu',
              active: _filters.isNotEmpty,
              onPressed: _filter,
            ),
          ),
          const SizedBox(height: 8),
          PgAsync(
            value: ref.watch(provider),
            retry: () => ref.invalidate(provider),
            placeholder: const PgSkeleton(height: 72),
            data: (data) {
              final days = [
                for (final (index, day) in data.days.indexed)
                  if (index < _days.length &&
                      (dayFilter == null || _days[index] == dayFilter) &&
                      (_search.isEmpty ||
                          _days[index].toLowerCase().contains(_search) ||
                          day.entries.any(
                            (entry) =>
                                (mealType == null || entry.key == mealType) &&
                                entry.value.toLowerCase().contains(_search),
                          )))
                    (_days[index], day),
              ];
              return Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Weekly menu'),
                    trailing: canEdit
                        ? TextButton(
                            onPressed: () => _edit(data),
                            child: const Text('Edit menu'),
                          )
                        : null,
                  ),
                  if (days.isEmpty)
                    const ListTile(title: Text('No meals found')),
                  for (final (label, day) in days)
                    PgCard(
                      key: ValueKey(label),
                      padding: EdgeInsets.zero,
                      child: ExpansionTile(
                        key: PageStorageKey(label),
                        title: Text(label),
                        subtitle: day.values.every((value) => value.isEmpty)
                            ? const Text('No meals planned')
                            : null,
                        children: [
                          for (final meal in _meals.entries)
                            if (mealType == null || meal.key == mealType)
                              ListTile(
                                title: Text(meal.value),
                                subtitle: Text(
                                  day[meal.key]?.isNotEmpty == true
                                      ? day[meal.key]!
                                      : '—',
                                ),
                              ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MenuEditor extends ConsumerStatefulWidget {
  const _MenuEditor({required this.propertyId, required this.schedule});
  final String propertyId;
  final _MealSchedule schedule;

  @override
  ConsumerState<_MenuEditor> createState() => _MenuEditorState();
}

class _MenuEditorState extends ConsumerState<_MenuEditor> {
  late final fields = [
    for (final day in widget.schedule.days)
      {
        for (final key in _meals.keys)
          key: TextEditingController(text: day[key]),
      },
  ];
  bool busy = false;
  String? error;
  bool conflict = false;

  @override
  void dispose() {
    for (final day in fields) {
      for (final controller in day.values) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || conflict) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(apiClientProvider).put(_path(widget.propertyId), {
        'version': widget.schedule.version,
        'days': [
          for (final day in fields)
            day.map((key, field) => MapEntry(key, field.text.trim())),
        ],
      });
      if (mounted) Navigator.pop(context, true);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        busy = false;
        conflict = failure.status == 409;
        error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: .92,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          ListTile(
            title: const Text('Edit weekly menu'),
            trailing: conflict
                ? TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Load latest menu'),
                  )
                : FilledButton(
                    onPressed: busy ? null : save,
                    child: Text(busy ? 'Saving…' : 'Save menu'),
                  ),
          ),
          if (error case final message?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _days.length,
              itemBuilder: (_, index) => PgCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _days[index],
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final meal in _meals.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextFormField(
                          enabled: !busy,
                          controller: fields[index][meal.key],
                          maxLength: 240,
                          decoration: InputDecoration(
                            labelText: meal.value,
                            counterText: '',
                          ),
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
  );
}
