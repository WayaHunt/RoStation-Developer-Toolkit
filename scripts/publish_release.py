#!/usr/bin/env python3
"""Prepare offline assets, or publish a new release from a trusted Actions run.

Never replaces a tag, release, or asset. A failed publication preserves any
new tag/draft for review; reruns refuse that version rather than overwrite it.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import posixpath
import re
import shutil
import subprocess
import sys
from urllib import error, parse, request
import zipfile

ROOT = Path(__file__).resolve().parent.parent
REPOSITORY = "WayaHunt/RoStation-Developer-Toolkit"


class ReleaseError(RuntimeError):
    pass


def version():
    value = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    if not re.fullmatch(r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)", value):
        raise ReleaseError("VERSION must contain a stable major.minor.patch version.")
    if not (ROOT / "release-notes" / f"v{value}.md").is_file():
        raise ReleaseError("The version's release notes are missing.")
    return value


def digest(data):
    return hashlib.sha256(data).hexdigest()


def names(value):
    return [f"RoStation-Developer-Toolkit-v{value}.zip", "RoStation-Toolkit.rbxmx", "Plugin.luau"]


def checksums(assets, value):
    return "".join(f"{digest((assets / name).read_bytes())}  {name}\n" for name in names(value))


def verify(assets):
    value = version()
    expected = set(names(value) + ["SHA256SUMS.txt"])
    if {p.name for p in assets.iterdir()} != expected or any(not (assets / n).is_file() for n in expected):
        raise ReleaseError("Expected exactly the ZIP, XML plugin, Luau source, and SHA256SUMS.txt assets.")
    if (assets / "SHA256SUMS.txt").read_text(encoding="utf-8") != checksums(assets, value):
        raise ReleaseError("Release asset checksums do not match.")
    for name in ("Plugin.luau", "RoStation-Toolkit.rbxmx"):
        if (assets / name).read_bytes() != (ROOT / name).read_bytes():
            raise ReleaseError("A plugin asset differs from the checked-out source commit.")
    prefix = f"RoStation-Developer-Toolkit-v{value}/"
    with zipfile.ZipFile(assets / names(value)[0]) as archive:
        manifest = json.loads(archive.read(prefix + "RELEASE_MANIFEST.json"))
        if manifest.get("version") != value or not isinstance(manifest.get("sha256"), dict):
            raise ReleaseError("The package manifest does not match VERSION.")
        expected_entries = {prefix + p for p in manifest["sha256"]} | {prefix + "RELEASE_MANIFEST.json"}
        if set(archive.namelist()) != expected_entries or len(archive.namelist()) != len(expected_entries):
            raise ReleaseError("The package contains unexpected or duplicate entries.")
        for relative, expected_digest in manifest["sha256"].items():
            source = (ROOT / relative).resolve()
            if not source.is_relative_to(ROOT) or not source.is_file():
                raise ReleaseError("The package contains an invalid source path.")
            data = archive.read(prefix + relative)
            if digest(data) != expected_digest or data != source.read_bytes():
                raise ReleaseError("Packaged source differs from the checked-out source commit.")
        for required in ("VERSION", "Plugin.luau", "RoStation-Toolkit.rbxmx", f"release-notes/v{value}.md"):
            if required not in manifest["sha256"]:
                raise ReleaseError("The package is missing a required release file.")
    return value


def prepare(assets):
    from build_release import package
    version()
    if assets.exists() and any(assets.iterdir()):
        raise ReleaseError("Use an empty asset directory to avoid mixing releases.")
    archive, _, _ = package(assets)
    first = digest(archive.read_bytes())
    second, _, _ = package(assets)
    if digest(second.read_bytes()) != first:
        raise ReleaseError("Two identical builds produced different archive bytes.")
    for name in ("Plugin.luau", "RoStation-Toolkit.rbxmx"):
        shutil.copyfile(ROOT / name, assets / name)
    (assets / "SHA256SUMS.txt").write_text(checksums(assets, version()), encoding="utf-8")
    value = verify(assets)
    print(f"Verified four deterministic release assets for v{value}.")


def release_body(value, sha):
    text = (ROOT / "release-notes" / f"v{value}.md").read_text(encoding="utf-8")

    def convert(match):
        target = parse.urlsplit(match.group(2))
        if target.scheme or target.netloc or not target.path:
            return match.group(0)
        path = posixpath.normpath(posixpath.join("release-notes", target.path))
        if path.startswith("../") or path.startswith("/") or not (ROOT / path).is_file():
            raise ReleaseError("A release-note link does not resolve inside the source repository.")
        url = f"https://github.com/{REPOSITORY}/blob/{sha}/{parse.quote(path, safe='/')}"
        if target.query:
            url += "?" + target.query
        if target.fragment:
            url += "#" + target.fragment
        return match.group(1) + url + ")"

    text = re.sub(r"(!?\[[^\]]*\]\()([^\s)]+)\)", convert, text)
    return text.rstrip() + f"\n\nSource commit: [{sha}](https://github.com/{REPOSITORY}/commit/{sha})\n"


class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self, *_args, **_kwargs):
        raise ReleaseError("Unexpected GitHub API redirect; token was not forwarded.")


class GitHub:
    def __init__(self, token):
        self.token = token
        self.opener = request.build_opener(NoRedirect())

    def call(self, method, path, body=None, *, absent=False, asset=None):
        host = "uploads.github.com" if asset else "api.github.com"
        url = f"https://{host}/repos/{REPOSITORY}/{path}"
        data = asset.read_bytes() if asset else (json.dumps(body).encode() if body is not None else None)
        headers = {"Authorization": "Bearer " + self.token, "Accept": "application/vnd.github+json",
                   "X-GitHub-Api-Version": "2026-03-10", "User-Agent": "RoStation-release-workflow"}
        if data is not None:
            headers["Content-Type"] = "application/octet-stream" if asset else "application/json"
        try:
            with self.opener.open(request.Request(url, data=data, headers=headers, method=method), timeout=90) as response:
                return json.load(response)
        except error.HTTPError as exc:
            if absent and exc.code == 404:
                return None
            raise ReleaseError(f"GitHub rejected {method} (HTTP {exc.code}); no existing release was overwritten.") from None
        except (error.URLError, TimeoutError, OSError, ValueError):
            raise ReleaseError("GitHub request failed. Review the run and any new draft/tag before retrying.") from None


def publish(assets):
    value = verify(assets)
    sha = os.environ.get("GITHUB_SHA", "")
    if (os.environ.get("GITHUB_ACTIONS") != "true" or os.environ.get("GITHUB_REPOSITORY") != REPOSITORY
            or os.environ.get("GITHUB_REF") != "refs/heads/main" or not re.fullmatch(r"[0-9a-f]{40}", sha)):
        raise ReleaseError("Publication is restricted to this repository's main-branch GitHub Actions run.")
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    if head != sha:
        raise ReleaseError("Checked-out HEAD differs from the triggering commit.")
    token = os.environ.get("GITHUB_TOKEN", "")
    if not token:
        raise ReleaseError("The publish job's ephemeral GITHUB_TOKEN is missing.")
    api = GitHub(token)
    tag = "v" + value
    body = release_body(value, sha)
    if api.call("GET", f"git/ref/tags/{tag}", absent=True) is not None:
        raise ReleaseError("This version tag already exists. It was not changed; use a new VERSION.")
    page = 1
    while True:
        releases = api.call("GET", f"releases?per_page=100&page={page}")
        if any(item["tag_name"] == tag for item in releases):
            raise ReleaseError("This version already has a release or draft. It was not changed.")
        if len(releases) < 100:
            break
        page += 1
    # Create-only reference API fails atomically if another writer wins the tag.
    created = api.call("POST", "git/refs", {"ref": f"refs/tags/{tag}", "sha": sha})
    if created.get("object", {}).get("sha") != sha:
        raise ReleaseError("Created tag did not resolve to the tested commit.")
    release = api.call("POST", "releases", {"tag_name": tag, "target_commitish": sha,
                      "name": f"RoStation Developer Toolkit {tag} — World, Build & Motion", "body": body,
                      "draft": True, "prerelease": False})
    release_id = release["id"]
    for name in names(value) + ["SHA256SUMS.txt"]:
        asset = assets / name
        uploaded = api.call("POST", f"releases/{release_id}/assets?name={parse.quote(name)}", asset=asset)
        if (uploaded.get("name") != name or uploaded.get("state") != "uploaded"
                or uploaded.get("size") != asset.stat().st_size
                or uploaded.get("digest") != "sha256:" + digest(asset.read_bytes())):
            raise ReleaseError("An uploaded asset failed verification. The release remains a draft.")
    current = api.call("GET", f"git/ref/tags/{tag}")
    if current.get("object", {}).get("sha") != sha:
        raise ReleaseError("The tag changed during upload. The release remains a draft.")
    published = api.call("PATCH", f"releases/{release_id}", {"draft": False, "make_latest": "true"})
    if published.get("draft") is not False or published.get("tag_name") != tag:
        raise ReleaseError("GitHub did not confirm publication; inspect the release before retrying.")
    print(f"Published https://github.com/{REPOSITORY}/releases/tag/{tag} at {sha}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("prepare", "publish"))
    parser.add_argument("--assets", type=Path, required=True)
    args = parser.parse_args()
    try:
        (prepare if args.action == "prepare" else publish)(args.assets.resolve())
    except (ReleaseError, OSError, KeyError, zipfile.BadZipFile) as exc:
        # Controlled errors and local file errors never contain the token.
        print(f"Release stopped: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
