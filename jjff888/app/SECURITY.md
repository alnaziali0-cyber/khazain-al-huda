# Security Policy

## Supported release line

Security fixes are developed against the latest Build line. Older ZIP archives are historical snapshots and may not receive fixes.

## Reporting a vulnerability

Do not publish exploit details, credentials, personal data, or a reproduction that exposes real users in a public issue. Use the repository host's private vulnerability-reporting feature when it is enabled, or contact the project maintainer through a private channel already established for this repository. Do not include production secrets in a report.

## Production security requirements

A successful CI run is not a security certification. A production deployment must have:

- unique production JWT and rate-limit HMAC secrets stored outside source control;
- HTTPS, explicit CORS origins, trusted host names and exact trusted reverse-proxy CIDRs;
- email verification and functioning SMTP delivery;
- PostgreSQL backups, tested restores, monitoring and alerting;
- MFA or step-up confirmation for high-impact administrative operations;
- dependency and container image review, plus an independent security assessment;
- a documented incident response and credential-rotation procedure.

Never commit `.env`, signing keys, certificates, database snapshots or production exports. The `.env.example` file contains placeholders only.
