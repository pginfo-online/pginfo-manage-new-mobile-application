import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/core/design_system/theme.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/features/authentication/presentation/login_screen.dart';
import 'package:mobile/features/support/support_data.dart';
import 'package:mobile/features/support/support_screen.dart';
import 'package:mobile/features/support/support_widgets.dart';

class _SupportApi extends ApiClient {
  _SupportApi() : super(const FlutterSecureStorage());

  final ticketQueries = <Map<String, dynamic>>[];
  final posts = <Map<String, dynamic>>[];

  final ticket = <String, dynamic>{
    'id': 'ticket-1',
    'number': 38,
    'description': 'The room status is not saving.',
    'priority': 'URGENT',
    'status': 'OPEN',
    'updatedAt': '2026-12-10T02:15:00.000Z',
  };

  Object _page(List<Map<String, dynamic>> data) => {
    'data': data,
    'meta': {'hasMore': false},
  };

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    switch (path) {
      case '/support/resources':
        return _page([
          if (query?['kind'] == 'FAQ')
            {
              'id': 'faq-1',
              'title': 'How do I report an issue?',
              'body': 'Tap Report an Issue to create a ticket.',
            }
          else
            {
              'id': 'video-1',
              'title': 'Create your first property',
              'videoUrl': 'https://example.test/tutorial.mp4',
            },
        ]);
      case '/support/tickets':
        ticketQueries.add(query!);
        return _page(
          query['group'] == 'RESOLVED' ||
                  query['search'] != null && query['search'] != 'PG-38'
              ? []
              : [ticket],
        );
      case '/support/tickets/ticket-1':
        return ticket;
      case '/listings/explore/summary':
        return {
          'popularCities': [],
          'popularLocalities': [],
          'featuredProperties': [],
        };
      case '/listings/dining/buffets':
        return {'items': [], 'next': null};
      default:
        return _page([]);
    }
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> data) async {
    posts.add({'path': path, ...data});
    return path == '/support/tickets' ? ticket : {'id': 'demo-1'};
  }
}

