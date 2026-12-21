#!/usr/bin/env python3
"""
Upload Aavija's signed .aab, localized store listings, graphics, and release notes
to Google Play Console via the Google Play Android Developer API v3.

Usage:
  python3 tools/play_publish.py --probe
  python3 tools/play_publish.py --listings-only
  python3 tools/play_publish.py --track internal --status draft
"""

import argparse
import os
import sys
from pathlib import Path

import httplib2
from google.oauth2 import service_account
from google_auth_httplib2 import AuthorizedHttp
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError
from googleapiclient.http import MediaFileUpload

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_KEY_PATH = REPO_ROOT / "fastlane" / "play-service-account.json"
DEFAULT_AAB_PATH = REPO_ROOT / "android" / "app" / "build" / "outputs" / "bundle" / "release" / "app-release.aab"
METADATA_DIR = REPO_ROOT / "fastlane" / "metadata" / "android"
PACKAGE_NAME = "com.aartiq.aavija"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def build_client(key_path: Path):
    if not key_path.exists():
        raise FileNotFoundError(f"Service account JSON not found at: {key_path}")
    creds = service_account.Credentials.from_service_account_file(str(key_path), scopes=[SCOPE])
    raw_http = httplib2.Http(timeout=180)
    raw_http.redirect_codes = set(raw_http.redirect_codes) - {308}
    authed_http = AuthorizedHttp(creds, http=raw_http)
    return build("androidpublisher", "v3", http=authed_http)


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8").strip()


def upload_listings(
    service,
    edit_id: str,
    package_name: str,
    default_locale: str = "en-US",
    assets_only: bool = False,
):
    if not METADATA_DIR.exists():
        print(f"Metadata directory missing: {METADATA_DIR}")
        return []

    updated = []
    for loc_dir in sorted(METADATA_DIR.iterdir()):
        if not loc_dir.is_dir():
            continue
        title_file = loc_dir / "title.txt"
        short_file = loc_dir / "short_description.txt"
        full_file = loc_dir / "full_description.txt"
        video_file = loc_dir / "video.txt"
        if not (title_file.exists() and short_file.exists() and full_file.exists()):
            continue

        locale = loc_dir.name
        if assets_only:
            if video_file.exists():
                service.edits().listings().patch(
                    packageName=package_name, editId=edit_id, language=locale,
                    body={"video": read_text(video_file)},
                ).execute()
                print(f"  Updated promo video: {locale}")
        else:
            body = {
                "language": locale,
                "title": read_text(title_file),
                "shortDescription": read_text(short_file),
                "fullDescription": read_text(full_file),
            }
            if video_file.exists():
                body["video"] = read_text(video_file)
            service.edits().listings().update(
                packageName=package_name,
                editId=edit_id,
                language=locale,
                body=body,
            ).execute()
            updated.append(locale)
            print(f"  Updated listing: {locale}")

    asset_locales = sorted(
        path.name for path in METADATA_DIR.iterdir()
        if path.is_dir() and (path / "images").is_dir()
    )
    if default_locale in asset_locales:
        asset_locales.remove(default_locale)
        asset_locales.insert(0, default_locale)
    for asset_locale in asset_locales:
        images_dir = METADATA_DIR / asset_locale / "images"
        for image_type, filename in [("icon", "icon.png"), ("featureGraphic", "featureGraphic.png")]:
            img_path = images_dir / filename
            if img_path.exists():
                service.edits().images().deleteall(
                    packageName=package_name,
                    editId=edit_id,
                    language=asset_locale,
                    imageType=image_type,
                ).execute()
                media = MediaFileUpload(str(img_path), mimetype="image/png")
                service.edits().images().upload(
                    packageName=package_name,
                    editId=edit_id,
                    language=asset_locale,
                    imageType=image_type,
                    media_body=media,
                ).execute()
                print(f"  Uploaded {asset_locale} {image_type}: {img_path.name}")

        screenshots_dir = images_dir / "phoneScreenshots"
        if screenshots_dir.exists():
            all_shots = [p for p in screenshots_dir.iterdir() if p.suffix.lower() in {".png", ".jpg", ".jpeg"}]
            shots = sorted(
                all_shots,
                key=lambda p: (int(p.stem) if p.stem.isdigit() else 999, p.name),
            )
            if shots:
                service.edits().images().deleteall(
                    packageName=package_name,
                    editId=edit_id,
                    language=asset_locale,
                    imageType="phoneScreenshots",
                ).execute()
                for shot in shots[:8]:
                    mime = "image/png" if shot.suffix.lower() == ".png" else "image/jpeg"
                    media = MediaFileUpload(str(shot), mimetype=mime)
                    service.edits().images().upload(
                        packageName=package_name,
                        editId=edit_id,
                        language=asset_locale,
                        imageType="phoneScreenshots",
                        media_body=media,
                    ).execute()
                    print(f"  Uploaded {asset_locale} phoneScreenshot: {shot.name}")

    return updated


