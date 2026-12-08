import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';

import '../../core/design_system/theme.dart';
import 'common.dart';

/// The title can collapse while the horizontally scrollable tab strip stays pinned.
class PgTabScaffold extends StatefulWidget {
  const PgTabScaffold({
    super.key,
    required this.title,
    required this.labels,
    required this.children,
    this.allowPageSwipe = false,
    this.showBack = false,
  });

  final String title;
  final List<String> labels;
  final List<Widget> children;
  final bool allowPageSwipe;
  final bool showBack;

  @override
  State<PgTabScaffold> createState() => _PgTabScaffoldState();
}

class _PgTabScaffoldState extends State<PgTabScaffold>
    with TickerProviderStateMixin {
  late final _tabs = TabController(length: widget.labels.length, vsync: this)
    ..addListener(_onTabChange);
  late final _toolbar = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 190),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final _height = _toolbar.drive(CurveTween(curve: Curves.easeOutCubic));
  int _index = 0;
  double _travel = 0;
  bool _toolbarVisible = true;
  ScrollDirection _scrollDirection = ScrollDirection.idle;

  void _onTabChange() {
    if (_tabs.index == _index) return;
    _index = _tabs.index;
    _travel = 0;
    _scrollDirection = ScrollDirection.idle;
    FocusScope.of(context).unfocus();
    _showToolbar(true);
  }

  void _showToolbar(bool visible) {
    if (_toolbarVisible == visible) return;
    _toolbarVisible = visible;
    if (MediaQuery.disableAnimationsOf(context)) {
      _toolbar.value = visible ? 1 : 0;
    } else if (visible) {
      _toolbar.forward();
    } else {
      _toolbar.reverse();
    }
  }

  bool _onScroll(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axis != Axis.vertical) return false;
    if (event is UserScrollNotification) {
      _scrollDirection = event.direction;
      return false;
    }
    if (event is! ScrollUpdateNotification) return false;
    if (event.metrics.pixels <= event.metrics.minScrollExtent + 1) {
      _travel = 0;
      _showToolbar(true);
      return false;
    }
    final delta = event.scrollDelta;
    if (delta == null || delta == 0) return false;
    if (event.dragDetails == null) {
      // Pointer scrolling has no drag details. Ignore idle/layout changes and
      // movement that runs against the user's direction, such as a rebound.
      final direction = delta < 0
          ? ScrollDirection.forward
          : ScrollDirection.reverse;
      if (_scrollDirection != direction) return false;
    }
    if (_travel.sign != delta.sign) _travel = 0;
    _travel += delta;
    if (delta < 0 && _travel <= -12) _showToolbar(true);
    if (delta > 0 && _travel >= 20) _showToolbar(false);
    return false;
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTabChange)
      ..dispose();
    _toolbar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final headerSurface = PgTheme.mainHeaderSurface(context);
    final labels = widget.labels;
    assert(
      labels.isEmpty
          ? widget.children.length == 1
          : labels.length == widget.children.length,
    );
    return Scaffold(
      body: Column(
        children: [
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: Material(
              color: headerSurface,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _toolbar,
                      builder: (_, child) => ExcludeSemantics(
                        excluding: _toolbar.isDismissed,
                        child: SizeTransition(
                          sizeFactor: _height,
                          alignment: Alignment.topCenter,
                          child: child,
                        ),
                      ),
                      child: PgToolbarTitle(
                        title: widget.title,
                        showBack: widget.showBack,
                      ),
                    ),
                    if (labels.isNotEmpty)
                      TabBar(
                        controller: _tabs,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 4,
                        ),
                        labelPadding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 14,
                        ),
                        labelColor: scheme.onSurface,
                        unselectedLabelColor: scheme.onSurfaceVariant,
                        indicatorSize: TabBarIndicatorSize.label,
                        indicatorColor: scheme.primary,
                        indicatorWeight: 3,
                        dividerColor: scheme.outlineVariant,
                        tabs: [for (final label in labels) Tab(text: label)],
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: labels.isEmpty
                ? NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: widget.children.single,
                  )
                : TabBarView(
                    controller: _tabs,
                    physics: widget.allowPageSwipe
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    children: [
                      for (final (i, child) in widget.children.indexed)
                        NotificationListener<ScrollNotification>(
                          onNotification: (event) =>
                              i == _tabs.index && _onScroll(event),
                          child: _KeepTabAlive(child: child),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _KeepTabAlive extends StatefulWidget {
  const _KeepTabAlive({required this.child});

  final Widget child;

  @override
  State<_KeepTabAlive> createState() => _KeepTabAliveState();
}

class _KeepTabAliveState extends State<_KeepTabAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class PgToolbarTitle extends StatelessWidget {
  const PgToolbarTitle({super.key, required this.title, this.showBack = false});

  final String title;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(start: showBack ? 4 : 16, end: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            if (showBack) const BackButton(),
            const PgLogo(size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PgFilterButton extends StatelessWidget {
  const PgFilterButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Badge(isLabelVisible: active, child: const Icon(Icons.tune_rounded)),
  );
}

typedef PgFilterGroup = ({String title, Map<String, String> options});

Future<Map<String, String>?> openPgFilters(
  BuildContext context, {
  required String title,
  required Map<String, String> values,
  required Map<String, PgFilterGroup> groups,
}) {
  FocusScope.of(context).unfocus();
  return Navigator.of(context, rootNavigator: true).push<Map<String, String>>(
    MaterialPageRoute(
      builder: (_) =>
          _FilterScreen(title: title, values: values, groups: groups),
    ),
  );
}

class _FilterScreen extends StatefulWidget {
  const _FilterScreen({
    required this.title,
    required this.values,
    required this.groups,
  });

  final String title;
  final Map<String, String> values;
  final Map<String, PgFilterGroup> groups;

  @override
  State<_FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<_FilterScreen> {
  late final _values = Map<String, String>.of(widget.values);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PgHeader(
      title: widget.title,
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: _values.isEmpty ? null : () => setState(_values.clear),
          child: const Text('Reset'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in widget.groups.entries) ...[
          Text(
            entry.value.title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: !_values.containsKey(entry.key),
                onSelected: (_) => setState(() => _values.remove(entry.key)),
              ),
              for (final option in entry.value.options.entries)
                ChoiceChip(
                  label: Text(option.value),
                  selected: _values[entry.key] == option.key,
                  onSelected: (_) =>
                      setState(() => _values[entry.key] = option.key),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: FilledButton(
        onPressed: () => Navigator.pop(context, _values),
        child: const Text('Apply filters'),
      ),
    ),
  );
}
