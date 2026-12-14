import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/features/home/presentation/property_overview.dart';

void main() {
  testWidgets(
    'portfolio keeps empty properties visible alongside occupied beds',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith((ref) async => null),
            homeReportProvider.overrideWith(
              (ref, report) async => {
                'period': {'month': 12},
                'properties': [
                  for (final count in [7, 0])
                    {
                      'id': 'id-$count',
                      'name': 'House $count',
                      'code': '123456789$count',
                      'occupiedBeds': count,
                      'totalBeds': count == 0 ? 0 : 22,
                      'activeTenants': count,
                      'underEvictionCount': 0,
                      'currentBookings': 0,
                      'pendingDuesPaise': 9600000,
                      'monthCollectedPaise': 3400000,
                    },
                ],
              },
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: PropertyOverview()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('7/22'), findsOneWidget);
      expect(find.text('₹96K'), findsNWidgets(2));
      expect(find.text("December's Collection"), findsNWidgets(2));
      await tester.drag(find.text('7/22'), const Offset(-305, 0));
      await tester.pumpAndSettle();
      expect(find.text('0/0').hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator).last,
            )
            .value,
        0,
      );
    },
  );
}
