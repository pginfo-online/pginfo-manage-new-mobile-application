import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/design_system/theme.dart';
import '../core/network/api_client.dart';
import 'di/providers.dart';
import 'release_gate.dart';
import '../shared/components/common.dart';
import '../shared/components/screen_swipe.dart';
import '../features/authentication/presentation/login_screen.dart';
import '../features/listings/explore_screen.dart';
import '../features/listings/buffets_screen.dart';
import '../features/listings/buffet_detail_screen.dart';
import '../features/listings/hotel_detail_screen.dart';
import '../features/listings/listings_models.dart';
import '../features/listings/search_screen.dart';
import '../features/listings/properties_screen.dart';
import '../features/listings/property_detail_screen.dart';
import '../features/listings/listing_create.dart';
import '../features/listings/listings_account.dart';
import '../features/listings/my_listings_screen.dart';
import '../features/listings/account_settings.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/property/presentation/property_screens.dart';
import '../features/property/presentation/property_dashboard_screen.dart';
import '../features/property/presentation/room_form_screen.dart';
import '../features/people/presentation/people_screen.dart';
import '../features/money/presentation/money_screen.dart';
import '../features/analytics/presentation/analytics_screen.dart';
import '../features/tenants/presentation/tenant_screens.dart';
import '../features/tenants/presentation/add_tenant_screen.dart';
import '../features/all/presentation/all_screen.dart';
import '../features/all/presentation/action_screen.dart';
import '../features/support/support_data.dart';
import '../features/support/support_library.dart';
import '../features/support/support_screen.dart';
import '../features/support/support_widgets.dart';

