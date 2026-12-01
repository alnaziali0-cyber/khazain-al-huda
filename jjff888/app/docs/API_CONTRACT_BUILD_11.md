# API contract — Build 11

The machine-readable FastAPI OpenAPI document is `docs/OPENAPI_BUILD_11.json` (28 paths and 30 schemas generated from the application route registry). API base prefix defaults to `/api/v1`.

## Authentication and account lifecycle

- `POST /auth/register`: development can return a session; when `EMAIL_VERIFICATION_REQUIRED=true`, returns HTTP 202 with `status=verification_required` and sends a one-time verification code.
- `POST /auth/login`: returns access/refresh tokens plus `user_id`, `email`, `role` and `email_verified`. Unverified accounts cannot sign in when verification is required.
- `POST /auth/verify-email`, `/auth/resend-verification`, `/auth/forgot-password`, `/auth/reset-password`: one-time expiring email actions. Resend and forgot-password use non-enumerating generic responses.
- `POST /auth/refresh`: rotates the opaque refresh token; reuse invalidates the current session.
- `POST /auth/logout` and `/auth/logout-all`: revoke one or all sessions.
- `GET /auth/me`: current identity, role and email-verification state.
- `GET /account/export`: JSON attachment containing allowlisted synchronized metadata.
- `DELETE /account/me`: requires current password and the exact confirmation phrase `DELETE MY ACCOUNT`; returns 204. The last active admin cannot delete their account.

## Administration and editorial permissions

Roles are `user`, `editor`, `admin`. The server enforces roles on every route. The app's local role field is a UI hint only.

- Admin: user listing/role/active management, admin audit and content approval/rejection.
- Editor: create/update own draft or rejected content, inspect own item audit and submit it for review.
- User: cannot access administration/editorial management.
- Public readers: only see approved editorial catalogue items. The catalogue response is allowlisted: it omits internal creator/reviewer identifiers and filters source metadata to public fields.

Editorial updates must include `expected_version`. A stale version returns HTTP 409 and `X-Current-Version`. Only an admin other than the submitter may approve/reject an in-review record. Approval requires a structured source object with `source_name`, `author`, `edition`, `locator`, `rights_status` and `rights_reference`.

## Rate limiting and deployment

The API has atomic database-backed fixed-window limits on login, register, refresh, email verification, resend and password action routes. Keys are HMAC-derived; no raw IP is stored. `X-Forwarded-For` is used only when the immediate peer matches a configured `TRUSTED_PROXY_CIDRS` range. Only controlled proxy networks may be trusted. Use the companion Nginx edge limits and TLS in production.

## First administrator

After migrations, use the trusted server shell:

```bash
cd backend
python -m app.admin_cli --email admin@example.org
```

For an existing active account, add `--promote-existing`, type the exact email at the interactive prompt, and set a new password. Existing sessions are revoked. There is no public unauthenticated admin promotion route.

## Stable response and error notes

- HTTP 204 logout/delete responses have no JSON response body.
- HTTP 202 verification/reset request responses intentionally avoid revealing whether an address belongs to an account.
- HTTP 409 indicates a state/version conflict or protected last-administrator operation.
- HTTP 429 includes `Retry-After` and `Cache-Control: no-store`.
- All authenticated sync and management endpoints require `Authorization: Bearer <access_token>`.
