import datetime
import json
import os
import re
import subprocess

PROJECT = os.environ.get("REPORT_PROJECT", "20741933")
USER_ID = int(os.environ.get("REPORT_USER_ID", "2925119"))
GH_USER = os.environ.get("REPORT_GH_USER", "dsalaza4")
REPORT = os.path.expanduser(os.environ.get("REPORT_FILE", "~/report.txt"))
BASE = "https://gitlab.com/fluidattacks/universe/-"
TOKEN_HINT = "an expired GITLAB_TOKEN overrides stored credentials: check `type glab` and refresh it"


class ApiError(Exception):
    pass


def pages(text):
    decoder = json.JSONDecoder(strict=False)
    items, i = [], 0
    while i < len(text):
        if text[i].isspace():
            i += 1
            continue
        page, i = decoder.raw_decode(text, i)
        items.append(page)
    return items


def _run(cmd):
    for attempt in (1, 2):
        try:
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
        except subprocess.TimeoutExpired:
            if attempt == 2:
                raise ApiError(f"timeout: {' '.join(cmd)}")
            continue
        found = pages(proc.stdout) if proc.stdout.strip() else []
        errors = [p for p in found if isinstance(p, dict) and ("message" in p or "error" in p)]
        if errors:
            message = str(errors[0].get("message") or errors[0].get("error"))
            raise ApiError(f"{message} ({TOKEN_HINT})" if "401" in message else message)
        if proc.returncode == 0:
            return found
        if attempt == 2:
            raise ApiError(proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else f"exit {proc.returncode}")


def get(path):
    return _run(["glab", "api", path])[0]


def get_all(path):
    items = []
    for page in _run(["glab", "api", "--paginate", path]):
        items.extend(page if isinstance(page, list) else [page])
    return items


def gh(path):
    return _run(["gh", "api", path])[0]


def window(day):
    lo = f"{day.isoformat()}T05:00:00Z"
    hi = f"{(day + datetime.timedelta(days=1)).isoformat()}T05:00:00Z"
    return lo, hi


def day_events(day):
    lo, hi = window(day)
    before = (day + datetime.timedelta(days=2)).isoformat()
    after = (day - datetime.timedelta(days=1)).isoformat()
    fetched = get_all(f"users/{USER_ID}/events?after={after}&before={before}&per_page=100")
    if fetched and len(fetched) % 100 == 0 and min(e["created_at"] for e in fetched) > lo:
        print("WARNING: events may be truncated")
    return sorted((e for e in fetched if lo <= e["created_at"] < hi), key=lambda e: e["created_at"])


def my_mrs(day, events):
    """The user's MRs touched on the day, and those only known to be touched after it."""
    lo, hi = window(day)
    iids, branches = set(), set()
    for e in events:
        if e["project_id"] != int(PROJECT):
            continue
        note = e.get("note") or {}
        if e.get("target_type") == "MergeRequest":
            iids.add(e["target_iid"])
        elif note.get("noteable_type") == "MergeRequest":
            iids.add(note["noteable_iid"])
        elif e.get("push_data"):
            branches.add(e["push_data"]["ref"])

    touched, later = [], []
    for m in get_all(
        f"projects/{PROJECT}/merge_requests?author_id={USER_ID}"
        f"&updated_after={lo}&created_before={hi}&per_page=100&scope=all"
    ):
        stamps = (m["created_at"], m["updated_at"], m["merged_at"], m["closed_at"])
        in_day = any(s and lo <= s < hi for s in stamps)
        known = in_day or m["iid"] in iids or m["source_branch"] in branches
        (touched if known else later).append(m)
    return sorted(touched, key=lambda m: m["iid"]), sorted(later, key=lambda m: m["iid"])


def strip_component(title):
    return re.sub(r"^\[[^\]]+\]\s*", "", title)


def issue_refs(text):
    return [int(n) for n in re.findall(r"#(\d+)(?!\d)", text)]


def mentions(title, iid):
    return re.search(rf"#{iid}(?!\d)", title) is not None
