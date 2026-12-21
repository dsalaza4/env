---
name: mr-review
description: Review every open fluidattacks/universe MR that lists the user as reviewer, plus the user's own MRs. Poll both, review new or moved MRs (inline or with background agents), post verified findings as threads and clean notes, verify the authors' fixes, retry flaky jobs, and report only the MRs ready for the user's approval and the blockers on the user's own MRs. Use when the user asks to review their MR queue, do a round, run the review loop, or review one MR URL.
disable-model-invocation: true
---

# MR Review

Run from inside a universe checkout (cwd), so `:id` resolves in `glab api`.
Use only the `glab` channel of each repository skill. How to review comes
from the repo skills; this skill adds the queue, the agents, the threads
and the follow-up:

- `.memory/skills/reviewing-mr/SKILL.md`
- `.memory/skills/code-review/SKILL.md`, for its Spec axis only

Where they conflict with this skill, they win, except for one deliberate
override: post the findings without asking.

## Standing rules

These hold in every mode, for the orchestrator and every agent:

- Never approve, unapprove or merge. Never reply to, resolve, reopen or
  edit a thread without the user's yes.
- Retry only flaky jobs (runner system failure, stuck or timeout,
  scheduler or API failure, cachix or OOM in the log), without asking,
  and say so. A failure the MR causes is a finding or a blocker, never a
  retry.
- Never print secrets, tokens, ciphertext or netrc contents, not even
  fragments, hunk headers or grep hits inside sealed files. Key names
  only. Never decrypt. Never call a provider with credentials.
- Exclude sealed files (any `*secrets*` path, and any yaml with a sealed
  marker) from every diff you read or print.
- Personal data stays out of output and out of every outbound request
  (no emails in a User-Agent, URL or payload). Redact staff emails in
  printed output.
- Stop only the programs you started.
- HOOK RULE: if a hook or permission blocks a command, STOP that check
  and report what it would have verified. Do not re-run it reworded,
  split, via globs, with the word moved into a file or JSON payload,
  from a different directory so the blocked word leaves the command,
  narrowed so the blocked word is no longer needed, or through another
  tool or method. Never glob, `ls` or path-pattern into blocked
  directories, never grep for a fragment of a blocked word, and never
  build a blocked name out of pieces. Reading a file with the Read tool
  is a normal read. Copy this rule verbatim into every agent prompt.
- Hook words inside review text are fine: post through a JSON `--input`
  file, never on the command line.

## Files

Skill dir `/Users/dsalazar/.claude/skills/mr-review/` (read-only):

- `poll.py`: one pass over both queues (sections below).
- `brief.md`: first-review agent prompt. `verify.md`: verify agent prompt.
- `ste.md`: add for docs STE100 series MRs.
- `pitfalls.md`: per-component lessons; paste the relevant ones into prompts.

State in `~/.local/state/`:

- `mr-review/<iid>.json`: per-MR state (schema below).
- `mr-review/inflight/<iid>`: marker while an agent works on the MR.
- `mr-review-reported.json`: MRs already announced as ready.

Scratch: one private dir per MR, `<scratchpad>/r<iid>/`, for diffs and
payloads. Never share a payload file between MRs or agents: two agents
once shared `f1.json` and posted a finding on the wrong MR.

## Modes

1. **Loop** (`/loop 5m /mr-review`, or a session cron): every tick ends
   with the short report below. When nothing changed, say so in one line
   plus the ready links.
2. **Round** ("do a round"): one pass, then one report when every agent
   finishes.
3. **Single URL** ("review <url>"): review that MR even if the user is not
   a reviewer or it is merged. For a merged MR, phrase findings as
   follow-ups for a new MR; post only when the user asks.

Background-task completion notices repeat agent reports: fold them into
the report, do not re-summarize.

## Pass

1. `python3 /Users/dsalazar/.claude/skills/mr-review/poll.py` from the
   repo. It reads both queues (reviewer and author), skips MRs the user
   approved (an approval reset brings them back), defers drafts by
   others, absorbs pure rebases (same per-file diff through the API),
   skips MRs in flight, reports MRs that left the queue as merged or
   closed and drops their state, and checks the head pipeline of the
   user's MRs and of every ready MR. Sections:
   - `TO_REVIEW`: new MRs, including the user's drafts.
   - `TO_VERIFY`: moved content, or all our threads resolved.
   - `DEFERRED`: drafts by others; review when marked ready.
   - `UNCHECKED APPROVALS`: approval lookups that failed; say so.
   - `NEWLY_READY`, `READY FOR APPROVAL`.
   - `OWN`: the user's MRs with head sha and pipeline status.
   - `RETRY`: flaky failed jobs; retry the latest attempt
     (`glab api -X POST projects/:id/jobs/<id>/retry`).
   - `BLOCKERS`: other failed jobs; read the trace, name the cause.
   - `GONE`, `UNPOSTED`.
