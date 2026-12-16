import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uninav/features/auth/login_screen.dart';
import 'package:uninav/features/navigation/navigation_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('login page requires a UniNav account instead of guest access', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onAuthenticated: (_) async {})),
    );

    await tester.pump();
    expect(find.text('UniNav'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Mobile number'), findsNothing);
    expect(find.text('Explore as guest'), findsNothing);
  });

  testWidgets('Android login offers Google Sign-In', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onAuthenticated: (_) async {})),
    );

    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets(
    'account creation requests name, UOG email, phone, and password',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: LoginScreen(onAuthenticated: (_) async {})),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Create your account'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.textContaining('Sign in with Google'), findsOneWidget);
      expect(
        find.text('name@gmail.com or rollnumber@uog.edu.pk'),
        findsOneWidget,
      );
    },
  );

  testWidgets('registration requires Google ownership verification', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onAuthenticated: (_) async {})),
    );
    await tester.pump();

    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Campus Test User',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'student@gmail.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '03001234567',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'a-test-only-password',
    );
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Verify this email address with Google to register.'),
      findsOneWidget,
    );
  });

  testWidgets('registration accepts a UOG email format pending Google proof', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onAuthenticated: (_) async {})),
    );
    await tester.pump();

    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(TextFormField, 'Email address'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      '23014119-050@uog.edu.pk',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Batch 23 Student',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '03001234567',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'a-test-only-password',
    );
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Use Gmail or a @uog.edu.pk address.'), findsNothing);
    expect(
      find.text('Verify this email address with Google to register.'),
      findsOneWidget,
    );
  });

  testWidgets('navigation renders route data from FastAPI', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NavigationScreen(
          destinationId: 'room_205',
          destinationName: 'Room 205',
          initialRoute: {
            'path': [
              'entrance',
              'junction_west',
              'junction_center',
              'room_205',
            ],
            'distance_m': 46.0,
            'estimated_minutes': 1,
            'instructions': [
              'Start at Main entrance.',
              'Continue along the corridor towards West corridor.',
              'Continue along the corridor towards Central junction.',
              'Arrive at Room 205 access.',
            ],
          },
          mapNodes: [
            {'id': 'entrance', 'label': 'Main entrance', 'x': 75, 'y': 240},
            {
              'id': 'junction_west',
              'label': 'West corridor',
              'x': 250,
              'y': 240,
            },
            {
              'id': 'junction_center',
              'label': 'Central junction',
              'x': 430,
              'y': 240,
            },
            {'id': 'room_205', 'label': 'Room 205 access', 'x': 447, 'y': 330},
          ],
          mapEdges: [
            {'from': 'entrance', 'to': 'junction_west'},
            {'from': 'junction_west', 'to': 'junction_center'},
            {'from': 'junction_center', 'to': 'room_205'},
          ],
          destinations: [
            {'id': 'room_205', 'name': 'Room 205', 'node_id': 'room_205'},
          ],
        ),
      ),
    );

    expect(find.text('46.0 metres'), findsOneWidget);
    expect(find.text('Arrive at Room 205 access.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Open AR guidance'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Open AR guidance'));
    await tester.pumpAndSettle();
    expect(
      find.text('Continue along the corridor towards West corridor.'),
      findsOneWidget,
    );
    expect(find.text('Analyze frame (ORB)'), findsOneWidget);
  });
}
