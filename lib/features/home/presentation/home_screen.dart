import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/screen_swipe.dart';
import 'home_actions.dart';
import 'home_header.dart';
import 'home_overview.dart';

const _homeContentWidth = 620.0;

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    try {
      ref.invalidate(dashboardProvider);
      await ref.read(dashboardProvider.future);
    } catch (_) {
      // The overview renders the error and keeps Home actions available.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: PgTheme.secondaryBg(context),
    body: Column(
      children: [
        const HomeHeader(contentWidth: _homeContentWidth),
        Expanded(
          child: ScreenSwipe(
            onRightEdge: () async {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/explore', extra: ScreenSwipeDirection.right);
              }
            },
            onRight: () => context.push<void>(
              '/properties/select',
              extra: ScreenSwipeDirection.right,
            ),
            onLeft: () => context.push<void>(
              '/profile',
              extra: ScreenSwipeDirection.left,
            ),
            child: RefreshIndicator(
              onRefresh: () => _refresh(ref),
              child: ListView(
                key: const PageStorageKey('home-scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                children: const [
                  _HomeSection(child: HomeOverview()),
                  SizedBox(height: 20),
                  _HomeSection(child: HomeSmartTools()),
                  SizedBox(height: 20),
                  _HomeSection(child: HomePlatformServices()),
                  SizedBox(height: 16),
                  _HomeSection(child: HomePropertyAction()),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _HomeSection extends StatelessWidget {
  const _HomeSection({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _homeContentWidth),
      child: child,
    ),
  );
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.swipeToClose = false});
  final bool swipeToClose;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const PgHeader(title: 'Profile & settings'),
    body: ScreenSwipe(
      onRight: swipeToClose ? () async => context.pop() : null,
      child: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.apartment_outlined),
            title: const Text('Switch property'),
            onTap: () => context.push('/properties/select'),
          ),
          ListTile(
            leading: const Icon(Icons.business_outlined),
            title: const Text('Switch organization'),
            onTap: () => context.push('/organizations/select'),
          ),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: const Text('Team access'),
            onTap: () => context.push('/action/team'),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () async {
              await ref.read(authRepositoryProvider).logout();
              ref.read(selectedOrganizationProvider.notifier).select(null);
              ref.invalidate(sessionProvider);
              ref.invalidate(propertiesProvider);
              ref.invalidate(dashboardProvider);
              ref.invalidate(roomsProvider);
              ref.invalidate(residentsProvider);
              ref.invalidate(globalSearchProvider);
              ref.invalidate(tenantLedgerProvider);
              ref.invalidate(membersProvider);
              ref.invalidate(organizationsProvider);
            },
          ),
        ],
      ),
    ),
  );
}

class OrganizationSelectScreen extends ConsumerWidget {
  const OrganizationSelectScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const PgHeader(title: 'Switch organization'),
    body: PgAsync(
      value: ref.watch(organizationsProvider),
      retry: () => ref.invalidate(organizationsProvider),
      data: (items) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final org in items)
            PgCard(
              onTap: () async {
                try {
                  await ref
                      .read(operationsViewModelProvider)
                      .switchOrganization(org['id'] as String);
                  ref
                      .read(selectedOrganizationProvider.notifier)
                      .select(org['id'] as String);
                  ref.invalidate(sessionProvider);
                  await ref.read(sessionProvider.future);
                  ref.invalidate(apiClientProvider);
                  ref.invalidate(propertiesProvider);
                  ref.invalidate(roomsProvider);
                  ref.invalidate(residentsProvider);
                  ref.invalidate(dashboardProvider);
                  ref.invalidate(globalSearchProvider);
                  ref.invalidate(tenantLedgerProvider);
                  ref.invalidate(membersProvider);
                  if (context.mounted) context.go('/home');
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              },
              child: ListTile(
                title: Text('${org['name']}'),
                subtitle: Text('Role: ${org['role']}'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
        ],
      ),
    ),
  );
}

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});
  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchState();
}

class _GlobalSearchState extends ConsumerState<GlobalSearchScreen> {
  String query = '';
  Timer? debounce;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const PgHeader(title: 'Search'),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SearchField(
          hint: 'Search across PgInfo',
          autofocus: true,
          onChanged: (v) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 300), () {
              if (mounted) setState(() => query = v.trim());
            });
          },
        ),
        const SizedBox(height: 20),
        if (query.isEmpty) ...[
          for (final item in [
            'Tenants',
            'Rooms',
            'Dues',
            'Collections',
            'Complaints',
            'Reports',
          ])
            ListTile(
              title: Text(item),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(
                item == 'Tenants'
                    ? '/people'
                    : item == 'Rooms'
                    ? '/property'
                    : item == 'Complaints'
                    ? '/action/complaints'
                    : '/money',
              ),
            ),
        ] else
          PgAsync(
            value: ref.watch(globalSearchProvider(query)),
            retry: () => ref.invalidate(globalSearchProvider(query)),
            placeholder: const Column(
              children: [
                PgCard(child: PgSkeleton(height: 42)),
                PgCard(child: PgSkeleton(height: 42)),
                PgCard(child: PgSkeleton(height: 42)),
              ],
            ),
            data: (results) => results.values.every((items) => items.isEmpty)
                ? const ListTile(title: Text('No results found'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in results.entries)
                        if (entry.value.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              entry.key,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          for (final item in entry.value)
                            ListTile(
                              title: Text(
                                '${item['name'] ?? item['firstName'] ?? item['description'] ?? 'Result'}',
                              ),
                              subtitle: Text(
                                '${item['mobile'] ?? item['status'] ?? ''}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                final id = item['id'];
                                if (entry.key == 'Tenants') {
                                  context.push('/tenants/$id');
                                } else if (entry.key == 'Rooms') {
                                  context.push('/rooms/$id');
                                } else {
                                  context.push(
                                    '/action/${entry.key.toLowerCase()}',
                                  );
                                }
                              },
                            ),
                        ],
                    ],
                  ),
          ),
      ],
    ),
  );
}
