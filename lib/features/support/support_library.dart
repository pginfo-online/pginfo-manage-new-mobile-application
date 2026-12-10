import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/di/providers.dart';
import '../../shared/components/common.dart';
import 'support_data.dart';
import 'support_widgets.dart';

class SupportLibraryScreen extends ConsumerStatefulWidget {
  const SupportLibraryScreen({super.key, required this.kind});
  final SupportResourceKind kind;

  @override
  ConsumerState<SupportLibraryScreen> createState() => _SupportLibraryState();
}

class _SupportLibraryState extends ConsumerState<SupportLibraryScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  int _page = 1;
  String _search = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _changeSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      text.isEmpty ? Duration.zero : const Duration(milliseconds: 300),
      () {
        if (mounted) {
          setState(() {
            _search = text.trim();
            _page = 1;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final faq = widget.kind == SupportResourceKind.faq;
    final provider = supportResourcesProvider((
      kind: widget.kind,
      page: _page,
      limit: 12,
      search: _search,
    ));
    final resources = ref.watch(provider);
    return Scaffold(
      appBar: PgHeader(
        title: faq ? 'FAQs' : 'Watch Tutorials',
        actions: [
          if (!faq)
            IconButton(
              tooltip: 'Open YouTube channel',
              onPressed: () => openSupportLink(context, supportYouTube),
              icon: const Icon(Icons.open_in_new_rounded),
            ),
        ],
      ),
      body: _LibraryScroll(
        onRefresh: () async {
          await ref
              .refresh(provider.future)
              .then<void>((_) {}, onError: (Object _, StackTrace _) {});
        },
        children: [
          TextField(
            maxLength: 120,
            controller: _searchController,
            onChanged: _changeSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: faq ? 'Search FAQs' : 'Search tutorials',
              counterText: '',
              prefixIcon: const Icon(Icons.search_rounded),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          ...resources.when(
            loading: () => [const SupportLoading()],
            error: (_, _) => [
              SupportFeedback(
                faq ? 'Could not load FAQs.' : 'Could not load tutorials.',
                retry: () => ref.invalidate(provider),
              ),
            ],
            data: (page) => [
              if (page.items.isEmpty)
                SupportFeedback(
                  _search.isNotEmpty
                      ? 'No results match your search.'
                      : faq
                      ? 'No FAQs have been published yet.'
                      : 'No tutorials have been published yet.',
                  actionLabel: !faq && _search.isEmpty
                      ? 'Open YouTube channel'
                      : null,
                  action: !faq && _search.isEmpty
                      ? () => openSupportLink(context, supportYouTube)
                      : null,
                ),
              for (final resource in page.items)
                Padding(
                  padding: EdgeInsets.only(bottom: faq ? 8 : 18),
                  child: faq
                      ? SupportFaq(resource: resource)
                      : SupportVideo(resource: resource),
                ),
              if (page.hasMore || _page > 1)
                SupportPager(
                  page: _page,
                  hasMore: page.hasMore,
                  changePage: (value) => setState(() => _page = value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class SupportUpdatesScreen extends ConsumerStatefulWidget {
  const SupportUpdatesScreen({super.key});

  @override
  ConsumerState<SupportUpdatesScreen> createState() =>
      _SupportUpdatesScreenState();
}

class _SupportUpdatesScreenState extends ConsumerState<SupportUpdatesScreen> {
  int _page = 1;
  final _opening = <String>{};

  Future<void> _open(SupportJson item) async {
    final id = item['id'] as String;
    if (_opening.contains(id)) return;
    setState(() => _opening.add(id));
    try {
      if (item['readAt'] == null) {
        await ref.read(supportApiProvider).markRead(id);
        if (!mounted) return;
        ref.invalidate(supportNotificationsProvider(_page));
      }
      if (item['ticketId'] case final String ticketId) {
        if (mounted) await context.push('$supportPath/tickets/$ticketId');
      } else if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(item['title'] as String),
            content: Text(item['message'] as String),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (_) {
      if (mounted) showError(context, 'Could not open this update. Try again.');
    } finally {
      if (mounted) setState(() => _opening.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = supportNotificationsProvider(_page);
    final signedIn = ref.watch(sessionProvider).value != null;
    final updates = signedIn ? ref.watch(provider) : null;
    return Scaffold(
      appBar: const PgHeader(title: 'Support updates'),
      body: _LibraryScroll(
        onRefresh: () async {
          if (!signedIn) return;
          await ref
              .refresh(provider.future)
              .then<void>((_) {}, onError: (Object _, StackTrace _) {});
        },
        children:
            updates?.when(
              loading: () => [const SupportLoading()],
              error: (_, _) => [
                SupportFeedback(
                  'Could not load updates.',
                  retry: () => ref.invalidate(provider),
                ),
              ],
              data: (page) => [
                if (page.items.isEmpty)
                  const SupportFeedback('No support updates yet.'),
                for (final item in page.items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        item['readAt'] == null
                            ? Icons.mark_email_unread_outlined
                            : Icons.drafts_outlined,
                      ),
                      title: Text(
                        item['title'] as String,
                        style: item['readAt'] == null
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null,
                      ),
                      subtitle: Text(
                        '${item['message']}\n${DateFormat.yMMMd().add_jm().format(DateTime.parse(item['createdAt'] as String).toLocal())}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _opening.contains(item['id'])
                          ? null
                          : () => _open(item),
                    ),
                  ),
                if (page.hasMore || _page > 1)
                  SupportPager(
                    page: _page,
                    hasMore: page.hasMore,
                    changePage: (value) => setState(() => _page = value),
                  ),
              ],
            ) ??
            [const SupportFeedback('Sign in to view your support updates.')],
      ),
    );
  }
}

class _LibraryScroll extends StatelessWidget {
  const _LibraryScroll({required this.onRefresh, required this.children});
  final RefreshCallback onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: ListView(
      padding: const EdgeInsets.all(18),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    ),
  );
}
