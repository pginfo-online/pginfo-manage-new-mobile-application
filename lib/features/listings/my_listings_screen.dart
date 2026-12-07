import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class MyListingsScreen extends ConsumerStatefulWidget {
  const MyListingsScreen({super.key});

  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends ConsumerState<MyListingsScreen> {
  final _items = <Json>[];
  String? _after;
  String? _error;
  bool _busy = false;
  bool _needsLink = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _needsLink = false;
      if (reset) {
        _items.clear();
        _after = null;
      }
    });
    try {
      final res = await ref.read(apiClientProvider).get(
        '/listings/account/properties',
        query: {'after': ?_after},
      ) as Json;
      if (!mounted) return;
      setState(() {
        _items.addAll((res['items'] as List? ?? []).cast<Json>());
        _after = res['nextCursor'] as String?;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _needsLink = e is ApiFailure && e.status == 403;
          _error = e is ApiFailure ? e.message : 'Could not load your listings';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEnquiries(Json listing) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _EnquiriesSheet(
        propertyId: listing['_id'] as String,
        title: listing['title'] as String? ?? 'Property',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final canPop =
        GoRouter.maybeOf(context)?.canPop() ?? Navigator.of(context).canPop();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Published Listings'),
        leading: canPop
            ? null
            : IconButton(
                tooltip: 'Back to Explore',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => GoRouter.maybeOf(context)?.go('/explore'),
              ),
        actions: [
          IconButton(
            tooltip: 'Publish new listing',
            icon: const Icon(Icons.add),
            onPressed: () async {
              await context.push('/listings/new');
              if (mounted) await _load(reset: true);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (_busy && _items.isEmpty)
              for (var i = 0; i < 3; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: PgShimmerBox(height: 98, radius: 14),
                ),
            for (final row in _items)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openEnquiries(row),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 72,
                            height: 72,
                            child: row['thumbnailUrl'] is String &&
                                    (row['thumbnailUrl'] as String)
                                        .startsWith('https://')
                                ? Image.network(
                                    row['thumbnailUrl'] as String,
                                    cacheWidth: 240,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: scheme.primaryContainer,
                                      child: Icon(
                                        Icons.apartment,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: scheme.primaryContainer,
                                    child: Icon(
                                      Icons.apartment,
                                      color: scheme.primary,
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
                                row['title'] as String? ?? 'Property',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatLocationLabel(row),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _StatusBadge(
                                    status: row['status'] as String? ?? 'submitted',
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${row['views'] ?? 0} views · ${row['inquiries'] ?? 0} enquiries',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              if ((row['correctionComments'] as String?)
                                      ?.isNotEmpty ==
                                  true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Feedback: ${row['correctionComments']}',
                                    style: TextStyle(
                                      color: scheme.error,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
              ),
            if (_needsLink)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Text(
                        'Verify your mobile number to view your published listings.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () async {
                          if (await context.push<bool>('/listings/link') ==
                                  true &&
                              mounted) {
                            await _load(reset: true);
                          }
                        },
                        child: const Text('Verify Mobile & Link'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_error != null && !_needsLink)
              TextButton(
                onPressed: () => _load(reset: _items.isEmpty),
                child: Text('$_error · Retry'),
              ),
            if (!_busy && _error == null && _items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Column(
                  children: [
                    const Text('You have not published any listings yet'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        await context.push('/listings/new');
                        if (mounted) await _load(reset: true);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Publish your first listing'),
                    ),
                  ],
                ),
              ),
            if (_after != null && !_busy && _error == null)
              OutlinedButton(
                onPressed: () => _load(reset: false),
                child: const Text('Load more'),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      'approved' => (
          PgTheme.availableBedBg(context),
          PgTheme.availableBedFg(context),
          'Approved',
        ),
      'rejected' || 'suspended' => (
          PgTheme.occupiedBedBg(context),
          PgTheme.occupiedBedFg(context),
          status.toUpperCase(),
        ),
      'correction_required' => (
          PgTheme.warningBg(context),
          PgTheme.warningFg(context),
          'Needs Edits',
        ),
      _ => (
          Theme.of(context).colorScheme.primaryContainer,
          Theme.of(context).colorScheme.primary,
          'Under Review',
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _EnquiriesSheet extends ConsumerWidget {
  const _EnquiriesSheet({required this.propertyId, required this.title});

  final String propertyId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_propertyEnquiriesProvider(propertyId));
    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.55,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Enquiries · $title',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: async.when(
                loading: () => ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: 3,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: PgShimmerBox(height: 64, radius: 12),
                  ),
                ),
                error: (_, _) =>
                    const Center(child: Text('Could not load enquiries')),
                data: (items) => items.isEmpty
                    ? const Center(child: Text('No enquiries yet'))
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (_, i) {
                          final e = items[i];
                          return ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person_outline),
                            ),
                            title: Text(
                              e['senderName'] as String? ?? 'Interested Tenant',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(e['message'] as String? ?? ''),
                            trailing: e['senderPhone'] is String
                                ? Text(e['senderPhone'] as String)
                                : null,
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _propertyEnquiriesProvider = FutureProvider.autoDispose
    .family<List<Json>, String>((ref, propertyId) async {
      final res = await ref
          .watch(apiClientProvider)
          .get('/listings/account/properties/$propertyId/enquiries') as Json;
      return (res['items'] as List? ?? []).cast<Json>();
    });
