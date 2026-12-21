---
name: sessions
description: Run omp sessions in their own Tern agent blocks (tabs or panes) and manage them from one place - optionally each in its own worktree, with live status (working / waiting for you / idle / closed), forks with lineage, one session per model for comparison, PR links, close/resume/remove. Use when the user asks for a parallel session they want to watch, a session in a separate worktree, a fork of a session into a new tab, comparing models on the same prompt, or to list/check/steer/close their sessions.
---

# Sessions

Each session here is an omp session running in its own Tern agent block. Tern draws it like any omp chat,
so its "needs you" cards, notifications and Notification Center cover these sessions too. `session` adds
what neither omp nor Tern keeps: one list across blocks, a worktree per session, close/resume/remove,
pins, model groups and PR links.

The script is `bin/session` in this skill's directory: from the bash tool run it as
`skill://sessions/bin/session`, or through the skill directory printed with this skill
(`<skill dir>/bin/session`). Below, `session` means that path.

Requires: running inside Tern (`TERN_PANE` set; check `tern --help` works), `jq`, `git`, `omp`; `gh` for
`pr`/`cleanup`.

## When invoked as `/skill:sessions ARGS`

Treat ARGS as a `session` command line and run it (`/skill:sessions ls` → `session ls`;
`/skill:sessions new --worktree "fix flaky auth test"` → `session new --worktree "fix flaky auth test"`).
A request in prose ("start a session that …", "open a tab that works on …") maps to `session new`.
With no ARGS, run `session ls`.

After every action, tell the user the session id prefix (8 chars) and where it opened (new tab / split
beside this pane, block id, worktree path and branch). Do not `focus` a session unless asked.

## Commands

| Command | What it does |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M \| --models a,b,c] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | `omp --session-id` in a new agent block. Default: current checkout, new Tern tab. `--worktree`: `omp worktree add` makes branch `omp/<slug>` in `~/.omp/worktrees/<repo>/<slug>` from `--base` (default: current branch). `--models`: one worktree + session per model, sharing a group id. `--split`: pane right of the caller. `PROMPT` `-` reads stdin; put `--` before a prompt that starts with `-`. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age. Order: pinned, waiting, working, idle, rest. `--all` includes removed sessions. |
| `read ID [--last N]` | Transcript on the active branch (user, assistant text, tool calls by intent, failed tools). |
| `last ID` | Final assistant text. |
| `send ID [--follow-up] TEXT` | Steer the running turn (omp's Enter) or queue a follow-up (Ctrl+Q). A closed session is resumed with TEXT as its next message. Refuses while the session waits for an approval or an answer. |
| `wait ID… [--any] [--timeout S]` | Block until idle/waiting/failed/closed. Exit 0 idle, 2 waiting for you, 3 failed or interrupted, 4 closed/exited/removed, 124 timeout. Prints `<id> <status>` per session. |
| `stop ID` | Interrupt the running turn (omp's Esc). |
| `focus ID` | Bring its block forward (`tern focus`). |
| `fork ID [--worktree [--branch B]] [--model M] [--thinking L] [--split] [--title T] [PROMPT]` | `omp --fork` into a new agent block; records the parent. `--worktree` branches from the parent's branch (committed state only). |
| `close ID` | Close the block; keep session and worktree. |
| `resume ID [--split]` | `omp --resume` in a new tab. |
| `remove ID [--delete-worktree] [--force]` | Close and drop from `ls` (the session file stays). `--delete-worktree` refuses uncommitted changes unless `--force`; deletes the branch only if merged into its base (or its PR merged). |
| `diff ID [--stat]` | Changes since the session's base commit: committed, uncommitted and untracked. |
| `pr ID [--create]` | Find the branch's PR (`gh pr list --head`); `--create` pushes the branch and runs `gh pr create --fill`. Only create when the user asks. |
| `cleanup [--apply]` | List sessions to close: PR merged/closed or idle more than 7 days (pinned, working and waiting sessions are skipped); `--apply` closes them. |
| `pin ID` / `unpin ID` | Keep a session at the top of `ls` and out of `cleanup`. |

IDs are omp session ids; any unique prefix works.

Statuses: `starting` (omp has not written the session yet), `working`, `waiting` (a tool approval or an
`ask` question is open: only the user answers it, in the block or on Tern's card), `idle`, `failed`
(model/API error), `interrupted`, `closed` (block closed; session kept), `exited` (omp ended and the block
stayed open), `removed`.

## Native equivalents

| Need | omp / Tern | `session` |
| --- | --- | --- |
| Worktree for the current session | omp `/wt` | — |
| Worktree for a new session | `omp worktree add` | `new --worktree` |
| Sessions that wait for you | Tern "needs you" cards, Notification Center | `ls`, `wait` |
| Steer / follow up / stop | omp Enter / Ctrl+Q / Esc | `send`, `send --follow-up`, `stop` |
| Fork into a tab | omp `/fork tab`, `omp --fork` | `fork` (records the parent) |
| Side question | omp `/btw` | — |
| Edits of one run | Tern's +/− review | `diff` (since the base commit) |
| PR of the branch | omp status line `pr` segment | `pr` |
| Link to a session | Tern **Copy link to chat** | — |
| Find old sessions | omp `/resume` | `ls --all` |

## Examples

```bash
session new --worktree "fix the flaky auth test"
session new --split --model opus --title "API review" "review src/api for error handling gaps"
session new --models opus,gpt-5.2 --title "parser rewrite" - <<'EOF'
Rewrite src/parse.ts as a recursive-descent parser. Keep the public API.
EOF
session wait 3f2a --timeout 900; session last 3f2a
session diff 3f2a --stat
session send 3f2a "also cover the empty-input case"
session close 3f2a
```

## Notes

- Registry: `~/.omp/agent/tern-sessions/<id>.json`. The sessions themselves stay in
  `~/.omp/agent/sessions`, so `/resume` lists worktree sessions too (`session.worktreeScope: repo`).
- Worktrees come from `omp worktree add`: on a copy-on-write filesystem (btrfs, APFS) it clones the
  checkout including ignored files (`node_modules`, build caches, `.env`); elsewhere a plain checkout.
  Uncommitted changes are not carried. Git's `post-checkout` hook runs either way.
- Each session opens with `omp --session-id <id>` (or `--fork`/`--resume`) through `session _exec`, never
  by putting the prompt on Tern's command line, so quotes, `$` and newlines in prompts are passed verbatim.
- Do not run two omp processes on one session: omp moves a session that another process opens to a new
  id. `session` reuses a block that already runs the session (and follows such moves, including blocks
  Tern reopens after a restart) instead of opening another.
- If the user typed a draft into a session's composer, `send` appends to it; prefer `send` on sessions the
  user is not typing in.
