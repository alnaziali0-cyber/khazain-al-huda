from __future__ import annotations

import argparse
from datetime import timedelta

from sqlalchemy import delete

from app.database import SessionLocal
from app.models import RateLimitBucket, utc_now


def cleanup_rate_limits(older_than_hours: int) -> int:
    cutoff = utc_now() - timedelta(hours=older_than_hours)
    with SessionLocal.begin() as db:
        result = db.execute(delete(RateLimitBucket).where(RateLimitBucket.window_started_at < cutoff))
        return int(result.rowcount or 0)


def main() -> int:
    parser = argparse.ArgumentParser(description="Khazaen API maintenance tasks")
    sub = parser.add_subparsers(dest="command", required=True)
    cleanup = sub.add_parser("cleanup-rate-limits", help="Delete expired authentication rate-limit buckets")
    cleanup.add_argument("--older-than-hours", type=int, default=48, choices=range(24, 24 * 31))
    args = parser.parse_args()
    if args.command == "cleanup-rate-limits":
        count = cleanup_rate_limits(args.older_than_hours)
        print(f"Deleted {count} expired rate-limit buckets")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
