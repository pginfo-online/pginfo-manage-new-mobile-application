import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/core/design_system/theme.dart';
import 'package:mobile/features/all/presentation/all_screen.dart';
import 'package:mobile/shared/components/tab_scaffold.dart';
import 'package:mobile/shared/models/models.dart';

final _overview = find.byKey(const ValueKey('home-overview'));
final _tools = find.byKey(const PageStorageKey('home-tools'));
final _services = find.byKey(const PageStorageKey('home-services'));
final _search = find.text('Search anything');

class _EmptyDirectory extends PagedListViewModel {
  _EmptyDirectory(super.query);

  @override
  Future<List<Map<String, dynamic>>> build() async {
    hasMore = false;
    return [];
  }
}

Future<void> _openHome(
  WidgetTester tester, {
  Future<Map<String, dynamic>> Function()? loadMetrics,
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pagedListProvider.overrideWith2(_EmptyDirectory.new),
        sessionProvider.overrideWith(
          (ref) async => (
            panel: '/home',
            scope: 'selectedProperty:user:org',
            organizationId: 'org',
            propertyId: null,
          ),
        ),
        propertiesProvider.overrideWith(
          (ref) async => const [
            Property(
              id: 'one',
              name: 'Hillside House',
              type: 'PG',
              city: 'Pune',
            ),
            Property(id: 'two', name: 'Lake View', type: 'PG', city: 'Mumbai'),
          ],
        ),
        propertyPickerProvider.overrideWith((ref, query) async {
          const properties = [
            Property(
              id: 'one',
              name: 'Hillside House',
              type: 'PG',
              city: 'Pune',
            ),
            Property(id: 'two', name: 'Lake View', type: 'PG', city: 'Mumbai'),
          ];
          return (
            items: properties
                .where(
                  (property) => '${property.name} ${property.city}'
                      .toLowerCase()
                      .contains(query.search.toLowerCase()),
                )
                .toList(),
            hasMore: false,
          );
        }),
        dashboardProvider.overrideWith((ref) async {
          return loadMetrics == null
              ? {
                  'financial': {'todayCollectedPaise': 5000},
                }
              : await loadMetrics();
        }),
      ],
      child: const PgInfoApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('system back leaves tabs before prompting to exit Explore', (
    tester,
  ) async {
    await _openHome(tester);
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_overview, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Exit PgInfo?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Exit PgInfo?'), findsNothing);
  });
  testWidgets('All uses the main tab header colors in both themes', (
    tester,
  ) async {
    await _openHome(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    final header = find.descendant(
      of: find.byType(AllScreen),
      matching: find.byType(AppBar),
    );
    for (final brightness in [Brightness.light, Brightness.dark]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();

      final scheme = PgTheme.build(brightness).colorScheme;
      final appBar = tester.widget<AppBar>(header);
      expect(
        appBar.backgroundColor,
        brightness == Brightness.light
            ? PgTheme.lightMainHeader
            : scheme.surface,
      );
      expect(appBar.foregroundColor, scheme.onSurface);
      expect(appBar.title, isA<PgToolbarTitle>());
      expect(find.text('Search shortcuts'), findsOneWidget);
    }
  });

  testWidgets(
    'Home preserves search, refresh and both navigation swipes in dark mode',
    (tester) async {
      var loads = 0;
      await _openHome(
        tester,
        brightness: Brightness.dark,
        loadMetrics: () async {
          loads++;
          return {
            'financial': {'todayCollectedPaise': 5000},
          };
        },
      );

      await tester.tap(_search);
      await tester.pumpAndSettle();
      expect(find.text('Search across PgInfo'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      final before = loads;
      await tester.drag(_overview, const Offset(0, 280));
      await tester.pumpAndSettle();
      expect(loads, before + 1);

      await tester.drag(_overview, const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(find.text('Search by name or city'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'mumbai');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Hillside House'), findsNothing);
      expect(find.text('Lake View'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(-155, 0));
      await tester.pumpAndSettle();
      expect(_search, findsOneWidget);

      await tester.drag(_overview, const Offset(-12, 0));
      await tester.pumpAndSettle();
      expect(_search, findsOneWidget);
      await tester.drag(_overview, const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(find.text('User Profile'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(_search, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'home tools and services keep horizontal drags inside their own sections',
    (tester) async {
      await _openHome(tester);
      expect(find.text('Add tenant'), findsOneWidget);
      await tester.drag(_tools, const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(_search, findsOneWidget);
      expect(find.text('Complaints'), findsOneWidget);

      await tester.scrollUntilVisible(
        _services,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final pages = tester.widget<PageView>(_services).controller!;
      await tester.drag(_services, const Offset(-222, 0));
      await tester.pumpAndSettle();
      expect(pages.page, closeTo(1, .01));
      expect(_search, findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Show Rent collection'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Show Rent collection'));
      await tester.pumpAndSettle();
      expect(pages.page, closeTo(0, .01));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('small Home handles larger text and partial or failed metrics', (
    tester,
  ) async {
    final Completer<Map<String, dynamic>> initial = Completer();
    var requests = 0;
    await _openHome(
      tester,
      size: const Size(320, 700),
      textScale: 2,
      loadMetrics: () {
        requests++;
        return requests == 1 ? initial.future : Future.value({});
      },
    );
    expect(_search, findsOneWidget);
    expect(find.text('Retry collection total'), findsNothing);
    initial.completeError(StateError('Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Retry collection total'), findsOneWidget);
    await tester.ensureVisible(find.text('Retry collection total'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry collection total'));
    await tester.pumpAndSettle();
    expect(find.text('Total unavailable'), findsOneWidget);

    expect(_services, findsNothing);
    await tester.scrollUntilVisible(
      find.text('Platform services'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Platform services'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'People add button floats above navigation and opens tenant onboarding',
    (tester) async {
      await _openHome(tester, brightness: Brightness.dark);
      await tester.tap(find.text('People'));
      await tester.pumpAndSettle();

      final add = find.byTooltip('Add tenant');
      final navigation = find.byType(NavigationBar);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(
        tester.getBottomLeft(add).dy,
        lessThan(tester.getTopLeft(navigation).dy),
      );
      expect(
        tester.getTopLeft(add).dy,
        greaterThan(tester.getBottomLeft(find.text('Search tenants')).dy),
      );

      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Add Tenant'), findsOneWidget);
      expect(find.text('Contact information'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(add, findsOneWidget);
    },
  );
}
