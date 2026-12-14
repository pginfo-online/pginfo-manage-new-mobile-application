import 'dart:async';

import 'package:intl/intl.dart';

import '../../money/money_data.dart' show moneyAmount;
import '../../tenants/presentation/tenant_qr.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/tab_scaffold.dart';
import '../../../shared/models/models.dart';
import '../../tenants/presentation/tenant_actions.dart';
import '../../tenants/presentation/tenant_skeleton.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) => const PgTabScaffold(
    title: 'People',
    labels: ['Tenants', 'Teams', 'Leads'],
    children: [_TenantsTab(), _TeamTab(), _LeadsTab()],
  );
}

const _tenantStatuses = {
  'ACTIVE': 'Active',
  'NOTICE_PERIOD': 'On notice',
  'PENDING_MOVE_IN': 'Pending move-in',
  'MOVED_OUT': 'Moved out',
};

const _leadStatuses = {
  'NEW': 'New',
  'CONTACTED': 'Contacted',
  'VISITED': 'Visited',
  'TOKEN_PAID': 'Token paid',
  'CONVERTED': 'Converted',
  'LOST': 'Lost',
};

Future<void> _loadNext(
  BuildContext context,
  WidgetRef ref,
  PagedQuery query,
) async {
  try {
    await ref.read(pagedListProvider(query).notifier).loadMore();
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

class _TenantsTab extends ConsumerStatefulWidget {
  const _TenantsTab();
  @override
  ConsumerState<_TenantsTab> createState() => _TenantsState();
}

class _TenantsState extends ConsumerState<_TenantsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String search = '';
  Map<String, String> filters = {};
  Timer? debounce;
  bool selecting = false, busy = false;
  final selected = <String>{};

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> bulkMoveOut() async {
    final archive = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Manage ${selected.length} tenants'),
        content: const Text(
          'Move tenants out to release their beds. Archive also hides their profiles from People and retains their history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Move out'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (archive == null || !mounted) return;
    setState(() => busy = true);
    try {
      await ref.read(operationsViewModelProvider).create(
        '/residents/bulk-move-out',
        {'residentIds': selected.toList(), 'archive': archive},
      );
      if (!mounted) return;
      setState(() {
        selected.clear();
        selecting = false;
      });
      ref.invalidate(pagedListProvider);
      ref.invalidate(roomsProvider);
      ref.invalidate(roomProvider);
      ref.invalidate(dashboardProvider);
      showSuccess(
        context,
        archive ? 'Selected tenants archived' : 'Selected tenants moved out',
      );
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> more() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('More Actions')),
            for (final (key, icon, title) in const [
              ('add', Icons.person_add_alt_1, 'Add a Single Tenant'),
              ('autopay', Icons.autorenew, 'Send Bulk Autopay Reminders'),
              ('report', Icons.download, 'Download Tenant Report'),
              (
                'whatsapp',
                Icons.chat_outlined,
                'Send Bulk WhatsApp Payment Reminders',
              ),
              ('bulk', Icons.delete_outline, 'Bulk Eviction/Delete Tenants'),
            ])
              ListTile(
                leading: Icon(icon),
                trailing: const Icon(Icons.chevron_right),
                title: Text(title),
                onTap: () => Navigator.pop(context, key),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'add':
        context.push('/tenants/new');
      case 'autopay':
        context.push('/action/reminders?kind=autopay');
      case 'report':
        final property = ref.read(selectedPropertyProvider);
        context.push(
          Uri(
            path: '/action/report',
            queryParameters: {'type': 'residents', 'propertyId': ?property},
          ).toString(),
        );
      case 'whatsapp':
        context.push('/action/reminders?kind=whatsapp');
      case 'bulk':
        setState(() => selecting = true);
    }
  }

  Future<void> filter() async {
    final values = await openPgFilters(
      context,
      title: 'Filter tenants',
      values: filters,
      groups: const {
        'status': (title: 'Tenancy status', options: _tenantStatuses),
        'kycStatus': (
          title: 'KYC documents',
          options: {'UPLOADED': 'Uploaded', 'PENDING': 'Pending'},
        ),
      },
    );
    if (mounted && values != null) setState(() => filters = values);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final propertyId = ref.watch(selectedPropertyProvider);
    ref.listen(selectedPropertyProvider, (_, _) {
      setState(() {
        selected.clear();
        selecting = false;
      });
    });
    final query = PagedQuery(
      path: '/residents',
      propertyId: propertyId,
      search: search,
      status: filters['status'],
      filterName: 'kycStatus',
      filterValue: filters['kycStatus'],
    );
    final provider = pagedListProvider(query);
    final state = ref.watch(provider);
    final items = state.value;
    return Scaffold(
      floatingActionButton: selecting
          ? null
          : PgAddButton(
              label: 'Add tenant',
              onPressed: () => context.push('/tenants/new'),
            ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.refresh(provider.future).then<void>((_) {});
        },
        child: CustomScrollView(
          key: PageStorageKey(('tenants', propertyId)),
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: SearchField(
                        hint: 'Search tenants',
                        maxLength: 120,
                        trailing: PgFilterButton(
                          label: 'Filter tenants',
                          active: filters.isNotEmpty,
                          onPressed: filter,
                        ),
                        onChanged: (value) {
                          debounce?.cancel();
                          debounce = Timer(
                            const Duration(milliseconds: 300),
                            () {
                              if (mounted) {
                                setState(() => search = value.trim());
                              }
                            },
                          );
                        },
                      ),
                    ),
                    IconButton(
                      tooltip: 'More actions',
                      onPressed: busy ? null : more,
                      icon: const Icon(Icons.more_vert),
                    ),
                  ],
                ),
              ),
            ),
            if (selecting)
              SliverToBoxAdapter(
                child: ListTile(
                  title: Text('${selected.length} selected'),
                  leading: IconButton(
                    tooltip: 'Cancel selection',
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            selected.clear();
                            selecting = false;
                          }),
                    icon: const Icon(Icons.close),
                  ),
                  trailing: FilledButton(
                    onPressed: busy || selected.isEmpty ? null : bulkMoveOut,
                    child: Text(busy ? 'Saving…' : 'Continue'),
                  ),
                ),
              ),
            if (items == null)
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverToBoxAdapter(
                  child: PgAsync(
                    value: state,
                    placeholder: const TenantSkeleton(TenantPlaceholder.cards),
                    retry: () => ref.invalidate(provider),
                    data: (_) => const SizedBox.shrink(),
                  ),
                ),
              )
            else if (items.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No tenants found')),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final person = Resident.fromJson(items[index]);
                    if (!selecting) {
                      return _TenantCard(person, key: ValueKey(person.id));
                    }
                    return CheckboxListTile(
                      key: ValueKey(person.id),
                      value: selected.contains(person.id),
                      title: Text(
                        '${person.firstName} ${person.lastName ?? ''}'.trim(),
                      ),
                      subtitle: Text(person.property?.name ?? ''),
                      onChanged: busy
                          ? null
                          : (value) {
                              if (value == true && selected.length >= 50) {
                                showError(
                                  context,
                                  'Select up to 50 tenants at a time',
                                );
                                return;
                              }
                              setState(() {
                                if (value == true) {
                                  selected.add(person.id);
                                } else {
                                  selected.remove(person.id);
                                }
                              });
                            },
                    );
                  },
                ),
              ),
            if (items != null && ref.read(provider.notifier).hasMore)
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () => _loadNext(context, ref, query),
                  child: const Text('Load more tenants'),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 88)),
          ],
        ),
      ),
    );
  }
}