String loginDestination(GoRouterState state) {
  final target = state.uri.queryParameters['next'];
  if (target == supportPath) {
    final action = state.uri.queryParameters['supportAction'];
    if (!const {'issue', 'demo', 'tickets'}.contains(action)) {
      return supportPath;
    }
    return Uri(
      path: supportPath,
      queryParameters: {'action': action},
    ).toString();
  }
  if (const {
    '/explore/account',
    '/listings/new',
    '/listings/wishlist',
    '/listings/link',
    '/listings/my',
    '/properties/new',
    '/home',
  }.contains(target)) {
    return target!;
  }
  final id = state.uri.queryParameters['listing'];
  return id != null && RegExp(r'^[a-f0-9]{24}$').hasMatch(id)
      ? '/explore/property/$id'
      : '/home';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.onDispose(refresh.dispose);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: ref.read(sessionProvider).value?.panel ?? '/explore',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider).value;
      if (state.uri.path == '/explore' ||
          state.uri.path.startsWith('/explore/')) {
        return null;
      }
      if (session == null && state.uri.path != '/login') {
        return Uri(
          path: '/login',
          queryParameters: {'next': state.uri.path},
        ).toString();
      }
      if (session != null && state.uri.path == '/login') {
        return loginDestination(state);
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) =>
            _smoothPage(context, state, ExploreShell(shell: shell)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                pageBuilder: (context, state) =>
                    _smoothPage(context, state, const ExploreScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore/create',
                pageBuilder: (context, state) =>
                    _smoothPage(context, state, const CreateMenu()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore/buffets',
                pageBuilder: (context, state) =>
                    _smoothPage(context, state, const BuffetsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore/account',
                pageBuilder: (context, state) =>
                    _smoothPage(context, state, const ExploreAccountScreen()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: supportPath,
        pageBuilder: (context, state) => _supportPage(
          context,
          state,
          SupportScreen(initialAction: state.uri.queryParameters['action']),
        ),
      ),
      GoRoute(
        path: '$supportPath/tutorials',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          const SupportLibraryScreen(kind: SupportResourceKind.tutorial),
        ),
      ),
      GoRoute(
        path: '$supportPath/faqs',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          const SupportLibraryScreen(kind: SupportResourceKind.faq),
        ),
      ),
      GoRoute(
        path: '$supportPath/updates',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const SupportUpdatesScreen()),
      ),
      GoRoute(
        path: '$supportPath/tickets/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          SupportTicketScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/explore/search',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          ExploreSearchScreen(initialExtra: state.extra),
          fade: true,
        ),
      ),
      GoRoute(
        path: '/explore/properties',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          PropertiesListScreen(
            initialFilter: state.extra is ListingFilterState
                ? state.extra as ListingFilterState
                : null,
          ),
        ),
      ),
      GoRoute(
        path: '/explore/city',
        pageBuilder: (context, state) {
          final includeEmpty =
              state.uri.queryParameters['includeEmpty'] == 'true';
          final allowAll = state.uri.queryParameters['allowAll'] != 'false';
          return _smoothPage(
            context,
            state,
            CitySearchScreen(
              includeEmpty: includeEmpty,
              allowAllCities: allowAll,
            ),
          );
        },
      ),
      GoRoute(
        path: '/explore/property/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          ListingDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/explore/buffets/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          BuffetDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/explore/hotels/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          HotelDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          LoginScreen(destination: loginDestination(state)),
        ),
      ),
      GoRoute(
        path: '/listings/link',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const LinkListingsScreen()),
      ),
      GoRoute(
        path: '/listings/wishlist',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const WishlistScreen()),
      ),
      GoRoute(
        path: '/listings/my',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const MyListingsScreen()),
      ),
      GoRoute(
        path: '/listings/new',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const ListingCreateScreen()),
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) =>
            _smoothPage(context, state, MainShell(shell: shell)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/money',
                builder: (context, state) => const MoneyScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/all',
                builder: (context, state) => const AllScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/people',
                builder: (context, state) => const PeopleScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/property',
                builder: (context, state) => const PropertyDashboardScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/properties/select',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const PropertySelectScreen()),
      ),
      GoRoute(
        path: '/organizations/select',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const OrganizationSelectScreen()),
      ),
      GoRoute(
        path: '/properties/new',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const PropertyFormScreen()),
      ),
      GoRoute(
        path: '/rooms/new',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const RedesignedRoomFormScreen()),
      ),
      GoRoute(
        path: '/rooms/:id/edit',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          RedesignedRoomFormScreen(id: state.pathParameters['id']),
        ),
      ),
      GoRoute(
        path: '/rooms/filter',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const RoomFilterScreen()),
      ),
      GoRoute(
        path: '/rooms/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          RoomDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/tenants/new',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          AddTenantScreen(
            lead: state.extra is Map<String, dynamic>
                ? state.extra as Map<String, dynamic>
                : null,
            initialRoomId: state.uri.queryParameters['roomId'],
            initialBedId: state.uri.queryParameters['bedId'],
          ),
        ),
      ),
      GoRoute(
        path: '/tenants/:id',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          TenantDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/analytics',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const AnalyticsScreen()),
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (context, state) => _smoothPage(
          context,
          state,
          ProfileScreen(swipeToClose: state.extra == ScreenSwipeDirection.left),
        ),
      ),
      GoRoute(
        path: '/search',
        pageBuilder: (context, state) =>
            _smoothPage(context, state, const GlobalSearchScreen(), fade: true),
      ),
      GoRoute(
        path: '/action/:name',
        pageBuilder: (context, state) {
          final name = state.pathParameters['name']!;
          final screen = ActionScreen(
            name: name,
            query: state.uri.queryParameters,
          );
          return _smoothPage(context, state, screen);
        },
      ),
    ],
  );
  final storage = ref.read(storageProvider);
  var writes = Future<void>.value();
  String? previous;
  void rememberPanel() {
    final session = ref.read(sessionProvider).value;
    final path =
        router.routerDelegate.currentConfiguration.lastOrNull?.matchedLocation;
    if (path == null || path == '/profile' || path.startsWith(supportPath)) {
      return;
    }
    if (session == null || path == '/login') return;
    final panel = path.startsWith('/explore') || path.startsWith('/listings')
        ? '/explore'
        : '/home';
    final key = 'panel:${session.scope}';
    if (previous == '$key:$panel') return;
    previous = '$key:$panel';
    writes = writes
        .then((_) => storage.write(key: key, value: panel))
        .catchError((Object _) {
          previous = null;
        });
  }

  router.routerDelegate.addListener(rememberPanel);
  ref.onDispose(router.dispose);
  return router;
});

