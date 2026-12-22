# Offline-First Contacts Manager

Flutter (`3.38.5`, Windows) contacts app using **Riverpod**, **`sqflite`**, **`go_router`**, and **`uuid`** with layered UI, state, and data architecture.

## Offline Sync & Conflict Handling
- Local SQLite (`app_db.dart`) stores `contacts`, `sync_queue`, and `deleted_remote_ids` tombstones so mutations survive restarts.
- `flushSyncQueue()` drains queued `create`/`update`/`delete` jobs with exponential backoff, and manual **Retry** resets `next_retry_at` so backed-off jobs are re-evaluated.
- Deleted remote IDs are recorded in `deleted_remote_ids` to prevent re-inserting deleted contacts during sync.

## UI & UX
- 350ms debounced search with stale-response guard (`_searchSeq`).
- Contact editor validation (required first name, email and phone format checks, duplicate-tap save guard).
- Delete confirmation `AlertDialog` before optimistic removal and queue reconciliation.

## Run & Test
- `flutter pub get`
- `flutter analyze`
- `flutter test`
- `flutter run -d windows`

## Known Limitations
- No automatic background flush triggered by a live connectivity listener; sync runs on explicit actions/retry.