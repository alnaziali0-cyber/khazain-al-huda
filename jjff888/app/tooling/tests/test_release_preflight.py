from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from tooling.release_preflight import _dart_source_audit, _migration_graph, run_preflight


class ReleasePreflightTests(unittest.TestCase):
    def test_current_project_passes_source_preflight_with_only_documented_warnings(self) -> None:
        project_root = Path(__file__).resolve().parents[2]
        checks = run_preflight(project_root)
        failures = [check for check in checks if check.status == "FAIL"]
        self.assertEqual(failures, [])


    def test_dart_source_audit_accepts_resolved_imports_and_unique_routes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "lib/app").mkdir(parents=True)
            (root / "lib/core/icons").mkdir(parents=True)
            (root / "lib/core/theme").mkdir(parents=True)
            (root / "lib/features/home").mkdir(parents=True)
            (root / "test").mkdir(parents=True)
            (root / "lib/features/home/home_page.dart").write_text("class HomePage {}", encoding="utf-8")
            (root / "lib/core/icons/app_icons.dart").write_text(
                "abstract final class AppIcons { static const home = 1; }", encoding="utf-8"
            )
            (root / "lib/core/theme/app_colors.dart").write_text(
                "abstract final class AppColors { static const navy = 1; }", encoding="utf-8"
            )
            (root / "lib/app/router.dart").write_text(
                "import '../features/home/home_page.dart';\n"
                "final routes = [GoRoute(path: '/', builder: HomePage.new)];",
                encoding="utf-8",
            )
            (root / "lib/features/home/home_page.dart").write_text(
                "import '../../core/icons/app_icons.dart';\n"
                "import '../../core/theme/app_colors.dart';\n"
                "class HomePage { final icon = AppIcons.home; final color = AppColors.navy; }",
                encoding="utf-8",
            )
            ok, detail = _dart_source_audit(root)
            self.assertTrue(ok, detail)
            self.assertIn("1 unique routes", detail)

    def test_dart_source_audit_rejects_missing_imports_and_duplicate_routes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "lib/app").mkdir(parents=True)
            (root / "lib/core/icons").mkdir(parents=True)
            (root / "lib/core/theme").mkdir(parents=True)
            (root / "test").mkdir(parents=True)
            (root / "lib/core/icons/app_icons.dart").write_text(
                "abstract final class AppIcons { static const home = 1; }", encoding="utf-8"
            )
            (root / "lib/core/theme/app_colors.dart").write_text(
                "abstract final class AppColors { static const navy = 1; }", encoding="utf-8"
            )
            (root / "lib/app/router.dart").write_text(
                "import '../missing.dart';\n"
                "final routes = [GoRoute(path: '/', builder: null), GoRoute(path: '/', builder: null)];",
                encoding="utf-8",
            )
            ok, detail = _dart_source_audit(root)
            self.assertFalse(ok)
            self.assertIn("missing local imports", detail)
            self.assertIn("duplicate GoRouter paths", detail)

    def test_migration_graph_detects_valid_linear_chain(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root / "backend/alembic/versions"
            directory.mkdir(parents=True)
            (directory / "001.py").write_text(
                "revision = '0001_initial'\ndown_revision = None\n", encoding="utf-8"
            )
            (directory / "002.py").write_text(
                "revision = '0002_account_admin_editorial'\ndown_revision = '0001_initial'\n", encoding="utf-8"
            )
            (directory / "003.py").write_text(
                "revision = '0003_editorial_content_delivery'\ndown_revision = '0002_account_admin_editorial'\n", encoding="utf-8"
            )
            ok, message = _migration_graph(root)
            self.assertTrue(ok, message)
            self.assertIn("head=0003_editorial_content_delivery", message)

    def test_migration_graph_rejects_missing_parent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root / "backend/alembic/versions"
            directory.mkdir(parents=True)
            (directory / "001.py").write_text(
                "revision = 'b'\ndown_revision = 'missing'\n", encoding="utf-8"
            )
            ok, message = _migration_graph(root)
            self.assertFalse(ok)
            self.assertIn("missing parent", message)

    def test_migration_graph_rejects_multiple_heads(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root / "backend/alembic/versions"
            directory.mkdir(parents=True)
            (directory / "001.py").write_text(
                "revision = '0001_initial'\ndown_revision = None\n", encoding="utf-8"
            )
            (directory / "002.py").write_text(
                "revision = 'b'\ndown_revision = None\n", encoding="utf-8"
            )
            ok, message = _migration_graph(root)
            self.assertFalse(ok)
            self.assertIn("one migration head", message)


if __name__ == "__main__":
    unittest.main()