Page<void> _supportPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return NoTransitionPage(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final reveal = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: reveal,
        child: AnimatedBuilder(
          animation: reveal,
          child: child,
          builder: (context, child) =>
              ClipRect(clipper: _SupportReveal(reveal.value), child: child),
        ),
      );
    },
  );
}

class _SupportReveal extends CustomClipper<Rect> {
  const _SupportReveal(this.progress);
  final double progress;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * (1 - progress), 0, size.width, size.height);

  @override
  bool shouldReclip(_SupportReveal oldClipper) =>
      oldClipper.progress != progress;
}

Page<void> _smoothPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  bool fade = false,
}) {
  final direction = state.extra;
  if (MediaQuery.disableAnimationsOf(context)) {
    return NoTransitionPage(key: state.pageKey, child: child);
  }
  final (beginOffset, parallaxOffset) = switch (direction) {
    ScreenSwipeDirection.left => (const Offset(1, 0), const Offset(-0.22, 0)),
    ScreenSwipeDirection.right => (const Offset(-1, 0), const Offset(0.22, 0)),
    _ => (Offset(fade ? .06 : .12, 0), const Offset(-0.05, 0)),
  };
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        buildSmoothSlideTransition(
          context: context,
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
          beginOffset: beginOffset,
          parallaxOffset: parallaxOffset,
          fade: direction is! ScreenSwipeDirection,
        ),
  );
}

class PgInfoApp extends ConsumerWidget {
  const PgInfoApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if ((!session.hasValue && session.isLoading) || session.hasError) {
      return MaterialApp(
        themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
        theme: PgTheme.build(Brightness.light),
        darkTheme: PgTheme.build(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: session.hasError
                ? FilledButton(
                    onPressed: () => ref.invalidate(sessionProvider),
                    child: const Text('Retry opening PgInfo'),
                  )
                : const PgLogo(size: 94),
          ),
        ),
      );
    }
    return MaterialApp.router(
      title: 'PgInfo',
      builder: (_, child) => ReleaseGate(child: child!),
      themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
      theme: PgTheme.build(Brightness.light),
      darkTheme: PgTheme.build(Brightness.dark),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

class ExploreShell extends StatelessWidget {
  const ExploreShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      if (shell.currentIndex != 0) {
        shell.goBranch(0);
        return;
      }
      if (context.canPop()) {
        context.pop();
        return;
      }
      final exit = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Exit PgInfo?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Stay'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Exit'),
            ),
          ],
        ),
      );
      if (exit == true && context.mounted) await SystemNavigator.pop();
    },
    child: Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Create',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Buffets',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Account',
          ),
        ],
      ),
    ),
  );
}

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  Future<void> _returnToExplore(BuildContext context) async {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/explore', extra: ScreenSwipeDirection.right);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) return;
      if (shell.currentIndex != 0) {
        shell.goBranch(0);
        return;
      }
      _returnToExplore(context);
    },
    child: Scaffold(
      body: ScreenSwipe(
        edgeOnlyRight: true,
        onRight: () => _returnToExplore(context),
        child: shell,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Money',
          ),
          NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'All'),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'People',
          ),
          NavigationDestination(
            icon: Icon(Icons.apartment_outlined),
            selectedIcon: Icon(Icons.apartment),
            label: 'Property',
          ),
        ],
      ),
    ),
  );
}
