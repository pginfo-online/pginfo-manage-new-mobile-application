import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/design_system/theme.dart';
import 'package:mobile/features/tenants/presentation/add_tenant_screen.dart';
import 'package:mobile/shared/models/models.dart';

class _SelectedProperty extends SelectedProperty {
  @override
  String? build() => 'property-1';
}

class _TenantRepository extends PgRepository {
  @override
  Future<void> createResident(Map<String, dynamic> body) async {}
  _TenantRepository() : super(ApiClient(const FlutterSecureStorage()));
  @override
  Future<List<Property>> properties() async => [
    const Property(id: 'property-1', name: 'Vanaliika', type: 'PG'),
    const Property(id: 'property-2', name: 'Sunshine', type: 'PG'),
  ];
  @override
  Future<List<Room>> rooms(
    String propertyId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String? floor,
    Set<String> filters = const {},
  }) async => [
    Room(
      id: 'room-1',
      roomNumber: '101',
      sharingType: 'DOUBLE',
      rentAmount: propertyId == 'property-1' ? 1200000 : 1450000,
      status: 'AVAILABLE',
      beds: const [Bed(id: 'bed-1', bedNumber: 'A', status: 'AVAILABLE')],
    ),
  ];
}

void main() {
  testWidgets('successful creation shows Tenant added on the previous screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/new'),
              child: const Text('Open'),
            ),
          ),
        ),
        GoRoute(path: '/new', builder: (_, _) => const AddTenantScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWith((ref) => _TenantRepository()),
          selectedPropertyProvider.overrideWith(_SelectedProperty.new),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'First name'),
      'Asha',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '9876543210',
    );
    for (final text in [
      'Room / Bed',
      'Room 101',
      'Bed A',
      'Payment\nDetails',
    ]) {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add Tenant'));
    await tester.pumpAndSettle();
    expect(find.text('Tenant added'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });
  testWidgets('changing property on the form preserves the People filter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWith((ref) => _TenantRepository()),
        selectedPropertyProvider.overrideWith(_SelectedProperty.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AddTenantScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Vanaliika'));
    await tester.tap(find.text('Vanaliika'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunshine').last);
    await tester.pumpAndSettle();
    expect(find.text('Sunshine'), findsOneWidget);
    expect(container.read(selectedPropertyProvider), 'property-1');
  });

  testWidgets(
    'tenant form selects an available bed and shows payment details',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWith((ref) => _TenantRepository()),
            selectedPropertyProvider.overrideWith(_SelectedProperty.new),
          ],
          child: const MaterialApp(home: AddTenantScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vanaliika'), findsOneWidget);
      await tester.ensureVisible(find.text('Room / Bed'));
      await tester.tap(find.text('Room / Bed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Room 101'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bed A'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Bed A'), findsOneWidget);
      await tester.tap(find.text('Payment\nDetails'));
      await tester.pumpAndSettle();
      expect(find.text('Opening balance'), findsOneWidget);
    },
  );

  testWidgets(
    'invalid wizard submission returns to contact fields without losing payment edits',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWith((ref) => _TenantRepository()),
            selectedPropertyProvider.overrideWith(_SelectedProperty.new),
          ],
          child: MaterialApp(
            theme: PgTheme.build(Brightness.dark),
            home: const AddTenantScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payment\nDetails'));
      await tester.pumpAndSettle();
      final rent = find.widgetWithText(TextFormField, 'Monthly rent');
      await tester.enterText(rent, '9250');
      await tester.tap(find.widgetWithText(FilledButton, 'Add Tenant'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a first name'), findsOneWidget);
      expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'First name'),
        'Asha',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '9876543210',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Stay dates'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(rent).controller!.text, '9250');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('changing allocation refreshes the suggested rent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWith((ref) => _TenantRepository()),
          selectedPropertyProvider.overrideWith(_SelectedProperty.new),
        ],
        child: MaterialApp(
          theme: PgTheme.build(Brightness.light),
          home: const AddTenantScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> allocate() async {
      await tester.ensureVisible(find.text('Room / Bed'));
      await tester.tap(find.text('Room / Bed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Room 101'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bed A'));
      await tester.pumpAndSettle();
    }

    await allocate();
    await tester.tap(find.text('Payment\nDetails'));
    await tester.pumpAndSettle();
    final rent = find.widgetWithText(TextFormField, 'Monthly rent');
    expect(tester.widget<TextFormField>(rent).controller!.text, '12000.00');
    await tester.tap(find.text('Tenant\nDetails'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Vanaliika'));
    await tester.tap(find.text('Vanaliika'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunshine').last);
    await tester.pumpAndSettle();
    await allocate();
    await tester.tap(find.text('Payment\nDetails'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(rent).controller!.text, '14500.00');
    expect(tester.takeException(), isNull);
  });
}
