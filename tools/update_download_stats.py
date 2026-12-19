#!/usr/bin/env python3
"""
Build web/stats.json with a combined download total:

    total downloads = GitHub release asset downloads
                    + Google Play installs (Firebase Analytics `first_open` events)
                    + optional baseline for installs older than GA4 retention

The JSON is consumed by web/index.html so the landing page shows one number.

Usage:
  python3 tools/update_download_stats.py --probe
  python3 tools/update_download_stats.py --property 123456789
  python3 tools/update_download_stats.py --start-date 2026-01-01 --baseline 1200

Requirements:
  python3 -m pip install google-auth

Auth:
  Service account JSON (default: fastlane/play-service-account.json) must have
  the Firebase Analytics Viewer role (analytics.readonly) on the GA4 property
  linked to the Aavija Firebase project.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_KEY_PATH = REPO_ROOT / "fastlane" / "play-service-account.json"
DEFAULT_OUTPUT = REPO_ROOT / "web" / "stats.json"
DEFAULT_REPO = os.environ.get("GITHUB_REPOSITORY", "preert/Aavija")
DEFAULT_PROJECT = os.environ.get("FIREBASE_PROJECT_ID", "aavija")
SCOPES = ["https://www.googleapis.com/auth/analytics.readonly"]

ANALYTICS_DATA_URL = "https://analyticsdata.googleapis.com/v1beta"
ANALYTICS_ADMIN_URL = "https://analyticsadmin.googleapis.com/v1beta"
GITHUB_API = "https://api.github.com"
USER_AGENT = "aavija-download-stats/1.0"


def log(message: str) -> None:
    print(message, file=sys.stderr)


def build_session(key_path: Path):
    try:
        from google.auth.transport.requests import AuthorizedSession
        from google.oauth2 import service_account
    except ImportError:
        raise SystemExit(
            "Missing dependency. Install it with: python3 -m pip install google-auth"
        )

    if not key_path.exists():
        raise SystemExit(f"Service account JSON not found at: {key_path}")

    credentials = service_account.Credentials.from_service_account_file(
        str(key_path), scopes=SCOPES
    )
    return AuthorizedSession(credentials)


def normalize_property(value: str | None) -> str | None:
    if not value:
        return None
    value = str(value).strip()
    if not value:
        return None
    return value if value.startswith("properties/") else f"properties/{value}"


def discover_property(session, project_id: str) -> str | None:
    """Find the first GA4 property the service account can access."""
    try:
        response = session.get(
            f"{ANALYTICS_ADMIN_URL}/properties",
            params={"filter": f"parent:projects/{project_id}", "pageSize": 100},
            timeout=30,
        )
        if response.status_code != 200:
            log(f"GA4 property discovery returned {response.status_code}")
            return None
        properties = response.json().get("properties") or []
        if not properties:
            return None
        for prop in properties:
            if DEFAULT_PROJECT.lower() in prop.get("displayName", "").lower():
                return prop.get("name")
        return properties[0].get("name")
    except Exception as exc:  # network / parsing issues
        log(f"GA4 property discovery failed: {exc}")
        return None


def fetch_play_installs(
    session, property_id: str, start_date: str, end_date: str, event_name: str
) -> int:
    """Count first_open events (one per app install / re-install)."""
    body = {
        "dateRanges": [{"startDate": start_date, "endDate": end_date}],
        "dimensions": [{"name": "eventName"}],
        "metrics": [{"name": "eventCount"}],
        "dimensionFilter": {
            "filter": {
                "fieldName": "eventName",
                "stringFilter": {"matchType": "EXACT", "value": event_name},
            }
        },
    }

    response = session.post(
        f"{ANALYTICS_DATA_URL}/{property_id}:runReport", json=body, timeout=60
    )
    if response.status_code != 200:
        hint = ""
        if response.status_code == 403:
            hint = (
                " Grant the service account Firebase Analytics Viewer "
                "(analytics.readonly) on the GA4 property."
            )
        elif response.status_code == 404:
            hint = " Check the property ID and that the Analytics Data API is enabled."
        elif response.status_code == 400:
            hint = (
                " Check the date range: Firebase/GA4 retention can limit history. "
                "Use --baseline for older installs."
            )
        raise SystemExit(
            f"Analytics Data API error {response.status_code}: "
            f"{response.text[:500]}{hint}"
        )

    payload = response.json()
    total = 0
    for row in payload.get("rows") or []:
        values = row.get("metricValues") or []
        if values:
            total += int(float(values[0].get("value") or 0))
    if total == 0 and payload.get("totals"):
        values = payload["totals"][0].get("metricValues") or []
        if values:
            total = int(float(values[0].get("value") or 0))
    return total


def fetch_github_downloads(repo: str) -> int:
    """Sum download_count across every asset of every GitHub release."""
    total = 0
    path: str | None = f"/repos/{repo}/releases"
    params: dict | None = {"per_page": 100}

    for _ in range(20):  # safety cap on pagination
        url = f"{GITHUB_API}{path}"
        if params:
            url += "?" + urllib.parse.urlencode(params)
        request = urllib.request.Request(
            url,
            headers={
                "Accept": "application/vnd.github+json",
                "User-Agent": USER_AGENT,
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                releases = json.loads(response.read().decode("utf-8"))
                link_header = response.headers.get("Link", "")
        except urllib.error.HTTPError as exc:
            raise SystemExit(f"GitHub API error {exc.code} for {url}") from exc
        except Exception as exc:
            raise SystemExit(f"GitHub API request failed: {exc}") from exc

        for release in releases:
            for asset in release.get("assets") or []:
                total += int(asset.get("download_count") or 0)

        next_match = re.search(r'<([^>]+)>;\s*rel="next"', link_header)
        if not next_match:
            break
        path = next_match.group(1).replace(GITHUB_API, "")
        params = None

    return total


def load_existing(path: Path) -> dict:
    if not path.exists():
        return {}
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--key",
        type=Path,
        default=Path(os.environ.get("GOOGLE_SERVICE_ACCOUNT_JSON", DEFAULT_KEY_PATH)),
        help="Google service account JSON (default: fastlane/play-service-account.json)",
    )
    parser.add_argument(
        "--property",
        default=os.environ.get("GA4_PROPERTY_ID")
        or os.environ.get("FIREBASE_GA4_PROPERTY_ID"),
        help="GA4 property ID, e.g. 123456789 (auto-discovered when omitted)",
    )
    parser.add_argument("--project", default=DEFAULT_PROJECT, help="Firebase project ID")
    parser.add_argument("--repo", default=DEFAULT_REPO, help="GitHub owner/repo")
    parser.add_argument(
        "--event", default="first_open", help="Analytics event counting installs"
    )
    parser.add_argument(
        "--start-date", default="2020-01-01", help="Analytics report start date"
    )
    parser.add_argument("--end-date", default="today", help="Analytics report end date")
    parser.add_argument(
        "--baseline",
        type=int,
        default=None,
        help="Installs older than GA4 retention (keeps previous value when omitted)",
    )
    parser.add_argument(
        "--output", type=Path, default=DEFAULT_OUTPUT, help="Where to write stats JSON"
    )
    parser.add_argument(
        "--probe", action="store_true", help="Print the result without writing it"
    )
    args = parser.parse_args()

    existing = load_existing(args.output)
    baseline = (
        args.baseline
        if args.baseline is not None
        else int(existing.get("baseline") or 0)
    )

    session = build_session(args.key)
    property_id = normalize_property(args.property) or discover_property(
        session, args.project
    )
    if not property_id:
        raise SystemExit(
            "No GA4 property found. Pass --property <ID> or set GA4_PROPERTY_ID."
        )

    play_installs = fetch_play_installs(
        session, property_id, args.start_date, args.end_date, args.event
    )
    github_downloads = fetch_github_downloads(args.repo)
    total = github_downloads + play_installs + baseline

    result = {
        "downloads": total,
        "githubDownloads": github_downloads,
        "playInstalls": play_installs,
        "baseline": baseline,
        "generatedAt": datetime.now(timezone.utc)
        .isoformat(timespec="seconds")
        .replace("+00:00", "Z"),
        "source": f"GitHub releases + Firebase Analytics {args.event}",
        "dateRange": {"start": args.start_date, "end": args.end_date},
        "property": property_id,
    }

    if args.probe:
        print(json.dumps(result, indent=2))
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    log(
        f"Wrote {args.output}: {github_downloads} GitHub + {play_installs} Play "
        f"+ {baseline} baseline = {total} downloads"
    )


if __name__ == "__main__":
    main()
