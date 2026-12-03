import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/components/common.dart';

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

class PropertyFoodMenu extends ConsumerWidget {
  const PropertyFoodMenu({super.key, required this.propertyId});
  final String propertyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = _mealSchedule(propertyId);
    final canEdit = ref.watch(_canEdit).asData?.value == true;
    return PgAsync(
      value: ref.watch(provider),
      retry: () => ref.invalidate(provider),
      data: (data) => ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
        itemCount: _days.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return ListTile(
              contentPadding: const EdgeInsets.only(bottom: 8),
              title: Text(
                'Weekly menu',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              subtitle: const Text('Breakfast, lunch and dinner'),
              trailing: canEdit
                  ? TextButton(
                      onPressed: () async {
                        final saved = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          showDragHandle: true,
                          builder: (_) => _MenuEditor(
                            propertyId: propertyId,
                            schedule: data,
                          ),
                        );
                        if (context.mounted && saved == true) {
                          ref.invalidate(provider);
                        }
                      },
                      child: const Text('Edit menu'),
                    )
                  : null,
            );
          }

          final day = data.days[index - 1];
          return PgCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              title: Text(_days[index - 1]),
              subtitle: day.values.every((value) => value.isEmpty)
                  ? const Text('No meals planned')
                  : null,
              children: [
                for (final meal in _meals.entries)
                  ListTile(
                    title: Text(meal.value),
                    subtitle: Text(
                      day[meal.key]?.isNotEmpty == true ? day[meal.key]! : '—',
                    ),
                  ),
              ],
            ),
          );
        },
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
