import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:qr_student_access/Services/auth_service.dart';
import 'package:qr_student_access/Services/event_service.dart';
import 'package:qr_student_access/main.dart' as app;

typedef Account = ({String email, String password});

const Account superAdmin = (
  email: 'admin@eventpass.com',
  password: 'AdminPassword123!',
);
// The scanner and "remove registration" endpoints only accept the 'Admin' role,
// so the shared event is managed by a category admin, not the SuperAdmin.
const Account musicAdmin = (
  email: 'music.admin@eventpass.com',
  password: 'MusicAdmin123!',
);
const Account hackathonAdmin = (
  email: 'hackathon.admin@eventpass.com',
  password: 'HackathonAdmin123!',
);

/// Pumps until [finder] matches. Used instead of pumpAndSettle, which returns
/// too early on a slow backend and never returns while a spinner is animating.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      
      
      fail('Timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
  // Let page, dialog and sheet transitions finish before interacting.
  await pumpFor(tester, const Duration(seconds: 1));
}

Future<void> pumpFor(WidgetTester tester, Duration duration) async {
  const step = Duration(milliseconds: 100);
  for (var elapsed = Duration.zero; elapsed < duration; elapsed += step) {
    await tester.pump(step);
  }
}

/// Closes the keyboard and scrolls to the target before tapping. An open
/// keyboard shrinks the screen and can hide the button being tapped.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await pumpFor(tester, const Duration(seconds: 1));
  await tester.ensureVisible(finder);
  await pumpFor(tester, const Duration(milliseconds: 500));
  await tester.tap(finder);
  await pumpFor(tester, const Duration(milliseconds: 500));
}

Future<void> scrollToTop(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isNotEmpty) {
    await tester.drag(scrollables.first, const Offset(0, 5000));
    await pumpFor(tester, const Duration(seconds: 1));
  }
}

/// The event list is ready once its "N total" counter replaces "Loading...".
Future<void> waitForEventList(WidgetTester tester) =>
    waitFor(tester, find.textContaining(' total'));

/// Every test starts from the login screen, whatever ran before it.
Future<void> startApp(WidgetTester tester) async {
  await AuthService.instance.logout();
  app.main();
  await waitFor(tester, find.text('Log In 🚀'));
}

Future<void> logIn(WidgetTester tester, Account account) async {
  await waitFor(tester, find.text('Log In 🚀'));
  await tester.enterText(find.byType(TextFormField).at(0), account.email);
  await tester.enterText(find.byType(TextFormField).at(1), account.password);
  await tapOn(tester, find.text('Log In 🚀'));
  await waitForEventList(tester);
  expect(find.text(account.email), findsOneWidget);
}

Future<void> logOut(WidgetTester tester) async {
  // The header scrolls with the list, so return to the top first.
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
  await pumpFor(tester, const Duration(seconds: 2));
  await waitForEventList(tester);
  await tapOn(tester, find.byTooltip('Log Out'));
  await waitFor(tester, find.text('Sign Out'));
  await tapOn(tester, find.text('Sign Out'));
  await waitFor(tester, find.text('Log In 🚀'));
}

/// The list builds lazily, so scroll until the event exists.
Future<void> scrollToEvent(WidgetTester tester, String title) async {
  await tester.scrollUntilVisible(
    find.text(title),
    300,
    scrollable: find.byType(Scrollable).first,
  );
}

Future<void> openEvent(WidgetTester tester, String title) async {
  await scrollToEvent(tester, title);
  await tapOn(tester, find.text(title));
}

Future<void> goBackToEventList(WidgetTester tester) async {
  await tapOn(tester, find.byIcon(Icons.arrow_back_rounded).first);
  await pumpFor(tester, const Duration(seconds: 1));
  await scrollToTop(tester);
  await waitForEventList(tester);
}

