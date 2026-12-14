import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../money/money_data.dart' show moneyAmount;
import 'home_actions.dart';
import 'property_overview.dart';

import 'rewind.dart';

class HomeOverview extends ConsumerWidget {
  const HomeOverview({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    void openRewind() {
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => const RentalRewind()));
    }

    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    final year = previous.year.toString();
    final month = DateFormat.MMMM('en_US').format(previous);
    Widget box(Widget child, {bool analytics = false}) => Material(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: c.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      color: analytics
          ? Color.alphaBlend(c.primary.withValues(alpha: .09), c.surface)
          : c.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: analytics
            ? () => context.push('/analytics')
            : () => context.go('/money'),
        child: Padding(padding: const EdgeInsets.all(14), child: child),
      ),
    );
    final analytics = box(
      Row(
        children: [
          Expanded(
            child: Text(
              'View Analytics Dashboard',
              style: type.titleSmall?.copyWith(height: 1.45),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Icon(Icons.auto_graph_rounded, color: c.primary, size: 32),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ],
      ),
      analytics: true,
    );
    final collection = box(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Image.asset(
            'assets/images/collection.png',
            width: 44,
            height: 30,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 10),
          ref
              .watch(dashboardProvider)
              .when(
                data: (v) {
                  final n = v['financial']?['todayCollectedPaise'];
                  return Text(
                    n is num ? moneyAmount(n) : 'Total unavailable',
                    style: type.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
                loading: () => const PgSkeleton(width: 90, height: 22),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(dashboardProvider),
                  child: const Text('Retry collection total'),
                ),
              ),
          Text(
            "Today's collection",
            style: type.bodySmall?.copyWith(color: c.onSurfaceVariant),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('home-overview'),
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(c.primary.withValues(alpha: .07), c.surface),
                c.surface,
              ],
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Overview',
                          style: type.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Tooltip(
                          message: "Today's total includes confirmed payments after refunds.",
                          triggerMode: TooltipTriggerMode.tap,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(Icons.info_outline, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (_, box) =>
                    box.maxWidth < MediaQuery.textScalerOf(context).scale(268)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [analytics, collection],
                      )
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: analytics),
                            const SizedBox(width: 14),
                            Expanded(child: collection),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          button: true,
          label: 'View Your Previous Month Rental Rewind, $month $year',
          excludeSemantics: true,
          onTap: openRewind,
          child: GestureDetector(
            onTap: openRewind,
            child: AspectRatio(
              aspectRatio: 3,
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/rewind.jpg',
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                      Positioned(
                        left: w * .635,
                        width: w * .266,
                        top: 0,
                        bottom: 0,
                        child: Row(
                          children: [
                            for (final digit in year.split(''))
                              Expanded(
                                child: Text(
                                  digit,
                                  textScaler: TextScaler.noScaling,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: w * .083,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xfffff6db),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: w * .04,
                        top: w * .04,
                        width: w * .52,
                        bottom: w * .04,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.contain,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your $month Rental\nRewind Is Live Now!',
                                style: const TextStyle(
                                  fontSize: 21,
                                  height: 1.23,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: const Color(0xffffca95),
                                  ),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xff9f4734),
                                      Color(0xffac511d),
                                    ],
                                  ),
                                ),
                                child: const Text(
                                  'Check Now   →',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class HomeDetails extends ConsumerStatefulWidget {
  const HomeDetails({super.key});
  @override
  ConsumerState<HomeDetails> createState() => _Details();
}

class _Details extends ConsumerState<HomeDetails> {
  bool beds = true;
  HomeReport range = HomeReport.today;
  static const labels = {
    HomeReport.today: 'Today',
    HomeReport.month: 'This Month',
    HomeReport.lastMonth: 'Last Month',
    HomeReport.year: 'This Year',
    HomeReport.lastYear: 'Last Year',
  };
  Widget section(String title, Widget body, {Widget? action}) => PgCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: 12),
        body,
      ],
    ),
  );
  Widget promo(IconData icon, String name, String detail, VoidCallback tap) =>
      Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(name),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: tap,
        ),
      );
  @override
  Widget build(BuildContext context) {
    final overview = homeReportProvider(HomeReport.overview);
    final period = homeReportProvider(range);
    final data = ref.watch(overview);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        section(
          'Shortcuts',
          Wrap(
            alignment: WrapAlignment.spaceAround,
            children: [
              for (final (icon, title, path) in [
                (Icons.bed_outlined, 'Rooms', '/property'),
                (Icons.people_outline, 'Tenants', '/people'),
                (Icons.wallet_outlined, 'Money', '/money'),
              ])
                TextButton.icon(
                  onPressed: () => context.go(path),
                  icon: Icon(icon),
                  label: Text(title),
                ),
            ],
          ),
        ),
        const PropertyOverview(),
        section(
          'Pending Tasks',
          PgAsync(
            value: data,
            retry: () => ref.invalidate(overview),
            data: (v) {
              final tasks = v['pendingTasks'] as Map;
              final rows = [
                for (final (key, title, path) in [
                  ('rentDefaulters', 'Overdue rent', '/money'),
                  (
                    'pendingComplaints',
                    'Open complaints',
                    '/action/complaints',
                  ),
                  ('tenantsWithoutIdProof', 'Missing ID proof', '/people'),
                  ('tenantsWithoutAgreement', 'Missing agreement', '/people'),
                  ('tenantsWithoutEmail', 'Missing email', '/people'),
                ])
                  if ((tasks[key] as num) > 0)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(title),
                      trailing: Text('${tasks[key]}  ›'),
                      onTap: () => path.startsWith('/action')
                          ? context.push(path)
                          : context.go(path),
                    ),
              ];
              return rows.isEmpty
                  ? const Text('All caught up')
                  : Column(children: rows);
            },
          ),
        ),
        promo(
          Icons.card_giftcard,
          'Refer & Earn',
          'Invite another PG owner',
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ReferralScreen()),
          ),
        ),
        section(
          'Occupancy',
          PgAsync(
            value: data,
            retry: () => ref.invalidate(overview),
            data: (v) => _occupancy(
              v['occupancyBreakdown'][beds ? 'beds' : 'units'] as Map,
            ),
          ),
          action: Wrap(
            children: [
              for (final b in [false, true])
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(b ? 'Beds' : 'Units'),
                  selected: beds == b,
                  onSelected: (_) => setState(() => beds = b),
                ),
            ],
          ),
        ),
        section(
          'Financials',
          PgAsync(
            value: ref.watch(period),
            retry: () => ref.invalidate(period),
            data: (v) => Column(
              children: [
                for (final (key, title, icon, color) in [
                  (
                    'collected',
                    'Collections',
                    Icons.payments_outlined,
                    Colors.teal,
                  ),
                  (
                    'dues',
                    'Pending Dues',
                    Icons.error_outline,
                    Colors.redAccent,
                  ),
                  ('expenses', 'Expenses', Icons.receipt_long_outlined, null),
                  (
                    'deposits',
                    'Available Deposits · Live',
                    Icons.savings_outlined,
                    null,
                  ),
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: color),
                    title: Text(title),
                    subtitle: Text(
                      moneyAmount(v[key] as num),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          action: SizedBox(
            width: MediaQuery.textScalerOf(context).scale(114),
            child: DropdownButton<HomeReport>(
              isExpanded: true,
              itemHeight: null,
              value: range,
              underline: const SizedBox(),
              items: [
                for (final e in labels.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Text(
                      e.value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => range = v);
              },
            ),
          ),
        ),
        promo(
          Icons.phone_android,
          'Tenant App',
          'Select a tenant to send an invitation',
          () => context.go('/people'),
        ),
        promo(
          Icons.qr_code_2,
          'Payment QR',
          'Open Dues and select Remind to Pay for a tenant',
          () => context.go('/money'),
        ),
        promo(
          Icons.campaign_outlined,
          'Marketing',
          'List a property for new tenants',
          () => context.push('/listings/new'),
        ),
        const HomePlatformServices(),
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              Image.asset(
                'assets/images/explore-hero-light.jpg',
                width: double.infinity,
                height: 270,
                fit: BoxFit.cover,
                cacheWidth: 960,
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 80, 22, 28),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
                child: const Text(
                  'Trusted by 10,000+ PG Owners',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _occupancy(Map v) {
    final total = v['total'] as num;
    final ratio = total == 0
        ? 0.0
        : ((v['occupied'] as num) / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text('Total ${beds ? "Beds" : "Units"} · $total'),
        Wrap(
          spacing: 20,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox.square(
              dimension: 110,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: ratio,
                    color: Colors.teal,
                    backgroundColor: total == 0
                        ? Colors.grey
                        : Colors.red.shade300,
                    strokeWidth: 7,
                  ),
                  Center(
                    child: Text(
                      '${(ratio * 100).round()}%',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, key, c) in [
                  ('Occupied', 'occupied', Colors.teal),
                  ('Vacant', 'vacant', Colors.redAccent),
                  beds
                      ? ('Reserved', 'reserved', Colors.blueGrey)
                      : ('Partial', 'semiVacant', Colors.blueGrey),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '●  ',
                            style: TextStyle(color: c),
                          ),
                          TextSpan(text: '$label   ${v[key]}'),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (title, key, c) in [
              ('On notice', 'underNotice', Colors.orange),
              ('Overbooked', 'overbooked', Colors.pink),
              ('Rebooked', 'underNoticeWithBooking', Colors.blue),
            ])
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${v[key]}\n$title',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class ReferralScreen extends StatelessWidget {
  const ReferralScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Refer & Earn')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(
          Icons.card_giftcard,
          size: 110,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 32),
        Text(
          'Know another PG owner?',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        const Text(
          'Invite them to manage rent and tenants with PgInfo. Contact support for current reward eligibility.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => SharePlus.instance.share(
            ShareParams(
              text: 'Manage your PG with PgInfo https://play.google.com/store/apps/details?id=com.pginfo.onlinee',
            ),
          ),
          icon: const Icon(Icons.share),
          label: const Text('Share invitation'),
        ),
      ],
    ),
  );
}
