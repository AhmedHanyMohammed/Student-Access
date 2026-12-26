import 'package:flutter_test/flutter_test.dart';
import 'package:qr_student_access/Widgets/validators.dart';

void main() {
  group('Validators.email', () {
    test('rejects null or empty email', () {
      expect(Validators.email(null), 'Email is required');
      expect(Validators.email('   '), 'Email is required');
    });

    test('rejects malformed email', () {
      expect(Validators.email('abc'), 'Enter a valid email address');
      expect(Validators.email('user@domain'), 'Enter a valid email address');
    });

    test('accepts valid email with whitespace', () {
      expect(Validators.email('  student@giu-uni.de  '), isNull);
    });
  });

  group('Validators.password', () {
    test('rejects empty or short password', () {
      expect(Validators.password(''), 'Password is required');
      expect(Validators.password('1234567'), 'Password must be at least 8 characters');
    });

    test('accepts 8+ character password', () {
      expect(Validators.password('AdminPassword123!'), isNull);
    });
  });

  group('Validators.confirmPassword', () {
    test('rejects mismatched passwords', () {
      expect(Validators.confirmPassword('different', 'Secret123!'), 'Passwords do not match');
    });

    test('accepts matching passwords', () {
      expect(Validators.confirmPassword('Secret123!', 'Secret123!'), isNull);
    });
  });

  group('Validators.fullName', () {
    test('rejects empty or 1-char name', () {
      expect(Validators.fullName(''), 'Full name is required');
      expect(Validators.fullName('A'), 'Enter your full name');
    });

    test('accepts valid full name', () {
      expect(Validators.fullName('Ahmed Hany'), isNull);
    });
  });
}
