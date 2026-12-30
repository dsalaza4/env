"""Print when one of my MRs in a milestone gets ready, breaks, merges or closes."""

import json
import pathlib
import re
import subprocess
import sys
import time

PROJECT = "projects/fluidattacks%2Funiverse"
INTERVAL = 60
FLUIDBOT_DONE = "**_FluidBot_** completed the review"
BOT_REVIEW = "GITLAB_BOT:MR_REVIEW"
WAITING = ("complete the MR checklists", "to approve")


def api(path):
    out = subprocess.run(
        ["glab", "api", path], capture_output=True, text=True, timeout=60
    )
    if out.returncode:
        raise RuntimeError(out.stderr.strip()[-200:])
    return json.loads(out.stdout, strict=False)


def pages(path):
    items, page = [], 1
    while batch := api(f"{path}{'&' if '?' in path else '?'}per_page=100&page={page}"):
        items += batch
        if len(batch) < 100:
            break
        page += 1
    return items


def open_mrs(milestone_id, me):
    issues = {i["iid"] for i in pages(f"{PROJECT}/milestones/{milestone_id}/issues")}
    mrs = pages(f"{PROJECT}/merge_requests?state=opened&author_username={me}")
    return {
        m["iid"]: m["title"]
        for m in mrs
        if issues & {int(n) for n in re.findall(r"#(\d+)", m["title"])}
    }


def blockers(notes):
    note = next((n["body"] for n in notes if BOT_REVIEW in n["body"]), "")
    rows = [r for r in re.findall(r"<tr>(.*?)</tr>", note, re.S) if "🚫" in r]
    texts = [re.sub(r"\s+", " ", re.sub(r"<[^>]+>|🚫", " ", r)).strip() for r in rows]
    waiting = [t for t in texts if any(w in t for w in WAITING)]
    return [t for t in texts if t not in waiting], waiting


def status(iid):
    base = f"{PROJECT}/merge_requests/{iid}"
    mr = api(base)
    if mr["state"] != "opened":
        return mr["state"], []
    # GitLab's own rebases only get skipped pipelines, so the last real one counts.
    pipeline = next(
        (
            p
            for p in api(f"{base}/pipelines")
            if p["status"] != "skipped" and p["source"] != "external"
        ),
        None,
    )
    notes = pages(f"{base}/notes?sort=desc")
    problems, waiting = blockers(notes)
    if mr["has_conflicts"]:
        problems.append("conflicts with trunk")
    if pipeline and pipeline["status"] in ("failed", "canceled"):
        problems.append(f"pipeline {pipeline['id']} {pipeline['status']}")
    problems += [
        f"open thread from {n['author']['username']}: {n['body'][:100]!r}"
        for d in pages(f"{base}/discussions")
        for n in d["notes"][:1]
        if n["resolvable"] and not n["resolved"]
    ]
    if problems:
        return "broken", problems
    if not pipeline or pipeline["status"] != "success":
        return "pending", []
    pushed = [
        v["created_at"]
        for v in api(f"{base}/versions")
        if v["head_commit_sha"] == pipeline["sha"]
    ]
    reviewed = [n["updated_at"] for n in notes if FLUIDBOT_DONE in n["body"]]
    if not pushed or not reviewed or max(reviewed) < min(pushed):
        return "pending", []
    return "ready", waiting


def main():
    milestone_iid = int(sys.argv[1])
    found = api(f"{PROJECT}/milestones?iids[]={milestone_iid}")
    if not found:
        sys.exit(f"milestone {milestone_iid} not found")
    me = api("user")["username"]
    file = pathlib.Path.home() / f".local/state/milestone-run/{milestone_iid}.json"
    file.parent.mkdir(parents=True, exist_ok=True)
    seen = json.loads(file.read_text()) if file.exists() else {}
    failures = 0
    while True:
        try:
            titles = open_mrs(found[0]["id"], me)
            tracked = {
                int(i) for i, s in seen.items() if s[0] not in ("merged", "closed")
            }
            for iid in sorted(titles.keys() | tracked):
                state, details = status(iid)
                old = seen.get(str(iid), ["new", []])
                if state == "pending" and str(iid) in seen:
                    continue
                if [state, details] == old:
                    continue
                if state != "pending":
                    print(f"!{iid} {state}", *details, sep=" | ", flush=True)
                seen[str(iid)] = [state, details]
                file.write_text(json.dumps(seen))
            failures = 0
        except (
            RuntimeError,
            json.JSONDecodeError,
            subprocess.TimeoutExpired,
        ) as error:
            failures += 1
            if failures in (5, 60):
                print(f"cannot read GitLab, {failures} tries: {error}", flush=True)
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
