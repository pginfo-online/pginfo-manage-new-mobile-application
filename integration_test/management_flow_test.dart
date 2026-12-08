import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/features/listings/account_settings.dart';
import 'package:mobile/shared/components/tab_scaffold.dart';
import 'package:package_info_plus/package_info_plus.dart';

const fixtureMobile = String.fromEnvironment('PGINFO_FIXTURE_MOBILE');

Future<void> tap(WidgetTester tester, Finder target) async {
  await waitFor(tester, target);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> waitFor(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (target.evaluate().isNotEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(target, findsWidgets);
}

Finder nav(String title) => find
    .descendant(of: find.byType(NavigationBar), matching: find.text(title))
    .hitTestable();

Future<String> fixtureCode() async {
  final client = HttpClient();
  try {
    final url = Uri.parse(
      apiBaseUrl,
    ).replace(path: '/fixture/otp', queryParameters: {'mobile': fixtureMobile});
    final response = await (await client.getUrl(url)).close();
    expect(response.statusCode, 200);
    final data =
        jsonDecode(await response.transform(utf8.decoder).join()) as Map;
    return data['code'] as String;
  } finally {
    client.close(force: true);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'registers and manages a property across the main tabs on Android',
    (tester) async {
      expect(Uri.parse(apiBaseUrl).host, '127.0.0.1');
      expect((await PackageInfo.fromPlatform()).packageName, endsWith('.qa'));
      const storage = FlutterSecureStorage();
      final api = ApiClient(storage);
      await api.clearTokens();
      final container = ProviderContainer(
        overrides: [
          storageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PgInfoApp(),
        ),
      );
      await waitFor(tester, find.text('Manage'));
      await tap(tester, find.text('Manage'));
      final phone = find.byKey(const ValueKey('otp-mobile-field'));
      await waitFor(tester, phone);
      await tester.enterText(phone, '+91 $fixtureMobile');
      await tap(tester, find.text('Get me in'));
      await waitFor(tester, find.text('Manager'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Device Fixture',
      );
      await tap(tester, find.text('Manager'));
      await tap(tester, find.text('Get me in'));
      final otp = find.widgetWithText(TextFormField, '4-digit code');
      await waitFor(tester, otp);
      final code = await fixtureCode();
      await tester.enterText(otp, code);
      await tap(tester, find.text('Verify and create account'));
      await waitFor(tester, nav('Home'));

      final property = await api.post('/properties', {
        'name': 'USB Fixture Property',
        'type': 'PG',
        'addressLine1': '123 Fixture Road',
        'city': 'Pune',
        'state': 'Maharashtra',
        'pincode': '411001',
      }) as Map;
      final id = property['id'] as String;
      for (var i = 1; i <= 12; i++) {
        await api.post('/properties/$id/rooms', {
          'roomNumber': 'USB-${100 + i}',
          'floor': '0',
          'sharingType': 'SINGLE',
          'rentAmount': 800000,
          'initialBedCount': 1,
        });
      }

      await api.post('/residents', {
        'propertyId': id,
        'firstName': 'Cable',
        'lastName': 'Tenant',
        'mobile': '9000007599',
        'monthlyRent': 800000,
        'joiningDate': '2026-12-01',
        'initialRent': 'SKIP',
        'openingBalances': [
          {
            'type': 'OTHER',
            'amount': 800000,
            'dueDate': '2026-12-05',
            'collectedAmount': 50000,
            'collectionDate': '2026-12-05',
            'collectionMode': 'CASH',
          },
        ],
      });
      final expenseCategory = await api.post('/expenses/categories', {
        'name': 'USB Fixture Supplies',
      }) as Map;
      await api.post('/expenses', {
        'propertyId': id,
        'categoryId': expenseCategory['id'],
        'amount': 15000,
        'expenseDate': '2026-12-05',
        'paymentMode': 'CASH',
        'description': 'USB test expense',
      });

      await tap(tester, find.text('All properties').first);
      await waitFor(tester, find.text('USB Fixture Property'));
      await tap(tester, find.text('USB Fixture Property'));
      await tap(tester, nav('Property'));
      await waitFor(tester, find.text('USB-101'));
      expect(find.text('Total Rooms · 12'), findsOneWidget);
      final roomFilter = find.byWidgetPredicate(
        (widget) => widget is PgFilterButton && widget.label == 'Filter rooms',
      );
      await tap(tester, roomFilter);
      await tap(tester, find.text('Apply'));
      await waitFor(tester, find.text('USB-101'));
      await tester.drag(find.text('USB-101'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit Room'), findsNothing);
      await tap(tester, find.byTooltip('Room actions').first);
      expect(find.text('Edit Room'), findsOneWidget);
      await tap(tester, find.text('Edit Room'));
      await waitFor(tester, find.text('Edit Room').hitTestable().first);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).hitTestable().first,
        const Offset(0, -340),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, 'Rooms'), findsOneWidget);
      final toolbar = find.ancestor(
        of: find.byType(PgToolbarTitle),
        matching: find.byType(SizeTransition),
      );
      expect(tester.getSize(toolbar).height, 0);
      await tester.drag(
        find.byType(CustomScrollView).hitTestable().first,
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(toolbar).height, greaterThan(0));

      await tap(tester, find.byTooltip('Add room'));
      await waitFor(tester, find.text('Room Renting Details'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await waitFor(tester, find.widgetWithText(Tab, 'Rooms').hitTestable());
      await tap(tester, find.widgetWithText(Tab, 'Complaints'));
      await tap(tester, find.byTooltip('Filter complaints'));
      await tap(tester, find.text('Resolved'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Food'));
      await tap(tester, find.byTooltip('Filter menu'));
      await tap(tester, find.text('Monday'));
      await tap(tester, find.text('Apply filters'));
      await waitFor(tester, find.text('Weekly menu'));

      await tap(tester, nav('People'));
      await waitFor(tester, find.text('Cable Tenant'));
      await tap(tester, find.byTooltip('Filter tenants'));
      await tap(tester, find.text('Active'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Teams'));
      await tap(tester, find.byTooltip('Filter teams'));
      await tap(tester, find.text('Owner'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Leads'));
      await tap(tester, find.byTooltip('Filter leads'));
      await tap(tester, find.text('Token paid'));
      await tap(tester, find.text('Apply filters'));

      await tap(tester, nav('Money'));
      await waitFor(tester, find.text('Cable Tenant'));
      expect(find.textContaining('days overdue'), findsOneWidget);
      await tester.drag(find.text('Cable Tenant'), const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(find.text('Give Discount'), findsNothing);
      await tap(tester, find.byTooltip('Quick actions'));
      expect(find.text('Give Discount'), findsOneWidget);
      await tap(tester, find.text('Add Remarks'));
      final remarksSheet = find.byType(BottomSheet);
      await waitFor(tester, remarksSheet);
      expect(
        find.descendant(of: remarksSheet, matching: find.text('Add Remarks')),
        findsWidgets,
      );
      Navigator.of(tester.element(remarksSheet)).pop();
      await tester.pumpAndSettle();
      await waitFor(tester, find.byTooltip('Filter dues'));
      await tap(tester, find.byTooltip('Filter dues'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Collection'));
      await waitFor(tester, find.text('Cable Tenant'));
      await waitFor(tester, find.byTooltip('Filter collections'));
      await tap(tester, find.byTooltip('Filter collections'));
      await tap(tester, find.text('Pending'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Expense'));
      await waitFor(tester, find.text('USB Fixture Supplies'));
      await tap(tester, find.byTooltip('Add Expense'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(Tab, 'Report'));
      await waitFor(tester, find.text('Dues Report'));

      await container.read(themeModeProvider.notifier).select(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Dues Report'))).brightness,
        Brightness.dark,
      );
      await tap(tester, find.widgetWithText(Tab, 'Bank'));
      await tap(tester, find.byTooltip('Filter bank accounts'));
      await tap(tester, find.text('Apply filters'));
      await tap(tester, find.widgetWithText(Tab, 'Dues Package'));
      await waitFor(tester, find.byTooltip('Filter packages'));

      await tap(tester, nav('Home'));
      await tap(tester, find.byTooltip('Profile and settings'));
      await waitFor(tester, find.text('User Profile'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.text('View insights'));
      await waitFor(tester, find.text('Analytics'));
      await tap(tester, find.widgetWithText(Tab, 'Financials'));
      await waitFor(tester, find.text('Dues Overview'));
      expect(tester.takeException(), isNull);
    },
    skip: fixtureMobile.isEmpty,
  );
}
