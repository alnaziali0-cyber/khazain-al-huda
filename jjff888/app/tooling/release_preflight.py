#!/usr/bin/env python3
"""Source-only release preflight for Khazaen Al-Huda.

This verifies repository consistency and release hygiene. It deliberately does
not replace Dart/Flutter compilation, platform builds, PostgreSQL integration,
signing, device tests or an independent security assessment.
"""
from __future__ import annotations

import argparse
import ast
import json
import re
import tomllib
from dataclasses import asdict, dataclass
from pathlib import Path


@dataclass(frozen=True)
class Check:
    name: str
    status: str
    detail: str


def _assignment(tree: ast.Module, name: str):
    for node in tree.body:
        if isinstance(node, (ast.Assign, ast.AnnAssign)):
            targets = node.targets if isinstance(node, ast.Assign) else [node.target]
            for target in targets:
                if isinstance(target, ast.Name) and target.id == name:
                    try:
                        return ast.literal_eval(node.value)
                    except (ValueError, TypeError):
                        return None
    return None


def _migration_graph(root: Path, expected_head: str | None = None) -> tuple[bool, str]:
    migration_dir = root / "backend/alembic/versions"
    migrations: dict[str, str | None] = {}
    for path in sorted(migration_dir.glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        revision = _assignment(tree, "revision")
        parent = _assignment(tree, "down_revision")
        if not isinstance(revision, str) or revision in migrations:
            return False, f"Invalid or duplicate migration revision in {path.name}"
        if parent is not None and not isinstance(parent, str):
            return False, f"Non-linear migration ancestry in {path.name}"
        migrations[revision] = parent
    if not migrations:
        return False, "No Alembic migrations found"
    for revision, parent in migrations.items():
        if parent is not None and parent not in migrations:
            return False, f"Migration {revision} points to missing parent {parent}"
    heads = sorted(set(migrations) - {parent for parent in migrations.values() if parent})
    if len(heads) != 1:
        return False, f"Expected one migration head, found {heads}"
    if migrations[heads[0]] is None:
        return False, "Migration head unexpectedly has no parent"
    if expected_head and heads[0] != expected_head:
        return False, f"Migration head={heads[0]!r}; release manifest expects {expected_head!r}"
    return True, f"Linear Alembic graph; head={heads[0]}, revisions={len(migrations)}"


def _dart_source_audit(root: Path) -> tuple[bool, str]:
    source_files = sorted([*root.glob("lib/**/*.dart"), *root.glob("test/**/*.dart")])
    if not source_files:
        return False, "No Dart source or test files found"

    missing_imports: list[str] = []
    directive_pattern = re.compile(r"^\s*(?:import|export|part)\s+(.+?);", re.MULTILINE | re.DOTALL)
    uri_pattern = re.compile(r"['\"]([^'\"]+\.dart)['\"]")
    for source in source_files:
        text = source.read_text(encoding="utf-8")
        for directive in directive_pattern.findall(text):
            for uri in uri_pattern.findall(directive):
                if uri.startswith("dart:"):
                    continue
                if uri.startswith("package:"):
                    package_path = uri.removeprefix("package:")
                    if package_path.startswith("khazaen_al_huda/"):
                        target = root / "lib" / package_path.removeprefix("khazaen_al_huda/")
                    else:
                        continue
                else:
                    target = (source.parent / uri).resolve()
                if not target.is_file():
                    missing_imports.append(f"{source.relative_to(root)} -> {uri}")

    router_path = root / "lib/app/router.dart"
    router_text = router_path.read_text(encoding="utf-8") if router_path.is_file() else ""
    route_paths = re.findall(r"GoRoute\s*\(\s*path:\s*'([^']+)'", router_text)
    duplicate_paths = sorted({path for path in route_paths if route_paths.count(path) > 1})

    icons_path = root / "lib/core/icons/app_icons.dart"
    colors_path = root / "lib/core/theme/app_colors.dart"
    icons_text = icons_path.read_text(encoding="utf-8") if icons_path.is_file() else ""
    colors_text = colors_path.read_text(encoding="utf-8") if colors_path.is_file() else ""
    icon_names = set(re.findall(r"static\s+const\s+(\w+)\s*=", icons_text))
    color_names = set(re.findall(r"static\s+const\s+(\w+)\s*=", colors_text))
    used_icons: set[str] = set()
    used_colors: set[str] = set()
    for source in source_files:
        text = source.read_text(encoding="utf-8")
        used_icons.update(re.findall(r"\bAppIcons\.(\w+)", text))
        used_colors.update(re.findall(r"\bAppColors\.(\w+)", text))
    missing_icons = sorted(used_icons - icon_names)
    missing_colors = sorted(used_colors - color_names)

    failures = []
    if missing_imports:
        failures.append(f"missing local imports: {missing_imports[:8]}")
    if not route_paths:
        failures.append("no GoRouter paths found")
    if duplicate_paths:
        failures.append(f"duplicate GoRouter paths: {duplicate_paths}")
    if missing_icons:
        failures.append(f"undefined AppIcons: {missing_icons}")
    if missing_colors:
        failures.append(f"undefined AppColors: {missing_colors}")
    if failures:
        return False, "; ".join(failures)
    return True, (
        f"{len(source_files)} Dart files; {len(route_paths)} unique routes; "
        f"{len(used_icons)} icon references and {len(used_colors)} color references resolved"
    )


def run_preflight(root: Path) -> list[Check]:
    checks: list[Check] = []
    manifest_path = root / "docs/RELEASE_MANIFEST.json"
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        manifest = {}

    pubspec = root / "pubspec.yaml"
    pubspec_text = pubspec.read_text(encoding="utf-8") if pubspec.is_file() else ""
    version_match = re.search(r"^version:\s*([^\s#]+)", pubspec_text, re.MULTILINE)
    app_version = version_match.group(1) if version_match else None
    expected_app_version = manifest.get("application_version")
    app_info_path = root / "lib/core/app_info.dart"
    app_info_text = app_info_path.read_text(encoding="utf-8") if app_info_path.is_file() else ""
    app_info_match = re.search(r"static\s+const\s+version\s*=\s*'([^']+)'", app_info_text)
    app_info_version = app_info_match.group(1) if app_info_match else None
    checks.append(Check(
        "Application version",
        "PASS" if app_version and app_version == expected_app_version == app_info_version else "FAIL",
        f"pubspec={app_version!r}; app-info={app_info_version!r}; manifest={expected_app_version!r}",
    ))

    flutter_match = re.search(r"^\s*flutter:\s*['\"]?([0-9]+\.[0-9]+\.[0-9]+)['\"]?\s*$", pubspec_text, re.MULTILINE)
    pinned_flutter = flutter_match.group(1) if flutter_match else None
    try:
        fvm_version = json.loads((root / ".fvmrc").read_text(encoding="utf-8")).get("flutter")
    except (OSError, json.JSONDecodeError, AttributeError):
        fvm_version = None
    expected_flutter = manifest.get("flutter_version")
    checks.append(Check(
        "Pinned Flutter SDK",
        "PASS" if pinned_flutter == expected_flutter == fvm_version else "FAIL",
        f"pubspec={pinned_flutter!r}; .fvmrc={fvm_version!r}; manifest={expected_flutter!r}",
    ))

    try:
        with (root / "backend/pyproject.toml").open("rb") as stream:
            backend_project = tomllib.load(stream)["project"]
        openapi_snapshot = json.loads((root / "docs/OPENAPI_BUILD_13.json").read_text(encoding="utf-8"))
        backend_version = backend_project.get("version")
        api_version = openapi_snapshot.get("info", {}).get("version")
    except (OSError, KeyError, tomllib.TOMLDecodeError, json.JSONDecodeError):
        backend_version = api_version = None
    expected_api = manifest.get("backend_api_version")
    checks.append(Check(
        "Backend package/API contract version",
        "PASS" if backend_version == api_version == expected_api else "FAIL",
        f"backend package={backend_version!r}; OpenAPI={api_version!r}; manifest={expected_api!r}",
    ))

    expected_head = manifest.get("alembic_head")
    migrations_ok, migration_detail = _migration_graph(
        root, expected_head if isinstance(expected_head, str) else None
    )
    checks.append(Check("Database migration graph", "PASS" if migrations_ok else "FAIL", migration_detail))

    database_path = root / "lib/core/database/khazaen_database.dart"
    database_text = database_path.read_text(encoding="utf-8") if database_path.is_file() else ""
    schema_match = re.search(r"const\s+_schemaVersion\s*=\s*(\d+)\s*;", database_text)
    sqlite_version = int(schema_match.group(1)) if schema_match else None
    expected_sqlite = manifest.get("sqlite_schema_version")
    checks.append(Check(
        "SQLite schema version",
        "PASS" if sqlite_version == expected_sqlite else "FAIL",
        f"source={sqlite_version!r}; manifest={expected_sqlite!r}",
    ))

    required = [
        ".github/workflows/ci.yml",
        "tooling/prepare_platforms.py",
        "tooling/release_preflight.py",
        "backend/scripts/postgres_smoke.py",
        "docs/RELEASE_CHECKLIST_BUILD_13.md",
        "docs/PLATFORM_PREPARATION_BUILD_13.md",
        "docs/API_CONTRACT_BUILD_13.md",
        "docs/OPENAPI_BUILD_13.json",
        "docs/QA_REPORT_BUILD_13.md",
        "docs/RELEASE_MANIFEST.json",
        "docs/RELEASE_CHECKLIST_BUILD_14.md",
        "docs/QA_REPORT_BUILD_14.md",
        "backend/scripts/export_openapi.py",
        "SECURITY.md",
        "backend/.env.example",
        "assets/brand/khazaen_logo.png",
        "assets/launcher/app_icon_1024.png",
        "lib/core/app_info.dart",
        "lib/features/diagnostics/presentation/diagnostics_page.dart",
        "test/database_test.dart",
        "test/diagnostics_page_test.dart",
    ]
    missing = [item for item in required if not (root / item).is_file()]
    checks.append(Check(
        "Release engineering and diagnostics files",
        "PASS" if not missing else "FAIL",
        "Required files present" if not missing else f"Missing: {', '.join(missing)}",
    ))

    workflow_path = root / ".github/workflows/ci.yml"
    workflow = workflow_path.read_text(encoding="utf-8") if workflow_path.is_file() else ""
    expected_ci = [
        "flutter analyze", "flutter test", "flutter build", "pytest", "alembic upgrade head",
        "postgres_smoke.py", "pip-audit", "bandit", "release_preflight.py",
    ]
    missing_ci = [item for item in expected_ci if item not in workflow]
    checks.append(Check(
        "CI release gates",
        "PASS" if not missing_ci else "FAIL",
        "All required gates declared" if not missing_ci else f"Missing CI steps: {', '.join(missing_ci)}",
    ))

    source_ok, source_detail = _dart_source_audit(root)
    checks.append(Check("Dart source references and route registry", "PASS" if source_ok else "FAIL", source_detail))

    router_text = (root / "lib/app/router.dart").read_text(encoding="utf-8") if (root / "lib/app/router.dart").is_file() else ""
    settings_text = (root / "lib/features/settings/presentation/settings_page.dart").read_text(encoding="utf-8") if (root / "lib/features/settings/presentation/settings_page.dart").is_file() else ""
    diagnostics_wired = "path: '/diagnostics'" in router_text and "context.push('/diagnostics')" in settings_text
    checks.append(Check(
        "In-app diagnostics navigation",
        "PASS" if diagnostics_wired else "FAIL",
        "Settings entry and GoRouter destination are connected" if diagnostics_wired else "Diagnostics screen is not connected from Settings",
    ))

    forbidden_suffixes = {
        ".db", ".sqlite", ".sqlite3", ".jks", ".keystore", ".p12", ".pfx",
        ".key", ".p8", ".mobileprovision", ".provisionprofile",
    }
    forbidden_files: list[str] = []
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        relative = path.relative_to(root)
        if path.name == ".env" or (path.name.startswith(".env.") and path.name != ".env.example"):
            forbidden_files.append(relative.as_posix())
        elif path.suffix.lower() in forbidden_suffixes:
            forbidden_files.append(relative.as_posix())
        elif path.suffix.lower() == ".pem" and "example" not in path.name.lower():
            forbidden_files.append(relative.as_posix())
    checks.append(Check(
        "Secret and local-data exclusion",
        "PASS" if not forbidden_files else "FAIL",
        "No environment secrets, signing keys or local databases found" if not forbidden_files
        else f"Forbidden files: {', '.join(forbidden_files)}",
    ))

    checks.append(Check(
        "Flutter dependency lockfile",
        "PASS" if (root / "pubspec.lock").is_file() else "WARN",
        "pubspec.lock is committed" if (root / "pubspec.lock").is_file()
        else "pubspec.lock is not present; resolve with the pinned Flutter SDK and commit before production release",
    ))

    runners = ["android", "ios", "web", "windows", "linux", "macos"]
    missing_runners = [name for name in runners if not (root / name).is_dir()]
    checks.append(Check(
        "Generated platform runners",
        "WARN" if missing_runners else "PASS",
        "All platform runners included" if not missing_runners
        else f"Source archive omits generated runners ({', '.join(missing_runners)}); CI/local instructions generate and configure them",
    ))
    return checks


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--json", action="store_true", help="Print machine-readable JSON")
    args = parser.parse_args()
    checks = run_preflight(args.root.resolve())
    failures = [item for item in checks if item.status == "FAIL"]
    warnings = [item for item in checks if item.status == "WARN"]
    if args.json:
        print(json.dumps({
            "checks": [asdict(item) for item in checks],
            "summary": {
                "passed": len(checks) - len(failures) - len(warnings),
                "warnings": len(warnings),
                "failed": len(failures),
            },
        }, ensure_ascii=False, indent=2))
    else:
        for item in checks:
            print(f"[{item.status}] {item.name}: {item.detail}")
        print(
            f"\nSummary: {len(checks) - len(failures) - len(warnings)} passed, "
            f"{len(warnings)} warnings, {len(failures)} failed"
        )
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
