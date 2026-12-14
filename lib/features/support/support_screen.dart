import 'package:mobile/shared/components/pg_toast.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/di/providers.dart';
import '../../core/design_system/theme.dart';
import '../../shared/components/common.dart';
import 'support_data.dart';
import 'support_forms.dart';
import 'support_widgets.dart';

typedef SupportFilters = ({String? status, String? priority});
const _noFilters = (status: null, priority: null);
const _resolved = {'RESOLVED', 'CLOSED'};

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key, this.initialAction});
  final String? initialAction;

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialAction == 'tickets' ? 1 : 0,
    animationDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
  );
  Timer? _debounce;
  String _search = '';
  SupportFilters _filters = _noFilters;
  bool _initialActionHandled = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _changeSearch(String value) {
    _debounce?.cancel();
    if (value.isEmpty) {
      setState(() => _search = '');
    } else {
      _debounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _search = value.trim());
      });
    }
    setState(() {});
  }

  void _signIn(String action) {
    context.push(
      Uri(
        path: '/login',
        queryParameters: {'next': supportPath, 'supportAction': action},
      ).toString(),
    );
  }

  Future<void> _issue() async {
    if (ref.read(sessionProvider).value == null) {
      _signIn('issue');
      return;
    }
    final number = await showIssueForm(context);
    if (!mounted || number == null) return;
    ref.invalidate(supportTicketsProvider);
    ref.invalidate(supportNotificationsProvider);
    _debounce?.cancel();
    setState(() {
      _filters = _noFilters;
      _search = '';
      _searchController.clear();
    });
    _tabs.animateTo(
      1,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : null,
    );
    ScaffoldMessenger.of(context)
        .showSnackBar(pgToast(ToastKind.success, content: Text('Ticket PG-$number submitted.')));
  }

  Future<void> _demo() async {
    if (ref.read(sessionProvider).value == null) {
      _signIn('demo');
      return;
    }
    final booked = await showDemoForm(context);
    if (!mounted || booked != true) return;
    ref.invalidate(supportNotificationsProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      pgToast(ToastKind.success,
        content: Text(
          'Demo requested. Check Support updates for confirmation.',
        ),
      ),
    );
  }

  Future<void> _filter() async {
    final selected = await showModalBottomSheet<SupportFilters>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _TicketFilterSheet(initial: _filters, tab: _tabs.index),
    );
    if (mounted && selected != null) setState(() => _filters = selected);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final signedIn = session.value != null;
    if (!_initialActionHandled && signedIn && widget.initialAction != null) {
      _initialActionHandled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (widget.initialAction) {
          case 'issue':
            unawaited(_issue());
          case 'demo':
            unawaited(_demo());
        }
      });
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final light = theme.brightness == Brightness.light;
    final header = PgTheme.subtleHeaderBg(context);
    final canvas = theme.scaffoldBackgroundColor;
    final searching = _search.isNotEmpty || _filters != _noFilters;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: canvas,
        body: ColoredBox(
          color: header,
          child: SafeArea(
            bottom: false,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: _SupportHeader(
                    controller: _searchController,
                    onSearchChanged: _changeSearch,
                    onFilter: _filter,
                    filtered: _filters != _noFilters,
                    signedIn: signedIn,
                  ),
                ),
                SliverAppBar(
                  primary: false,
                  pinned: true,
                  toolbarHeight: 0,
                  automaticallyImplyLeading: false,
                  backgroundColor: header,
                  scrolledUnderElevation: 0,
                  bottom: TabBar(
                    controller: _tabs,
                    isScrollable:
                        MediaQuery.textScalerOf(context).scale(14) > 19,
                    tabAlignment:
                        MediaQuery.textScalerOf(context).scale(14) > 19
                        ? TabAlignment.center
                        : null,
                    indicatorColor: scheme.primary,
                    labelColor: scheme.primary,
                    unselectedLabelColor: scheme.onSurfaceVariant,
                    dividerColor: scheme.outlineVariant,
                    tabs: const [
                      Tab(text: 'Overview'),
                      Tab(text: 'In Progress'),
                      Tab(text: 'Resolved'),
                    ],
                  ),
                ),
              ],
              body: ColoredBox(
                color: canvas,
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    if (searching)
                      _TicketList(
                        key: const ValueKey('all'),
                        search: _search,
                        group: null,
                        filters: _filters,
                        signedIn: signedIn,
                        signIn: () => _signIn('tickets'),
                      )
                    else
                      _SupportOverview(onDemo: _demo),
                    _TicketList(
                      key: const ValueKey('active'),
                      search: _search,
                      group: 'ACTIVE',
                      filters: _filters,
                      signedIn: signedIn,
                      signIn: () => _signIn('tickets'),
                    ),
                    _TicketList(
                      key: const ValueKey('resolved'),
                      search: _search,
                      group: 'RESOLVED',
                      filters: _filters,
                      signedIn: signedIn,
                      signIn: () => _signIn('tickets'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: ColoredBox(
          color: canvas,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: session.isLoading && session.value == null
                          ? null
                          : _issue,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      label: const Text('Report an Issue'),
                      icon: const Icon(Icons.send_outlined, size: 20),
                      iconAlignment: IconAlignment.end,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SupportHeader extends StatelessWidget {
  const _SupportHeader({
    required this.controller,
    required this.onSearchChanged,
    required this.onFilter,
    required this.filtered,
    required this.signedIn,
  });
  final TextEditingController controller;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilter;
  final bool filtered;
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go('/explore'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text(
                      'Support',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (signedIn)
                    IconButton(
                      tooltip: 'Support updates',
                      onPressed: () => context.push('$supportPath/updates'),
                      icon: const Icon(Icons.notifications_none_rounded),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final heading = Text(
                      'Hi, how can we help?',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    );
                    const contacts = SupportContactActions(includeEmail: true);
                    if (constraints.maxWidth < 360 ||
                        MediaQuery.textScalerOf(context).scale(14) > 19) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          heading,
                          const SizedBox(height: 4),
                          contacts,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: heading),
                        const SizedBox(width: 10),
                        contacts,
                      ],
                    );
                  },
                ),
              ),
              Text(
                '$supportPhone · $supportEmail',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                onChanged: onSearchChanged,
                maxLength: 120,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                decoration: InputDecoration(
                  hintText: 'Search tickets',
                  counterText: '',
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            controller.clear();
                            onSearchChanged('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        tooltip: filtered
                            ? 'Ticket filters applied'
                            : 'Filter tickets',
                        onPressed: onFilter,
                        icon: Badge(
                          isLabelVisible: filtered,
                          child: const Icon(Icons.filter_list_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketFilterSheet extends StatefulWidget {
  const _TicketFilterSheet({required this.initial, required this.tab});
  final SupportFilters initial;
  final int tab;

  @override
  State<_TicketFilterSheet> createState() => _TicketFilterSheetState();
}

class _TicketFilterSheetState extends State<_TicketFilterSheet> {
  late SupportFilters _value = widget.initial;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Filter tickets', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          const Text('Status'),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in supportStatuses.entries)
                if (widget.tab == 0 ||
                    (_resolved.contains(entry.key) == (widget.tab == 2)))
                  FilterChip(
                    label: Text(entry.value),
                    selected: _value.status == entry.key,
                    onSelected: (selected) => setState(
                      () => _value = (
                        status: selected ? entry.key : null,
                        priority: _value.priority,
                      ),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Priority'),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in supportPriorities.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _value.priority == entry.key,
                  onSelected: (selected) => setState(
                    () => _value = (
                      status: _value.status,
                      priority: selected ? entry.key : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(_noFilters),
                child: const Text('Clear filters'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_value),
                child: const Text('Apply filters'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SupportOverview extends ConsumerWidget {
  const _SupportOverview({required this.onDemo});
  final VoidCallback onDemo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const tutorials = (
      kind: SupportResourceKind.tutorial,
      page: 1,
      limit: 2,
      search: null as String?,
    );
    const faqs = (
      kind: SupportResourceKind.faq,
      page: 1,
      limit: 3,
      search: null as String?,
    );
    final videos = ref.watch(supportResourcesProvider(tutorials));
    final questions = ref.watch(supportResourcesProvider(faqs));
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.refresh(supportResourcesProvider(tutorials).future),
          ref.refresh(supportResourcesProvider(faqs).future),
        ]).catchError((Object _) => <SupportPage<SupportResource>>[]);
      },
      child: ListView(
        key: const PageStorageKey('support-overview'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        children: [
          _OverviewSection(
            title: 'Watch Tutorials',
            onViewAll: () => context.push('$supportPath/tutorials'),
            child: videos.when(
              loading: () => const SupportLoading(count: 1, height: 118),
              error: (_, _) => SupportFeedback(
                'Could not load tutorials.',
                retry: () =>
                    ref.invalidate(supportResourcesProvider(tutorials)),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return SupportFeedback(
                    'No tutorials are available here yet.',
                    actionLabel: 'Open YouTube channel',
                    action: () => openSupportLink(context, supportYouTube),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 280 ||
                        MediaQuery.textScalerOf(context).scale(14) > 21) {
                      return Column(
                        children: [
                          for (final video in page.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: SupportVideo(
                                resource: video,
                                compact: true,
                              ),
                            ),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (index, video) in page.items.indexed) ...[
                          if (index > 0) const SizedBox(width: 12),
                          Expanded(
                            child: SupportVideo(resource: video, compact: true),
                          ),
                        ],
                        if (page.items.length == 1) const Spacer(),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          _OverviewWidth(child: _DemoBanner(onDemo: onDemo)),
          const SizedBox(height: 20),
          _OverviewSection(
            title: 'FAQs',
            onViewAll: () => context.push('$supportPath/faqs'),
            child: questions.when(
              loading: () => const SupportLoading(),
              error: (_, _) => SupportFeedback(
                'Could not load FAQs.',
                retry: () => ref.invalidate(supportResourcesProvider(faqs)),
              ),
              data: (page) => page.items.isEmpty
                  ? const SupportFeedback('No FAQs have been published yet.')
                  : Column(
                      children: [
                        for (final faq in page.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SupportFaq(resource: faq),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          const _OverviewSection(
            title: 'Need help fast?',
            child: _SupportContacts(),
          ),
        ],
      ),
    );
  }
}

class _OverviewWidth extends StatelessWidget {
  const _OverviewWidth({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: child,
    ),
  );
}

class _OverviewSection extends StatelessWidget {
  const _OverviewSection({
    required this.title,
    required this.child,
    this.onViewAll,
  });
  final String title;
  final Widget child;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) => _OverviewWidth(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (onViewAll != null)
              TextButton.icon(
                onPressed: onViewAll,
                label: const Text('View All'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner({required this.onDemo});
  final VoidCallback onDemo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: PgTheme.headerGradient(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Book Demo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'See PgInfo in action',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FilledButton(
                onPressed: onDemo,
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primaryFixed,
                  foregroundColor: scheme.onPrimaryFixed,
                ),
                child: const Text('Reserve Now', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportContacts extends StatelessWidget {
  const _SupportContacts();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (name, subtitle) in const [
        ('Arun', 'Get help with your PgInfo account.'),
        ('Arvind', 'Get help with day-to-day property management.'),
        ('Krishna', 'Ask about getting started or booking a demo.'),
      ])
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(child: Icon(Icons.person_outline_rounded)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(subtitle),
                      Text(
                        supportPhone,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: SupportContactActions(name: name),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _TicketList extends ConsumerStatefulWidget {
  const _TicketList({
    super.key,
    required this.search,
    required this.group,
    required this.filters,
    required this.signedIn,
    required this.signIn,
  });
  final String search;
  final String? group;
  final SupportFilters filters;
  final bool signedIn;
  final VoidCallback signIn;

  @override
  ConsumerState<_TicketList> createState() => _TicketListState();
}

class _TicketListState extends ConsumerState<_TicketList> {
  int _page = 1;

  @override
  void didUpdateWidget(covariant _TicketList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search ||
        oldWidget.filters != widget.filters) {
      _page = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = (
      group: widget.group,
      search: widget.search,
      status: widget.filters.status,
      priority: widget.filters.priority,
      page: _page,
    );
    final provider = supportTicketsProvider(request);
    final tickets = widget.signedIn ? ref.watch(provider) : null;
    final content =
        tickets?.when(
          loading: () => [const SupportLoading()],
          error: (_, _) => [
            SupportFeedback(
              'Could not load tickets.',
              retry: () => ref.invalidate(provider),
            ),
          ],
          data: (page) => <Widget>[
            if (page.items.isEmpty)
              SupportFeedback(
                widget.search.isNotEmpty || widget.filters != _noFilters
                    ? 'No tickets match your search or filters.'
                    : widget.group == 'RESOLVED'
                    ? 'No resolved tickets yet.'
                    : 'No active tickets yet.',
              ),
            for (final ticket in page.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _TicketCard(ticket: ticket),
              ),
            if (page.hasMore || _page > 1)
              SupportPager(
                page: _page,
                hasMore: page.hasMore,
                changePage: (value) => setState(() => _page = value),
              ),
          ],
        ) ??
        [
          SupportFeedback(
            'Sign in to view your support tickets.',
            actionLabel: 'Sign in',
            action: widget.signIn,
          ),
        ];
    return RefreshIndicator(
      onRefresh: () async {
        if (!widget.signedIn) return;
        await ref
            .refresh(provider.future)
            .then<void>((_) {}, onError: (Object _, StackTrace _) {});
      },
      child: ListView(
        key: PageStorageKey('support-tickets-${widget.group}'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        children: [
          for (final child in content)
            _OverviewWidth(
              child: SizedBox(width: double.infinity, child: child),
            ),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});
  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) => PgCard(
    onTap: () => context.push('$supportPath/tickets/${ticket.id}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              ticket.reference,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            _StatusPill(status: ticket.status),
            if (ticket.priority == 'URGENT') const Text('Urgent'),
          ],
        ),
        const SizedBox(height: 8),
        Text(ticket.description, maxLines: 3, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 6),
        Text(
          DateFormat.yMMMd().add_jm().format(ticket.updatedAt),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          supportStatuses[status] ?? status,
          style: TextStyle(fontSize: 12, color: scheme.onSecondaryContainer),
        ),
      ),
    );
  }
}

class SupportTicketScreen extends ConsumerWidget {
  const SupportTicketScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = supportTicketProvider(id);
    final signedIn = ref.watch(sessionProvider).value != null;
    final result = signedIn ? ref.watch(provider) : null;
    final ticket = result?.value;
    return Scaffold(
      appBar: PgHeader(title: ticket?.reference ?? 'Support ticket'),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _OverviewWidth(
            child: SizedBox(
              width: double.infinity,
              child:
                  result?.when(
                    loading: () => const SupportLoading(),
                    error: (_, _) => SupportFeedback(
                      'Could not load this ticket.',
                      retry: () => ref.invalidate(provider),
                    ),
                    data: (ticket) => _TicketDetails(ticket: ticket),
                  ) ??
                  const SupportFeedback('Sign in to view this ticket.'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketDetails extends ConsumerWidget {
  const _TicketDetails({required this.ticket});
  final SupportTicket ticket;

  Future<void> _openAttachment(
    BuildContext context,
    WidgetRef ref,
    String attachmentId,
  ) async {
    try {
      final link = await ref
          .read(supportApiProvider)
          .attachment(ticket.id, attachmentId);
      if (context.mounted) await openSupportLink(context, link);
    } catch (_) {
      if (context.mounted) showError(context, 'Could not open the attachment.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final timeline = <SupportJson>[];
    for (final event in ticket.events.reversed) {
      if (timeline.isEmpty || timeline.last['status'] != event['status']) {
        timeline.add(event);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _StatusPill(status: ticket.status),
            Text(
              '${supportPriorities[ticket.priority] ?? ticket.priority} priority',
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text('Reported issue', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        SelectableText(ticket.description),
        if (ticket.resolution case final resolution?) ...[
          const SizedBox(height: 20),
          Text('Resolution', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          SelectableText(resolution),
        ],
        if (ticket.attachments.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Attachments', style: theme.textTheme.titleMedium),
          for (final attachment in ticket.attachments)
            ListTile(
              leading: const Icon(Icons.attachment_rounded),
              title: Text(attachment['filename'] as String),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () =>
                  _openAttachment(context, ref, attachment['id'] as String),
            ),
        ],
        const SizedBox(height: 20),
        Text('Status history', style: theme.textTheme.titleMedium),
        for (final event in timeline.reversed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history_rounded),
            title: Text(supportStatuses[event['status']] ?? 'Updated'),
            subtitle: Text(
              DateFormat.yMMMd().add_jm().format(
                DateTime.parse(event['createdAt'] as String).toLocal(),
              ),
            ),
          ),
      ],
    );
  }
}
