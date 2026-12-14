import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/features/all/presentation/action_screen.dart';
import 'package:mobile/features/money/presentation/payment_expiry.dart';
import 'package:mobile/features/tenants/presentation/tenant_qr.dart';
import 'package:mobile/features/tenants/presentation/add_tenant_screen.dart';
import 'package:mobile/shared/models/models.dart';

class _Repository extends PgRepository {
  _Repository() : super(ApiClient(const FlutterSecureStorage()));
  Map<String, dynamic>? saved;
  @override
  Future<Map<String, dynamic>> lead(String id) async => {
    'name': 'Asha',
    'mobile': '9876543210',
    'status': 'VISITED',
    'visitScheduledAt': '2026-11-03T10:00:00Z',
  };
  @override
  Future<void> update(String path, Map<String, dynamic> body) async {
    saved = body;
  }

  @override
  Future<List<Room>> rooms(
    String propertyId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String? floor,
    Set<String> filters = const {},
  }) async => [
    const Room(
      id: 'r',
      roomNumber: '301',
      sharingType: 'DOUBLE',
      rentAmount: 900000,
      status: 'AVAILABLE',
    ),
  ];
}

void main() {
  testWidgets('a lead preselects its own property and contact details', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith((ref) async => null),
          propertiesProvider.overrideWith(
            (ref) async => const [
              Property(id: 'one', name: 'First', type: 'PG'),
              Property(id: 'two', name: 'Second', type: 'PG'),
            ],
          ),
        ],
        child: const MaterialApp(
          home: AddTenantScreen(
            lead: {
              'name': 'Asha Rao',
              'mobile': '9876543210',
              'propertyId': 'two',
              'id': 'lead2',
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final value in ['Asha', 'Rao', '9876543210', 'Second']) {
      expect(find.text(value), findsOneWidget);
    }
    expect(find.text('Add Tenant via QR'), findsNothing);
  });
  test('QR encodes only joining context, including an optional room', () {
    expect(
      tenantJoinUrl('p').toString(),
      'https://www.pginfo.in/join?propertyId=p',
    );
    expect(tenantJoinUrl('p', 'r').queryParameters, {
      'propertyId': 'p',
      'roomId': 'r',
    });
  });
  testWidgets('a different room invalidates the displayed QR', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          propertiesProvider.overrideWith(
            (_) async => [const Property(id: 'p', name: 'House', type: 'PG')],
          ),
          repositoryProvider.overrideWith((_) => (_Repository())),
        ],
        child: const MaterialApp(home: TenantQrScreen(propertyId: 'p')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate QR'));
    await tester.pumpAndSettle();
    expect(find.text('Scan to join · pginfo.in'), findsOneWidget);
    await tester.tap(find.text('Any room'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Room 301'));
    await tester.pumpAndSettle();
    expect(find.text('Generate QR'), findsOneWidget);
    await tester.tap(find.text('Generate QR'));
    await tester.pumpAndSettle();
    expect(find.text('House · Room 301'), findsOneWidget);
  });
  testWidgets(
    'clearing an existing visit sends null without dropping the stage',
    (tester) async {
      final repo = _Repository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith((ref) async => null),
            repositoryProvider.overrideWith((_) => repo),
          ],
          child: MaterialApp(
            home: ActionScreen(
              name: 'lead',
              query: const {'id': 'existing'},
              onSaved: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear visit'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repo.saved?['status'], 'VISITED');
      expect(repo.saved?.containsKey('visitScheduledAt'), true);
      expect(repo.saved?['visitScheduledAt'], isNull);
    },
  );
  testWidgets('expiry is notified once and a replacement deadline resets it', (
    tester,
  ) async {
    int count = 0;
    Widget app(DateTime date) => MaterialApp(
      home: Scaffold(
        body: PaymentExpiry(deadline: date, onExpired: () => count++),
      ),
    );
    final date = DateTime.now().subtract(const Duration(minutes: 1));
    await tester.pumpWidget(app(date));
    await tester.pumpWidget(app(date));
    expect(count, 1);
    await tester.pumpWidget(app(date.add(const Duration(days: 1))));
    expect(find.textContaining('remaining'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
