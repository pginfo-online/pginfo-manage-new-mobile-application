import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/tab_scaffold.dart';
import '../../tenants/presentation/tenant_screens.dart';
import '../money_data.dart';
import 'money_forms.dart';
import 'money_widgets.dart';

class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key});
  @override
  Widget build(BuildContext context) => const PgTabScaffold(
    title: 'Money',
    labels: ['Dues', 'Collection', 'Expense', 'Report', 'Bank', 'Dues Package'],
    children: [
      MoneyTab(kind: 'dues'),
      MoneyTab(kind: 'collections'),
      MoneyTab(kind: 'expenses'),
      MoneyReportsTab(),
      MoneyTab(kind: 'banks'),
      MoneyTab(kind: 'packages'),
    ],
  );
}

class MoneyTab extends ConsumerStatefulWidget {
  const MoneyTab({super.key, required this.kind});
  final String kind;
  @override
  ConsumerState<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends ConsumerState<MoneyTab>
    with AutomaticKeepAliveClientMixin {
  String search = '';
  Map<String, String> filters = {};
  Timer? debounce;
  @override
  bool get wantKeepAlive => true;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> filter() async {
    final result = await Navigator.of(context, rootNavigator: true)
        .push<Map<String, String>>(
          MaterialPageRoute(
            builder: (_) => MoneyFilterScreen(
              values: filters,
              dues: widget.kind == 'dues',
              packages: widget.kind == 'packages',
              expense: widget.kind == 'expenses',
              collection: widget.kind == 'collections',
            ),
          ),
        );
    if (result != null && mounted) setState(() => filters = result);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final property = ref.watch(selectedPropertyProvider), kind = widget.kind;
    final paths = {
      'packages': '/money/packages',
      'dues': '/money/dues',
      'collections': '/payments',
      'expenses': '/expenses',
      'banks': '/payouts/accounts',
    };
    final query = MoneyQuery(paths[kind]!, {
      'propertyId': ?['packages', 'banks'].contains(kind) ? null : property,
      'search': search,
      for (final filter in filters.entries)
        if (kind != 'collections' || filter.key != 'status')
          filter.key: filter.value,
      if (kind == 'collections')
        'status': ?switch (filters['status']) {
          '' => null,
          final value => value ?? 'CONFIRMED',
        },
    });
    final metrics = <String, String>{
      if (kind == 'dues') ...{
        'allDues': 'All Dues',
        'currentDues': 'Current Dues',
        'monthDues': 'Current Month Dues',
        'unpaidRent': 'Total Unpaid Rent',
      },
      if (kind == 'collections') ...{
        'monthCollection': 'All Collections · Current Month',
        'totalCollection': 'Total Collection',
        'monthDuesCollection': 'Current Month Dues Collection',
        'monthRentCollection': 'Current Month Rent Collection',
        'monthElectricityCollection': 'Current Month Electricity Collection',
        'monthUnattributedCollection': 'Other / Unattributed Collections',
      },
      if (kind == 'expenses') ...{
        'monthExpenses': 'Current Month Total Expenses',
        'activeExpenseCategories': 'Active Expense Categories',
        'salaryExpenses': 'Current Month Salary Expenses',
        'rentExpenses': 'Rent Expenses',
      },
    };
    return Scaffold(
      floatingActionButton: ['packages', 'expenses', 'banks'].contains(kind)
          ? FloatingActionButton(
              heroTag: null,
              tooltip: kind == 'packages'
                  ? 'Add Due Package'
                  : kind == 'expenses'
                  ? 'Add Expense'
                  : 'Add Bank',
              onPressed: () async {
                if (kind == 'banks') {
                  final account = await context.push<MoneyRow>('/action/bank');
                  if (mounted && account != null) {
                    refreshMoney(ref);
                    if (account['cashfreeVendorId'] == null) {
                      await updateCashfreeBank(account);
                    }
                  }
                } else {
                  await openMoneyScreen(
                    context,
                    MoneyEditor(
                      kind: kind == 'packages' ? 'package' : 'expense',
                    ),
                  );
                }
              },
              child: const Icon(Icons.add),
            )
          : null,
      body: MoneyList(
        query: query,
        header: [
          SearchField(
            hint: kind == 'dues'
                ? 'Search tenant, phone or room'
                : 'Search ${kind == 'packages' ? 'due packages' : kind}',
            maxLength: 100,
            trailing: PgFilterButton(
              label: 'Filter ${kind == 'banks' ? 'bank accounts' : kind}',
              active: filters.isNotEmpty,
              onPressed: kind == 'banks' ? bankFilter : filter,
            ),
            onChanged: (v) {
              debounce?.cancel();
              debounce = Timer(const Duration(milliseconds: 300), () {
                if (mounted) setState(() => search = v.trim());
              });
            },
          ),
          if (kind == 'banks')
            OutlinedButton.icon(
              onPressed: () =>
                  openMoneyScreen(context, const _CashfreeCollectionsScreen()),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Cashfree collections and settlements'),
            ),
          if (kind == 'dues')
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () =>
                    openMoneyScreen(context, const MoneyBulkReminderScreen()),
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: const Text('Bulk reminder'),
              ),
            ),
          if (filters.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                InputChip(
                  label: Text('${filters.length} active filter(s)'),
                  onDeleted: () => setState(() => filters = {}),
                ),
              ],
            ),
          const SizedBox(height: 12),
          if (kind == 'collections') ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (status, label) in [
                    ('CONFIRMED', 'Confirmed'),
                    ('PENDING', 'Pending'),
                    ('DISPUTED', 'Disputed'),
                    ('FAILED', 'Failed'),
                    ('REFUNDED', 'Refunded'),
                    ('EXPIRED', 'Expired'),
                    ('', 'All'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: (filters['status'] ?? 'CONFIRMED') == status,
                        onSelected: (_) => setState(
                          () => filters = {...filters, 'status': status},
                        ),
                      ),
                    ),
                ],
              ),
            ),
            MoneyReconciliationBanner(property: property),
          ],
          if (metrics.isNotEmpty)
            MoneyStats(
              property: property,
              labels: metrics,
              amountColor: Theme.of(context).brightness == Brightness.light
                  ? switch (kind) {
                      'dues' => Theme.of(context).colorScheme.error,
                      'collections' => PgTheme.lightCollectionAmount,
                      'expenses' => PgTheme.lightExpenseAmount,
                      _ => null,
                    }
                  : null,
            ),
          const SizedBox(height: 12),
        ],
        item: (row) => switch (kind) {
          'packages' => packageCard(row),
          'dues' => MoneyDueCard(due: row),
          'collections' => collectionCard(row),
          'expenses' => expenseCard(row),
          _ => bankCard(row),
        },
      ),
    );
  }

  Future<void> bankFilter() async {
    final result = await openPgFilters(
      context,
      title: 'Filter bank accounts',
      values: filters,
      groups: const {
        'status': (
          title: 'Account status',
          options: {
            'ACTIVE': 'Active',
            'PENDING': 'Pending',
            'SUSPENDED': 'Suspended',
            'REJECTED': 'Rejected',
          },
        ),
      },
    );
    if (result != null && mounted) setState(() => filters = result);
  }

  Widget packageCard(MoneyRow row) => PgCard(
    onTap: () =>
        openMoneyScreen(context, MoneyEditor(kind: 'package', initial: row)),
    child: Row(
      children: [
        const CircleAvatar(child: Icon(Icons.inventory_2_outlined)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${row['name']}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('${row['category']} · ${row['propertyType']}'),
              Text(
                '${row['billing']} · ${row['isActive'] == true ? 'Active' : 'Disabled'}',
              ),
            ],
          ),
        ),
        Text(moneyAmount(moneyInt(row['amount']))),
        PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'edit') {
              await openMoneyScreen(
                context,
                MoneyEditor(kind: 'package', initial: row),
              );
              return;
            }
            try {
              await ref.read(apiClientProvider).patch(
                '/money/packages/${row['id']}',
                {...row, 'isActive': row['isActive'] != true},
              );
              if (mounted) refreshMoney(ref);
            } catch (e) {
              if (mounted) {
                showError(context, e);
              }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit package')),
            PopupMenuItem(
              value: 'toggle',
              child: Text(
                row['isActive'] == true ? 'Disable package' : 'Enable package',
              ),
            ),
          ],
        ),
      ],
    ),
  );
  Widget collectionCard(MoneyRow row) {
    final resident = {
      ...moneyMap(row['resident']),
      if (row['collectionProperty'] case final String name)
        'property': {'name': name},
    };
    final status = row['status'] ?? 'CONFIRMED';
    final refund = moneyInt(row['gatewayRefundedAmount']);
    return PgCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MoneyRecordTitle(
            icon: Icons.payments_outlined,
            title: moneyName(resident),
            subtitle: moneyRoom(resident),
            amount: moneyAmount(
              moneyInt(row['netAmountPaise'] ?? row['amount']),
            ),
            lightAmountColor: PgTheme.lightCollectionAmount,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_moneyLabel(row['mode'])} · ${_moneyDate(row['collectionDate'])} · ${_moneyLabel(status)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (status == 'CONFIRMED')
                TextButton.icon(
                  onPressed: () =>
                      context.push('/action/receipt?id=${row['id']}'),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Receipt'),
                ),
            ],
          ),
          if (refund > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Refunded ${moneyAmount(refund)}'),
            ),
        ],
      ),
    );
  }

  Widget expenseCard(MoneyRow row) {
    final category = row['category']?['name']?.toString() ?? 'Expense';
    final parties = [
      if (row['paidBy'] case final String name when name.isNotEmpty) 'By $name',
      if (row['paidTo'] case final String name when name.isNotEmpty) 'To $name',
    ];
    return PgCard(
      padding: const EdgeInsets.all(12),
      onTap: () =>
          openMoneyScreen(context, MoneyEditor(kind: 'expense', initial: row)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MoneyRecordTitle(
            icon: moneyExpenseIcon(category),
            title: category,
            subtitle:
                '${_moneyDate(row['expenseDate'])} · ${_moneyLabel(row['paymentMode'])}',
            amount: moneyAmount(moneyInt(row['amount'])),
            lightAmountColor: PgTheme.lightExpenseAmount,
          ),
          if (parties.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 46, top: 4),
              child: Text(
                parties.join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> updateCashfreeBank(MoneyRow row) async {
    final id = row['id'];
    try {
      final api = ref.read(apiClientProvider);
      if (row['cashfreeVendorId'] != null) {
        await api.post('/payouts/accounts/$id/cashfree/refresh', {});
      } else {
        final saved = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _CashfreeBankDialog(
            accountId: '$id',
            isIndividual:
                row['businessType'] == null ||
                row['businessType'] == 'individual',
          ),
        );
        if (saved != true || !mounted) return;
      }
      if (mounted) refreshMoney(ref);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Widget bankCard(MoneyRow row) {
    final vendorStatus = row['cashfreeVendorStatus'] as String?;
    final status =
        vendorStatus?.replaceAll('_', ' ') ?? 'Cashfree setup needed';
    return PgCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              child: Icon(Icons.account_balance_outlined),
            ),
            title: Text('${row['beneficiaryName'] ?? row['businessName']}'),
            subtitle: Text(
              '${row['accountNumberMasked']} · ${row['ifscCode']}\n$status',
            ),
          ),
          TextButton.icon(
            onPressed: () => updateCashfreeBank(row),
            icon: Icon(
              vendorStatus == null ? Icons.account_balance : Icons.refresh,
            ),
            label: Text(
              vendorStatus == null
                  ? 'Set up Cashfree'
                  : 'Refresh Cashfree status',
            ),
          ),
          Text(
            'Property: ${row['property']?['name'] ?? 'Organization default'}',
          ),
          TextButton.icon(
            onPressed: () async {
              final picked = await Navigator.push<MoneyRow>(
                context,
                MaterialPageRoute(
                  builder: (_) => const MoneyPropertyScreen(allowUnlink: true),
                ),
              );
              final selected = picked?['id'] as String?;
              if (selected == null) return;
              try {
                await ref.read(apiClientProvider).patch(
                  '/money/banks/${row['id']}/property',
                  {'propertyId': selected.isEmpty ? null : selected},
                );
                if (mounted) refreshMoney(ref);
              } catch (e) {
                if (mounted) {
                  showError(context, e);
                }
              }
            },
            icon: const Icon(Icons.link),
            label: const Text('Link a Property'),
          ),
        ],
      ),
    );
  }
}

