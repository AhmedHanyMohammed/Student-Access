import 'package:flutter_test/flutter_test.dart';
import 'package:qr_student_access/Models/event.dart';
import 'package:qr_student_access/Models/user.dart';

void main() {
  group('UserProfile Role & Serialization', () {
    test('recognizes SuperAdmin as both superAdmin and admin', () {
      final user = UserProfile.fromJson({
        'id': 1,
        'fullName': 'System Admin',
        'email': 'admin@eventpass.com',
        'role': 'SuperAdmin',
      });

      expect(user.isSuperAdmin, isTrue);
      expect(user.isAdmin, isTrue);
    });

    test('recognizes Category Admin with assignedCategoryId', () {
      final user = UserProfile.fromJson({
        'id': 2,
        'fullName': 'Music Admin',
        'email': 'music.admin@eventpass.com',
        'role': 'Admin',
        'assignedCategoryId': 3,
        'assignedCategoryName': 'Music & Arts',
      });

      expect(user.isSuperAdmin, isFalse);
      expect(user.isAdmin, isTrue);
      expect(user.assignedCategoryId, 3);
      expect(user.assignedCategoryName, 'Music & Arts');
    });

    test('treats Student as non-admin', () {
      final user = UserProfile.fromJson({
        'id': 3,
        'fullName': 'Student User',
        'email': 'student@giu-uni.de',
        'role': 'Student',
      });

      expect(user.isSuperAdmin, isFalse);
      expect(user.isAdmin, isFalse);
    });
  });

  group('EventItem Model', () {
    test('parses categoryId, categoryName, and active future date', () {
      final futureDate = DateTime.now().toUtc().add(const Duration(days: 5)).toIso8601String();
      final event = EventItem.fromJson({
        'id': 10,
        'title': 'Campus Hackathon',
        'description': '24h coding event',
        'eventDate': futureDate,
        'location': 'Main Hall',
        'isActive': true,
        'categoryId': 2,
        'categoryName': 'Hackathons & Coding',
      });

      expect(event.id, '10');
      expect(event.categoryId, 2);
      expect(event.categoryName, 'Hackathons & Coding');
      expect(event.isPast, isFalse);
      expect(event.isCurrentlyActive, isTrue);
    });

    test('marks past events as isPast and not isCurrentlyActive', () {
      final pastDate = DateTime.now().toUtc().subtract(const Duration(days: 2)).toIso8601String();
      final event = EventItem.fromJson({
        'id': 11,
        'title': 'Old Concert',
        'eventDate': pastDate,
        'location': 'Auditorium',
        'isActive': true,
      });

      expect(event.isPast, isTrue);
      expect(event.isCurrentlyActive, isFalse);
    });
  });
}
