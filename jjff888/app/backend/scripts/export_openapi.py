"""Export or verify the checked-in OpenAPI contract for the current backend routes."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

BACKEND_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND_ROOT))

from app.main import app  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SNAPSHOT = ROOT / "docs/OPENAPI_BUILD_13.json"


def normalized(value: dict) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--write", action="store_true")
    group.add_argument("--check", action="store_true")
    args = parser.parse_args()

    current = app.openapi()
    if args.write:
        SNAPSHOT.parent.mkdir(parents=True, exist_ok=True)
        SNAPSHOT.write_text(
            json.dumps(current, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(f"Wrote OpenAPI {current['info']['version']} snapshot: {SNAPSHOT}")
        return 0

    if not SNAPSHOT.is_file():
        print(f"OpenAPI snapshot is missing: {SNAPSHOT}")
        return 1
    expected = json.loads(SNAPSHOT.read_text(encoding="utf-8"))
    if normalized(expected) != normalized(current):
        print("OpenAPI contract drift detected. Review changes, then run --write intentionally.")
        return 1
    print(
        f"OpenAPI contract matches: version={current['info']['version']}, "
        f"paths={len(current.get('paths', {}))}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