IconData moneyExpenseIcon(String name) => switch (name.toLowerCase()) {
  'salary' || 'salaries' => Icons.badge_outlined,
  'groceries' => Icons.shopping_basket_outlined,
  'emi' || 'loan emi' => Icons.account_balance_outlined,
  'electrical appliances' => Icons.electrical_services,
  'travel & fuel' => Icons.local_gas_station_outlined,
  'cleaning' => Icons.cleaning_services_outlined,
  'maintenance' => Icons.build_outlined,
  'tax' => Icons.receipt_outlined,
  _ => Icons.receipt_long_outlined,
};

class MoneyReconciliationBanner extends ConsumerWidget {
  const MoneyReconciliationBanner({super.key, this.property});
  final String? property;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(
          moneyObjectProvider(
            MoneyQuery('/money/summary', {'propertyId': ?property}),
          ),
        )
        .asData
        ?.value;
    final count = moneyInt(data?['reconciliationCount']);
    if (count == 0) return const SizedBox.shrink();
    return PgCard(
      onTap: () => openMoneyScreen(
        context,
        MoneyReconciliationScreen(property: property),
      ),
      child: ListTile(
        leading: const Icon(Icons.rule),
        title: Text('$count captured payment(s) need review'),
        subtitle: Text(
          '${moneyAmount(moneyInt(data?['reconciliationAmount']))} · Tap to review balance changes',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class MoneyReconciliationScreen extends StatelessWidget {
  const MoneyReconciliationScreen({super.key, this.property});
  final String? property;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment Review')),
    body: MoneyList(
      query: MoneyQuery('/payments', {
        'status': 'DISPUTED',
        'propertyId': ?property,
      }),
      header: const [
        Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text(
            'These payments were captured after the tenant’s balance changed. Check the gateway transaction and tenant passbook before arranging a refund or adjustment.',
          ),
        ),
      ],
      item: (p) => MoneyTenantCard(
        resident: moneyMap(p['resident']),
        trailing: Text(moneyAmount(moneyInt(p['amount']))),
        children: [
          Text(
            'Gateway reference: ${p['cashfreePaymentId'] ?? p['razorpayPaymentId'] ?? '—'}',
          ),
          TextButton(
            onPressed: () => openMoneyScreen(
              context,
              TenantDetailScreen(id: '${p['residentId']}', initialTab: 2),
            ),
            child: const Text('Open Passbook'),
          ),
        ],
      ),
    ),
  );
}

String _moneyLabel(Object? value) => (value?.toString() ?? '—')
    .split('_')
    .map(
      (word) =>
          word.isEmpty ? word : '${word[0]}${word.substring(1).toLowerCase()}',
    )
    .join(' ');

String _moneyDate(Object? value) => value?.toString().split('T').first ?? '—';

class _MoneyRecordTitle extends StatelessWidget {
  const _MoneyRecordTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.lightAmountColor,
  });

