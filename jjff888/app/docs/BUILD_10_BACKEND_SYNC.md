# Build 10 — Backend & Sync Architecture

## Delivered components

### Flutter client

- `lib/core/sync/sync_api_client.dart`: Dio transport, API URL policy, encrypted credential storage, access token refresh and session management.
- `lib/core/sync/sync_engine.dart`: single-flight synchronization, bounded push batches, paginated pull and server-version conflict handling.
- `lib/core/sync/sync_providers.dart`: Riverpod API client provider.
- `lib/features/account_sync/presentation/account_sync_page.dart`: login/register, first-sync consent, manual synchronization, explicit account rebind and logout state.
- `lib/core/database/khazaen_database.dart`: SQLite v7 outbox, per-record versions, per-user cursor and additively migrated sync tables.
- Existing bookmark and reading-progress persistence enqueues a sync operation inside the same SQLite transaction as the local write.

### Backend

- FastAPI request layer and generated OpenAPI schema.
- SQLAlchemy models for users, sessions, sync records, change log, sync revisions and idempotent operation responses.
- Alembic initial migration.
- PostgreSQL Compose service and non-root API image.
- Pydantic request validation, production configuration guard, security headers and reverse-proxy rate-limit example.

## Client sync flow

1. User registers or signs in; access and refresh credentials are stored in platform secure storage.
2. For an unbound device, the user sees an explicit dialog describing the first upload. On consent, local favorites, bookmarks, Quran/library progress and Tasbih are queued. Books, text corpora, audio and location are excluded.
3. The client binds the SQLite queue to one account ID. An account mismatch stops syncing; an explicit rebind clears only the sync outbox/version/cursor metadata and then re-seeds currently selected local personal records.
4. The client pushes up to 100 outbox items. UUID operation IDs provide retry idempotency. On `applied`, server version is saved. If the user edits a record while the request is in flight, the newer outbox row remains and its base version advances to the acknowledged server version.
5. On `conflict`, the current server snapshot is applied and the queued local operation for that record is removed. This is server-wins conflict behavior.
6. The client pulls changes in pages of 200, applies each record transactionally, then saves that event cursor. Old server versions are ignored so a replay cannot regress a locally known server version.
7. Network failures keep the local outbox; sync remains user-initiated in this build.

## Backend security choices

- Scrypt password derivation with a random 16-byte salt and 32-byte derived key; no raw password storage.
- HS256 access JWT with `iss`, `aud`, `sub`, `sid`, `jti`, `typ`, `iat`, `nbf` and `exp` claims.
- 15-minute access lifetime and 30-day refresh lifetime by default (bounded in settings).
- Opaque refresh token includes a session UUID plus random secret; database stores only SHA-256 hash. Rotation is enforced. Token reuse revokes the session.
- Each protected request verifies token claims, session ownership/revocation/expiry and user active status.
- Sync records, idempotency operations, revisions and change events are scoped to the authenticated user.
- Request payloads are bounded and validated; only allowlisted entities can be synced.
- Production settings reject weak/default secrets, SQLite, wildcard CORS and wildcard trusted-host values.

## Current limitations / release blockers

- No email ownership verification or password reset flow.
- No account deletion or data export endpoint yet.
- No production admin/editor role service; local editorial review labels remain non-authoritative.
- No built-in application rate limiter; Nginx example must be enabled at the edge.
- Change-event history is currently retained without compaction. Do not prune rows without adding device cursor acknowledgements/retention rules.
- No scheduled/background sync, push notifications or automatic conflict-resolution preference UI.
- No backend hosting, DNS, TLS certificate, production secrets or live Postgres credentials are supplied by this project.
- Run Flutter analyzer/tests/native builds and physical device sync/offline/reinstall tests before release.

See `API_CONTRACT_BUILD_10.md`, `PRIVACY_AND_SECURITY.md` and `backend/README.md`.
