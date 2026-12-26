import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_student_access/Screens/login.dart';

void main() {
  Widget createLoginTestApp() {
    return const MaterialApp(
      home: LoginScreen(),
    );
  }

  group('LoginScreen Widget Tests', () {
    testWidgets('renders email, password fields and Log In button', (tester) async {
      await tester.pumpWidget(createLoginTestApp());

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Log In 🚀'), findsOneWidget);
    });

    testWidgets('shows validation errors when submitting empty form', (tester) async {
      await tester.pumpWidget(createLoginTestApp());

      await tester.tap(find.text('Log In 🚀'));
      await tester.pumpAndSettle();

      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
    });

    testWidgets('shows invalid email error for malformed email', (tester) async {
      await tester.pumpWidget(createLoginTestApp());

      await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
      await tester.tap(find.text('Log In 🚀'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets('toggles password visibility icon', (tester) async {
      await tester.pumpWidget(createLoginTestApp());

      final toggleButton = find.byType(IconButton).first;
      expect(toggleButton, findsOneWidget);
      await tester.tap(toggleButton);
      await tester.pump();
    });
  });
}
