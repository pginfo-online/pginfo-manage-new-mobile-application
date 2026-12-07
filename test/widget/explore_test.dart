import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/di/providers.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/features/listings/listing_create.dart';
import 'package:mobile/features/listings/listings_account.dart';
import 'package:mobile/features/listings/properties_screen.dart';
import 'package:mobile/features/listings/search_screen.dart';

const id = '507f1f77bcf86cd799439011';

class CatalogueApi extends ApiClient {
  CatalogueApi() : super(const FlutterSecureStorage());
  final paths = <String>[];

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    paths.add(path);
    final row = {
      '_id': id,
      'id': id,
      'title': 'Park House',
      'category': 'pg',
      'propertyType': 'PG',
      'city': 'Pune',
      'area': 'Wadgaon Sheri',
      'gender': 'any',
      'minRent': 7500,
      'pricing': {'expectedPrice': 7500, 'securityDeposit': 7500},
      'amenities': ['WiFi', 'AC', 'Hot Water'],
      'roomConfigs': [
        {
          'shareType': 'double',
          'rent': 7500,
          'bathroomType': 'attached',
          'acIncluded': true,
        },
      ],
      'photos': <Map<String, dynamic>>[],
    };

    if (path.startsWith('/listings/dining/')) {
      return {'items': [], 'next': null};
    }
    if (path == '/listings/explore/summary') {
      return {
        'selectedCity': {
          'id': '6a8698dfcfb45c57ac09ad31',
          'name': 'Pune',
          'propertyCount': 100,
        },
        'popularCities': [
          {
            'id': '6a8698dfcfb45c57ac09ad31',
            'name': 'Pune',
            'propertyCount': 100,
          },
        ],
        'popularLocalities': [
          {
            'id': '6ad98c2738fd5264b8537487',
            'name': 'Wadgaon Sheri',
            'cityId': '6a8698dfcfb45c57ac09ad31',
            'cityName': 'Pune',
            'propertyCount': 24,
            'imageUrl': null,
          },
        ],
        'featuredProperties': [row],
      };
    }
    if (path == '/listings/properties') {
      return {
        'items': [row],
        'nextCursor': null,
        'pagination': {'page': 1, 'limit': 15, 'total': 1, 'hasNext': false},
      };
    }
    if (path == '/listings/properties/$id') {
      return {...row, 'description': 'Near the station'};
    }
    if (path == '/listings/cities') {
      return {
        'items': [
          {
            'id': '6a8698dfcfb45c57ac09ad31',
            'name': 'Pune',
            'propertyCount': 100,
          },
        ],
      };
    }
    throw StateError('Unexpected request: $path');
  }
}