Future<void> submitToken(WidgetTester tester, String token) async {
  await tapOn(tester, find.text('Enter Token Manually ⌨️'));
  await waitFor(tester, find.text('Validate Pass'));
  await tester.enterText(find.byType(TextField), token);
  await tapOn(tester, find.text('Validate Pass'));
  await waitFor(tester, find.textContaining('STATUS:'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // A tap that misses its widget fails the test instead of only warning.
  WidgetController.hitTestWarningShouldBeFatal = true;

  // Shared by the whole run. The tests below are steps of one flow, in order:
  // each one continues from what the earlier ones created.
  final stamp = DateTime.now().millisecondsSinceEpoch;
  // Long name verifies that headers, attendee rows, and scan sheets never overflow.
  const studentName =
      'Bartholomew-Christopher-Montgomery-Fitzwilliam-the-Third Student';
  final Account student = (
    email: 'e2e_$stamp@giu-uni.de',
    password: 'StudentPass123!',
  );
  final originalTitle = 'E2E Event $stamp';
  final eventTitle = '$originalTitle Updated';

  var studentRegistered = false;
  var eventReady = false;
  var checkedIn = false;
  String? passToken;

  /// Fails with a clear reason when an earlier step didn't finish.
  void requireStep(bool done, String step) {
    if (!done) fail('Skipped: the "$step" step did not succeed in this run.');
  }

  // Remove the shared event even if a step failed before deleting it.
  tearDownAll(() async {
    await AuthService.instance.login(
      email: musicAdmin.email,
      password: musicAdmin.password,
    );
    for (final event in await EventService.instance.getEvents()) {
      if (event.title == originalTitle || event.title == eventTitle) {
        await EventService.instance.deleteEvent(int.parse(event.id));
      }
    }
    await AuthService.instance.logout();
  });

  group('EventPass End-to-End Multi-Role Flow', () {
    testWidgets('1. admins log in with the correct roles', (tester) async {
      await startApp(tester);

      // Edge case: wrong password keeps user on LoginScreen with an error.
      await tester.enterText(find.byType(TextFormField).at(0), superAdmin.email);
      await tester.enterText(find.byType(TextFormField).at(1), 'WrongPass123!');
      await tapOn(tester, find.text('Log In 🚀'));
      await waitFor(tester, find.byIcon(Icons.error_outline_rounded));
      expect(find.text('Log In 🚀'), findsOneWidget);

      for (final (account, badge) in [
        (superAdmin, 'SUPERADMIN'),
        (musicAdmin, 'MUSIC & ARTS'),
        (hackathonAdmin, 'HACKATHONS & CODING'),
      ]) {
        await logIn(tester, account);
        expect(find.text(badge), findsOneWidget);
        expect(find.text('Create Event'), findsOneWidget);
        await logOut(tester);
      }
    });

    // The only place in the run that creates an account.
    testWidgets('2. registers the student account used by this run', (
      tester,
    ) async {
      await startApp(tester);
      await tapOn(tester, find.text('Register'));
      final submit = find.text('Create Account 🚀');
      await waitFor(tester, submit);

      // Edge case 1: empty form.
      await tapOn(tester, submit);
      expect(find.text('Full name is required'), findsOneWidget);
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      // Edge case 2: invalid email, short password, and mismatched confirmation.
      Finder field(int index) => find.byType(TextFormField).at(index);
      await tester.enterText(field(0), studentName);
      await tester.enterText(field(1), 'not-an-email');
      await tester.enterText(field(2), '01000000000');
      await tester.enterText(field(3), '123');
      await tester.enterText(field(4), 'different');
      await tapOn(tester, submit);
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(
        find.text('Password must be at least 8 characters'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match'), findsOneWidget);

      // Edge case 3: the backend rejects an email that is already taken.
      await tester.enterText(field(1), superAdmin.email);
      await tester.enterText(field(3), student.password);
      await tester.enterText(field(4), student.password);
      await tapOn(tester, submit);
      await waitFor(
        tester,
        find.text('An account with this email already exists.'),
      );

      // Happy path.
      await tester.enterText(field(1), student.email);
      await tapOn(tester, submit);
      await waitForEventList(tester);
      expect(find.text('Featured Events'), findsOneWidget);
      expect(find.text(student.email), findsOneWidget);
      expect(find.text('Create Event'), findsNothing);
      studentRegistered = true;

      await logOut(tester);
    });

    testWidgets('3. an admin creates and edits an event', (tester) async {
      await startApp(tester);
      await logIn(tester, musicAdmin);

      await tapOn(tester, find.text('Create Event'));
      await waitFor(tester, find.text('Create Event 🚀'));

      // Edge case: empty title and location are rejected before calling API.
      await tapOn(tester, find.text('Create Event 🚀'));
      expect(find.text('Title is required'), findsOneWidget);
      expect(find.text('Location is required'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), originalTitle);
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'E2E Description',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'E2E Hall');
      // Date and time use pickers and already default to a week from now.
      await tapOn(tester, find.text('Create Event 🚀'));
      await waitForEventList(tester);

      await openEvent(tester, originalTitle);
      await waitFor(tester, find.byTooltip('Edit Event'));
      await tapOn(tester, find.byTooltip('Edit Event'));
      await waitFor(tester, find.text('Save Changes'));

      // Edge case: editing dateTime to a past date/time is blocked.
      final now = DateTime.now();
      if (now.hour > 0 || now.minute > 5) {
        // Set date to today via date picker text-input mode.
        await tapOn(tester, find.byIcon(Icons.calendar_month_rounded));
        await waitFor(tester, find.text('OK'));
        final switchToDateInput = find.byIcon(Icons.edit_outlined);
        if (switchToDateInput.evaluate().isNotEmpty) {
          await tapOn(tester, switchToDateInput);
          final todayStr =
              '${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}/${now.year}';
          await tester.enterText(find.byType(TextFormField).last, todayStr);
          await tapOn(tester, find.text('OK'));

          // Now attempt to pick 00:01 (past time for today).
          await tapOn(tester, find.byIcon(Icons.access_time_rounded));
          await waitFor(tester, find.text('OK'));
          final switchToTimeInput = find.byIcon(Icons.keyboard_outlined);
          if (switchToTimeInput.evaluate().isNotEmpty) {
            await tapOn(tester, switchToTimeInput);
            final timeFields = find.byType(TextFormField);
            if (timeFields.evaluate().length >= 2) {
              await tester.enterText(
                timeFields.at(timeFields.evaluate().length - 2),
                '12',
              );
              await tester.enterText(
                timeFields.at(timeFields.evaluate().length - 1),
                '01',
              );
              if (find.text('AM').evaluate().isNotEmpty) {
                await tapOn(tester, find.text('AM'));
              }
              await tapOn(tester, find.text('OK'));
              await waitFor(
                tester,
                find.text(
                  'Cannot select a past time for today. Please pick a future time.',
                ),
              );
            } else {
              await tapOn(tester, find.text('Cancel'));
            }
          } else {
            await tapOn(tester, find.text('Cancel'));
          }

          // Restore future date (7 days from now) so Save Changes succeeds.
          final future = now.add(const Duration(days: 7));
          await tapOn(tester, find.byIcon(Icons.calendar_month_rounded));
          await waitFor(tester, find.text('OK'));
          if (find.byIcon(Icons.edit_outlined).evaluate().isNotEmpty) {
            await tapOn(tester, find.byIcon(Icons.edit_outlined));
            final futureStr =
                '${future.month.toString().padLeft(2, '0')}/${future.day.toString().padLeft(2, '0')}/${future.year}';
            await tester.enterText(find.byType(TextFormField).last, futureStr);
          }
          await tapOn(tester, find.text('OK'));
        } else {
          await tapOn(tester, find.text('Cancel'));
        }
      }

      await tester.enterText(find.byType(TextFormField).at(0), eventTitle);
      await tapOn(tester, find.text('Save Changes'));
      await waitFor(tester, find.byTooltip('Edit Event'));
      expect(find.text(eventTitle), findsOneWidget);

      await goBackToEventList(tester);
      await scrollToEvent(tester, eventTitle);
      eventReady = true;
    });

    testWidgets('4. the student logs in and registers for the event', (
      tester,
    ) async {
      requireStep(studentRegistered, 'register the student account');
      requireStep(eventReady, 'create and edit an event');
      await startApp(tester);
      await logIn(tester, student);

      await openEvent(tester, eventTitle);
      await waitFor(tester, find.text('Register Me 🚀'));
      await tapOn(tester, find.text('Register Me 🚀'));
      await waitFor(tester, find.text("You're in! 🎊"));

      final tokenText = find.byWidgetPredicate(
        (w) => w is Text && w.style?.fontFamily == 'monospace',
      );
      final token = tester.widget<Text>(tokenText).data!;
      expect(token, isNotEmpty);
      passToken = token;

      await tapOn(tester, find.text('Open in My QR Pass 🎟️'));
      await waitFor(tester, find.text('CONFIRMED PASS'));

      // Edge case: returning to the event shows already-registered state.
      await tapOn(tester, find.byIcon(Icons.arrow_back_rounded).first);
      await waitFor(tester, find.text("You're in! 🎊"));
      expect(find.text('Register Me 🚀'), findsNothing);
    });

    testWidgets('5. an admin checks the student in with the token', (
      tester,
    ) async {
      requireStep(passToken != null, 'student registers for the event');
      await startApp(tester);
      await logIn(tester, musicAdmin);

      await tapOn(tester, find.text('Gate Scanner'));
      await waitFor(tester, find.text('Enter Token Manually ⌨️'));

      // Edge case: invalid/unknown QR token is rejected cleanly.
      await submitToken(tester, 'INVALID-QR-TOKEN-999');
      expect(find.text('STATUS: INVALID'), findsOneWidget);
      await tapOn(tester, find.text('Scan Next Pass 📷'));

      await submitToken(tester, passToken!);
      expect(find.text('Access Granted! 🎉'), findsOneWidget);
      expect(find.text('STATUS: VALID'), findsOneWidget);
      expect(find.text(studentName), findsOneWidget);
      expect(find.text(student.email), findsOneWidget);
      expect(find.text(eventTitle), findsOneWidget);
      await tapOn(tester, find.text('Scan Next Pass 📷'));

      // The same pass must not get in twice.
      await submitToken(tester, passToken!);
      expect(find.text('STATUS: ALREADY CHECKED IN'), findsOneWidget);
      await tapOn(tester, find.text('Scan Next Pass 📷'));
      await goBackToEventList(tester);

      await openEvent(tester, eventTitle);
      await waitFor(tester, find.text(student.email));
      expect(find.text(studentName), findsOneWidget);
      expect(find.text('Checked-In'), findsOneWidget);
      checkedIn = true;
    });

    testWidgets('6. the student sees the check-in on their pass', (
      tester,
    ) async {
      requireStep(checkedIn, 'admin checks the student in');
      await startApp(tester);
      await logIn(tester, student);

      await openEvent(tester, eventTitle);
      await waitFor(tester, find.text("You're in! 🎊"));
      await tapOn(tester, find.text('Open in My QR Pass 🎟️'));
      await waitFor(tester, find.text('CHECKED IN'));
    });

    testWidgets('7. an admin removes the student and deletes the event', (
      tester,
    ) async {
      requireStep(passToken != null, 'student registers for the event');
      await startApp(tester);
      await logIn(tester, musicAdmin);

      await openEvent(tester, eventTitle);
      await waitFor(tester, find.text(student.email));
      await tapOn(tester, find.byTooltip('Cancel Registration'));
      await waitFor(tester, find.text('Remove'));
      await tapOn(tester, find.text('Remove'));
      await waitFor(
        tester,
        find.text('No students registered yet for this event.'),
      );
      await goBackToEventList(tester);
      await logOut(tester);

      // The removed student can register again.
      await logIn(tester, student);
      await openEvent(tester, eventTitle);
      await waitFor(tester, find.text('Register Me 🚀'));
      await goBackToEventList(tester);
      await logOut(tester);

      await logIn(tester, musicAdmin);
      await openEvent(tester, eventTitle);
      await waitFor(tester, find.byTooltip('Delete Event'));
      await tapOn(tester, find.byTooltip('Delete Event'));
      await waitFor(tester, find.text('Delete'));
      await tapOn(tester, find.text('Delete'));
      await pumpFor(tester, const Duration(seconds: 3));
      await scrollToTop(tester);
      await waitForEventList(tester);

      // Ask the backend too: a lazy list can't prove the event is gone.
      final remaining = await tester.runAsync(
        () => EventService.instance.getEvents(),
      );
      expect(remaining!.where((e) => e.title == eventTitle), isEmpty);
    });
  });
}
