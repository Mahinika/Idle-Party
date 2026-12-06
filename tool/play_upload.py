#!/usr/bin/env python3
"""
Google Play Android Publisher helpers for Idle Party release CI.

Modes:
  upload       — resumable AAB upload + track release (internal or production)
  promote      — same versionCode from internal to production (no re-upload)
  set_fraction — change production staged rollout fraction or halt

Requires PLAY_SERVICE_ACCOUNT_JSON (plain JSON string) or PLAY_SERVICE_ACCOUNT_FILE.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
if str(_TOOL) not in sys.path:
    sys.path.insert(0, str(_TOOL))

from aab_info import dump_manifest_xml, inspect_aab, version_code_from_manifest

PKG = "com.idleparty.app"
_UPLOAD_CN = "Idle Party"
API_HOST = "https://androidpublisher.googleapis.com"
UPLOAD_HOST = "https://androidpublisher.googleapis.com/upload"
HTTP_TIMEOUT_SEC = 900
MAX_RETRIES = 5


def _load_service_account() -> dict:
    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    if raw:
        return json.loads(raw)
    path = os.environ.get("PLAY_SERVICE_ACCOUNT_FILE", "").strip()
    if path:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    default = Path.home() / ".config" / "idle-party" / "play-console.json"
    if default.is_file():
        return json.loads(default.read_text(encoding="utf-8"))
    raise SystemExit("PLAY_SERVICE_ACCOUNT_JSON is empty and no key file found")


def _access_token(sa: dict) -> str:
    try:
        import jwt  # type: ignore
    except ImportError as e:
        raise SystemExit(
            "PyJWT is required for play_upload.py (pip install PyJWT cryptography)"
        ) from e
    now = int(time.time())
    assertion = jwt.encode(
        {
            "iss": sa["client_email"],
            "scope": "https://www.googleapis.com/auth/androidpublisher",
            "aud": sa["token_uri"],
            "iat": now,
            "exp": now + 3600,
        },
        sa["private_key"],
        algorithm="RS256",
    )
    data = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        }
    ).encode()
    req = urllib.request.Request(sa["token_uri"], data=data, method="POST")
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.load(res)["access_token"]


class PlayClient:
    def __init__(self, token: str) -> None:
        self.token = token

    def _request(
        self,
        method: str,
        url: str,
        data: bytes | None = None,
        headers: dict[str, str] | None = None,
        timeout: int = HTTP_TIMEOUT_SEC,
    ) -> tuple[int, dict, dict]:
        hdrs = {"Authorization": f"Bearer {self.token}"}
        if headers:
            hdrs.update(headers)
        req = urllib.request.Request(url, data=data, method=method, headers=hdrs)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as res:
                raw = res.read()
                body = json.loads(raw) if raw else {}
                return res.status, body, dict(res.headers)
        except urllib.error.HTTPError as e:
            raw = e.read()
            try:
                body = json.loads(raw) if raw else {}
            except json.JSONDecodeError:
                body = {"raw": raw[:2000].decode("utf-8", errors="replace")}
            return e.code, body, dict(e.headers)

    def api(
        self, method: str, path: str, body: dict | None = None
    ) -> tuple[int, dict]:
        url = API_HOST + path
        data = None if body is None else json.dumps(body).encode()
        headers = {"Content-Type": "application/json"} if data else {}
        status, resp, _ = self._request(method, url, data=data, headers=headers)
        if status >= 400:
            raise RuntimeError(f"{method} {path} → {status}: {resp!r}")
        return status, resp

    def create_edit(self) -> str:
        _, resp = self.api("POST", f"/androidpublisher/v3/applications/{PKG}/edits", {})
        return resp["id"]

    def delete_edit(self, edit_id: str) -> None:
        self.api("DELETE", f"/androidpublisher/v3/applications/{PKG}/edits/{edit_id}")

    def commit_edit(self, edit_id: str) -> dict:
        _, resp = self.api(
            "POST",
            f"/androidpublisher/v3/applications/{PKG}/edits/{edit_id}:commit",
        )
        return resp

    def get_track(self, edit_id: str, track: str) -> dict:
        _, resp = self.api(
            "GET",
            f"/androidpublisher/v3/applications/{PKG}/edits/{edit_id}/tracks/{track}",
        )
        return resp

    def put_track(self, edit_id: str, track: str, body: dict) -> dict:
        _, resp = self.api(
            "PUT",
            f"/androidpublisher/v3/applications/{PKG}/edits/{edit_id}/tracks/{track}",
            body,
        )
        return resp

    def upload_bundle_resumable(self, edit_id: str, aab: Path) -> int:
        size = aab.stat().st_size
        init_path = (
            f"/androidpublisher/v3/applications/{PKG}/edits/{edit_id}/bundles"
            f"?uploadType=resumable"
        )
        init_url = UPLOAD_HOST + init_path
        init_headers = {
            "Content-Type": "application/json; charset=UTF-8",
            "X-Upload-Content-Type": "application/octet-stream",
            "X-Upload-Content-Length": str(size),
        }
        status, _, headers = self._request(
            "POST", init_url, data=b"{}", headers=init_headers
        )
        if status not in (200, 201):
            raise RuntimeError(f"resumable init failed: HTTP {status}")
        upload_url = headers.get("Location") or headers.get("location")
        if not upload_url:
            raise RuntimeError("resumable init missing Location header")

        data = aab.read_bytes()
        uploaded = self._upload_bytes(upload_url, data)
        return int(uploaded["versionCode"])

    def _upload_bytes(self, upload_url: str, data: bytes) -> dict:
        offset = 0
        total = len(data)
        while offset < total:
            chunk = data[offset:total]
            end = offset + len(chunk) - 1
            headers = {
                "Content-Length": str(len(chunk)),
                "Content-Range": f"bytes {offset}-{end}/{total}",
            }
            status, body, resp_headers = self._request(
                "PUT", upload_url, data=chunk, headers=headers
            )
            if status in (200, 201):
                return body if isinstance(body, dict) else json.loads(json.dumps(body))
            if status == 308:
                loc = resp_headers.get("Location") or resp_headers.get("location")
                if loc:
                    upload_url = loc
                # Retry same range after redirect.
                for attempt in range(MAX_RETRIES):
                    status, body, resp_headers = self._request(
                        "PUT", upload_url, data=chunk, headers=headers
                    )
                    if status in (200, 201):
                        return body
                    if status != 308:
                        break
                    loc = resp_headers.get("Location") or resp_headers.get("location")
                    if loc:
                        upload_url = loc
                    time.sleep(2**attempt)
                raise RuntimeError(f"upload stalled after 308: last status {status}")
            if status == 503 or status == 500:
                time.sleep(2)
                continue
            raise RuntimeError(f"upload failed HTTP {status}: {body!r}")
        raise RuntimeError("upload finished without response body")


def _read_whatsnew() -> list[dict]:
    root = Path(".github/play")
    notes = []
    for lang, fname in (("en-US", "whatsnew-en-US"), ("sv-SE", "whatsnew-sv-SE")):
        text = (root / fname).read_text(encoding="utf-8").strip()
        if not text:
            raise SystemExit(f"empty whatsnew: {fname}")
        if len(text) > 500:
            raise SystemExit(f"{fname} is {len(text)} chars (Play max 500)")
        notes.append({"language": lang, "text": text})
    return notes


def _release_body(
    version_name: str,
    version_codes: list[int],
    track: str,
    user_fraction: float | None,
) -> dict:
    release: dict = {
        "name": version_name,
        "versionCodes": [str(v) for v in version_codes],
        "releaseNotes": _read_whatsnew(),
    }
    if track == "production":
        if user_fraction is None or user_fraction >= 1.0:
            release["status"] = "completed"
        else:
            release["status"] = "inProgress"
            release["userFraction"] = user_fraction
    else:
        release["status"] = "completed"
    return {"track": track, "releases": [release]}


def cmd_upload(
    client: PlayClient,
    aab: Path,
    track: str,
    user_fraction: float | None,
) -> None:
    info = inspect_aab(aab)
    print(f"AAB sha256={info['sha256']}")
    print(f"AAB versionCode={info['versionCode']} versionName={info['versionName']}")
    if not info["uploadCertOk"]:
        raise SystemExit(
            f"AAB cert CN is {info['certCn']!r}; expected {_UPLOAD_CN!r}"
        )

    manifest = dump_manifest_xml(aab)
    version_code = version_code_from_manifest(manifest)
    version_name = info["versionName"] or "release"

    edit_id = client.create_edit()
    try:
        uploaded_vc = client.upload_bundle_resumable(edit_id, aab)
        if uploaded_vc != version_code:
            raise SystemExit(
                f"Play returned versionCode {uploaded_vc} != local {version_code}"
            )
        body = _release_body(version_name, [version_code], track, user_fraction)
        client.put_track(edit_id, track, body)
        result = client.commit_edit(edit_id)
        print(json.dumps(result, indent=2))
        print(f"Committed edit: track={track} versionCode={version_code}")
    except BaseException:
        client.delete_edit(edit_id)
        raise


def _find_release_on_track(track_data: dict, version_code: int) -> dict | None:
    for rel in track_data.get("releases") or []:
        codes = [int(c) for c in rel.get("versionCodes") or []]
        if version_code in codes:
            return rel
    return None


def _max_version_code(release: dict) -> int:
    codes = [int(c) for c in release.get("versionCodes") or []]
    if not codes:
        return -1
    return max(codes)


def find_adjustable_production_release(releases: list[dict]) -> dict | None:
    """Latest production release that staged rollout can change (inProgress or halted)."""
    candidates: list[tuple[int, dict]] = []
    for rel in releases:
        status = rel.get("status")
        if status not in ("inProgress", "halted"):
            continue
        code = _max_version_code(rel)
        if code < 0:
            continue
        candidates.append((code, rel))
    if not candidates:
        return None
    candidates.sort(key=lambda item: item[0], reverse=True)
    return candidates[0][1]


def apply_set_fraction_to_release(
    release: dict,
    *,
    halt: bool,
    user_fraction: float | None,
) -> None:
    if halt:
        release["status"] = "halted"
        release.pop("userFraction", None)
        return
    if user_fraction is None:
        raise SystemExit("set_fraction needs --user-fraction or --halt")
    if user_fraction >= 1.0:
        release["status"] = "completed"
        release.pop("userFraction", None)
    else:
        release["status"] = "inProgress"
        release["userFraction"] = user_fraction


def cmd_promote(
    client: PlayClient,
    version_code: int,
    user_fraction: float | None,
) -> None:
    edit_id = client.create_edit()
    try:
        internal = client.get_track(edit_id, "internal")
        rel = _find_release_on_track(internal, version_code)
        if rel is None:
            raise SystemExit(
                f"versionCode {version_code} not found on internal track; upload there first"
            )
        version_name = rel.get("name") or str(version_code)
        body = _release_body(version_name, [version_code], "production", user_fraction)
        client.put_track(edit_id, "production", body)
        result = client.commit_edit(edit_id)
        print(json.dumps(result, indent=2))
        print(f"Promoted {version_code} to production")
    except BaseException:
        client.delete_edit(edit_id)
        raise


def cmd_set_fraction(
    client: PlayClient,
    user_fraction: float | None,
    halt: bool,
) -> None:
    edit_id = client.create_edit()
    try:
        prod = client.get_track(edit_id, "production")
        releases = list(prod.get("releases") or [])
        if not releases:
            raise SystemExit("no production releases on track")
        target = find_adjustable_production_release(releases)
        if target is None:
            raise SystemExit(
                "no inProgress or halted production release to adjust"
            )
        apply_set_fraction_to_release(
            target, halt=halt, user_fraction=user_fraction
        )
        prod["releases"] = releases
        client.put_track(edit_id, "production", prod)
        result = client.commit_edit(edit_id)
        print(json.dumps(result, indent=2))
    except BaseException:
        client.delete_edit(edit_id)
        raise


def _parse_fraction(raw: str | None) -> float | None:
    if raw is None or raw == "":
        return None
    value = float(raw)
    if value < 0 or value > 1:
        raise SystemExit("user_fraction must be between 0 and 1")
    return value


def main(argv: list[str] | None = None) -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Idle Party Play upload helper")
    parser.add_argument(
        "mode", choices=["upload", "promote", "set_fraction"], help="operation"
    )
    parser.add_argument("--aab", type=Path, help="AAB path (upload mode)")
    parser.add_argument(
        "--track",
        choices=["internal", "production"],
        default="internal",
        help="Play track (upload mode)",
    )
    parser.add_argument(
        "--user-fraction",
        dest="user_fraction",
        default=None,
        help="0–1 staged rollout (production only); 1.0 = completed",
    )
    parser.add_argument(
        "--version-code", type=int, default=None, help="versionCode (promote mode)"
    )
    parser.add_argument(
        "--halt",
        action="store_true",
        help="halt an inProgress production rollout (set_fraction mode)",
    )
    args = parser.parse_args(argv)

    sa = _load_service_account()
    client = PlayClient(_access_token(sa))
    fraction = _parse_fraction(args.user_fraction)

    if args.mode == "upload":
        if args.aab is None:
            raise SystemExit("upload requires --aab")
        if args.track == "internal" and fraction is not None and fraction < 1.0:
            print("note: user_fraction ignored on internal track", file=sys.stderr)
            fraction = None
        cmd_upload(client, args.aab.resolve(), args.track, fraction)
    elif args.mode == "promote":
        if args.version_code is None:
            raise SystemExit("promote requires --version-code")
        cmd_promote(client, args.version_code, fraction)
    else:
        cmd_set_fraction(client, fraction, args.halt)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())