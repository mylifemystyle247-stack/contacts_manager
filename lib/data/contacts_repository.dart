import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/contact.dart';
import 'app_db.dart';
import 'contacts_api.dart';

abstract class ContactsRepository {
  Future<List<Contact>> getContacts({
    int limit = 20,
    int offset = 0,
    String? query,
  });

  Future<Contact?> getContactById(String id);

  Future<Contact> createContact({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    String avatarUrl = '',
  });

  Future<Contact> updateContact(Contact contact);

  Future<void> deleteContact(String id);

  Future<int> pendingQueueCount();

  Future<int> pullFromRemote({int limit = 20, int skip = 0});

  Future<int> flushSyncQueue();
}

class OfflineContactsRepository implements ContactsRepository {
  final AppDatabase _db;
  final ContactsApi _api;
  final Uuid _uuid;

  OfflineContactsRepository(
    this._db,
    this._api, {
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  @override
  Future<List<Contact>> getContacts({
    int limit = 20,
    int offset = 0,
    String? query,
  }) async {
    final db = await _db.database;
    final trimmed = query?.trim() ?? '';

    if (trimmed.isEmpty) {
      final rows = await db.query(
        'contacts',
        where: 'is_deleted = 0',
        orderBy: 'first_name COLLATE NOCASE ASC, last_name COLLATE NOCASE ASC',
        limit: limit,
        offset: offset,
      );
      return rows.map(Contact.fromMap).toList();
    }

    final like = '%$trimmed%';
    final rows = await db.query(
      'contacts',
      where: '''
        is_deleted = 0 AND (
          first_name LIKE ? OR
          last_name LIKE ? OR
          email LIKE ? OR
          phone LIKE ?
        )
      ''',
      whereArgs: [like, like, like, like],
      orderBy: 'first_name COLLATE NOCASE ASC, last_name COLLATE NOCASE ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(Contact.fromMap).toList();
  }

  @override
  Future<Contact?> getContactById(String id) async {
    final db = await _db.database;
    final rows = await db.query(
      'contacts',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Contact.fromMap(rows.first);
  }

  @override
  Future<Contact> createContact({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    String avatarUrl = '',
  }) async {
    final db = await _db.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final contact = Contact(
      id: _uuid.v4(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      avatarUrl: avatarUrl.trim(),
      syncStatus: 'pending',
      isDeleted: false,
      updatedAt: now,
    );

    await db.transaction((txn) async {
      await txn.insert('contacts', contact.toMap());
      await _enqueue(txn, contact.id, 'create', contact.toMap());
    });

    return contact;
  }

  @override
  Future<Contact> updateContact(Contact contact) async {
    final db = await _db.database;
    final updated = contact.copyWith(
      syncStatus: 'pending',
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    await db.transaction((txn) async {
      await txn.update(
        'contacts',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );
      await _enqueue(txn, updated.id, 'update', updated.toMap());
    });

    return updated;
  }

  @override
  Future<void> deleteContact(String id) async {
    final db = await _db.database;
    final rows =
        await db.query('contacts', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final current = Contact.fromMap(rows.first);
    final deleted = current.copyWith(
      isDeleted: true,
      syncStatus: 'pending',
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    await db.transaction((txn) async {
      if (current.remoteId != null) {
        await txn.insert(
          'deleted_remote_ids',
          {
            'remote_id': current.remoteId,
            'deleted_at': DateTime.now().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await txn.update(
        'contacts',
        deleted.toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );
      await _enqueue(txn, id, 'delete', {'remote_id': current.remoteId});
    });
  }

  @override
  Future<int> pendingQueueCount() async {
    final db = await _db.database;
    final result = await db.rawQuery('SELECT COUNT(*) AS cnt FROM sync_queue');
    return (result.first['cnt'] as int?) ?? 0;
  }

  @override
  Future<int> pullFromRemote({int limit = 20, int skip = 0}) async {
    final (remoteItems, _) = await _api.fetchContacts(
      limit: limit,
      skip: skip,
      idGenerator: _uuid.v4,
    );
    final db = await _db.database;

    await db.transaction((txn) async {
      for (final remote in remoteItems) {
        if (remote.remoteId == null) continue;

        final tombstoned = await txn.query(
          'deleted_remote_ids',
          where: 'remote_id = ?',
          whereArgs: [remote.remoteId],
          limit: 1,
        );
        if (tombstoned.isNotEmpty) continue;

        final existing = await txn.query(
          'contacts',
          where: 'remote_id = ?',
          whereArgs: [remote.remoteId],
          limit: 1,
        );

        if (existing.isEmpty) {
          await txn.insert('contacts', remote.toMap());
        } else {
          final local = Contact.fromMap(existing.first);
          if (local.syncStatus == 'synced' && !local.isDeleted) {
            await txn.update(
              'contacts',
              remote.copyWith(id: local.id).toMap(),
              where: 'id = ?',
              whereArgs: [local.id],
            );
          }
        }
      }
    });

    return remoteItems.length;
  }

  @override
  Future<int> flushSyncQueue() async {
    final db = await _db.database;
    await db.update('sync_queue', {'next_retry_at': 0});
    final now = DateTime.now().millisecondsSinceEpoch;
    final jobs = await db.query(
      'sync_queue',
      where: 'next_retry_at <= ?',
      whereArgs: [now],
      orderBy: 'next_retry_at ASC',
    );

    var synced = 0;
    for (final job in jobs) {
      final jobId = job['id'] as String;
      final contactId = job['contact_id'] as String;
      final operation = job['operation'] as String;
      final payloadJson = job['payload_json'] as String;
      final retryCount = (job['retry_count'] as int?) ?? 0;

      try {
        final payload = jsonDecode(payloadJson) as Map<String, dynamic>;
        final rows = await db.query(
          'contacts',
          where: 'id = ?',
          whereArgs: [contactId],
          limit: 1,
        );
        final contact = rows.isNotEmpty ? Contact.fromMap(rows.first) : null;

        if (operation == 'create' && contact != null) {
          final remoteId = await _api.createContact(contact);
          await db.update(
            'contacts',
            {
              'remote_id': remoteId,
              'sync_status': 'synced',
            },
            where: 'id = ?',
            whereArgs: [contactId],
          );
        } else if (operation == 'update' && contact != null) {
          await _api.updateContact(contact);
          await db.update(
            'contacts',
            {'sync_status': 'synced'},
            where: 'id = ?',
            whereArgs: [contactId],
          );
        } else if (operation == 'delete') {
          final remoteId = (payload['remote_id'] as int?) ?? contact?.remoteId;
          if (remoteId != null) {
            await _api.deleteContact(remoteId);
            await db.insert(
              'deleted_remote_ids',
              {
                'remote_id': remoteId,
                'deleted_at': DateTime.now().millisecondsSinceEpoch,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
          await db.delete('contacts', where: 'id = ?', whereArgs: [contactId]);
        }

        await db.delete('sync_queue', where: 'id = ?', whereArgs: [jobId]);
        synced++;
      } catch (e) {
        final nextRetry = retryCount + 1;
        final delaySeconds = (1 << nextRetry.clamp(1, 5)) * 2;
        final nextTime =
            DateTime.now().millisecondsSinceEpoch + (delaySeconds * 1000);

        await db.update(
          'sync_queue',
          {
            'retry_count': nextRetry,
            'next_retry_at': nextTime,
            'last_error': e.toString(),
          },
          where: 'id = ?',
          whereArgs: [jobId],
        );

        await db.update(
          'contacts',
          {'sync_status': 'failed'},
          where: 'id = ?',
          whereArgs: [contactId],
        );
      }
    }
    return synced;
  }

  Future<void> _enqueue(
    DatabaseExecutor txn,
    String contactId,
    String operation,
    Map<String, Object?> payload,
  ) async {
    await txn.insert('sync_queue', {
      'id': _uuid.v4(),
      'contact_id': contactId,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'retry_count': 0,
      'next_retry_at': 0,
      'last_error': null,
    });
  }
}

