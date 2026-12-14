import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';

bool _needsStackedCards(BuildContext context, double width) =>
    width < 280 || MediaQuery.textScalerOf(context).scale(14) > 22;

class HomeViewAll extends StatelessWidget {
  const HomeViewAll(this.onPressed, {super.key});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('View All'),
        const SizedBox(width: 5),
        CircleAvatar(
          radius: 9,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: const Icon(Icons.chevron_right, size: 16),
        ),
      ],
    ),
  );
}

class HomeSmartTools extends StatefulWidget {
  const HomeSmartTools({super.key});
  @override
  State<HomeSmartTools> createState() => _ToolsState();
}

class _ToolsState extends State<HomeSmartTools> {
  static const tools = [
    ('Add tenant', '/tenants/new', Icons.person_add_alt_outlined),
    ('Add Complaint', '/action/complaint-new', Icons.contact_support_outlined),
    ('Collect Payment', '/action/collect', Icons.payments_outlined),
    ('Send Update', '/action/announcements', Icons.send_outlined),
    ('Add due', '/action/due', Icons.note_add_outlined),
    ('Complaints', '/action/complaints', Icons.support_agent_outlined),
    ('Add expense', '/action/expense', Icons.receipt_long_outlined),
  ];
  bool second = false;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: Row(
                children: [
                  const Expanded(child: _SectionTitle('Quick Actions')),
                  HomeViewAll(() => context.go('/all')),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final width = (box.maxWidth / 3.72).clamp(
                  MediaQuery.textScalerOf(context).scale(90),
                  double.infinity,
                );
                return NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    final value =
                        n.metrics.pixels > n.metrics.maxScrollExtent / 2;
                    if (value != second) setState(() => second = value);
                    return false;
                  },
                  child: SingleChildScrollView(
                    key: const PageStorageKey('home-tools'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (name, path, icon) in tools)
                          SizedBox(
                            width: width,
                            child: InkWell(
                              onTap: () => context.push(path),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: colors.primary.withValues(
                                      alpha: .1,
                                    ),
                                    child: Icon(
                                      icon,
                                      color: colors.primary,
                                      size: 23,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      name,
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            fontSize: 13,
                                            height: 1.25,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final active in [!second, second])
                  Padding(
                    padding: const EdgeInsets.all(2),
                    child: CircleAvatar(
                      radius: active ? 4.5 : 3.5,
                      backgroundColor: active
                          ? colors.onSurface
                          : colors.outlineVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

typedef _HomeService = ({
  String title,
  String description,
  String action,
  String route,
  IconData icon,
  Color top,
  Color bottom,
});

const _services = <_HomeService>[
  (
    title: 'Rent collection',
    description:
        'Open Money to track collections, review dues and find payment links.',
    action: 'Open Money',
    route: '/money',
    icon: Icons.account_balance_wallet_outlined,
    top: Color(0xff244ca8),
    bottom: Color(0xff162c69),
  ),
  (
    title: 'Property operations',
    description: 'See your rooms, bed availability and occupancy in one place.',
    action: 'Open Property',
    route: '/property',
    icon: Icons.apartment_rounded,
    top: Color(0xff08786b),
    bottom: Color(0xff004f4a),
  ),
  (
    title: 'Performance insights',
    description:
        'See how rent, occupancy and expenses change across properties.',
    action: 'View analytics',
    route: '/analytics',
    icon: Icons.auto_graph_rounded,
    top: Color(0xff644188),
    bottom: Color(0xff46255d),
  ),
];

class HomePlatformServices extends StatefulWidget {
  const HomePlatformServices({super.key});

  @override
  State<HomePlatformServices> createState() => _HomePlatformServicesState();
}

class _HomePlatformServicesState extends State<HomePlatformServices> {
  final _pages = PageController(viewportFraction: .94);
  int _currentPage = 0;

  void _goTo(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      unawaited(
        _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scaledText = MediaQuery.textScalerOf(context).scale(14);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = _needsStackedCards(context, constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SectionTitle('Platform services'),
            const SizedBox(height: 10),
            if (stacked)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  for (final service in _services)
                    _ServiceCard(service: service, stacked: true),
                ],
              )
            else ...[
              SizedBox(
                height: 186 + 5 * scaledText,
                child: PageView.builder(
                  key: const PageStorageKey('home-services'),
                  controller: _pages,
                  padEnds: false,
                  allowImplicitScrolling: true,
                  itemCount: _services.length,
                  onPageChanged: (page) => setState(() => _currentPage = page),
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _ServiceCard(service: _services[index]),
                  ),
                ),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var page = 0; page < _services.length; page++)
                      Semantics(
                        selected: page == _currentPage,
                        child: IconButton(
                          tooltip: 'Show ${_services[page].title}',
                          onPressed: () => _goTo(page),
                          icon: Container(
                            width: page == _currentPage ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: page == _currentPage
                                  ? scheme.primary
                                  : scheme.outline,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, this.stacked = false});
  final _HomeService service;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final typography = Theme.of(context).textTheme;
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [service.top, service.bottom],
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -8,
              top: -14,
              child: ExcludeSemantics(
                child: Icon(
                  service.icon,
                  size: 136,
                  color: const Color(0x27ffffff),
                ),
              ),
            ),
            InkWell(
              onTap: () {
                if (service.route == '/analytics') {
                  context.push(service.route);
                } else {
                  context.go(service.route);
                }
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  mainAxisSize: stacked ? MainAxisSize.min : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0x26ffffff),
                      ),
                      child: Icon(service.icon, color: Colors.white, size: 23),
                    ),
                    if (stacked) const SizedBox(height: 14) else const Spacer(),
                    Text(
                      service.title,
                      style: typography.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      service.description,
                      style: typography.bodyMedium?.copyWith(
                        color: const Color(0xffeef3ff),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          service.action,
                          style: typography.labelLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomePropertyAction extends ConsumerWidget {
  const HomePropertyAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedPropertyProvider);
    return Card(
      color: PgTheme.cardBg(context),
      margin: EdgeInsets.zero,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: const Icon(Icons.apartment_outlined),
        title: Text(
          selected == null
              ? 'Choose or add a property'
              : 'Manage selected property',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push('/properties/select'),
      ),
    );
  }
}
