---
name: threads
description: T3 Code-style threads for omp in Tern. A thread is an omp session running in its own Tern agent block (tab or pane), optionally in its own worktree, tracked with live status (working / needs input / idle / settled), forks with lineage, multi-model fan-out, PR linking, settle/archive. Use when the user asks for a thread, a parallel task they want to watch, a task in a separate worktree, a fork of a session into a new tab, comparing models on the same prompt, or to list/check/steer/settle their threads.
---

# Threads

A **thread** is an omp session running in its own Tern agent block. Tern draws it as any omp chat, so its
"needs you" cards, notifications and Notification Center cover threads too. `thread` adds what neither
omp nor Tern keeps: the list, worktree per session, settle/archive/pin, fan-out groups, PR links.

The script is `bin/thread` in this skill's directory: from the bash tool run it as
`skill://threads/bin/thread`, or through the skill directory printed with this skill
(`<skill dir>/bin/thread`). Below, `thread` means that path.

Requires: running inside Tern (`TERN_PANE` set; check `tern --help` works), `jq`, `git`, `omp`; `gh` for
`pr`/`sweep`.

## When invoked as `/skill:threads ARGS`

Treat ARGS as a `thread` command line and run it (`/skill:threads ls` → `thread ls`;
`/skill:threads new --worktree "fix flaky auth test"` → `thread new --worktree "fix flaky auth test"`).
A bare request in prose ("start a thread that …") maps to `thread new`. With no ARGS, run `thread ls`.

After every action, tell the user the thread id prefix (8 chars) and where it opened (new tab / split
beside this pane, block id, worktree path and branch). Do not `focus` a thread unless asked.

## Commands

| Command | What it does |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | Start a session in a new agent block. Default: current checkout, new Tern tab. `--worktree`: `omp worktree add` makes branch `thread/<slug>` in `~/.omp/worktrees/<repo>/<slug>` from `--base` (default: current branch). `--split`: pane right of the caller. `PROMPT` `-` reads stdin; put `--` before a prompt that starts with `-`. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age. Order: pinned, needs input, working, idle, rest. `--all` includes archived. |
| `read ID [--last N]` | Session transcript on the active branch (user, assistant text, tool calls by intent, failed tools). |
| `last ID` | Final assistant text. |
| `send ID [--queue] TEXT` | Steer the running turn (omp's Enter) or queue a follow-up (Ctrl+Q). A closed or settled thread is resumed with TEXT as its next message. Refuses while the session waits for an approval or an answer. |
| `wait ID… [--any] [--timeout S]` | Block until idle/needs input/failed/closed. Exit 0 idle, 2 needs input, 3 failed or interrupted, 4 closed/exited/settled, 124 timeout. Prints `<id> <status>` per thread. |
| `stop ID` | Interrupt the running turn (omp's Esc). |
| `focus ID` | Bring its block forward (`tern focus`). |
| `fork ID [--worktree [--branch B]] [--model M] [--thinking L] [--split] [--title T] [PROMPT]` | `omp --fork` into a new agent block; records the parent. `--worktree` branches from the parent's branch (committed state only). |
| `settle ID` | Close the block; keep session and worktree. |
| `reopen ID [--split]` | `omp --resume` the session in a new tab. |
| `archive ID [--delete-worktree] [--force]` | Close and hide. `--delete-worktree` refuses uncommitted changes unless `--force`; deletes the branch only if merged into its base (or its PR merged). |
| `diff ID [--stat]` | Changes since the thread's base commit: committed, uncommitted and untracked. |
| `fanout --models a,b,c [new options] PROMPT` | One worktree + session per model, shared group id (`ls --group`). |
| `pr ID [--create]` | Find the branch's PR (`gh pr list --head`); `--create` pushes the branch and runs `gh pr create --fill`. Only create when the user asks. |
| `sweep [--apply]` | Plan to settle threads whose PR merged/closed or idle more than 7 days (pinned, working and needs-input threads are skipped); `--apply` settles them. |
| `pin ID` / `unpin ID` | Keep a thread at the top of `ls` and out of `sweep`. |

IDs are omp session ids; any unique prefix works.

Statuses: `starting` (omp has not written the session yet), `working`, `needs_input` (a tool approval or an
`ask` question is open: only the user answers it, in the block or on Tern's card), `idle`, `failed`
(model/API error), `interrupted`, `closed` (block gone, not settled), `exited` (block's program ended and
the block stayed open), `settled`, `archived`.

## T3 Code terms here

| T3 Code | omp / Tern | `thread` |
| --- | --- | --- |
| Thread | omp session in a Tern agent block | `new` |
| Project | repo or working directory (`/resume` groups worktrees of a repo) | `--cwd` |
| New worktree | `omp worktree add`, `/wt` (moves the current session) | `new --worktree` |
| Sidebar | Tern Notification Center, omp `/resume` | `ls` |
| Working / needs input dots | Tern's working flag, "needs you" cards | `ls`, `wait` |
| Send / queue / stop | omp Enter / Ctrl+Q / Esc | `send`, `send --queue`, `stop` |
| Fork | omp `/fork tab`, `omp --fork` | `fork` (with lineage) |
| Side chat | omp `/btw` | — |
| Subagents | omp `task` | — (see `thread-delegate`) |
| Multi-model | — | `fanout` |
| Diff panel | Tern's +/− edit review of a run | `diff` (since the base commit) |
| PR link | omp status line `pr` segment | `pr` |
| Copy thread link | Tern **Copy link to chat** (`tern://omp?…`) | — |
| Settle / archive / pin / groups / auto-settle | — | `settle`, `archive`, `pin`, `--group`, `sweep` |
| Snooze | — | not provided |

## Examples

```bash
thread new --worktree "fix the flaky auth test"
thread new --split --model opus --title "API review" "review src/api for error handling gaps"
thread fanout --models opus,gpt-5.2 --title "parser rewrite" - <<'EOF'
Rewrite src/parse.ts as a recursive-descent parser. Keep the public API.
EOF
thread wait 3f2a --timeout 900; thread last 3f2a
thread diff 3f2a --stat
thread send 3f2a "also cover the empty-input case"
thread settle 3f2a
```

## Notes

- Registry: `~/.omp/agent/threads/<id>.json`. Sessions stay in `~/.omp/agent/sessions`, so `/resume`
  lists worktree threads too (`session.worktreeScope: repo`).
- Worktrees come from `omp worktree add`: on a copy-on-write filesystem (btrfs, APFS) it clones the
  checkout including ignored files (`node_modules`, build caches, `.env`); elsewhere a plain checkout.
  Uncommitted changes are not carried. Git's `post-checkout` hook runs either way.
- Each session opens with `omp --session-id <id>` (or `--fork`/`--resume`) through `thread _exec`, never by
  putting the prompt on Tern's command line, so quotes, `$` and newlines in prompts are passed verbatim.
- Do not run two omp processes on one session: omp moves a session that another process opens to a new
  id. `thread` reuses a block that already runs the session (and follows such moves, including blocks Tern
  reopens after a restart) instead of opening another.
- If the user typed a draft into a thread's composer, `send` appends to it; prefer `send` on threads the
  user is not typing in.
