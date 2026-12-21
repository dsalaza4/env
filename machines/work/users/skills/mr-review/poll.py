import json, pathlib, subprocess, time
from concurrent.futures import ThreadPoolExecutor

ME = "dsalazaratfluid"
URL = "https://gitlab.com/fluidattacks/universe/-/merge_requests/"
STALE_INFLIGHT = 90 * 60
STALE_STATE = 7 * 24 * 3600
FLAKY = {
    "runner_system_failure",
    "stuck_or_timeout_failure",
    "scheduler_failure",
    "api_failure",
    "data_integrity_failure",
    "runner_unsupported",
}


def pages(text):
    dec = json.JSONDecoder(strict=False)
    items, i = [], 0
    while i < len(text):
        if text[i].isspace():
            i += 1
            continue
        page, i = dec.raw_decode(text, i)
        items.extend(page if isinstance(page, list) else [page])
    return items


def api(path, paginate=True):
    cmd = ["glab", "api", path] + (["--paginate"] if paginate else [])
    for attempt in (1, 2):
        try:
            out = subprocess.run(
                cmd, capture_output=True, text=True, timeout=60, check=True,
            ).stdout
            return pages(out)
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
            if attempt == 2:
                raise
            time.sleep(5)


def parallel(fn, items):
    with ThreadPoolExecutor(8) as pool:
        return dict(zip(items, pool.map(fn, items)))


root = pathlib.Path.home() / ".local/state"
state = root / "mr-review"
inflight = state / "inflight"
inflight.mkdir(parents=True, exist_ok=True)
reported_file = root / "mr-review-reported.json"


def busy(iid):
    marker = inflight / str(iid)
    return marker.exists() and time.time() - marker.stat().st_mtime < STALE_INFLIGHT


def tracked_open(s):
    threads = s.get("threads") or {}
    if isinstance(threads, list):
        threads = {t: "open" for t in threads}
    return {k for k, v in threads.items() if v == "open"}


def diffs(iid, version_id):
    out = api(f"projects/:id/merge_requests/{iid}/versions/{version_id}", paginate=False)[0]
    return {
        d["new_path"]: [l for l in d["diff"].splitlines() if not l.startswith("@@")]
        for d in out.get("diffs", [])
        if "secrets" not in d["new_path"]
    }


# Read through the API: SSH fetch can fail when the agent refuses to sign.
def same_content(iid, reviewed, head):
    versions = api(f"projects/:id/merge_requests/{iid}/versions", paginate=False)
    old = next((v for v in versions if v["head_commit_sha"].startswith(reviewed)), None)
    new = next((v for v in versions if v["head_commit_sha"] == head), None)
    return bool(old and new) and diffs(iid, old["id"]) == diffs(iid, new["id"])


def approved_by_me(iid):
    try:
        data = api(f"projects/:id/merge_requests/{iid}/approvals", paginate=False)[0]
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return None
    return any(a["user"]["username"] == ME for a in data.get("approved_by", []))


def pipeline(iid):
    try:
        runs = api(f"projects/:id/merge_requests/{iid}/pipelines", paginate=False)
        if not runs:
            return None, []
        head = runs[0]
        failed = []
        if head["status"] == "failed":
            jobs = api(f"projects/:id/pipelines/{head['id']}/jobs?scope[]=failed&per_page=100")
            failed = [j for j in jobs if not j["allow_failure"]]
        return head, failed
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return "unchecked", []


reviewer = api(f"projects/:id/merge_requests?reviewer_username={ME}&state=opened&per_page=100")
own = api(f"projects/:id/merge_requests?author_username={ME}&state=opened&per_page=100")
others = {m["iid"]: m for m in reviewer if m["author"]["username"] != ME}
mine = {m["iid"]: m for m in own}
queue = {**others, **mine}
approved = parallel(approved_by_me, sorted(others))
print("others:", *sorted(others), "| own:", *sorted(mine))


def skipped(iid):
    return iid in others and (approved.get(iid) or queue[iid]["draft"])


review, verify, ready, unposted, gone = [], [], {}, [], []
deferred = [i for i in sorted(others) if others[i]["draft"] and not approved.get(i)]
for iid in sorted(queue):
    if not skipped(iid) and not (state / f"{iid}.json").exists() and not busy(iid):
        review.append(iid)

dropped = 0
for f in sorted(state.glob("*.json")):
    iid = int(f.stem)
    if iid not in queue:
        if time.time() - f.stat().st_mtime < STALE_STATE:
            try:
                status = api(f"projects/:id/merge_requests/{iid}", paginate=False)[0]["state"]
            except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
                status = "state unchecked"
            gone.append(f"{URL}{iid} {status}")
        else:
            dropped += 1
        f.unlink()
        (inflight / str(iid)).unlink(missing_ok=True)
        continue
    if skipped(iid):
        continue
    mr = queue[iid]
    s = json.loads(f.read_text())
    if s.get("unposted"):
        unposted.append(f"{URL}{iid} {s['unposted']}")
    moved = not mr["sha"].startswith(s["reviewed_head"])
    if moved and not busy(iid) and same_content(iid, s["reviewed_head"], mr["sha"]):
        s["reviewed_head"] = mr["sha"]
        f.write_text(json.dumps(s))
        print(iid, "rebased, content unchanged: absorbed")
        moved = False
    tracked = tracked_open(s)
    unresolved = [
        t["id"] for t in api(f"projects/:id/merge_requests/{iid}/discussions?per_page=100")
        if t["id"] in tracked and not t["notes"][0].get("resolved")
    ] if tracked else []
    if busy(iid):
        print(iid, "agent in flight")
    elif (tracked and not unresolved) or moved:
        verify.append(iid)
    elif iid in others and s.get("ready") and not unresolved:
        ready[str(iid)] = f"{URL}{iid} {mr['title']}"

pipelines = parallel(pipeline, sorted(set(mine) | {int(i) for i in ready}))
retry, blockers, own_lines = [], [], []
for iid, (head, failed) in pipelines.items():
    for job in failed:
        line = f"{URL}{iid} job {job['id']} {job['name']} ({job['failure_reason']})"
        (retry if job["failure_reason"] in FLAKY else blockers).append(line)
    if iid in mine:
        draft = "draft " if mine[iid]["draft"] else ""
        if head == "unchecked":
            own_lines.append(f"{URL}{iid} {draft}pipeline unchecked")
        elif head:
            own_lines.append(f"{URL}{iid} {draft}{head['sha'][:8]} {head['status']}")
        else:
            own_lines.append(f"{URL}{iid} {draft}no pipeline")

try:
    reported = set(json.loads(reported_file.read_text()))
except (OSError, ValueError):
    reported = set()
newly = sorted(set(ready) - reported)
reported_file.write_text(json.dumps(sorted(ready)))


def section(title, lines):
    print(f"{title}:")
    for line in lines or ["(none)"]:
        print(" ", line)


print("TO_REVIEW:", *review)
print("TO_VERIFY:", *verify)
print("DEFERRED (drafts by others):", *deferred)
print("UNCHECKED APPROVALS:", *[i for i, ok in approved.items() if ok is None])
print("NEWLY_READY:", *newly)
section("READY FOR APPROVAL", list(ready.values()))
section("OWN", own_lines)
section("RETRY (flaky: retry without asking)", retry)
section("BLOCKERS (read the job log)", blockers)
section("GONE", gone + ([f"{dropped} older state files dropped"] if dropped else []))
section("UNPOSTED (awaiting the user)", unposted)
