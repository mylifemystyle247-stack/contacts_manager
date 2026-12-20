import 'package:flutter_test/flutter_test.dart';
import 'package:contacts_manager/models/contact.dart';

void main() {
  test('Contact toMap/fromMap round-trip preserves sync fields', () {
    final original = Contact(
      id: 'c-1',
      remoteId: 42,
      firstName: 'Ganesh',
      lastName: 'Patil',
      email: 'ganesh@example.com',
      phone: '+91-9876543210',
      avatarUrl: '',
      syncStatus: 'pending',
      isDeleted: true,
      updatedAt: 1734700000000,
    );

    final restored = Contact.fromMap(original.toMap());
    expect(restored.id, original.id);
    expect(restored.remoteId, original.remoteId);
    expect(restored.fullName, 'Ganesh Patil');
    expect(restored.syncStatus, 'pending');
    expect(restored.isDeleted, isTrue);
    expect(restored.updatedAt, 1734700000000);
  });
}
