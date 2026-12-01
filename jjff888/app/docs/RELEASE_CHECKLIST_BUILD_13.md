# Build 13 — Release Engineering Checklist

## Source and toolchain

- [x] Application version bumped to `1.0.0+13`.
- [x] Flutter stable SDK pinned to `3.50.1` in `pubspec.yaml` and `.fvmrc`.
- [x] CI resolves one lockfile and reuses that exact lockfile for all platform builds in the workflow run.
- [ ] Commit the generated `pubspec.lock` to source control after the first successful Flutter 3.50.1 dependency resolution. The current source archive intentionally does not fabricate a lockfile.
- [x] Release preflight checks application version, Flutter pin, migration graph, required files and secret/local-database exclusions.

## Native runner configuration

- [x] Idempotent native preparation tool added and covered by unit tests.
- [x] Android location permissions are foreground-only; no background location permission is introduced.
- [x] Android audio service/receiver, notification resources and minSdk 23 are prepared after runner generation.
- [x] iOS When-In-Use location text and background-audio mode are applied; iOS deployment target is raised to 15.0 where configured.
- [ ] Validate Android permission prompts, foreground-media notification and audio controls on physical Android devices.
- [ ] Validate iOS location prompt, background audio, lock-screen controls and interruption behavior on physical iPhone hardware.

## Automated quality gates configured in GitHub Actions

- [x] Dart format, Flutter analyzer and Flutter tests.
- [x] Web release compilation.
- [x] Android APK and App Bundle compilation.
- [x] iOS unsigned release compilation.
- [x] macOS, Windows and Linux release compilation.
- [x] Backend pytest, compileall, Ruff lint, Bandit and pip-audit.
- [x] PostgreSQL 17 migration and application smoke test.
- [x] Non-root API Docker image build check.
- [x] Native platform-preparation unit tests and source preflight.

## Release gates that still require external execution or human review

- [ ] Run the GitHub Actions workflow; workflows are configured but have not run from this generated archive.
- [ ] Review dependency audit findings and triage any vulnerability before release.
- [ ] Generate and commit `pubspec.lock` from Flutter 3.50.1.
- [ ] Review/sign Android App Bundle and iOS archive using private signing infrastructure. Signing keys must never be stored in this source ZIP.
- [ ] Deploy PostgreSQL-backed staging with real HTTPS, SMTP, trusted proxy configuration, backups and alerting.
- [ ] Run PostgreSQL multi-process concurrency/load tests and restore drills.
- [ ] Perform manual accessibility, Arabic RTL, screen-reader, low-memory and offline usability review.
- [ ] Verify the provenance, edition, rights and textual correctness of every religious text and audio asset independently.
- [ ] Complete independent security and privacy review before onboarding users.

## Archive status

Build 13 is a source archive with automated release gates configured. It is not a signed application binary, a deployed backend, or a release certification. The archive-generation environment does not contain Flutter/Dart, Docker or PostgreSQL; those checks are delegated to the CI runners and staging environment.
