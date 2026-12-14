import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/home/presentation/rewind.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/shared/components/pg_toast.dart';

void main() {
  testWidgets('Rewind starts manually, pauses, advances and replays', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith((ref) async => null),
          homeReportProvider.overrideWith(
            (ref, report) async => {
              'from': '2025-12-01',
              'rent': 120000,
              'dues': 500,
              'tenants': 3,
              'rooms': 1,
              'beds': 3,
              'expenses': 900,
              'collected': 130000,
              'occupancyBreakdown': {
                'units': {'vacant': 1},
                'beds': {'vacant': 2},
              },
            },
          ),
        ],
        child: const MaterialApp(home: RentalRewind()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('December 2025'), findsOneWidget);
    await tester.tap(find.textContaining('Start my Rewind'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Rent Collected'), findsOneWidget);
    await tester.tap(find.byTooltip('Resume'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    expect(find.text('Pending Dues'), findsOneWidget);
    for (int i = 3; i <= 7; i++) {
      await tester.tap(find.byTooltip('Next story'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('${i + 1} / 8'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.ensureVisible(find.text('Replay'));
    await tester.tap(find.text('Replay'));
    await tester.pumpAndSettle();
    expect(find.text('REWIND'), findsOneWidget);
  });
  testWidgets('Toast exposes type and dismisses via close button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                pgToast(ToastKind.error, content: const Text('Unable to save')),
              ),
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to save'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.error_rounded)).semanticLabel,
      'Error',
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Unable to save'), findsNothing);
  });
}
