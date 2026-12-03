import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';

typedef _HomeTool = ({
  String title,
  String path,
  IconData icon,
  Color tint,
  Color ink,
});

const _tools = <_HomeTool>[
  (
    title: 'Add tenant',
    path: '/tenants/new',
    icon: Icons.person_add_alt_rounded,
    tint: Color(0xffedeaff),
    ink: Color(0xff5141a5),
  ),
  (
    title: 'Collect payment',
    path: '/action/collect',
    icon: Icons.payments_outlined,
    tint: Color(0xffe2f4ed),
    ink: Color(0xff19654c),
  ),
  (
    title: 'Add due',
    path: '/action/due',
    icon: Icons.note_add_outlined,
    tint: Color(0xfffff2da),
    ink: Color(0xff865003),
  ),
  (
    title: 'Add expense',
    path: '/action/expense',
    icon: Icons.receipt_long_outlined,
    tint: Color(0xffe1f0ff),
    ink: Color(0xff285e9f),
  ),
  (
    title: 'Announcements',
    path: '/action/announcements',
    icon: Icons.campaign_outlined,
    tint: Color(0xfffce8ee),
    ink: Color(0xff953e60),
  ),
  (
    title: 'Complaints',
    path: '/action/complaints',
    icon: Icons.support_agent_rounded,
    tint: Color(0xffe6ebff),
    ink: Color(0xff3954a0),
  ),
];

bool _needsStackedCards(BuildContext context, double width) =>
    width < 280 || MediaQuery.textScalerOf(context).scale(14) > 22;

class HomeSmartTools extends StatelessWidget {
  const HomeSmartTools({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stacked = _needsStackedCards(context, constraints.maxWidth);
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: _SectionTitle('Smart tools')),
              TextButton(
                onPressed: () => context.go('/all'),
                child: const Text('View all'),
              ),
            ],
          ),
          if (stacked)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final tool in _tools)
                  _ToolTile(tool: tool, horizontal: true),
              ],
            )
          else
            SizedBox(
              height: 98 + 24 * scale,
              child: ListView.separated(
                key: const PageStorageKey('home-tools'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 2),
                itemCount: _tools.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) => SizedBox(
                  width: (104 + 25 * (scale - 1)).clamp(96.0, 155.0),
                  child: _ToolTile(tool: _tools[index]),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.tool, this.horizontal = false});
  final _HomeTool tool;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? tool.tint : tool.ink;
    final icon = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: dark ? .10 : .6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(tool.icon, color: ink, size: 25),
    );
    final title = Text(
      tool.title,
      maxLines: horizontal ? null : 3,
      overflow: horizontal ? null : TextOverflow.ellipsis,
      style: theme.textTheme.labelLarge?.copyWith(
        height: 1.18,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    );
    return Material(
      color: dark ? tool.tint.withValues(alpha: .16) : tool.tint,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(tool.path),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: horizontal
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Expanded(child: title),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: title),
                    const SizedBox(height: 5),
                    Center(child: icon),
                  ],
                ),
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
