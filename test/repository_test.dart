import 'package:flutter_test/flutter_test.dart';
import 'package:contacts_manager/models/contact.dart';

void main() {
  test('Contact.fromDummyJson maps remote user fields cleanly', () {
    final json = <String, dynamic>{
      'id': 7,
      'firstName': 'Aarav',
      'lastName': 'Deshmukh',
      'email': 'aarav@example.com',
      'phone': '+91-9000000000',
      'image': 'https://dummyjson.com/icon/aarav/128',
    };

    final contact = Contact.fromDummyJson(json, 'local-uuid-7');

    expect(contact.id, 'local-uuid-7');
    expect(contact.remoteId, 7);
    expect(contact.fullName, 'Aarav Deshmukh');
    expect(contact.avatarUrl, contains('dummyjson.com'));
    expect(contact.syncStatus, 'synced');
    expect(contact.isDeleted, isFalse);
  });
}
