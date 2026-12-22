---
name: mr-open
description: Open a merge request for the current branch in fluidattacks/universe and drive it to green — track the latest MR pipeline, fix failed jobs, and address every FluidBot review thread, amending and force-pushing until nothing is left. Use when the user asks to open an MR and babysit it.
disable-model-invocation: true
---

# MR Open

Run from inside `~/fluidattacks/universe`, using only the `glab` channel of
each repository skill. This skill only chains them into a loop; read them
first and follow them for every step they cover:

- `.memory/skills/pushing-code/SKILL.md`
- `.memory/skills/opening-mr/SKILL.md`
- `.memory/skills/retrieving-failed-jobs/SKILL.md`
- `.memory/skills/addressing-mr-comments/SKILL.md`

Where they conflict with this skill, they win, except for these deliberate
overrides: fix failures and accepted findings without asking, commit and
push them without asking, and retry an infrastructure failure once.

The goal is an MR ready for the user's author checklist: green pipeline,
FluidBot reviewed, no open threads. Never tick the checklist and never
merge; the bot merges once the user ticks it.

## Access

Both logins read the macOS Keychain, which the sandbox cannot reach, so
always run them with the sandbox disabled.

- **Cloudsmith**: on a 401 from uv, pnpm or nix, renew by running only the
  netrc writer:
  `nix run path:$PWD/develops/utils/cloudsmith#netrc -- ~/.config/cloudsmith/netrc < /dev/null`.
- **AWS**: source `fluid-aws-login <role>` inside the same script as the
  calls that need it; the environment never persists between calls. Stay
  read-only unless the user approves a write.

## 1. Push and open

Push following `pushing-code`. A push can fail without creating the remote
branch: commitlint (scope list, body lines over 72 characters), a commit
spanning more than one product, or an outdated internal dependency. Read the
push output, fix the cause and push again. The pre-push hook may also rebase
and drop changes while still exiting 0, so after every push confirm the
remote branch exists and carries the whole change:

```bash
git fetch origin "$branch" trunk
git diff --stat origin/trunk...origin/"$branch"
```

Then record what defines the pipeline and review that matter until the
next push:

```bash
pushed_sha=$(git rev-parse HEAD)
pushed_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
```

If the branch has no open MR
(`glab mr list --source-branch "$(git branch --show-current)"`), open one
following `opening-mr`.

## 2. Watch the push pipeline

GitLab rebases MRs and creates `skipped` pipelines for the rebased SHAs.
MR pipelines run as `merge_request_event`, next to an `external` one, so
never filter on `source=push`. The one that matters is the newest pipeline
for `pushed_sha` that is neither `skipped` nor `external`:

```bash
glab api "projects/:id/pipelines?sha=$pushed_sha&per_page=10"
```

Watch it with the Monitor tool, one event per failed job as soon as it
fails, not when the pipeline ends; act on each failure right away. Monitors
expire, so re-arm them until the MR merges. On `canceled`, ask before
continuing. Inspect failures following `retrieving-failed-jobs` from step 2
with this pipeline's ID, ignoring jobs with `allow_failure: true`. Fix
code-related failures; retry an infrastructure failure once with
`glab ci retry <job_id>` and report it if it fails again.

### Infra plans

A green `*-infra plan` job proves nothing: plan exits 0 whether or not it
replaces or destroys. Read the plan's action list and account for every
`must be replaced` and `will be destroyed` before calling the MR ready. MR
plans run with a dev role, so some lines are known artifacts (resources
shown as `will be created`, WARP environments replaced); confirm them
against the last trunk apply of the same root before dismissing them.

### Internal dependency bumps

Internal packages and modules release often, so any job or the pre-push
hook can fail asking for a newer internal library mid-MR. Bump it directly
in the same MR, never in a separate one:

- Rebase on trunk first, then bump every package the gate reports and
  relock each affected project from the branch's own files. Never copy lock
  files from another branch: they carry that branch's base and show up as
  unrelated dependency changes.
- Re-run the gate locally until it is clean before pushing.
- A lock taken while a release is still uploading records only the wheels
  published so far, and CI fails with "No compatible wheel". Check each
  bumped package lists a Linux wheel; if not, relock with
  `--refresh-package <name>`.

## 3. Watch the FluidBot review

Every push triggers a FluidBot review
(`project_20741933_bot_4cc04bdace09f17f4f8ad9eb0f6dfff1`), in parallel with
the pipeline, so watch both.

- Its summary note (`🤖 **_FluidBot_** completed the review`, then
  `No findings ✅` or `🔍 N finding(s)`) is edited in place per review. The
  latest push is reviewed once its `updated_at` is after `pushed_at`.
- The N findings arrive as `DiffNote` threads up to a couple of minutes
  later. Wait for all of them.
- On a new push FluidBot usually resolves its earlier threads. Do not rely
  on it: you own making sure no thread is left unresolved.

Address threads following `addressing-mr-comments`, but on every
unresolved resolvable thread of this MR, whatever review or author it came
from.

Decide per thread whether the finding is right:

- **Accepted**: fix it, reply with what changed, resolve once pushed.
- **Rejected**: reply with a concrete reason grounded in the code, then
  resolve. For a human reviewer's thread, ask the user instead. Automated
  reviews posted under the user's account count as bot threads.

In every reply, write issues and MRs as markdown links, such as
`[#123](https://gitlab.com/fluidattacks/universe/-/issues/123)` and
`[!456](https://gitlab.com/fluidattacks/universe/-/merge_requests/456)`,
never as a bare `#123` or `!456`.

```bash
glab api -X POST "projects/:id/merge_requests/<iid>/discussions/<discussion_id>/notes" -f body="<reply>"
glab api -X PUT "projects/:id/merge_requests/<iid>/discussions/<discussion_id>" -f resolved=true
```

## 4. Amend, push, repeat

Put every fix of the round into one amend, pushed following `pushing-code`,
so each round costs one pipeline and one review. Then update `pushed_sha`
and `pushed_at`, resolve the accepted threads FluidBot has not already
closed, and go back to step 2. Stop and ask the user if the same failure or
finding survives three rounds.

## 5. Ready, then merged

The MR is ready when the pipeline for `pushed_sha` succeeded, FluidBot
reviewed `pushed_sha`, and a final fetch of the discussions shows no
resolvable thread unresolved, from any review, bot or human. Report the MR
URL, rounds taken, what was fixed, and every rejected thread with its
reason.

Keep watching until it merges: a rebase or a new release can turn it red
again while it waits for the checklist.

When MRs must land in order, link them with GitLab dependencies. These only
wait for the merge, so when the next MR needs a deploy or apply to finish
first, hold it with `merge_after`. After the merge, watch the trunk deploy
or apply jobs and the workloads they affect.
