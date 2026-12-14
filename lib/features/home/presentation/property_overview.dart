import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../money/money_data.dart' show moneyAmount;
import 'home_actions.dart';

class PropertyOverview extends ConsumerWidget {
  const PropertyOverview({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedPropertyProvider);
    final provider = homeReportProvider(
      selected == null ? HomeReport.overview : HomeReport.portfolio,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 18),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Property Overview',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  HomeViewAll(() => context.push('/properties/select')),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PgAsync(
              value: ref.watch(provider),
              retry: () => ref.invalidate(provider),
              data: (data) {
                final items = (data['properties'] as List? ?? [])
                    .whereType<Map>()
                    .toList();
                if (items.isEmpty) {
                  return TextButton(
                    onPressed: () => context.push('/properties/new'),
                    child: const Text('Add property'),
                  );
                }
                final month = DateFormat.MMMM('en_US')
                    .format(DateTime(2000, data['period']['month'] as int));
                return LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 14,
                      children: [
                        for (final item in items)
                          SizedBox(
                            width: items.length == 1
                                ? box.maxWidth - 30
                                : box.maxWidth * .81,
                            child: _PropertyCard(
                              item,
                              month,
                              selected == item['id'],
                              () => ref
                                  .read(selectedPropertyProvider.notifier)
                                  .select(
                                    selected == item['id']
                                        ? null
                                        : item['id'] as String,
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PropertyCard extends StatelessWidget {
  const _PropertyCard(this.item, this.month, this.selected, this.onTap);
  final Map item;
  final String month;
  final bool selected;
  final VoidCallback onTap;
  String money(String field) {
    final n = item[field] as num;
    return n.abs() < 100000
        ? moneyAmount(n)
        : '₹${NumberFormat.compact(locale: "en_US").format(n / 100)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final code = item['code'] as String;
    final used = item['occupiedBeds'] as int, total = item['totalBeds'] as int;
    return Semantics(
      selected: selected,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? c.primary : c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['name'] as String,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'PgInfo ID · $code',
                        style: t.bodyMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy property ID',
                      icon: const Icon(Icons.copy_outlined, size: 17),
                      onPressed: () async {
                        try {
                          await Clipboard.setData(ClipboardData(text: code));
                          if (context.mounted) {
                            showSuccess(context, 'Property ID copied');
                          }
                        } catch (_) {
                          if (context.mounted) {
                            showError(context, 'Could not copy property ID');
                          }
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Occupied Beds', style: t.bodySmall),
                          ),
                          Text(
                            '$used/$total',
                            style: t.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      LinearProgressIndicator(
                        value: total == 0 ? 0 : (used / total).clamp(0, 1),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xff19be92),
                        backgroundColor: c.outlineVariant,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                for (final (label, value, icon, color) in [
                  (
                    'Active Tenants',
                    '${item["activeTenants"]}',
                    Icons.people_outline,
                    Colors.purpleAccent,
                  ),
                  (
                    'Under Eviction',
                    '${item["underEvictionCount"]}',
                    Icons.schedule,
                    Colors.deepOrange,
                  ),
                  (
                    'Current Bookings',
                    '${item["currentBookings"]}',
                    Icons.group_outlined,
                    Colors.amber,
                  ),
                  (
                    'Pending Dues',
                    money('pendingDuesPaise'),
                    Icons.warning_amber_rounded,
                    Colors.red,
                  ),
                  (
                    "$month's Collection",
                    money('monthCollectedPaise'),
                    Icons.currency_rupee,
                    Colors.green,
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: color,
                          child: Icon(icon, size: 15, color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(label, style: t.bodySmall)),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .28,
                          ),
                          child: Text(
                            value,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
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
