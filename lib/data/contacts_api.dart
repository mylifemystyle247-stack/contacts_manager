import 'package:dio/dio.dart';
import '../models/contact.dart';

class ContactsApi {
  final Dio _dio;

  ContactsApi({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: 'https://dummyjson.com',
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 10),
                headers: {'Content-Type': 'application/json'},
              ),
            );

  Future<(List<Contact> items, int total)> fetchContacts({
    int limit = 20,
    int skip = 0,
    String? query,
    required String Function() idGenerator,
  }) async {
    final hasQuery = query != null && query.trim().isNotEmpty;
    final path = hasQuery ? '/users/search' : '/users';
    final params = <String, dynamic>{
      'limit': limit,
      'skip': skip,
      if (hasQuery) 'q': query.trim(),
    };

    final res = await _dio.get(path, queryParameters: params);
    final data = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : const <String, dynamic>{};
    final rawUsers = (data['users'] as List<dynamic>?) ?? const [];
    final total = (data['total'] as int?) ?? rawUsers.length;

    final items = rawUsers
        .whereType()
        .map((json) => Contact.fromDummyJson(
              Map<String, dynamic>.from(json),
              idGenerator(),
            ))
        .toList();

    return (items, total);
  }

  Future<int?> createContact(Contact contact) async {
    final res = await _dio.post(
      '/users/add',
      data: {
        'firstName': contact.firstName,
        'lastName': contact.lastName,
        'email': contact.email,
        'phone': contact.phone,
      },
    );
    if (res.data is Map) {
      return (res.data as Map)['id'] as int?;
    }
    return null;
  }

  Future<void> updateContact(Contact contact) async {
    final remoteId = contact.remoteId;
    if (remoteId == null) return;
    await _dio.put(
      '/users/$remoteId',
      data: {
        'firstName': contact.firstName,
        'lastName': contact.lastName,
        'email': contact.email,
        'phone': contact.phone,
      },
    );
  }

  Future<void> deleteContact(int remoteId) async {
    await _dio.delete('/users/$remoteId');
  }
}
