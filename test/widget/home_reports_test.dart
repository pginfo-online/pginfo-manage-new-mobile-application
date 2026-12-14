import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/home/presentation/home_overview.dart';
import 'package:mobile/app/di/providers.dart';

void main() {
  testWidgets(
    'Financial periods request distinct reports and referral opens without sharing',
    (tester) async {
      final requests = <HomeReport>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith((ref) async => null),
            dashboardPropertiesProvider.overrideWith(
              (ref, query) async => (items: const <Never>[], hasMore: false),
            ),
            homeReportProvider.overrideWith((ref, report) async {
              requests.add(report);
              const counts = {
                'total': 3,
                'occupied': 1,
                'vacant': 2,
                'underNotice': 0,
                'overbooked': 0,
                'underNoticeWithBooking': 0,
                'reserved': 0,
                'semiVacant': 0,
              };
              return {
                'collected': report.index * 100,
                'expenses': 0,
                'deposits': 0,
                'dues': 0,
                'pendingTasks': {
                  'rentDefaulters': 0,
                  'pendingComplaints': 0,
                  'tenantsWithoutIdProof': 0,
                  'tenantsWithoutAgreement': 0,
                  'tenantsWithoutEmail': 0,
                },
                'occupancyBreakdown': {'units': counts, 'beds': counts},
              };
            }),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: HomeDetails())),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (title, range) in [
        ('This Month', HomeReport.month),
        ('Last Month', HomeReport.lastMonth),
        ('This Year', HomeReport.year),
        ('Last Year', HomeReport.lastYear),
        ('Today', HomeReport.today),
      ]) {
        final menu = find.byType(DropdownButton<HomeReport>);
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text(title).last);
        await tester.pumpAndSettle();
        expect(requests.last, range);
        expect(find.text('₹${range.index}'), findsOneWidget);
      }
      final referral = find.text('Refer & Earn');
      await tester.ensureVisible(referral);
      await tester.pumpAndSettle();
      await tester.tap(referral);
      await tester.pumpAndSettle();
      expect(find.text('Share invitation'), findsOneWidget);
    },
  );
}
