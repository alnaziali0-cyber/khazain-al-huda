# Build 11 — Account lifecycle, administration and editorial governance

## Flutter additions

- Account screen supports registration with pending email verification, login, email verification/resend, password reset, manual sync, data export and explicit account deletion.
- Session metadata stores role and email-verification state in secure storage. The server remains authoritative; client-side role labels are only for navigation and never grant API access.
- Account deletion asks for the current password and the exact confirmation phrase `DELETE MY ACCOUNT`. It removes remote account/sync data and clears local sync binding while preserving local religious content and personal reading data on the device.
- Admin console provides editorial draft creation, expected-version updates, submission, independent approval/rejection, account role/active controls and an administrative audit view.
- Sensitive administrator changes require a confirmation dialog. Server authorization remains mandatory.

## Backend routes

| Method | Endpoint | Permission | Purpose |
|---|---|---|---|
| POST | `/api/v1/auth/verify-email` | Public one-time code | Verify email ownership |
| POST | `/api/v1/auth/resend-verification` | Public | Send verification code without account enumeration |
| POST | `/api/v1/auth/forgot-password` | Public | Request password reset without account enumeration |
| POST | `/api/v1/auth/reset-password` | Public one-time code | Change password and revoke all active sessions |
| GET | `/api/v1/account/export` | Account owner | Export allowlisted synchronized personal metadata |
| DELETE | `/api/v1/account/me` | Account owner + current password | Delete account and remote synchronized data |
| GET | `/api/v1/admin/users` | Admin | List users |
| PATCH | `/api/v1/admin/users/{id}/role` | Admin | Change role |
| PATCH | `/api/v1/admin/users/{id}/active` | Admin | Activate/deactivate user and revoke active sessions |
| GET | `/api/v1/admin/audit` | Admin | Read administrator audit events |
| POST/PATCH/GET | `/api/v1/editorial/items` | Editor or admin | Create, update and list editorial records |
| POST | `/api/v1/editorial/items/{id}/submit` | Owner editor or admin | Submit a draft for review |
| POST | `/api/v1/editorial/items/{id}/approve` | Admin, not submitter | Approve independently reviewed content |
| POST | `/api/v1/editorial/items/{id}/reject` | Admin, not submitter | Reject with reason |
| GET | `/api/v1/editorial/catalog` | Public approved-only | Read approved editorial catalogue |

## Bootstrap the first administrator

After installing dependencies, configuring `.env`, and applying migrations:

```bash
cd backend
alembic upgrade head
python -m app.admin_cli --email admin@example.org
```

The CLI prompts for a new password of at least 14 characters. For an existing active account, use `--promote-existing`, type the exact email at the prompt, and provide a new password. Promotion marks the account as manually verified and revokes its existing sessions. This action requires trusted local server-shell access; there is no unauthenticated HTTP promotion endpoint.

## Reverse proxy and IP rate limiting

The application rate limiter stores HMAC-derived client keys rather than raw IP addresses. It trusts `X-Forwarded-For` only when the immediate peer is inside `TRUSTED_PROXY_CIDRS`. Configure that setting with only the exact reverse-proxy source addresses/CIDRs. The reverse proxy must overwrite or append the forwarding chain correctly; never trust all private networks without controlling membership.

Example for a host-local Nginx proxy:

```env
TRUSTED_PROXY_CIDRS=127.0.0.1/32,::1/128
```

If Nginx runs in a container, configure only its actual stable network/address range. The provided Nginx sample includes edge request limits for all authentication email and password endpoints.

## Concurrency, audit and constraints

- Editorial updates require `expected_version`. A stale version receives HTTP 409 and `X-Current-Version` so the editor can reload before overwriting newer work.
- Approval requires structured source and rights metadata and must be performed by a different account from the submitter.
- The last active administrator cannot demote, deactivate or delete themselves. At least one other active administrator must be established first.
- Admin bootstrap and administrative actions create audit events. Account deletion replaces direct account identifiers in existing admin/editorial audit records with a non-identifying tombstone marker.
- Rate-limit buckets use an atomic SQLite/PostgreSQL UPSERT and can be pruned with `python -m app.maintenance_cli cleanup-rate-limits --older-than-hours 48`.

## Export/delete scope

The export contains account metadata and the current allowlisted synchronized records: favorites, supported reading progress, bookmarks and Tasbih state. It excludes password hashes, tokens, session identifiers, religious text corpora, downloaded audio and location/sensor data. Account deletion removes remote account sessions, action tokens and sync records, but does not remotely erase the user's offline local app data or third-party backups.

## Deployment requirements and remaining release blockers

Build 11 provides reference implementations for the flows above; it is not itself a deployed or independently certified identity service. Before real users are onboarded:

1. Deploy behind HTTPS with secrets unique to the deployment; set `APP_ENV=production`, `EMAIL_VERIFICATION_REQUIRED=true`, SMTP credentials, explicit CORS and trusted hosts, a strong JWT secret and a separate rate-limit HMAC secret.
2. Set the trusted proxy CIDR accurately; verify proxy headers using an external staging host.
3. Test email delivery and abuse throttling with the actual SMTP provider and reverse proxy.
4. Run the PostgreSQL integration suite and migration/rollback drill against the target PostgreSQL major version; Build 11's local test environment uses SQLite for API tests.
5. Configure backup encryption, retention, restore drills, operational alerting and sync-event compaction only after device cursor acknowledgement semantics are designed.
6. Run `flutter analyze`, `flutter test`, Android/iOS builds and device testing; Dart/Flutter SDK is not available in the archive-generation environment.
7. Complete a professional security review, including MFA/step-up authentication for administrator operations, account recovery review and incident response.

Do not put backend secrets in Flutter assets or `--dart-define`. Do not treat importer-provided rights metadata as independent proof of a content license.
