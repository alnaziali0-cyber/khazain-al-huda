# Privacy & Security — Build 11

## Data sent to the synchronization API

Only allowlisted personal metadata is synchronized:

1. Favorites: ID, title, category, internal route and short description.
2. Reading progress: supported Quran/library scope, target ID, position and optional total units.
3. Reading bookmarks: bookmark ID, target type/ID, title, optional subtitle and position.
4. One Tasbih count.

The sync API does not upload Quran/dua/ziyarat source text, book files, audio files, location, Qibla data, prayer settings or local source packages.

## User control and account lifecycle

- Registration/login is optional; local functionality remains usable without a server account.
- First upload requires explicit confirmation. Synchronization is user-initiated.
- Email verification is a server policy, mandatory in production configuration.
- Password reset uses an expiring single-use token and revokes existing device sessions after a successful reset.
- Account export is an allowlisted JSON document containing account metadata and synchronized personal records. It omits secrets, password hashes and session/token material.
- Account deletion requires the current password and the exact phrase `DELETE MY ACCOUNT`. The server deletes sessions, action tokens and synchronized data, while anonymizing direct actor/target identifiers in audit records. It does not delete offline local data on the device or erase third-party backups.
- The last active administrator cannot be demoted, deactivated or deleted until administration is transferred to another active account.
- Rebinding a device clears only sync outbox/version/cursor metadata; it preserves local books, source content and reading data.

## Credential and role handling

- Passwords are stored as scrypt hashes with per-password random salts.
- Access tokens are short-lived HS256 JWTs; opaque refresh tokens are rotated and stored only as hashes.
- Email verification/reset tokens are high-entropy random values stored only as SHA-256 hashes, one-use and expiring.
- Access/refresh credentials and role/verification session metadata are stored in Flutter secure storage, not SharedPreferences.
- Backend role checks are authoritative. Flutter role labels and route visibility are not security boundaries.
- Admin/editor operations are audited. Editors cannot approve content; an administrator other than the submitter must approve.

## Transport, reverse proxy and abuse control

- Public API base URLs must use HTTPS. Development HTTP is restricted to local hosts by the Flutter client.
- Production CORS origins must be explicit HTTPS origins. Trusted hosts must be explicit.
- Production requires email verification, SMTP STARTTLS, non-default JWT secret and a separate HMAC rate-limit secret.
- Database-backed fixed-window authentication rate limits store HMAC-derived identifiers, not raw IP addresses.
- `X-Forwarded-For` is considered only when the immediate proxy is inside explicitly configured `TRUSTED_PROXY_CIDRS`. Configure only controlled reverse-proxy source addresses. The proxy must sanitize or append the forwarding chain correctly.
- Keep all API secrets, SMTP credentials, database passwords and signing keys on the server. Never put them in Flutter assets, source files or `--dart-define`.

## Editorial governance and content rights

- Editorial API approvals require source name, author, edition, locator, rights status and rights reference.
- Approved content is publicly readable; draft, in-review and rejected content is restricted to authorized editors/admins.
- A metadata claim is not legal proof or an independent scholarly verification. Validate the exact edition, provenance, license and permissions separately.
- Religious text correctness requires human comparison with the named authoritative edition. The app does not bundle a verified Quran or devotional corpus.

## Remaining release gates

Build 11 is a backend reference implementation, not a deployed or independently certified service. Before launch, complete PostgreSQL integration/multi-process race tests, trusted-proxy staging verification, SMTP deliverability tests, backup/restore drills, sync-event retention/compaction design, observability/alerting, MFA or step-up authentication for administrators and an independent security review. Run Flutter analyzer/tests and Android/iOS/desktop builds on the official Flutter toolchain and validate secure storage and account flows on real devices.
