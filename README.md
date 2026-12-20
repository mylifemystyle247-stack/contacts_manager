# Contacts Manager (Offline-First Flutter)

Offline-first Contacts Manager built with Flutter 3.38.5, Riverpod 3.x (`NotifierProvider`), `go_router`, `sqflite`, `dio`, and `connectivity_plus` for the Meru Technosoft take-home assignment.

## Architecture & Trade-offs
- **Local source of truth (`sqflite`):** Two tables (`contacts` and `sync_queue`) with indexes for `remote_id`, active-contact search, and retry scheduling.
- **No code generation:** Models, mappers (`toMap`, `fromMap`, `fromDummyJson`), and providers are handwritten so every line is transparent and easy to walk through in an interview.
- **Optimistic CRUD + retry backoff:** Creates, updates, and soft deletes write to `contacts` and enqueue an operation inside a single SQLite transaction. Failed replays apply capped exponential backoff (`next_retry_at`) and mark the contact `failed` without dropping local edits.
- **Remote API:** Uses `https://dummyjson.com/users` via `ContactsApi` (`dio`) with explicit timeouts.

## Project Structure
- `lib/models/contact.dart` — Domain model and SQLite/DummyJSON mappers.
- `lib/data/app_db.dart` — SQLite database initialization and schema.
- `lib/data/contacts_api.dart` — `dio` client for remote reads and mutations.
- `lib/data/contacts_repository.dart` — Repository contract and `OfflineContactsRepository`.
- `lib/state/contacts_providers.dart` — Riverpod 3.x providers, connectivity stream, search query, and paginated list notifier.
- `lib/ui/app_router.dart` & `lib/ui/screens.dart` — List (search, pagination, sync banner, status badges), detail, and create/edit screens.

## Verification
```bash
flutter analyze
flutter test

@'
# Contacts Manager (Offline-First Flutter)

Offline-first Contacts Manager built with Flutter 3.38.5, Riverpod 3.x (`NotifierProvider`), `go_router`, `sqflite`, `dio`, and `connectivity_plus` for the Meru Technosoft take-home assignment.

## Architecture & Trade-offs
- **Local source of truth (`sqflite`):** Two tables (`contacts` and `sync_queue`) with indexes for `remote_id`, active-contact search, and retry scheduling.
- **No code generation:** Models, mappers (`toMap`, `fromMap`, `fromDummyJson`), and providers are handwritten so every line is transparent and easy to walk through in an interview.
- **Optimistic CRUD + retry backoff:** Creates, updates, and soft deletes write to `contacts` and enqueue an operation inside a single SQLite transaction. Failed replays apply capped exponential backoff (`next_retry_at`) and mark the contact `failed` without dropping local edits.
- **Remote API:** Uses `[https://dummyjson.com/users](https://dummyjson.com/users)` via `ContactsApi` (`dio`) with explicit timeouts.

## Project Structure
- `lib/models/contact.dart` — Domain model and SQLite/DummyJSON mappers.
- `lib/data/app_db.dart` — SQLite database initialization and schema.
- `lib/data/contacts_api.dart` — `dio` client for remote reads and mutations.
- `lib/data/contacts_repository.dart` — Repository contract and `OfflineContactsRepository`.
- `lib/state/contacts_providers.dart` — Riverpod 3.x providers, connectivity stream, search query, and paginated list notifier.
- `lib/ui/app_router.dart` & `lib/ui/screens.dart` — List (search, pagination, sync banner, status badges), detail, and create/edit screens.

## Verification
```bash
flutter analyze
flutter test