  final IconData icon;
  final String title, subtitle, amount;
  final Color lightAmountColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Icon(icon, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Text(
            amount,
            textAlign: TextAlign.end,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.brightness == Brightness.light
                  ? lightAmountColor
                  : scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class MoneyDueCard extends ConsumerWidget {
  const MoneyDueCard({super.key, required this.due});

  final MoneyRow due;

  static const _actions = {
    'Give Discount': Icons.percent,
    'Add Dues': Icons.add_circle_outline,
    'Remind Parent': Icons.notifications_outlined,
    'Add Remarks': Icons.note_add_outlined,
  };

  Future<void> _action(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final id = '${due['id']}';
    if (action == 'Add Dues') {
      await context.push('/action/due?residentId=$id');
      if (context.mounted) refreshMoney(ref);
    } else {
      await showMoneySheet(context, id, action);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final resident = moneyMap(due['resident']);
    final days = moneyInt(due['overdueDays']);
    final isOverdue = days > 0;
    final amountColor = theme.brightness == Brightness.light || isOverdue
        ? scheme.error
        : scheme.onSurface;
    final date = DateTime.tryParse(_moneyDate(due['dueDate']));
    final dueDate = date == null
        ? 'Due date unavailable'
        : 'Due ${MaterialLocalizations.of(context).formatShortDate(date)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: theme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: const Icon(Icons.person_outline, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          moneyName(resident),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          moneyRoom(resident),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Quick actions',
                    onSelected: (action) => _action(context, ref, action),
                    itemBuilder: (_) => [
                      for (final action in _actions.entries)
                        PopupMenuItem(
                          value: action.key,
                          child: Row(
                            children: [
                              Icon(action.value, size: 20),
                              const SizedBox(width: 12),
                              Flexible(child: Text(action.key)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  Text(
                    moneyAmount(moneyInt(due['outstanding'])),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: amountColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isOverdue)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Text(
                          '$days ${days == 1 ? 'day' : 'days'} overdue',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                dueDate,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => showMoneySheet(
                        context,
                        '${due['id']}',
                        'Remind to Pay',
                      ),
                      child: const Text('Remind to Pay'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => openMoneyScreen(
                        context,
                        RecordMoneyPaymentScreen(residentId: '${due['id']}'),
                      ),
                      child: const Text('Record Now'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MoneyBulkReminderScreen extends ConsumerStatefulWidget {
  const MoneyBulkReminderScreen({super.key});
  @override
  ConsumerState<MoneyBulkReminderScreen> createState() => _MoneyBulkState();
}

class _MoneyBulkState extends ConsumerState<MoneyBulkReminderScreen> {
  final selected = <String>{};
  String search = '';
  Timer? debounce;
  bool busy = false;
  MoneyRow? batch;
  bool queued = false;
  MoneyRow? result;
  String? status;

  bool canSelect(MoneyRow row) {
    final resident = moneyMap(row['resident']);
    return resident['sendWhatsappReminder'] != false &&
        !['MOVED_OUT', 'ARCHIVED', 'INACTIVE'].contains(resident['status']);
  }

  Future<void> send(String? property) async {
    if (busy || (selected.isEmpty && batch == null)) return;
    setState(() {
      batch ??= {
        'requestId': const Uuid().v4(),
        'residentIds': selected.toList()..sort(),
        'propertyId': ?property,
        'channel': 'WHATSAPP',
        'kind': 'rent',
      };
      busy = true;
      result = null;
      status = queued
          ? 'Checking WhatsApp reminders…'
          : 'Queuing WhatsApp reminders…';
    });
    final request = batch!;
    final api = ref.read(apiClientProvider);
    const endpoint = '/announcements/reminders/rent/batches';
    try {
      if (!queued) {
        await api.post(endpoint, request);
        if (!mounted || batch != request) return;
        queued = true;
      }
      setState(() => status = 'Sending WhatsApp reminders…');
      for (
        var attempt = 0;
        attempt < 30 && mounted && batch == request;
        attempt++
      ) {
        final job = moneyMap(
          await api.get('$endpoint/${request['requestId']}'),
        );
        if (!mounted || batch != request) return;
        if (job['state'] == 'completed') {
          final summary = moneyMap(job['result']);
          setState(() {
            result = summary;
            status = null;
            batch = null;
            queued = false;
            selected
              ..clear()
              ..addAll(
                (summary['failedResidentIds'] as List? ?? [])
                    .whereType<String>(),
              );
          });
          return;
        }
        if (job['state'] == 'failed') {
          setState(() {
            status = 'The batch stopped. Check WhatsApp history before sending again.';
            batch = null;
            queued = false;
            selected.clear();
          });
          return;
        }
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      if (mounted && batch == request) {
        setState(() => status = 'The worker is still processing this batch.');
      }
    } catch (error) {
      if (mounted && batch == request) {
        setState(() {
          if (queued && error is ApiFailure && error.status == 404) {
            status = 'The batch status is unavailable. Check WhatsApp history before sending again.';
            batch = null;
            queued = false;
            selected.clear();
          } else {
            status = error.toString();
          }
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final property = ref.watch(selectedPropertyProvider);
    ref.listen(selectedPropertyProvider, (_, next) {
      setState(() {
        batch = null;
        queued = false;
        result = null;
        status = null;
        selected.clear();
      });
    });
    final query = MoneyQuery('/money/dues', {
      'propertyId': ?property,
      'search': search,
    });
    final page = ref.watch(moneyFeedProvider(query));
    final locked = busy || batch != null;
    final whatsapp = result == null
        ? <String, dynamic>{}
        : moneyMap(result!['whatsapp']);
    return Scaffold(
      appBar: AppBar(title: const Text('Bulk WhatsApp reminders')),
      body: MoneyList(
        query: query,
        header: [
          SearchField(
            hint: 'Search tenant, phone or room',
            onChanged: (v) {
              debounce?.cancel();
              debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) setState(() => search = v.trim());
              });
            },
          ),
          Row(
            children: [
              TextButton(
                onPressed: locked || page.asData == null
                    ? null
                    : () => setState(
                        () => selected.addAll(
                          page.asData!.value.items
                              .where(canSelect)
                              .map((r) => '${r['id']}')
                              .where((id) => !selected.contains(id))
                              .take(100 - selected.length),
                        ),
                      ),
                child: const Text('Select loaded'),
              ),
              TextButton(
                onPressed: locked || selected.isEmpty
                    ? null
                    : () => setState(() => selected.clear()),
                child: const Text('Deselect all'),
              ),
            ],
          ),
          Text('${selected.length} selected · Up to 100 per batch'),
          if (status != null || result != null)
            PgCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status ??
                        '${whatsapp['accepted'] ?? 0} accepted · ${whatsapp['failed'] ?? 0} failed · ${whatsapp['skipped'] ?? 0} skipped',
                  ),
                  if (result?['whatsappError'] case final String error)
                    Text(error),
                  if (moneyInt(result?['whatsappUnconfirmed']) > 0)
                    Text(
                      '${result!['whatsappUnconfirmed']} could not be confirmed. Check WhatsApp history before resending these reminders.',
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
        ],
        item: (row) => MoneyTenantCard(
          resident: moneyMap(row['resident']),
          trailing: Checkbox(
            value: selected.contains(row['id']),
            onChanged: locked || !canSelect(row)
                ? null
                : (v) => setState(() {
                    if (v == true && selected.length < 100) {
                      selected.add('${row['id']}');
                    } else {
                      selected.remove(row['id']);
                    }
                  }),
          ),
          children: [
            const SizedBox(height: 8),
            Text('Outstanding: ${moneyAmount(moneyInt(row['outstanding']))}'),
            if (!canSelect(row)) const Text('WhatsApp reminders unavailable'),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: busy || (selected.isEmpty && batch == null)
                ? null
                : () => send(property),
            child: Text(
              busy
                  ? 'Processing…'
                  : batch != null
                  ? 'Check batch status'
                  : 'Send via WhatsApp (${selected.length})',
            ),
          ),
        ),
      ),
    );
  }
}

class MoneyReportsTab extends ConsumerStatefulWidget {
  const MoneyReportsTab({super.key});
  @override
  ConsumerState<MoneyReportsTab> createState() => _MoneyReportsState();
}

class _MoneyReportsState extends ConsumerState<MoneyReportsTab> {
  String search = '';
  Map<String, String> filters = {};
  String? busy;
  @override
  Widget build(BuildContext context) {
    final property = ref.watch(selectedPropertyProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: SearchField(
                hint: 'Search reports',
                onChanged: (v) =>
                    setState(() => search = v.trim().toLowerCase()),
              ),
            ),
            PgFilterButton(
              label: 'Report date filters',
              active: filters.isNotEmpty,
              onPressed: () async {
                final result = await Navigator.of(context, rootNavigator: true)
                    .push<Map<String, String>>(
                      MaterialPageRoute(
                        builder: (_) =>
                            MoneyFilterScreen(values: filters, report: true),
                      ),
                    );
                if (result != null && mounted) setState(() => filters = result);
              },
            ),
          ],
        ),
        if (filters.isNotEmpty)
          InputChip(
            label: const Text('Date / mode filters applied'),
            onDeleted: () => setState(() => filters = {}),
          ),
        const SizedBox(height: 16),
        if (![
          'dues',
          'collections',
          'expenses',
        ].any((type) => type.contains(search)))
          const ListTile(title: Text('No reports found')),
        for (final type in ['dues', 'collections', 'expenses'])
          if (type.contains(search))
            PgCard(
              child: ListTile(
                leading: const Icon(Icons.analytics_outlined),
                title: Text(
                  '${type[0].toUpperCase()}${type.substring(1)} Report',
                ),
                subtitle: const Text('Generate and download CSV'),
                trailing: busy == type
                    ? const CircularProgressIndicator()
                    : const Icon(Icons.download_outlined),
                onTap: busy != null
                    ? null
                    : () async {
                        setState(() => busy = type);
                        try {
                          final csv = await ref
                              .read(apiClientProvider)
                              .get(
                                '/money/reports/$type',
                                query: {'propertyId': ?property, ...filters},
                              );
                          final directory = await getTemporaryDirectory();
                          final file = File(
                            '${directory.path}/$type-${DateTime.now().millisecondsSinceEpoch}.csv',
                          );
                          await file.writeAsString(csv.toString(), flush: true);
                          if (!context.mounted) return;
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [XFile(file.path, mimeType: 'text/csv')],
                              subject: 'PgInfo $type report',
                              sharePositionOrigin: moneyShareOrigin(context),
                            ),
                          );
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        } finally {
                          if (mounted) setState(() => busy = null);
                        }
                      },
              ),
            ),
      ],
    );
  }
}

class _CashfreeBankDialog extends ConsumerStatefulWidget {
  const _CashfreeBankDialog({
    required this.accountId,
    required this.isIndividual,
  });
  final String accountId;
  final bool isIndividual;

  @override
  ConsumerState<_CashfreeBankDialog> createState() =>
      _CashfreeBankDialogState();
}

class _CashfreeBankDialogState extends ConsumerState<_CashfreeBankDialog> {
  final form = GlobalKey<FormState>();
  final pan = TextEditingController();
  final category = TextEditingController(text: 'Real Estate, Housing, Rentals');
  final gst = TextEditingController();
  late String type = widget.isIndividual ? 'INDIVIDUAL' : 'BUSINESS';
  bool busy = false;
  String? error;

  Future<void> verify() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(apiClientProvider).post(
        '/payouts/accounts/${widget.accountId}/cashfree',
        {
          'pan': pan.text.trim().toUpperCase(),
          'account_type': type,
          'business_type': category.text.trim(),
          if (gst.text.trim().isNotEmpty) 'gst': gst.text.trim().toUpperCase(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    pan.dispose();
    category.dispose();
    gst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Verify with Cashfree'),
    content: Form(
      key: form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Step 2 of 2 · Verification'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'Account type'),
              items: const [
                DropdownMenuItem(
                  value: 'INDIVIDUAL',
                  child: Text('Individual'),
                ),
                DropdownMenuItem(value: 'BUSINESS', child: Text('Business')),
              ],
              onChanged: (value) =>
                  setState(() => type = value ?? 'INDIVIDUAL'),
            ),
            TextFormField(
              controller: pan,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'PAN'),
              validator: (value) =>
                  RegExp(r'^[A-Z]{5}\d{4}[A-Z]$')
                      .hasMatch(value?.trim().toUpperCase() ?? '')
                  ? null
                  : 'Enter a valid PAN',
            ),
            TextFormField(
              controller: category,
              decoration: const InputDecoration(labelText: 'Line of business'),
              validator: (value) => (value?.trim().length ?? 0) < 2
                  ? 'Enter the Cashfree line of business'
                  : null,
            ),
            TextFormField(
              controller: gst,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'GSTIN if applicable',
                helperText: 'Individual vendors can leave this blank.',
              ),
              validator: (value) {
                final gstin = value?.trim().toUpperCase() ?? '';
                if (gstin.isEmpty) return null;
                if (!RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][A-Z0-9]{3}$')
                    .hasMatch(gstin)) {
                  return 'Enter a valid GSTIN';
                }
                if (gstin.substring(2, 12) != pan.text.trim().toUpperCase()) {
                  return 'GSTIN must match the PAN above';
                }
                return null;
              },
            ),
            if (error case final String message)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Finish later'),
      ),
      FilledButton(
        onPressed: busy ? null : verify,
        child: Text(busy ? 'Verifying…' : 'Verify account'),
      ),
    ],
  );
}

class _CashfreeCollectionsScreen extends ConsumerStatefulWidget {
  const _CashfreeCollectionsScreen();

  @override
  ConsumerState<_CashfreeCollectionsScreen> createState() =>
      _CashfreeCollectionsState();
}

class _CashfreeCollectionsState
    extends ConsumerState<_CashfreeCollectionsScreen> {
  int page = 1;

  @override
  Widget build(BuildContext context) {
    final query = MoneyQuery('/payouts/cashfree/collections', {
      'page': '$page',
    });
    final result = ref.watch(moneyObjectProvider(query));
    return Scaffold(
      appBar: AppBar(title: const Text('Cashfree collections')),
      body: result.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(moneyObjectProvider(query)),
            child: const Text('Could not load settlements. Try again.'),
          ),
        ),
        data: (data) {
          List<MoneyRow> records(dynamic value) =>
              value is List ? value.map(moneyMap).toList() : const [];
          final summary = moneyMap(data['summary']);
          final splits = records(summary['splits']);
          final settled = records(summary['bankSettlements']);
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          int share(String? status) => splits
              .where((row) => status == null || row['status'] == status)
              .fold(
                0,
                (total, row) =>
                    total + moneyInt(moneyMap(row['_sum'])['ownerAmount']),
              );
          final completed = settled
              .where((row) => row['status'] == 'COMPLETED')
              .fold(0, (total, row) => total + moneyInt(row['amount']));
          final rows = records(data['data']);
          final hasMore = moneyMap(data['meta'])['hasMore'] == true;
          return RefreshIndicator(
            onRefresh: () => ref
                .refresh(moneyObjectProvider(query).future)
                .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView.builder(
                  key: ValueKey(page),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: rows.length + 2,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            color: scheme.primaryContainer,
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.account_balance_outlined,
                                    color: scheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Settled to bank',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    moneyAmount(completed),
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          PgCard(
                            padding: EdgeInsets.zero,
                            child: ExpansionTile(
                              title: const Text('Settlement breakdown'),
                              subtitle: Text(
                                '${moneyAmount(share(null))} owner earnings before refunds',
                              ),
                              children: [
                                for (final entry in [
                                  ('Pending', 'PENDING'),
                                  ('Processing', 'PROCESSING'),
                                  ('Failed', 'FAILED'),
                                  ('Reversed', 'REVERSED'),
                                ])
                                  ListTile(
                                    title: Text(entry.$1),
                                    trailing: Text(
                                      moneyAmount(share(entry.$2)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Rent payments',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          if (rows.isEmpty)
                            const PgCard(
                              child: Text(
                                'No Cashfree rent payments on this page.',
                              ),
                            ),
                        ],
                      );
                    }
                    if (index == rows.length + 1) {
                      if (page == 1 && !hasMore) return const SizedBox.shrink();
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: page > 1
                                ? () => setState(() => page--)
                                : null,
                            child: const Text('Previous'),
                          ),
                          Text('Page $page'),
                          TextButton(
                            onPressed: hasMore
                                ? () => setState(() => page++)
                                : null,
                            child: const Text('Next'),
                          ),
                        ],
                      );
                    }
                    final row = rows[index - 1];
                    final refunded = moneyInt(row['gatewayRefundedAmount']);
                    final status = '${row['status'] ?? 'Unknown'}'
                        .replaceAll('_', ' ')
                        .toLowerCase();
                    final timestamp = row['capturedAt'] ?? row['createdAt'];
                    final date = timestamp is String
                        ? DateTime.tryParse(timestamp)?.toLocal()
                        : null;
                    return PgCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.secondaryContainer,
                          foregroundColor: scheme.onSecondaryContainer,
                          child: const Icon(Icons.receipt_long_outlined),
                        ),
                        title: Text(
                          '${moneyMap(row['resident'])['firstName'] ?? 'Tenant'}',
                        ),
                        subtitle: Text(
                          [
                            if (status.isNotEmpty)
                              status[0].toUpperCase() + status.substring(1),
                            if (date != null)
                              MaterialLocalizations.of(context)
                                  .formatShortDate(date),
                            if (refunded > 0)
                              'Refunded ${moneyAmount(refunded)}',
                          ].join(' · '),
                        ),
                        trailing: Text(
                          moneyAmount(moneyInt(row['amount'])),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