class _TenantCard extends StatelessWidget {
  const _TenantCard(this.person, {super.key});
  final Resident person;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = '${person.firstName} ${person.lastName ?? ''}'.trim();
    final location = [
      person.property?.name,
      if (person.room != null) 'Room ${person.room!.roomNumber}',
      if (person.bed != null) 'Bed ${person.bed!.bedNumber}',
    ].nonNulls.join(' · ');
    return TenantQuickActions(
      person: person,
      child: PgCard(
        onTap: () => context.push('/tenants/${person.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text(name.characters.firstOrNull ?? '?')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.titleMedium),
                      if (location.isNotEmpty)
                        Text(location, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Call',
                  icon: const Icon(Icons.call_outlined),
                  onPressed: () =>
                      launchUrl(Uri(scheme: 'tel', path: person.mobile)),
                ),
                IconButton(
                  tooltip: 'WhatsApp',
                  icon: const Icon(Icons.chat_outlined),
                  onPressed: () =>
                      context.push('/action/message?residentId=${person.id}'),
                ),
              ],
            ),
            const Divider(),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Rent ${rupees(person.monthlyRent)}'),
                Text(
                  'Due ${rupees(person.dues)}',
                  style: TextStyle(
                    color: person.dues > 0
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurface,
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      context.push('/action/due?residentId=${person.id}'),
                  icon: const Icon(Icons.add),
                  label: const Text('Due'),
                ),
              ],
            ),
            Text(
              person.autopayActive ? 'Autopay active' : 'Autopay inactive',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadsTab extends ConsumerStatefulWidget {
  const _LeadsTab();
  @override
  ConsumerState<_LeadsTab> createState() => _LeadsState();
}

class _LeadsState extends ConsumerState<_LeadsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String search = '';
  String? status;
  Timer? debounce;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final property = ref.watch(selectedPropertyProvider);
    final query = PagedQuery(
      path: '/leads',
      propertyId: property,
      search: search,
      status: status,
    );
    final provider = pagedListProvider(query);
    final state = ref.watch(provider);
    final items = state.value;
    return Scaffold(
      floatingActionButton: PgAddButton(
        label: 'Add lead',
        onPressed: () => context.push(
          property == null ? '/properties/select' : '/action/lead',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(leadStatsProvider);
          await ref.refresh(provider.future).then<void>((_) {});
        },
        child: CustomScrollView(
          key: const PageStorageKey('people-leads'),
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              sliver: SliverList.list(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('Add Tenant via QR'),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TenantQrScreen(propertyId: property),
                        ),
                      );
                      if (mounted) {
                        ref.invalidate(leadStatsProvider);
                        ref.invalidate(provider);
                      }
                    },
                  ),
                  if (property == null)
                    TextButton(
                      onPressed: () => context.push('/properties/select'),
                      child: const Text('Select property to add a lead'),
                    ),
                  const SizedBox(height: 8),
                  SearchField(
                    hint: 'Search leads',
                    onChanged: (value) {
                      debounce?.cancel();
                      debounce = Timer(const Duration(milliseconds: 300), () {
                        if (mounted) setState(() => search = value.trim());
                      });
                    },
                    trailing: PgFilterButton(
                      label: 'Filter leads',
                      active: status != null,
                      onPressed: () async {
                        final values = await openPgFilters(
                          context,
                          title: 'Filter leads',
                          values: {'status': ?status},
                          groups: const {
                            'status': (
                              title: 'Lead status',
                              options: _leadStatuses,
                            ),
                          },
                        );
                        if (mounted && values != null) {
                          setState(() => status = values['status']);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  PgAsync(
                    value: ref.watch(leadStatsProvider),
                    placeholder: const PgSkeleton(height: 60),
                    retry: () => ref.invalidate(leadStatsProvider),
                    data: (stats) {
                      final byStatus = stats['byStatus'] as Map? ?? const {};
                      return Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Chip(label: Text('${stats['total'] ?? 0} total')),
                          Chip(label: Text('${byStatus['NEW'] ?? 0} new')),
                          Chip(
                            label: Text('${byStatus['VISITED'] ?? 0} visited'),
                          ),
                          Chip(
                            label: Text(
                              '${stats['conversionRate'] ?? 0}% conversion',
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            if (items == null)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: PgAsync(
                    value: state,
                    placeholder: const TenantSkeleton(TenantPlaceholder.cards),
                    retry: () => ref.invalidate(provider),
                    data: (_) => const SizedBox.shrink(),
                  ),
                ),
              )
            else if (items.isEmpty)
              const SliverToBoxAdapter(
                child: ListTile(title: Text('No leads found')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final lead = items[index];
                    return _LeadCard(key: ValueKey(lead['id']), lead: lead);
                  },
                ),
              ),
            if (items != null && ref.read(provider.notifier).hasMore)
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () => _loadNext(context, ref, query),
                  child: const Text('Load more leads'),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 88)),
          ],
        ),
      ),
    );
  }
}

