# Build 13 API contract

- API version: `1.2.0` (unchanged from Build 12; Build 13 adds release validation, not a new endpoint contract).
- OpenAPI snapshot: `OPENAPI_BUILD_13.json`.
- Current application routes are captured from FastAPI and compared in CI using `backend/scripts/export_openapi.py --check`.
- The snapshot currently contains 31 paths.

When an API change is intentional, update Pydantic schemas/routes, add API tests, regenerate the snapshot with `python scripts/export_openapi.py --write`, review the JSON diff, and document compatibility behavior before merging.