2. Review each `TO_REVIEW` and `TO_VERIFY` MR:
   - Small diffs (relicense or version bumps, a few files, under about
     150 changed lines outside lockfiles) the orchestrator reviews
     inline, following `brief.md`.
   - Larger ones go to agents: group up to 3 small related docs MRs per
     agent; one agent per code or infra MR; one verify agent for several
     MRs. `touch` each inflight marker first, and brief with `brief.md`
     or `verify.md` (plus `ste.md` for docs series), the issue, the
     series, the relevant `pitfalls.md` entries, what earlier MRs of the
     same issue changed, and the MR's private scratch dir. State
     premises as things to verify, not facts.
3. When an agent returns: delete its markers, fold its report in, rerun
   the poll.

## Agent contract

Every brief must keep these; edit `brief.md`/`verify.md` rather than
dropping them.

- **Worktree**: `<repo>/.claude/worktrees/review-<iid>`, detached at the
  head SHA; remove with `git -C <repo> worktree remove --force`. When SSH
  fetch fails (the agent refuses to sign), read through the API instead
  (`versions`, `repository/files/<path>/raw?ref=<sha>`,
  `repository/tree`, `search?scope=blobs&ref=<sha>`) and say so.
- **No hangs**: `GIT_TERMINAL_PROMPT=0`; `timeout` on every network or
  test command; `< /dev/null` for anything that can read stdin; fetch
  each SHA separately.
- **Posting**: one anchored thread per finding (problem, why, fix;
  non-blocking marked). `glab api -X POST ... --input file.json -H
  'Content-Type: application/json'`; confirm the returned note has a
  `position`. Positions come from `/versions` (base, start, head SHA);
  added lines take `new_line`, deleted lines `old_line`. Anchor on
  changed lines only; on rejection retry the nearest changed line; a file
  outside the diff gets an MR-wide thread. Drop findings FluidBot,
  another reviewer or our earlier threads already raised.
- **Clean note**: an MR with no findings gets one note, `Reviewed at
  <sha8>: no findings.`; a verify pass with every thread fixed and
  nothing new gets `Re-reviewed at <sha8>: the N findings are addressed
  and nothing new came up.` (adapt the wording when the push only
  changed something else). Record its id as `clean_note`. Never on drafts
  by others.
- **The user's own MRs**: review and post like any other MR, drafts
  included. End every post (thread or note) with:
  `\n\n_Note: this review was generated by an unbiased model, not by me
  personally, so it can be challenged and should not be blindly
  followed._` Posts on others' MRs never carry it.
- **Paired MRs**: a rename, switch or removal must have its other side.
  Grep every consumer of the old name (code, tests, docs tables, infra
  pins) and name the MR that carries the other side, with the merge
  order, in the finding or the report.
- **Blocked post**: record `unposted`, return the full thread text and
  anchor (path, line, base/start/head SHA). The orchestrator asks the user
  to allow the post once or post it by hand. Once the user decides, a
  posted finding becomes an `open` thread, and `unposted` is removed
  either way.
- **State**:
  ```json
  {
    "reviewed_head": "<sha>",
    "reviewed_base": "<sha>",
    "threads": { "<discussion_id>": "open | reported" },
    "ready": true,
    "clean_note": "<note id, when one was posted>",
    "unposted": "<only when a finding could not be posted>"
  }
  ```
- **Return**: per MR, link, title, author, findings with file:line and
  discussion id, ready yes/no, anything blocked.

## Verify and readiness

- New findings during verify are posted as new threads, tracked `open`.
- Existing threads: never reply, resolve or reopen. Report disagreement;
  if the user says yes, reply on that discussion
  (`.../discussions/<id>/notes`) and give the note link
  (`<mr_url>#note_<note_id>`).
- Check the code even when a thread was resolved with no reply. Verify
  fixes that came from our own suggestion. Pushback holds if it is an
  editorial choice, an exception declared in the issue, or a linked
  follow-up issue that exists and is open.
- Not ready while any of our threads is open, even non-blocking.
  Unposted non-blocking nits do not block.
- A skipped push pipeline on the head means CI is unconfirmed; ready
  needs a passing push pipeline on the final head.
- For provider-backed config (Cloudflare, AWS, GitLab), check provider
  limits and the post-merge apply, not only syntax.

## Reporting

Approvals only. Every report has at most these parts, and drops a part
that is empty:

1. **Ready for approval**: markdown links (`[!iid](url)`), one short
   clause each. Hide MRs the user approved.
2. **Blockers on the user's MRs**: open findings, MR-caused job failures
   with the cause and the fix, merge-order constraints.
3. One line for what happened: new reviews posted, jobs retried, MRs
   merged or closed, drafts deferred.

No "waiting on authors" or "fixed in code" lists, no optional "your
call" offers: do what matters, drop the rest, and ask only for real user
decisions. Use markdown links for every `#iid` and `!iid`. No em dashes.

Once, recommend the user narrow hooks to block running `aws`,
`terraform` and `sops` rather than the substring. Never change hook
config.

## Do not

- Retry a job the MR broke, reply to threads or open issues without the
  user's yes.
- Re-review an MR whose head moved by a pure rebase.
- Repeat findings the user already dropped.
- Review drafts by others.