class _TeamTab extends ConsumerStatefulWidget {
  const _TeamTab();
  @override
  ConsumerState<_TeamTab> createState() => _TeamState();
}

class _TeamState extends ConsumerState<_TeamTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String search = '';
  Map<String, String> filters = {};
  Timer? debounce;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> filter() async {
    final values = await openPgFilters(
      context,
      title: 'Filter teams',
      values: filters,
      groups: const {
        'role': (
          title: 'Organization role',
          options: {
            'OWNER': 'Owner',
            'ADMIN': 'Admin',
            'MANAGER': 'Manager',
            'STAFF': 'Staff',
            'VIEWER': 'Viewer',
          },
        ),
        'status': (
          title: 'Property staff status',
          options: {
            'ACTIVE': 'Active',
            'INACTIVE': 'Inactive',
            'TERMINATED': 'Terminated',
          },
        ),
      },
    );
    if (mounted && values != null) setState(() => filters = values);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final activeOrganization = ref.watch(selectedOrganizationProvider);
    final orgId =
        activeOrganization ??
        ref.watch(organizationsProvider).asData?.value.firstOrNull?['id']
            as String?;
    final staffQuery = PagedQuery(
      path: '/staff',
      propertyId: ref.watch(selectedPropertyProvider),
      search: search,
      status: filters['status'],
    );
    return Scaffold(
      floatingActionButton: PgAddButton(
        label: 'Add member',
        onPressed: () => context.push('/action/team'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (orgId != null) ref.invalidate(membersProvider(orgId));
          await ref
              .refresh(pagedListProvider(staffQuery).future)
              .then<void>((_) {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            SearchField(
              hint: 'Search team',
              trailing: PgFilterButton(
                label: 'Filter teams',
                active: filters.isNotEmpty,
                onPressed: filter,
              ),
              onChanged: (value) {
                debounce?.cancel();
                debounce = Timer(
                  const Duration(milliseconds: 350),
                  () => mounted ? setState(() => search = value) : null,
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Organization access',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (orgId == null)
              const ListTile(title: Text('No organization selected'))
            else
              PgAsync(
                value: ref.watch(membersProvider(orgId)),
                placeholder: const TenantSkeleton(TenantPlaceholder.cards),
                retry: () => ref.invalidate(membersProvider(orgId)),
                data: (members) => Column(
                  children: [
                    for (final member in members.where((member) {
                      final role = filters['role'];
                      if (role != null && member['role'] != role) return false;
                      final user = member['user'] as Map?;
                      return [
                            user?['firstName'],
                            user?['lastName'],
                            user?['email'],
                            user?['mobile'],
                            member['role'],
                          ]
                          .whereType<String>()
                          .join(' ')
                          .toLowerCase()
                          .contains(search.trim().toLowerCase());
                    }))
                      PgCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: const Icon(
                            Icons.admin_panel_settings_outlined,
                          ),
                          title: Text(
                            '${(member['user'] as Map?)?['firstName'] ?? ''} ${(member['user'] as Map?)?['lastName'] ?? ''}',
                          ),
                          subtitle: Text(
                            '${(member['user'] as Map?)?['mobile'] ?? (member['user'] as Map?)?['email'] ?? ''}',
                          ),
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Change access',
                            initialValue: member['role'] as String?,
                            onSelected: (role) async {
                              try {
                                if (role == 'REMOVE') {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('Remove team member?'),
                                      content: const Text(
                                        'Their organization access will be revoked immediately.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => context.pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () => context.pop(true),
                                          child: const Text('Remove'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true) return;
                                  await ref
                                      .read(operationsViewModelProvider)
                                      .delete(
                                        '/organizations/$orgId/members/${member['id']}',
                                      );
                                } else {
                                  await ref
                                      .read(operationsViewModelProvider)
                                      .update(
                                        '/organizations/$orgId/members/${member['id']}',
                                        {'role': role},
                                      );
                                }
                                ref.invalidate(membersProvider(orgId));
                              } catch (e) {
                                if (context.mounted) showError(context, e);
                              }
                            },
                            itemBuilder: (_) =>
                                [
                                      'ADMIN',
                                      'MANAGER',
                                      'STAFF',
                                      'VIEWER',
                                      'REMOVE',
                                    ]
                                    .map(
                                      (role) => PopupMenuItem(
                                        value: role,
                                        child: Text(
                                          role == 'REMOVE'
                                              ? 'Remove access'
                                              : role,
                                        ),
                                      ),
                                    )
                                    .toList(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Property staff',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: ref.watch(selectedPropertyProvider) == null
                      ? null
                      : () => context.push('/action/staff'),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Add staff'),
                ),
              ],
            ),
            PgAsync(
              value: ref.watch(pagedListProvider(staffQuery)),
              placeholder: const TenantSkeleton(TenantPlaceholder.cards),
              retry: () => ref.invalidate(pagedListProvider(staffQuery)),
              data: (staffMembers) => Column(
                children: [
                  if (staffMembers.isEmpty)
                    const ListTile(title: Text('No property staff found')),
                  for (final staff in staffMembers)
                    PgCard(
                      padding: EdgeInsets.zero,
                      onTap: () =>
                          context.push('/action/staff?id=${staff['id']}'),
                      child: ListTile(
                        title: Text(
                          '${staff['firstName']} ${staff['lastName'] ?? ''}',
                        ),
                        subtitle: Text(
                          '${staff['mobile']} · ${staff['status'] ?? ''}',
                        ),
                        leading: const Icon(Icons.badge_outlined),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  if (ref.read(pagedListProvider(staffQuery).notifier).hasMore)
                    TextButton(
                      onPressed: () => _loadNext(context, ref, staffQuery),
                      child: const Text('Load more staff'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({super.key, required this.lead});
  final Map<String, dynamic> lead;
  @override
  Widget build(BuildContext context) {
    final visit = DateTime.tryParse('${lead["visitScheduledAt"]}')?.toLocal();
    final mobile = lead['mobile'] as String;
    final status = lead['status'];
    final theme = Theme.of(context);
    return PgCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${lead["name"]}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Chip(label: Text(_leadStatuses[status] ?? '$status')),
            ],
          ),
          if (lead['source'] == 'qr_self_onboarding')
            const Text('QR joining request'),
          if (lead['email'] case final String email) SelectableText(email),
          if (lead['budget'] case final num budget)
            Text('Budget · ${moneyAmount(budget)}'),
          if (lead['sharingPreference'] case final String preference)
            if (preference.isNotEmpty) Text('Sharing · $preference'),
          Text(
            visit == null
                ? 'No visit scheduled'
                : 'Visit · ${DateFormat.yMMMd().add_jm().format(visit)}',
          ),
          if (lead['notes'] case final String notes)
            if (notes.isNotEmpty) Text(notes),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () async {
                  try {
                    if (!await launchUrl(Uri(scheme: 'tel', path: mobile)) &&
                        context.mounted) {
                      showError(context, 'Unable to open the dialer');
                    }
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
                icon: const Icon(Icons.call_outlined),
                label: Text(mobile),
              ),
              TextButton.icon(
                onPressed: () => context.push('/action/lead?id=${lead["id"]}'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              if (status != 'CONVERTED' && status != 'LOST')
                FilledButton.tonalIcon(
                  onPressed: () => context.push('/tenants/new', extra: lead),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Convert to tenant'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
