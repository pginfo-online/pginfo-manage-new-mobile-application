import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/authentication/presentation/login_screen.dart';

void main() {
  testWidgets('onboarding opens with only the phone field', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    expect(find.text('Enter your personal number'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('Get me in'), findsOneWidget);
  });
}
