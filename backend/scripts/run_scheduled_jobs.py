"""
Run the periodic work for every company. Nothing else calls it: schedule it with the
systemd timers in deploy/ (see DEPLOYMENT.md).

  python scripts/run_scheduled_jobs.py reminders reports webhooks   # every 15 minutes
  python scripts/run_scheduled_jobs.py scoring predictions          # once a day
  python scripts/run_scheduled_jobs.py                              # everything

Exits 1 if any company's job failed.
"""
from __future__ import annotations

import argparse
import logging
import os
import sys

BACKEND_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, BACKEND_DIR)
if __name__ == "__main__":
    # Settings read .env from the working folder; started elsewhere they would fall back to SQLite.
    os.chdir(BACKEND_DIR)

from app.config import settings  # noqa: E402
from app.database import SessionLocal  # noqa: E402
from app.services.scheduled_jobs import JOBS, run_for_all  # noqa: E402


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run scheduled CRM jobs for every company.")
    parser.add_argument("jobs", nargs="*", metavar="job", help=f"any of: {', '.join(JOBS)} (default: all)")
    args = parser.parse_args(argv)
    unknown = [job for job in args.jobs if job not in JOBS]
    if unknown:
        parser.error(f"unknown job: {', '.join(unknown)}")
    logging.basicConfig(level=settings.LOG_LEVEL.upper(), format="%(asctime)s [%(levelname)s] %(name)s: %(message)s")
    return 1 if run_for_all(SessionLocal, args.jobs or list(JOBS)) else 0


if __name__ == "__main__":
    sys.exit(main())
