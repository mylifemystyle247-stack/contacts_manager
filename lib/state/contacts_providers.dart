import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/app_db.dart';
import '../data/contacts_api.dart';
import '../data/contacts_repository.dart';
import '../models/contact.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final contactsApiProvider = Provider<ContactsApi>((ref) => ContactsApi());

final contactsRepositoryProvider = Provider<ContactsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final api = ref.watch(contactsApiProvider);
  return OfflineContactsRepository(db, api);
});

final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  final initial = await connectivity.checkConnectivity();
  yield !initial.contains(ConnectivityResult.none);

  await for (final results in connectivity.onConnectivityChanged) {
    yield !results.contains(ConnectivityResult.none);
  }
});

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
}

final searchQueryProvider =
    NotifierProvider<SearchQueryNotifier, String>(SearchQueryNotifier.new);

final pendingQueueCountProvider = FutureProvider<int>((ref) {
  final repo = ref.watch(contactsRepositoryProvider);
  return repo.pendingQueueCount();
});

class ContactsListState {
  final List<Contact> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  const ContactsListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  ContactsListState copyWith({
    List<Contact>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) {
    return ContactsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}

class ContactsNotifier extends Notifier<ContactsListState> {
  static const _pageSize = 20;
  int _searchSeq = 0;

  ContactsRepository get _repo => ref.read(contactsRepositoryProvider);

  @override
  ContactsListState build() {
    Future.microtask(() => loadInitial());
    return const ContactsListState(isLoading: true);
  }

  Future<void> loadInitial({String? query}) async {
    final seq = ++_searchSeq;
    final q = query ?? ref.read(searchQueryProvider);
    state = state.copyWith(isLoading: true, error: null);
    try {
      final rows =
          await _repo.getContacts(limit: _pageSize, offset: 0, query: q);
      if (seq != _searchSeq) return;
      state = ContactsListState(
        items: rows,
        isLoading: false,
        isLoadingMore: false,
        hasMore: rows.length == _pageSize,
      );
      ref.invalidate(pendingQueueCountProvider);
    } catch (e) {
      if (seq != _searchSeq) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final q = ref.read(searchQueryProvider);
    state = state.copyWith(isLoadingMore: true);
    try {
      final next = await _repo.getContacts(
        limit: _pageSize,
        offset: state.items.length,
        query: q,
      );
      state = state.copyWith(
        items: [...state.items, ...next],
        isLoadingMore: false,
        hasMore: next.length == _pageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> syncNow({bool pullRemote = true}) async {
    try {
      await _repo.flushSyncQueue();
      if (pullRemote) {
        await _repo.pullFromRemote(limit: _pageSize, skip: 0);
      }
      await loadInitial();
    } catch (e) {
      state = state.copyWith(error: e.toString());
      await loadInitial();
    }
  }

  Future<void> createContact({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  }) async {
    await _repo.createContact(
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
    );
    await loadInitial();
    try {
      await _repo.flushSyncQueue();
      await loadInitial();
    } catch (_) {}
  }

  Future<void> updateContact(Contact contact) async {
    await _repo.updateContact(contact);
    await loadInitial();
    try {
      await _repo.flushSyncQueue();
      await loadInitial();
    } catch (_) {}
  }

  Future<void> deleteContact(String id) async {
    await _repo.deleteContact(id);
    await loadInitial();
    try {
      await _repo.flushSyncQueue();
      await loadInitial();
    } catch (_) {}
  }
}

final contactsListProvider =
    NotifierProvider<ContactsNotifier, ContactsListState>(ContactsNotifier.new);