def collect_release_notes(version_code: int) -> list[dict]:
    notes = []
    for loc_dir in sorted(METADATA_DIR.iterdir()):
        if not loc_dir.is_dir():
            continue
        cl_file = loc_dir / "changelogs" / f"{version_code}.txt"
        if cl_file.exists():
            notes.append({"language": loc_dir.name, "text": read_text(cl_file)})
    return notes


def main():
    parser = argparse.ArgumentParser(description="Publish Aavija to Google Play Console")
    parser.add_argument("--key", type=Path, default=DEFAULT_KEY_PATH, help="Path to Play service account JSON")
    parser.add_argument("--aab", type=Path, default=DEFAULT_AAB_PATH, help="Path to signed .aab bundle")
    parser.add_argument("--package", default=PACKAGE_NAME, help="Android applicationId")
    parser.add_argument(
        "--track",
        action="append",
        choices=["internal", "alpha", "beta", "production"],
        help="Track(s) to update (repeatable; defaults to internal)",
    )
    parser.add_argument("--version-name", default="1.2.3", help="Release versionName label")
    parser.add_argument("--skip-listings", action="store_true", help="Skip updating store listings & images")
    parser.add_argument("--assets-only", action="store_true", help="Upload graphics and screenshots without changing listing copy")
    parser.add_argument("--status", default="draft", choices=["draft", "completed", "halted", "inProgress"])
    parser.add_argument("--contact-email", default="latestinssan@icloud.com")
    parser.add_argument("--website", default="https://aavija.ponsrischool.in")
    parser.add_argument("--probe", action="store_true", help="Only verify Play Console API permissions")
    parser.add_argument("--listings-only", action="store_true", help="Update listings & graphics without uploading AAB")
    args = parser.parse_args()

    service = build_client(args.key)

    try:
        edit = service.edits().insert(body={}, packageName=args.package).execute()
        edit_id = edit["id"]
    except HttpError as e:
        print(f"Play API error ({e.resp.status}): {e.content.decode('utf-8', errors='ignore')}", file=sys.stderr)
        if e.resp.status == 403:
            print(
                "\nFix in Play Console -> Users and permissions:\n"
                "  Invite the service account client_email from your JSON key and grant\n"
                "  Release manager / Admin permissions for com.aartiq.aavija.",
                file=sys.stderr,
            )
        return 1

    try:
        if args.probe:
            details = service.edits().details().get(packageName=args.package, editId=edit_id).execute()
            tracks = service.edits().tracks().list(packageName=args.package, editId=edit_id).execute()
            print("Play Console API access verified!")
            print("Details:", details)
            print("Tracks:", [t.get("track") for t in tracks.get("tracks", [])])
            service.edits().delete(packageName=args.package, editId=edit_id).execute()
            return 0

        current_details = service.edits().details().get(packageName=args.package, editId=edit_id).execute()
        default_lang = current_details.get("defaultLanguage") or "en-US"
        service.edits().details().patch(
            packageName=args.package,
            editId=edit_id,
            body={
                "defaultLanguage": default_lang,
                "contactEmail": args.contact_email,
                "contactWebsite": args.website,
            },
        ).execute()
        print(f"Updated app contact details (defaultLanguage={default_lang}).")

        if not args.skip_listings:
            upload_listings(
                service,
                edit_id,
                args.package,
                default_locale=default_lang,
                assets_only=args.assets_only,
            )

        if not args.listings_only:
            if not args.aab.exists():
                raise FileNotFoundError(f"AAB not found at: {args.aab}")
            print(f"Uploading AAB: {args.aab} ...")
            media = MediaFileUpload(
                str(args.aab),
                mimetype="application/octet-stream",
                chunksize=8 * 1024 * 1024,
                resumable=True,
            )
            request = service.edits().bundles().upload(
                packageName=args.package,
                editId=edit_id,
                media_body=media,
            )
            bundle = None
            while bundle is None:
                status, bundle = request.next_chunk(num_retries=5)
                if status:
                    print(f"  Upload progress: {int(status.progress() * 100)}%")
            version_code = bundle["versionCode"]
            print(f"Uploaded bundle versionCode={version_code}")

            tracks = args.track or ["internal"]
            release_notes = collect_release_notes(version_code)
            release_body = {
                "name": f"v{args.version_name} ({version_code})",
                "versionCodes": [str(version_code)],
                "status": args.status,
                "releaseNotes": release_notes,
            }
            for track in tracks:
                service.edits().tracks().update(
                    packageName=args.package,
                    editId=edit_id,
                    track=track,
                    body={"track": track, "releases": [release_body]},
                ).execute()
                print(
                    f"Assigned versionCode={version_code} to track='{track}' ({args.status}) "
                    f"with {len(release_notes)} localized release notes."
                )

        committed = service.edits().commit(packageName=args.package, editId=edit_id).execute()
        print(f"Committed edit {committed['id']} successfully!")
        return 0
    except HttpError as e:
        print(f"Play API error ({e.resp.status}): {e.content.decode('utf-8', errors='ignore')}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
