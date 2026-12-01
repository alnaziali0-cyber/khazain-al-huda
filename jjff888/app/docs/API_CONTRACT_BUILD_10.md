# API Contract — Build 10

Base path: `/api/v1`. JSON is UTF-8. Protected endpoints require `Authorization: Bearer <access_token>`. Error bodies use FastAPI's standard `detail` field unless validation errors are returned.

## Authentication

### Register / login

`POST /auth/register` and `POST /auth/login`

```json
{"email":"person@example.org","password":"a-long-user-chosen-passphrase"}
```

Successful response:

```json
{
  "access_token":"<short-lived-jwt>",
  "refresh_token":"<opaque-rotating-token>",
  "token_type":"bearer",
  "expires_in":900,
  "user_id":"<uuid>",
  "email":"person@example.org"
}
```

Passwords must be 10–128 characters. Email is normalized to lowercase. Login errors do not distinguish an unknown account from a wrong password.

### Refresh

`POST /auth/refresh`

```json
{"refresh_token":"<current-refresh-token>"}
```

The current refresh token is invalidated and replaced. Reusing an old token revokes the session. Clients must store the new refresh token before retrying an authenticated request.

### Session endpoints

- `GET /auth/me` returns `id`, `email`, `created_at`.
- `POST /auth/logout` revokes the current session.
- `POST /auth/logout-all` revokes every session for the account.

## Synchronization model

Supported entity names:

- `favorite`
- `reading_progress`
- `reading_bookmark`
- `tasbih_state`

Religious text, book content, audio media and location are explicitly excluded.

### Push

`POST /sync/push`; 1–100 operations per request. Each operation must have a UUID `operation_id`, `entity_type`, `record_id`, `action`, `base_version`, and an upsert payload (delete has no payload).

```json
{
  "operations": [
    {
      "operation_id":"550e8400-e29b-41d4-a716-446655440000",
      "entity_type":"reading_progress",
      "record_id":"quran::surah:2",
      "action":"upsert",
      "base_version":0,
      "payload":{"scope":"quran","targetId":"surah:2","position":8,"totalUnits":286}
    }
  ]
}
```

Per-record version starts at 0. On a matching `base_version`, server applies the change and increments the version. A repeated operation UUID for the same user replays the first response without adding a second change. Batches reject duplicate operation IDs or duplicate entity/record keys.

`status` values:
- `applied`: update accepted; response includes new `version` and `cursor`.
- `conflict`: base version was stale; response includes current server version and server snapshot/tombstone. The client normally accepts the server snapshot and clears that pending local record. If the server snapshot is older than the version already known on the device (for example after a server restore), the client preserves the pending local edit, records a recovery error and stops retrying that conflict in a loop.

### Pull

`GET /sync/changes?cursor=0&limit=200`; `limit` range 1–500.

Response:

```json
{
  "changes": [
    {
      "cursor": 12,
      "entity_type":"favorite",
      "record_id":"quran-home",
      "action":"upsert",
      "payload":{"id":"quran-home","title":"القرآن الكريم","category":"quran","route":"/quran","description":""},
      "version":2,
      "created_at":"2026-11-29T00:00:00Z"
    }
  ],
  "next_cursor":12,
  "server_cursor":12,
  "has_more":false
}
```

Cursors are monotonically increasing per user. Clients persist `next_cursor` only after applying each event locally. A cursor ahead of the server is rejected with HTTP 400.

### Payload limits

- JSON payload limit: 16 KiB.
- Favorite: ID matches record ID; title ≤300, category ≤80, description ≤500; route must be an internal path, not an external URL or traversal path.
- Reading progress: scope is `quran` or `library_book`; record key must exactly equal `<scope>::<targetId>`; target ID ≤160; position is non-negative; totalUnits, if present, is at least position.
- Reading bookmark: ID matches record ID; target type is `quran_ayah`, legacy-compatible `quran_surah`, `library_chapter`, or `audio_track`; target ID ≤200; title ≤300; subtitle ≤300; position non-negative.
- Tasbih: record ID is exactly `main`; count 0–999999.

## Conflict and privacy behavior

- Conflict policy normally accepts the server snapshot for the conflicted record. A server snapshot older than the device's known version is not applied; the local operation remains pending and is marked for manual recovery. The first-upload dialog explains the normal server-wins rule.
- Initial local upload requires explicit user consent.
- The API does not receive religious texts, books, recorded audio, prayer settings or location.
- No account deletion/export or content-authoring endpoints are exposed in Build 10.
