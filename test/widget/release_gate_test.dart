import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/release_gate.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _ReleaseApi extends ApiClient {
  _ReleaseApi(this.mode, {this.latestVersion, this.latestBuild})
      : super(const FlutterSecureStorage());
  final String mode;
  final String? latestVersion;
  final int? latestBuild;
  int build = 5;
  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return {
      'mode': mode,
      'build': build,
      if (latestVersion != null) 'latestVersion': latestVersion,
      if (latestBuild != null) 'latestBuild': latestBuild,
      'revision': 1,
      'message': 'Release notice',
      'url': '',
    };
  }
}

void main() {
  testWidgets('ignores a lower latest version with a higher stale build', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PgInfo',
      packageName: 'com.pginfo.onlinee',
      version: '1.0.6',
      buildNumber: '8',
      buildSignature: '',
    );
    final api = _ReleaseApi(
      'optional',
      latestVersion: '1.0.4',
      latestBuild: 25,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const MaterialApp(
          home: ReleaseGate(child: Text('Home')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('New Update Available'), findsNothing);
  });

  for (final mode in [
    'remind',
    'optional',
    'mandatory',
    'maintenance',
    'off',
  ]) {
    testWidgets('applies the $mode release policy', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'PgInfo',
        packageName: 'com.pginfo.onlinee',
        version: '1.0.1',
        buildNumber: '3',
        buildSignature: '',
      );
      final api = _ReleaseApi(mode);
      Widget app() => ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const MaterialApp(home: ReleaseGate(child: Text('Home'))),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(
        find.text('Release notice'),
        mode == 'off' ? findsNothing : findsOneWidget,
      );
      if (mode == 'optional' || mode == 'remind') {
        await tester.tap(
          find.text(
            mode == 'optional' ? 'Skip This Version' : 'Remind Me Tomorrow',
          ),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);
      } else if (mode == 'mandatory' || mode == 'maintenance') {
        expect(find.text('Home'), findsNothing);
        api.build = 3;
        await tester.tap(
          find.text(mode == 'maintenance' ? 'Check Status' : 'Check Again'),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Home'),
          mode == 'mandatory' ? findsOneWidget : findsNothing,
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
