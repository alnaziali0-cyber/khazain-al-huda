# Build 11 QA Report — Final Archive Snapshot

## Automated backend validation

- `python -m pytest -q`: **22 passed**.
- `python -m compileall -q app alembic tests`: passed.
- Fresh SQLite Alembic migration from the frozen Build 10 baseline through `0002_account_admin_editorial`: passed.
- `alembic current`: `0002_account_admin_editorial (head)`.
- FastAPI OpenAPI export regenerated from the app route registry: **28 API paths, 30 schemas**.

Backend test coverage includes account export and confirmed deletion, the last-active-administrator protections, deletion after administrator handoff, email verification and password-reset token single-use behavior, role isolation, independent editorial approval, public-catalogue metadata allowlisting, expected-version conflicts, rate limiting, trusted-proxy forwarding, administrator bootstrap/promotion, and the prior-build sync isolation/pagination behaviors.

## Static project checks

- **72 Dart source files** scanned for relative import resolution: passed.
- **23 unique GoRouter paths** scanned: passed.
- Dart lexical delimiter/string/comment balance: passed. This is a structural check, not a Dart parser or compiler.
- YAML and JSON files, including `pubspec.yaml`, Docker Compose and generated OpenAPI: parsed successfully.
- OpenAPI contract includes the public editorial response schema, which excludes internal creator/reviewer identifiers and exposes only allowlisted source metadata.
- ZIP package validation and secret/local-database exclusion checks: passed after archive creation.

## Not run / not certified

- `dart analyze` / `flutter analyze`.
- `flutter test`.
- Android APK/AAB, iOS IPA, Web or desktop builds.
- PostgreSQL integration and multi-process concurrency/race testing. Backend tests ran against SQLite.
- Docker Compose semantic validation, image build or deployment.
- Live SMTP delivery, TLS reverse-proxy validation from a staging network, physical-device secure-storage checks, backup/restore drills or penetration testing.
- Ruff linting. The Ruff executable/module was not present and package installation could not be completed in the offline build environment.

The archive-generation environment did not contain Flutter/Dart SDKs, Docker or a live PostgreSQL service. Do not interpret static checks or SQLite tests as a full platform, PostgreSQL, deployment or production-security certification.

## Release gates before real-user onboarding

1. Run Flutter dependency resolution, analyzer, widget/unit tests and platform builds on the declared Flutter 3.50+ toolchain; commit the generated `pubspec.lock`.
2. Run the backend migration and concurrency suite against the exact production PostgreSQL major version.
3. Configure real SMTP, HTTPS, explicit CORS/trusted hosts and exact trusted-proxy networks; verify forwarded-header behavior externally.
4. Add MFA/step-up authentication for high-impact administrator operations and perform an independent security review.
5. Configure encrypted backups, retention, restore drills, observability and incident response.
6. The remote editorial catalogue remains separate from the local Quran, dua, ziyarat, library and audio SQLite repositories. Build 12 must add typed, transactional publication adapters and tests before remote approvals populate those readers.
7. Verify the authenticity, edition and legal rights of each religious/audio resource independently. Metadata submitted by an editor is a claim, not proof.
