import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../../shared/components/tab_scaffold.dart';

typedef _Shortcut = (String label, IconData icon, String path);

const _sections = <String, List<_Shortcut>>{
  'People': [
    ('Add tenant', Icons.person_add_alt_1_outlined, '/tenants/new'),
    ('Add lead', Icons.person_search_outlined, '/action/lead'),
    ('Add team member', Icons.groups_outlined, '/action/team'),
    ('Send announcement', Icons.campaign_outlined, '/action/announcements'),
  ],
  'Money': [
    ('Collect payment', Icons.payments_outlined, '/action/collect'),
    ('Add due', Icons.note_add_outlined, '/action/due'),
    ('Add expense', Icons.receipt_long_outlined, '/action/expense'),
    ('Reports', Icons.analytics_outlined, '/action/report'),
  ],
  'Property': [
    ('Explore listings', Icons.travel_explore, '/explore'),
    ('Add room', Icons.bed_outlined, '/rooms/new'),
    ('Add property', Icons.apartment_outlined, '/properties/new'),
    ('Complaints', Icons.report_problem_outlined, '/action/complaints'),
  ],
};

class AllScreen extends StatefulWidget {
  const AllScreen({super.key});
  @override
  State<AllScreen> createState() => _AllState();
}

class _AllState extends State<AllScreen> {
  String search = '';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final matches = <String, List<_Shortcut>>{
      for (final section in _sections.entries)
        section.key: [
          for (final action in section.value)
            if (action.$1.toLowerCase().contains(search) ||
                section.key.toLowerCase().contains(search))
              action,
        ],
    };
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 52,
        titleSpacing: 0,
        backgroundColor: PgTheme.mainHeaderSurface(context),
        foregroundColor: colors.onSurface,
        title: const PgToolbarTitle(title: 'All'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          SearchField(
            hint: 'Search shortcuts',
            onChanged: (value) =>
                setState(() => search = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 16),
          for (final section in matches.entries)
            if (section.value.isNotEmpty)
              _ShortcutGroup(label: section.key, actions: section.value),
          if (matches.values.every((items) => items.isEmpty))
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No shortcuts found')),
            ),
        ],
      ),
    );
  }
}

class _ShortcutGroup extends StatelessWidget {
  const _ShortcutGroup({required this.label, required this.actions});

  final String label;
  final List<_Shortcut> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              child: Semantics(
                header: true,
                child: Text(label, style: theme.textTheme.titleMedium),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final columns = (constraints.maxWidth / (102 * scale))
                    .floor()
                    .clamp(1, 4);
                return Wrap(
                  children: [
                    for (final (label, icon, path) in actions)
                      SizedBox(
                        width: constraints.maxWidth / columns,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => context.push(path),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 10,
                            ),
                            child: Column(
                              spacing: 8,
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: colors.primaryContainer,
                                  foregroundColor: colors.onPrimaryContainer,
                                  child: Icon(icon, size: 21),
                                ),
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