Future<void> _launch(
  WidgetTester tester,
  _SupportApi api, {
  required bool signedIn,
  required String path,
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        sessionProvider.overrideWith(
          (ref) async => signedIn
              ? (
                  scope: 'user',
                  panel: '/home',
                  organizationId: null,
                  propertyId: null,
                )
              : null,
        ),
        dashboardProvider.overrideWith((ref) async => <String, dynamic>{}),
      ],
      child: const PgInfoApp(),
    ),
  );
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(Navigator).first);
  GoRouter.of(context).go(path);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Support shows its icon and full label immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: SupportHeaderAction())),
      ),
    );

    final button = find.byType(SupportHeaderAction);
    final initialSize = tester.getSize(button);
    expect(find.byIcon(Icons.support_agent_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Support'), findsOneWidget);
    expect(initialSize.width, greaterThan(48));

    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.getSize(button), initialSize);
  });

  testWidgets('Support shares the User and Manage row on compact screens', (
    tester,
  ) async {
    await _launch(
      tester,
      _SupportApi(),
      signedIn: true,
      path: '/home',
      size: const Size(320, 720),
      textScale: 2,
    );
    final support = find.byType(SupportHeaderAction);
    final user = find.widgetWithText(FilledButton, 'User');
    final bell = find.byTooltip('Notifications');
    expect(tester.getCenter(support).dy, closeTo(tester.getCenter(user).dy, 1));
    expect(tester.getCenter(bell).dy, closeTo(tester.getCenter(user).dy, 1));
    expect(tester.getCenter(support).dx, lessThan(tester.getCenter(user).dx));
    expect(tester.getCenter(user).dx, lessThan(tester.getCenter(bell).dx));
    expect(find.byIcon(Icons.travel_explore_rounded), findsNothing);
    await tester.tap(user);
    await tester.pumpAndSettle();

    final manage = find.widgetWithText(FilledButton, 'Manage');
    expect(
      tester.getCenter(support).dy,
      closeTo(tester.getCenter(manage).dy, 1),
    );
    expect(find.byIcon(Icons.dashboard_customize_outlined), findsNothing);
    await tester.tap(manage);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'User'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Explore opens Support and guests can browse FAQ and tutorial libraries',
    (tester) async {
      final api = _SupportApi();
      await _launch(tester, api, signedIn: false, path: '/explore');
      final entry = find.widgetWithText(TextButton, 'Support');
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(SupportScreen), findsOneWidget);
      expect(find.byTooltip('Call support at 9545351234'), findsOneWidget);
      expect(find.byTooltip('WhatsApp support at 9545351234'), findsOneWidget);
      expect(find.byTooltip('Email support@pginfo.in'), findsOneWidget);
      expect(find.text('Watch Tutorials'), findsOneWidget);

      final viewAll = find.widgetWithText(TextButton, 'View All');
      await tester.tap(viewAll.first);
      await tester.pumpAndSettle();
      expect(find.text('Search tutorials'), findsOneWidget);
      expect(find.text('Create your first property'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.ensureVisible(viewAll.last);
      await tester.tap(viewAll.last);
      await tester.pumpAndSettle();
      expect(find.text('Search FAQs'), findsOneWidget);
      await tester.tap(find.text('How do I report an issue?'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tap Report an Issue to create a ticket.'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Report an Issue'));
      await tester.pumpAndSettle();
      final login = tester.widget<LoginScreen>(find.byType(LoginScreen));
      expect(Uri.parse(login.destination).queryParameters['action'], 'issue');
      expect(api.posts, isEmpty);
    },
  );

  testWidgets(
    'Home exposes Support and the issue sheet validates, submits, searches and filters tickets',
    (tester) async {
      final api = _SupportApi();
      await _launch(tester, api, signedIn: true, path: '/home');
      expect(find.byTooltip('Profile and settings'), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report an Issue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit ticket'));
      await tester.pumpAndSettle();
      expect(find.text('Enter at least 10 characters.'), findsOneWidget);
      expect(api.posts, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Describe the Issue'),
        'The room status is not saving.',
      );
      await tester.tap(find.text('Is This Urgent?'));
      await tester.tap(find.text('Submit ticket'));
      await tester.pumpAndSettle();
      expect(api.posts.single, containsPair('urgent', true));
      expect(api.posts.single, containsPair('path', '/support/tickets'));
      expect(find.text('PG-38'), findsOneWidget);
      await tester.tap(find.text('PG-38'));
      await tester.pumpAndSettle();
      expect(find.text('Reported issue'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Search tickets'),
        'PG-38',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(api.ticketQueries.last, containsPair('search', 'PG-38'));
      await tester.tap(find.byTooltip('Filter tickets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urgent').last);
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(api.ticketQueries.last, containsPair('priority', 'URGENT'));
      await tester.drag(find.byType(TabBarView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(
        find.text('No tickets match your search or filters.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Demo requests validate fields, use IST and show a confirmation',
    (tester) async {
      final api = _SupportApi();
      await _launch(tester, api, signedIn: true, path: '/explore/support');
      final reserve = find.text('Reserve Now');
      await tester.ensureVisible(reserve);
      await tester.tap(reserve);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Join Free Demo'));
      await tester.tap(find.text('Join Free Demo'));
      await tester.pumpAndSettle();
      expect(api.posts, isEmpty);
      expect(find.text('Select a date.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name'),
        'Demo Guest',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contact Number'),
        '9545351234',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Number of Rooms/Beds'),
        '12',
      );
      final date = find.widgetWithText(TextFormField, 'Date');
      await tester.ensureVisible(date);
      await tester.tap(date);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to input'));
      await tester.pumpAndSettle();
      final tomorrow = supportIstNow().add(const Duration(days: 1));
      final dateField = find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.byType(TextField),
      );
      final mm = tomorrow.month.toString().padLeft(2, '0');
      final dd = tomorrow.day.toString().padLeft(2, '0');
      await tester.enterText(dateField, '$mm/$dd/${tomorrow.year}');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final time = find.widgetWithText(TextFormField, 'Time (IST)');
      await tester.ensureVisible(time);
      await tester.tap(time);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Join Free Demo'));
      await tester.tap(find.text('Join Free Demo'));
      await tester.pumpAndSettle();
      expect(
        api.posts.single['scheduledAt'],
        supportDemoInstant(
          tomorrow.year,
          tomorrow.month,
          tomorrow.day,
          10,
          0,
        ).toIso8601String(),
      );
      expect(
        find.text('Demo requested. Check Support updates for confirmation.'),
        findsOneWidget,
      );
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('Support uses the shared ${brightness.name} colors', (
      tester,
    ) async {
      await _launch(
        tester,
        _SupportApi(),
        signedIn: true,
        path: '/explore/support',
        brightness: brightness,
      );

      final theme = PgTheme.build(brightness);
      final scheme = theme.colorScheme;
      final tabs = tester.widget<TabBar>(find.byType(TabBar));
      final header = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      final screen = find.byType(SupportScreen);
      final scaffold = tester.widget<Scaffold>(
        find.descendant(of: screen, matching: find.byType(Scaffold)),
      );

      expect(scaffold.backgroundColor, theme.scaffoldBackgroundColor);
      expect(
        header.backgroundColor,
        brightness == Brightness.dark
            ? PgTheme.darkHeader
            : PgTheme.brandContainer,
      );
      expect(tabs.indicatorColor, scheme.primary);
      expect(tabs.unselectedLabelColor, scheme.onSurfaceVariant);

      final banner = find.ancestor(
        of: find.text('Book Demo'),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).gradient != null,
        ),
      );
      final decoration =
          tester.widget<DecoratedBox>(banner).decoration as BoxDecoration;
      expect(
        decoration.gradient,
        PgTheme.headerGradient(tester.element(screen)),
      );

      void expectButtonColors(
        String label,
        Color background,
        Color foreground,
      ) {
        final button = find.widgetWithText(FilledButton, label);
        final material = tester.widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)).first,
        );
        expect(material.color, background);
        expect(material.textStyle?.color, foreground);
      }

      expectButtonColors(
        'Reserve Now',
        scheme.primaryFixed,
        scheme.onPrimaryFixed,
      );
      expectButtonColors('Report an Issue', scheme.primary, scheme.onPrimary);
      await tester.tap(find.text('Report an Issue'));
      await tester.pumpAndSettle();
      expectButtonColors('Submit ticket', scheme.primary, scheme.onPrimary);
    });
  }

  testWidgets('Support remains usable at narrow width with large text', (
    tester,
  ) async {
    await _launch(
      tester,
      _SupportApi(),
      signedIn: false,
      path: '/explore/support',
      size: const Size(320, 720),
      textScale: 2,
    );
    expect(find.text('Hi, how can we help?'), findsOneWidget);
    expect(find.text('Report an Issue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
