import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:contacts_manager/data/contacts_repository.dart';
import 'package:contacts_manager/models/contact.dart';
import 'package:contacts_manager/state/contacts_providers.dart';
import 'package:contacts_manager/ui/screens.dart';

class _FakeContactsRepository implements ContactsRepository {
  final List<Contact> seed;
  _FakeContactsRepository(this.seed);

  @override
  Future<List<Contact>> getContacts({
    int limit = 20,
    int offset = 0,
    String? query,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    final filtered = q.isEmpty
        ? seed
        : seed.where((c) {
            return c.firstName.toLowerCase().contains(q) ||
                c.lastName.toLowerCase().contains(q) ||
                c.email.toLowerCase().contains(q) ||
                c.phone.toLowerCase().contains(q);
          }).toList();
    return filtered.skip(offset).take(limit).toList();
  }

  @override
  Future<Contact?> getContactById(String id) async => null;

  @override
  Future<Contact> createContact({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    String avatarUrl = '',
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<Contact> updateContact(Contact contact) async => contact;

  @override
  Future<void> deleteContact(String id) async {}

  @override
  Future<int> pendingQueueCount() async => 0;

  @override
  Future<int> pullFromRemote({int limit = 20, int skip = 0}) async => 0;

  @override
  Future<int> flushSyncQueue() async => 0;
}

class _FakeContactsNotifier extends ContactsNotifier {
  final List<Contact> seed;
  _FakeContactsNotifier(this.seed);

  @override
  ContactsListState build() {
    return ContactsListState(
      items: seed,
      isLoading: false,
      isLoadingMore: false,
      hasMore: false,
    );
  }

  @override
  Future<void> loadInitial({String? query}) async {
    final repo = ref.read(contactsRepositoryProvider);
    final rows = await repo.getContacts(limit: 20, offset: 0, query: query);
    state = ContactsListState(
      items: rows,
      isLoading: false,
      isLoadingMore: false,
      hasMore: false,
    );
  }
}

void main() {
  testWidgets('renders empty state when no contacts exist', (tester) async {
    final repo = _FakeContactsRepository(const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsRepositoryProvider.overrideWithValue(repo),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          pendingQueueCountProvider.overrideWith((ref) async => 0),
          contactsListProvider.overrideWith(() => _FakeContactsNotifier(const [])),
        ],
        child: const MaterialApp(home: ContactsListScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No contacts yet. Pull to sync or tap +.'), findsOneWidget);
  });

  testWidgets('filters contacts when typing in search field', (tester) async {
    final contacts = [
      Contact(
        id: '1',
        remoteId: 1,
        firstName: 'Ganesh',
        lastName: 'Patil',
        email: 'ganesh@example.com',
        phone: '+91-9876543210',
        avatarUrl: '',
        syncStatus: 'synced',
        isDeleted: false,
        updatedAt: 1734700000000,
      ),
      Contact(
        id: '2',
        remoteId: 2,
        firstName: 'Riya',
        lastName: 'Sharma',
        email: 'riya@example.com',
        phone: '+91-9123456780',
        avatarUrl: '',
        syncStatus: 'pending',
        isDeleted: false,
        updatedAt: 1734700000000,
      ),
    ];
    final repo = _FakeContactsRepository(contacts);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsRepositoryProvider.overrideWithValue(repo),
          isOnlineProvider.overrideWith((ref) => Stream.value(false)),
          pendingQueueCountProvider.overrideWith((ref) async => 1),
          contactsListProvider.overrideWith(() => _FakeContactsNotifier(contacts)),
        ],
        child: const MaterialApp(home: ContactsListScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ganesh Patil'), findsOneWidget);
    expect(find.text('Riya Sharma'), findsOneWidget);
    expect(
      find.text('Offline mode — changes are queued (1 pending)'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'Ganesh');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Ganesh Patil'), findsOneWidget);
    expect(find.text('Riya Sharma'), findsNothing);
  });
}

