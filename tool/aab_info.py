#!/usr/bin/env python3
"""Read Idle Party AAB metadata (versionCode, signing cert) for release checks."""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

_PKG = "com.idleparty.app"
_UPLOAD_CN = "Idle Party"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _find_bundletool_jar() -> Path | None:
    env = os.environ.get("BUNDLETOOL_JAR", "").strip()
    if env and Path(env).is_file():
        return Path(env)
    for candidate in (
        Path.home() / ".cache" / "idle-party" / "bundletool.jar",
        Path("/tmp/bundletool.jar"),
    ):
        if candidate.is_file():
            return candidate
    return None


def _ensure_bundletool_jar() -> Path:
    found = _find_bundletool_jar()
    if found:
        return found
    cache = Path.home() / ".cache" / "idle-party"
    cache.mkdir(parents=True, exist_ok=True)
    dest = cache / "bundletool.jar"
    if dest.is_file():
        return dest
    import urllib.request

    # Pinned release used by many CI recipes (1.17.2).
    url = (
        "https://github.com/google/bundletool/releases/download/"
        "1.17.2/bundletool-all-1.17.2.jar"
    )
    print(f"Downloading bundletool to {dest} …", file=sys.stderr)
    urllib.request.urlretrieve(url, dest)
    return dest


def dump_manifest_xml(aab: Path) -> str:
    jar = _ensure_bundletool_jar()
    java = shutil.which("java")
    if not java:
        raise RuntimeError("java not found; install a JRE to read AAB manifests")
    proc = subprocess.run(
        [java, "-jar", str(jar), "dump", "manifest", f"--bundle={aab}"],
        check=True,
        capture_output=True,
        text=True,
    )
    return proc.stdout


def version_code_from_manifest(manifest_xml: str) -> int:
    m = re.search(r'android:versionCode="(\d+)"', manifest_xml)
    if not m:
        m = re.search(r"versionCode='(\d+)'", manifest_xml)
    if not m:
        raise RuntimeError("could not parse versionCode from AAB manifest")
    return int(m.group(1))


def version_name_from_manifest(manifest_xml: str) -> str | None:
    m = re.search(r'android:versionName="([^"]+)"', manifest_xml)
    if not m:
        m = re.search(r"versionName='([^']+)'", manifest_xml)
    return m.group(1) if m else None


def signing_cert_cn(aab: Path) -> str:
    """Return the signing certificate CN from the first entry in META-INF/*.RSA."""
    with zipfile.ZipFile(aab, "r") as zf:
        names = [n for n in zf.namelist() if re.match(r"META-INF/.*\.(RSA|DSA|EC)$", n)]
        if not names:
            raise RuntimeError("AAB has no META-INF signature block")
        data = zf.read(names[0])
    with tempfile.NamedTemporaryFile(suffix=".rsa", delete=False) as tmp:
        tmp.write(data)
        tmp_path = Path(tmp.name)
    try:
        keytool = shutil.which("keytool")
        if not keytool:
            raise RuntimeError("keytool not found; install a JDK for cert checks")
        proc = subprocess.run(
            [keytool, "-printcert", "-file", str(tmp_path)],
            check=True,
            capture_output=True,
            text=True,
        )
        out = proc.stdout
    finally:
        tmp_path.unlink(missing_ok=True)
    for line in out.splitlines():
        if "Owner:" in line:
            cm = re.search(r"CN=([^,]+)", line)
            if cm:
                return cm.group(1).strip()
    raise RuntimeError("could not read certificate CN from AAB")


def inspect_aab(aab: Path) -> dict:
    aab = aab.resolve()
    if not aab.is_file():
        raise FileNotFoundError(aab)
    manifest = dump_manifest_xml(aab)
    cn = signing_cert_cn(aab)
    info = {
        "path": str(aab),
        "sha256": sha256_file(aab),
        "versionCode": version_code_from_manifest(manifest),
        "versionName": version_name_from_manifest(manifest),
        "package": _PKG,
        "certCn": cn,
        "uploadCertOk": cn == _UPLOAD_CN,
    }
    return info


def main(argv: list[str] | None = None) -> int:
    argv = argv if argv is not None else sys.argv[1:]
    if len(argv) != 1:
        print("usage: aab_info.py <path-to.aab>", file=sys.stderr)
        return 2
    info = inspect_aab(Path(argv[0]))
    print(json.dumps(info, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())