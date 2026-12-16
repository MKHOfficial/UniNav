import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uninav/core/auth_store.dart';
import 'package:uninav/core/profile_store.dart';
import 'package:uninav/features/profile/profile_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('profile activity opens the navigation history screen', (
    WidgetTester tester,
  ) async {
    await ProfileStore.instance.loadForUser(1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            user: const AuthUser(
              id: 1,
              name: 'Campus Test User',
              phoneNumber: '+923001234567',
              email: 'student@gmail.com',
              emailFormatValidated: true,
              phoneVerified: false,
              universityVerified: false,
            ),
            onSignOut: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus Test User'), findsOneWidget);
    expect(find.text('+923001234567'), findsOneWidget);
    expect(find.text('student@gmail.com'), findsOneWidget);
    await tester.ensureVisible(find.text('Routes visited'));
    await tester.tap(find.text('Routes visited'));
    await tester.pumpAndSettle();

    expect(find.text('No routes visited yet'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('About UniNav'));
    await tester.tap(find.text('About UniNav'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Google Sign-In verifies control of the Google account',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('one-time code'), findsNothing);
  });

  testWidgets('Google-only accounts render without a phone number', (
    WidgetTester tester,
  ) async {
    await ProfileStore.instance.loadForUser(2);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            user: const AuthUser(
              id: 2,
              name: 'Batch 23 Student',
              email: '23014119-050@uog.edu.pk',
              phoneVerified: false,
              universityVerified: false,
            ),
            onSignOut: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Batch 23 Student'), findsOneWidget);
    expect(find.text('23014119-050@uog.edu.pk'), findsOneWidget);
  });
}
