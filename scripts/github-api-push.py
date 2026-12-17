#!/usr/bin/env python3
"""Push the current git HEAD to GitHub through the REST API.

Handy on machines where `git push https://github.com/...` is blocked at the
TLS layer but api.github.com is reachable. Uses GITHUB_TOKEN from the
environment and only uploads blobs whose SHA differs from the remote tree.

Usage: scripts/github-api-push.py [repo] [branch]
       (defaults: yjlc-pc/pomodoro-app, main)
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

TOKEN = os.environ.get("GITHUB_TOKEN")
if not TOKEN:
    sys.exit("GITHUB_TOKEN is not set")

REPO = sys.argv[1] if len(sys.argv) > 1 else "yjlc-pc/pomodoro-app"
BRANCH = sys.argv[2] if len(sys.argv) > 2 else "main"
API = "https://api.github.com"


def api(method, path, data=None, attempts=5):
    body = json.dumps(data).encode() if data is not None else None
    last_error = None
    for attempt in range(attempts):
        req = urllib.request.Request(
            API + path,
            data=body,
            method=method,
            headers={
                "Authorization": f"Bearer {TOKEN}",
                "Accept": "application/vnd.github+json",
                "Content-Type": "application/json",
                "X-GitHub-Api-Version": "2022-11-28",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                raw = resp.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            detail = e.read().decode(errors="replace")
            if e.code >= 500 and attempt + 1 < attempts:
                last_error = f"{method} {path} -> {e.code}: {detail}"
                time.sleep(2 * (attempt + 1))
                continue
            raise RuntimeError(f"{method} {path} -> {e.code}: {detail}") from None
        except (urllib.error.URLError, ConnectionError, TimeoutError) as e:
            last_error = f"{method} {path} -> {e}"
            if attempt + 1 < attempts:
                time.sleep(2 * (attempt + 1))
                continue
            raise
    raise RuntimeError(last_error or f"{method} {path} failed")


def git(*args, binary=False):
    out = subprocess.check_output(["git", *args])
    return out if binary else out.decode().strip()


def main():
    head = git("rev-parse", "HEAD")
    message = git("log", "-1", "--format=%B")
    author_name = git("log", "-1", "--format=%an")
    author_email = git("log", "-1", "--format=%ae")
    author_date = git("log", "-1", "--format=%aI")
    identity = {
        "name": author_name,
        "email": author_email,
        "date": author_date,
    }

    remote_sha = None
    try:
        ref = api("GET", f"/repos/{REPO}/git/ref/heads/{BRANCH}")
        remote_sha = ref["object"]["sha"]
    except RuntimeError as e:
        if "-> 404" not in str(e):
            raise

    if remote_sha == head:
        print(f"up to date: {BRANCH} already at {head}")
        return

    remote_tree = {}
    base_tree = None
    if remote_sha:
        commit = api("GET", f"/repos/{REPO}/git/commits/{remote_sha}")
        base_tree = commit["tree"]["sha"]
        tree = api("GET", f"/repos/{REPO}/git/trees/{base_tree}?recursive=1")
        if tree.get("truncated"):
            print("warning: remote tree listing was truncated", file=sys.stderr)
        for entry in tree["tree"]:
            if entry["type"] == "blob":
                remote_tree[entry["path"]] = entry["sha"]

    local_tree = {}
    raw = git("ls-tree", "-r", "-z", "HEAD", binary=True)
    for record in raw.split(b"\0"):
        if not record:
            continue
        meta, path = record.split(b"\t", 1)
        mode, kind, sha = meta.decode().split()
        if kind != "blob":
            continue
        path_str = path.decode()
        local_tree[path_str] = (mode, sha)

    changed = []
    for path_str, (mode, sha) in local_tree.items():
        if remote_tree.get(path_str) != sha:
            changed.append((path_str, mode, sha))

    deleted = [p for p in remote_tree if p not in local_tree]

    print(
        f"{len(changed)} changed/new, {len(deleted)} deleted "
        f"(remote {'empty' if not remote_sha else remote_sha[:8]})"
    )

    entries = []
    for path_str, mode, sha in changed:
        if mode == "160000":
            continue  # submodule entries are not supported by this helper
        content = git("cat-file", "blob", sha, binary=True)
        blob = api(
            "POST",
            f"/repos/{REPO}/git/blobs",
            {
                "content": base64.b64encode(content).decode(),
                "encoding": "base64",
            },
        )
        entries.append(
            {
                "path": path_str,
                "mode": mode,
                "type": "blob",
                "sha": blob["sha"],
            }
        )
        print(f"  blob {path_str}")

    for path_str in deleted:
        entries.append(
            {"path": path_str, "mode": "100644", "type": "blob", "sha": None}
        )

    if not entries:
        new_tree_sha = base_tree
    else:
        new_tree = api(
            "POST",
            f"/repos/{REPO}/git/trees",
            {"base_tree": base_tree, "tree": entries},
        )
        new_tree_sha = new_tree["sha"]

    commit_payload = {
        "message": message,
        "tree": new_tree_sha,
        "author": identity,
        "committer": identity,
    }
    if remote_sha:
        commit_payload["parents"] = [remote_sha]
    new_commit = api("POST", f"/repos/{REPO}/git/commits", commit_payload)

    if remote_sha:
        api(
            "PATCH",
            f"/repos/{REPO}/git/refs/heads/{BRANCH}",
            {"sha": new_commit["sha"], "force": True},
        )
    else:
        api(
            "POST",
            f"/repos/{REPO}/git/refs",
            {"ref": f"refs/heads/{BRANCH}", "sha": new_commit["sha"]},
        )
    print(f"pushed {BRANCH}: {remote_sha or '(new)'} -> {new_commit['sha']}")


if __name__ == "__main__":
    main()