void main() {
  testWidgets(
    'guest can browse Explore, tap locality into Properties, open details, and redirect to login on Contact',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = CatalogueApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: const PgInfoApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Wishlist'), findsNothing);
      expect(find.byTooltip('Search properties'), findsOneWidget);
      expect(find.text('Manage'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Create'), findsOneWidget);
      expect(find.text('Buffets'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Wadgaon Sheri'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Wadgaon Sheri'), findsWidgets);

      await tester.tap(find.text('Wadgaon Sheri').first);
      await tester.pumpAndSettle();

      expect(find.text('Properties'), findsOneWidget);
      expect(find.text('Park House'), findsOneWidget);
      expect(find.text('Filters'), findsOneWidget);
      expect(find.text('Sort by'), findsOneWidget);

      await tester.tap(find.text('Park House'));
      await tester.pumpAndSettle();

      expect(find.text('Near the station'), findsOneWidget);
      expect(find.text('Two Sharing'), findsOneWidget);

      await tester.tap(find.text('Contact'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsWidgets);
      expect(api.paths, contains('/listings/explore/summary'));
      expect(api.paths, contains('/listings/properties'));
      expect(api.paths, contains('/listings/properties/$id'));
    },
  );

  testWidgets(
    'Properties screen opens Filters (gender, sharing, price, amenities) & Sort by sheets',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = CatalogueApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: const MaterialApp(home: PropertiesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Sharing Type'), findsOneWidget);
      final sheetScroll = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Gender'),
        180,
        scrollable: sheetScroll,
      );
      expect(find.text('Gender'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Monthly Price Range'),
        180,
        scrollable: sheetScroll,
      );
      expect(find.text('Monthly Price Range'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Amenities'),
        180,
        scrollable: sheetScroll,
      );
      expect(find.text('Amenities'), findsOneWidget);
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sort by'));
      await tester.pumpAndSettle();
      expect(find.text('Price: High to Low'), findsOneWidget);
      expect(find.text('Price: Low to High'), findsOneWidget);
      await tester.tap(find.text('Price: High to Low'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Search screen renders City selector, PG/Flats/Commercial tabs, and Popular cities',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = CatalogueApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ExploreSearchScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PG / Hostel'), findsOneWidget);
      expect(find.text('Flats'), findsOneWidget);
      expect(find.text('Commercial'), findsOneWidget);
      expect(find.text('Popular cities in India'), findsOneWidget);
    },
  );

  testWidgets(
    'LinkListingsScreen uses passwordless mobile verification without password input',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = _AccountStatusApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            sessionProvider.overrideWith(
              (ref) async => (
                panel: '/home',
                scope: 'selectedProperty:u1:o1',
                organizationId: 'o1',
                propertyId: null,
              ),
            ),
          ],
          child: const MaterialApp(home: LinkListingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verify your mobile number'), findsOneWidget);
      expect(find.text('Link with +91 9876543210'), findsOneWidget);
      expect(find.text('Listings password'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Send OTP'), findsOneWidget);
    },
  );

  testWidgets(
    'Explore header expands search bar horizontally, Buffets shows No upcoming buffets, and left-swipe opens PG Management',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = CatalogueApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: const PgInfoApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Buffets tab -> No upcoming buffets
      await tester.tap(find.text('Buffets'));
      await tester.pumpAndSettle();
      expect(find.text('No upcoming buffets'), findsOneWidget);

      // Return to Explore tab
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();

      // Expand header search horizontally
      await tester.tap(find.byTooltip('Search properties'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close search'), findsOneWidget);
      await tester.tap(find.byTooltip('Close search'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Search properties'), findsOneWidget);

      // Right-swipe on Explore must NOT trigger navigation
      await tester.drag(find.byType(ListView).first, const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(find.text('Manage'), findsOneWidget);

      // Left-swipe on Explore opens PG Management (or redirects to Login when guest)
      await tester.drag(find.byType(ListView).first, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(find.text('Enter your personal number'), findsOneWidget);
    },
  );

  testWidgets(
    'ListingCreateScreen preserves remaining room config controllers on delete and validates beds',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = CatalogueApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ListingCreateScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Add Another Sharing Type'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Add Another Sharing Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Another Sharing Type'));
      await tester.pumpAndSettle();

      // Update second room rent to 11000 then delete the first room option
      final rentFields = find.widgetWithText(TextFormField, 'Monthly Rent (₹)');
      expect(rentFields, findsNWidgets(2));
      await tester.ensureVisible(rentFields.at(1));
      await tester.pumpAndSettle();
      await tester.enterText(rentFields.at(1), '11000');
      await tester.pump();

      await tester.scrollUntilVisible(
        find.byTooltip('Remove room option').first,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Remove room option').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove room option').first);
      await tester.pumpAndSettle();

      final remainingRent = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Monthly Rent (₹)').first,
      );
      expect(remainingRent.controller?.text, '11000');
      expect(find.widgetWithText(TextFormField, 'Total Beds'), findsOneWidget);

      // Scroll all the way to Publish Listing at the bottom and tap Publish:
      // Off-screen Section 2/3 fields must still be validated rather than skipped!
      await tester.scrollUntilVisible(
        find.text('Publish Listing'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Publish Listing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish Listing'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please fix the highlighted fields above before publishing'),
        findsOneWidget,
      );
    },
  );
}

class _AccountStatusApi extends CatalogueApi {
  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    if (path == '/listings/account/status') {
      return {
        'linked': false,
        'centralMobile': '9876543210',
        'centralMobileVerified': true,
        'hasExistingListingsAccount': false,
      };
    }
    return super.get(path, query: query, cancelToken: cancelToken);
  }
}
