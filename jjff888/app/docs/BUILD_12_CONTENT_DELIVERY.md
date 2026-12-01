# Build 12 — Typed Editorial Content Delivery

## Purpose

Build 11 introduced the authenticated editorial workflow. Build 12 adds a public, read-only, cursor-based delivery feed and a Flutter client adapter that installs approved editorial snapshots into the existing typed local SQLite repositories. The feature is user-initiated from Settings → Content Updates. It does not upload account data, favorites, reading positions, device location or personal sync records.

## Server contract

- `GET /api/v1/editorial/delivery/status` returns `server_cursor`, `page_limit` (maximum 5), and supported content types. The client validates the contract and negotiates the smaller server-advertised page size.
- `GET /api/v1/editorial/delivery/changes?after_cursor=N&limit=5` returns ordered events, `next_cursor`, `server_cursor`, and `has_more`. The client checks `has_more == (next_cursor < server_cursor)` on each page and tracks a server cursor that grows while a run is in progress.
- Every event has a monotonically increasing integer cursor, `content_id`, `content_type`, `content_key`, `action`, `version`, payload and SHA-256 digest.
- Publish events contain an immutable snapshot. Withdraw events contain a tombstone with identity/type/key/version only.
- A publication snapshot contains `id`, `content_type`, `content_key`, `title`, `body`, `source_metadata`, `content_metadata`, `version`, and `published_at`.
- Bibliographic fields are exposed under `payload.source_metadata.source`; content-specific fields are allowlisted by the backend. Internal reviewer notes and account IDs are not included.
- Source property names are snake_case: `source_name`, `author`, `edition`, `locator`, `rights_status`, `rights_reference`, `source_url`, and `license_url`.

## Client integrity checks

The Flutter client checks: canonical UTF-8 payload byte size (maximum 5 MiB per event), canonical JSON SHA-256, event and payload identity equality, supported actions, strictly increasing page cursors, negotiated page size (maximum 5), bounded pages per run (20), remote version monotonicity, and required source/rights evidence. Quran, devotional, library chapter and audio schemas are checked before a typed record is created. Unknown or structurally invalid publication types are skipped without blocking later valid events; a corrected later publication version can be delivered as a new event. A bad checksum or invalid feed envelope blocks the current page and does not advance its cursor.

## Local transaction rules

Each page and its cursor are written in one SQLite transaction. The local `remote_delivery_items` map stores remote ID/type, local ID, remote version, checksum and publication state.

| Editorial type | Local destination |
|---|---|
| `quran` | `content_entries` as `quran` |
| `dua` | `content_entries` as `dua` |
| `ziyarat` | `content_entries` as `ziyarat` |
| `tasbih` | `content_entries` as `dhikr` |
| `article` | `content_entries` as `article` |
| `library` | `library_books` + `library_chapters` |
| `audio` | `audio_tracks` |

Withdrawn items are changed to a non-approved state, so approved-only readers hide them. Existing user bookmarks are retained except when a referenced library chapter is actually removed by a later book version. Withdrawn audio is removed from the persisted playback queue and loses its playback position.

## Audio cache invalidation (SQLite schema v9)

An audio stream URL or expected checksum change invalidates the old download row and playback position. Its app-owned local/temporary file path is inserted into `audio_file_cleanup_queue` in the same transaction. A running download records its `.part` path and uses an expected stream/checksum compare-and-set when updating download state; if the editorial asset changes before completion, the old download cannot be marked as current. Cleanup cancels and waits for an in-flight download, deletes only paths lexically inside the app-owned audio directory, and retains failures for retry.

## Rights and authenticity boundary

Source and rights metadata is a declaration, not proof. HTTPS and SHA-256 establish transport and payload integrity; they do not prove authorship, attribution, religious authenticity, edition correctness or license ownership. Content teams must independently verify exact texts, edition/page locators and rights before publication. This is particularly important for Quran orthography/ayah boundaries, hadith attribution and dua/ziyarat text variants.

## Validation state

Build 12 validation result: 31 backend API tests passed; Python compilation succeeded; a fresh SQLite database upgraded through Alembic to `0003_editorial_content_delivery`; OpenAPI 1.2.0 was generated with 31 paths, 33 operations and 33 schemas. Static Dart import/route scans found no missing relative imports or duplicate routes. Backend API tests and SQLite migrations are executed in the available Python environment. Flutter analyzer, Flutter tests, APK/IPA builds, Web/WASM runtime checks and real-device playback/cleanup tests must be run on the target Flutter toolchain. The API remains a reference implementation until deployed with production PostgreSQL, TLS, verified secrets, SMTP policy, monitoring, backup and incident-response controls.
