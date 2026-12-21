#!/usr/bin/env python3
"""
Build web/stats.json with a combined download total:

    total downloads = GitHub release asset downloads
                    + Firebase Analytics `first_open` events
                    + optional baseline for installs older than GA4 retention

The landing page and README badge both use this JSON. First opens are an
installation proxy and may include reinstalls and non-Play installations.

Usage:
  python3 tools/update_download_stats.py --probe
  python3 tools/update_download_stats.py --property 123456789
  python3 tools/update_download_stats.py --start-date 2026-01-01 --baseline 1200

Requirements:
  python3 -m pip install google-auth requests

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
DEFAULT_REPO = os.environ.get("GITHUB_REPOSITORY", "Latestinssan/Aavija")
DEFAULT_PROJECT = os.environ.get("FIREBASE_PROJECT_ID", "aavija")
DEFAULT_PROPERTY_ID = "563192952"
# Analytics arrived after the first releases, so older installs cannot be
# measured. This is an explicit approximation, not a measured count.
DEFAULT_BASELINE = 2000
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
            "Missing dependency. Install it with: python3 -m pip install google-auth requests"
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


def project_number() -> str | None:
    """Read the Firebase project number from the Android config when present."""
    from_env = os.environ.get("FIREBASE_PROJECT_NUMBER")
    if from_env:
        return from_env
    config = REPO_ROOT / "android" / "app" / "google-services.json"
    if config.exists():
        try:
            data = json.loads(config.read_text(encoding="utf-8"))
            return str(data.get("project_info", {}).get("project_number") or "") or None
        except (OSError, ValueError):
            return None
    return None


def discover_property(session, project_id: str) -> str | None:
    """Find a GA4 property the service account can access."""
    number = project_number()
    filters = []
    if number:
        # Analytics Admin v1beta only accepts account/project-number filters.
        filters += [
            f"firebase_project:{number}",
            f"ancestor:accounts/{number}",
            f"parent:accounts/{number}",
        ]

    properties = []
    for filter_value in filters:
        try:
            response = session.get(
                f"{ANALYTICS_ADMIN_URL}/properties",
                params={"filter": filter_value, "pageSize": 100},
                timeout=30,
            )
        except Exception as exc:  # network / parsing issues
            log(f"GA4 property discovery failed for {filter_value!r}: {exc}")
            continue
        if response.status_code != 200:
            log(
                f"GA4 property discovery filter {filter_value!r} returned "
                f"{response.status_code}"
            )
            continue
        properties = response.json().get("properties") or []
        if properties:
            break

    if not properties:
        try:
            response = session.get(
                f"{ANALYTICS_ADMIN_URL}/accountSummaries", timeout=30
            )
            if response.ok:
                for account in response.json().get("accountSummaries") or []:
                    for summary in account.get("propertySummaries") or []:
                        properties.append(
                            {
                                "name": summary.get("property"),
                                "displayName": summary.get("displayName"),
                            }
                        )
        except Exception as exc:
            log(f"GA4 account discovery failed: {exc}")

    for prop in properties:
        if DEFAULT_PROJECT.lower() in (prop.get("displayName") or "").lower():
            return prop.get("name")
    for prop in properties:
        if prop.get("name"):
            return prop["name"]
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


def classify_asset(name: str) -> str:
    """Map a release asset filename to a platform. Extension only, never a path."""
    lower = (name or "").lower()
    if lower.endswith((".dmg", ".pkg")) or "macos" in lower or "mac" in lower:
        return "macos"
    if lower.endswith((".exe", ".msi", ".appx", ".msix", ".zip")) and "windows" in lower:
        return "windows"
    if lower.endswith((".exe", ".msi", ".appx", ".msix")):
        return "windows"
    if lower.endswith((".apk", ".aab")):
        return "android"
    return "other"


def fetch_github_downloads(repo: str) -> tuple[int, dict[str, int]]:
    """Sum download_count across every asset of every GitHub release.

    Returns the total and a per-platform breakdown. macOS command-line installs
    (`web/install.sh` downloads Aavija-macOS.dmg from GitHub Releases) are
    included here exactly like browser downloads.
    """
    total = 0
    platforms = {"macos": 0, "windows": 0, "android": 0, "other": 0}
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
                count = int(asset.get("download_count") or 0)
                total += count
                platforms[classify_asset(asset.get("name") or "")] += count

        next_match = re.search(r'<([^>]+)>;\s*rel="next"', link_header)
        if not next_match:
            break
        path = next_match.group(1).replace(GITHUB_API, "")
        params = None

    return total, platforms


def fetch_usage(session, property_id: str, start_date: str, end_date: str) -> dict | None:
    """Aggregate pseudonymous usage from GA4.

    Returns None on any API error so the caller can keep the previous block
    instead of failing the whole stats job.
    """
    events = [
        "aavija_app_open",
        "aavija_transfer_started",
        "aavija_transfer_success",
        "aavija_transfer_failed",
        "aavija_transfer_cancelled",
    ]
    try:
        # `app_platform` is a registered custom dimension; the built-in
        # `platform` is the fallback while it has not been registered yet.
        def run_platform_report(dimensions: list[str], metrics: list[str]) -> object:
            body = {
                "dateRanges": [{"startDate": start_date, "endDate": end_date}],
                "dimensions": [{"name": d} for d in dimensions],
                "metrics": [{"name": m} for m in metrics],
            }
            if "eventName" in dimensions:
                body["dimensionFilter"] = {
                    "filter": {"fieldName": "eventName", "inListFilter": {"values": events}}
                }
            response = session.post(
                f"{ANALYTICS_DATA_URL}/{property_id}:runReport", json=body, timeout=60
            )
            return response

        def platform_dimension() -> str:
            probe = run_platform_report(["app_platform"], ["eventCount"])
            if getattr(probe, "status_code", 0) == 200:
                return "app_platform"
            log("usage: app_platform dimension not registered yet; using platform")
            return "platform"

        dimension = platform_dimension()
        event_resp = run_platform_report([dimension, "eventName"], ["eventCount"])
        if event_resp.status_code != 200:
            raise RuntimeError(f"events report {event_resp.status_code}: {event_resp.text[:200]}")

        opens: dict[str, int] = {}
        shared: dict[str, int] = {}
        totals = {name: 0 for name in events}
        for row in event_resp.json().get("rows") or []:
            dims = [d.get("value", "") for d in row.get("dimensionValues") or []]
            platform = dims[0] if dims else "unknown"
            event = dims[1] if len(dims) > 1 else ""
            count = int(float((row.get("metricValues") or [{}])[0].get("value") or 0))
            totals[event] = totals.get(event, 0) + count
            if event == "aavija_app_open":
                opens[platform] = opens.get(platform, 0) + count
            elif event == "aavija_transfer_success":
                shared[platform] = shared.get(platform, 0) + count

        eng_resp = run_platform_report([dimension], ["sessions", "userEngagementDuration"])
        screen_time: dict[str, int] = {}
        if eng_resp.status_code == 200:
            for row in eng_resp.json().get("rows") or []:
                dims = [d.get("value", "") for d in row.get("dimensionValues") or []]
                values = row.get("metricValues") or []
                seconds = int(float(values[1].get("value") or 0)) if len(values) > 1 else 0
                screen_time[dims[0] if dims else "unknown"] = seconds
        else:
            log(f"usage: engagement report unavailable ({eng_resp.status_code})")

        return {
            "appOpensByPlatform": opens,
            "filesSharedByPlatform": shared,
            "screenTimeSecondsByPlatform": screen_time,
            "transfers": {
                "started": totals.get("aavija_transfer_started", 0),
                "success": totals.get("aavija_transfer_success", 0),
                "failed": totals.get("aavija_transfer_failed", 0),
                "cancelled": totals.get("aavija_transfer_cancelled", 0),
            },
            "note": "Pseudonymous aggregates from GA4. Not unique people; first opens may include reinstalls.",
        }
    except Exception as exc:  # never fail the whole job for a usage block
        log(f"usage: skipped ({exc})")
        return None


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
        or os.environ.get("FIREBASE_GA4_PROPERTY_ID")
        or DEFAULT_PROPERTY_ID,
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
        else int(existing.get("baseline") or DEFAULT_BASELINE)
    )

    session = build_session(args.key)
    property_id = normalize_property(args.property) or discover_property(
        session, args.project
    )
    if not property_id:
        raise SystemExit(
            "No GA4 property accessible. Enable Firebase Analytics for the app, "
            "grant the service account Firebase Analytics Viewer on the GA4 "
            "property, then pass --property <ID> or set GA4_PROPERTY_ID."
        )

    play_installs = fetch_play_installs(
        session, property_id, args.start_date, args.end_date, args.event
    )
    github_downloads, platform_downloads = fetch_github_downloads(args.repo)
    total = github_downloads + play_installs + baseline

    usage = fetch_usage(session, property_id, args.start_date, args.end_date)
    if usage is None:
        # Keep whatever the last successful run published.
        usage = existing.get("usage")

    result = {
        "downloads": total,
        "githubDownloads": github_downloads,
        "playInstalls": play_installs,
        "baseline": baseline,
        "baselineApproximate": True,
        "platformDownloads": {
            **platform_downloads,
            "source": "GitHub release asset download counts by file type (includes the macOS install script's DMG download)",
        },
        "generatedAt": datetime.now(timezone.utc)
        .isoformat(timespec="seconds")
        .replace("+00:00", "Z"),
        "source": f"GitHub releases + Firebase Analytics {args.event}",
        "dateRange": {"start": args.start_date, "end": args.end_date},
        "property": property_id,
    }
    if usage is not None:
        result["usage"] = usage

    if args.probe:
        print(json.dumps(result, indent=2))
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    log(
        f"Wrote {args.output}: {github_downloads} GitHub downloads + "
        f"{play_installs} Firebase first opens + {baseline} approximate baseline = {total}"
    )


if __name__ == "__main__":
    main()
