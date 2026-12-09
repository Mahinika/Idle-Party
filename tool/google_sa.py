"""Shared service-account auth for Idle Party's Google API tools.

Key lookup order:
  1. PLAY_SERVICE_ACCOUNT_JSON_B64 (the key file, base64; safest in cloud
     environment variables)
  2. PLAY_SERVICE_ACCOUNT_JSON  (the whole key file as one JSON string)
  3. PLAY_SERVICE_ACCOUNT_FILE  (path to the key file)
  4. ~/.config/idle-party/play-console.json

Never print the key. Only client_email is safe to show.
"""

from __future__ import annotations

import base64
import gzip
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

SCOPE_ANDROIDPUBLISHER = "https://www.googleapis.com/auth/androidpublisher"
SCOPE_REMOTE_CONFIG = "https://www.googleapis.com/auth/firebase.remoteconfig"


def load_service_account() -> dict:
    b64 = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON_B64", "").strip()
    if b64:
        return json.loads(base64.b64decode(b64).decode("utf-8-sig"))
    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    if raw:
        return json.loads(raw)
    path = os.environ.get("PLAY_SERVICE_ACCOUNT_FILE", "").strip()
    if path:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    default = Path.home() / ".config" / "idle-party" / "play-console.json"
    if default.is_file():
        return json.loads(default.read_text(encoding="utf-8"))
    raise SystemExit(
        "No service-account key: set PLAY_SERVICE_ACCOUNT_JSON_B64, "
        "PLAY_SERVICE_ACCOUNT_JSON or PLAY_SERVICE_ACCOUNT_FILE."
    )


def access_token(sa: dict, scopes: list[str]) -> str:
    try:
        import jwt  # type: ignore
    except ImportError as e:
        raise SystemExit("pip install PyJWT cryptography") from e
    now = int(time.time())
    assertion = jwt.encode(
        {
            "iss": sa["client_email"],
            "scope": " ".join(scopes),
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


class ApiClient:
    """Tiny JSON-over-HTTPS client with a bearer token."""

    def __init__(self, scopes: list[str]) -> None:
        sa = load_service_account()
        self.client_email = sa.get("client_email", "?")
        self.token = access_token(sa, scopes)

    def request(
        self,
        method: str,
        url: str,
        body: dict | None = None,
        headers: dict[str, str] | None = None,
    ) -> tuple[int, dict, dict]:
        hdrs = {"Authorization": f"Bearer {self.token}"}
        data = None
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            hdrs["Content-Type"] = "application/json; charset=utf-8"
        if headers:
            hdrs.update(headers)
        req = urllib.request.Request(url, data=data, method=method, headers=hdrs)
        try:
            with urllib.request.urlopen(req, timeout=120) as res:
                raw = res.read()
                if res.headers.get("Content-Encoding", "").lower() == "gzip":
                    raw = gzip.decompress(raw)
                return res.status, (json.loads(raw) if raw else {}), dict(res.headers)
        except urllib.error.HTTPError as e:
            raw = e.read()
            if (e.headers.get("Content-Encoding") or "").lower() == "gzip":
                raw = gzip.decompress(raw)
            try:
                parsed = json.loads(raw) if raw else {}
            except json.JSONDecodeError:
                parsed = {"raw": raw[:2000].decode("utf-8", errors="replace")}
            return e.code, parsed, dict(e.headers)

    def ok(self, method: str, url: str, body: dict | None = None,
           headers: dict[str, str] | None = None) -> tuple[dict, dict]:
        status, data, hdrs = self.request(method, url, body, headers)
        if status >= 300:
            err = data.get("error", data)
            raise SystemExit(
                f"{method} {url} -> HTTP {status} as {self.client_email}:\n"
                f"{json.dumps(err, indent=2)[:3000]}"
            )
        return data, hdrs
