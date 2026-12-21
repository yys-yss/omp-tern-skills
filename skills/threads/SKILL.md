---
name: threads
description: T3 Code-style threads for omp in Tern. A thread is one omp session in its own Tern tab or pane, optionally in its own git worktree, tracked with live status (working / needs input / idle / settled), forks with lineage, multi-model fan-out, PR linking, settle/archive. Use when the user asks for a thread, a parallel task they want to watch, a task in a separate worktree, a fork of a conversation into a new tab, comparing models on the same prompt, or to list/check/steer/settle their threads.
---

# Threads

`thread` drives omp sessions that run in visible Tern blocks. The script is `bin/thread` in this skill's
directory: from the bash tool run it as `skill://threads/bin/thread`, or through the skill directory
printed with this skill (`<skill dir>/bin/thread`). Below, `thread` means that path.

Requires: running inside Tern (`TERN_PANE` set; check `tern --help` works), `jq`, `git`; `gh` for `pr`/`sweep`.

## When invoked as `/skill:threads ARGS`

Treat ARGS as a `thread` command line and run it (`/skill:threads ls` → `thread ls`;
`/skill:threads new --worktree "fix flaky auth test"` → `thread new --worktree "fix flaky auth test"`).
A bare request in prose ("start a thread that …") maps to `thread new`. With no ARGS, run `thread ls`.

After every action, tell the user the thread id prefix (8 chars) and where it opened (new tab / split
beside this pane, block id, worktree path and branch). Do not `focus` a thread unless asked.

## Commands

| Command | What it does |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | Start a thread. Default: current checkout, new Tern tab. `--worktree`: new branch `thread/<slug>` in `~/.omp/worktrees/<repo>/<slug>` from `--base` (default: current branch). `--split`: pane right of the caller. `PROMPT` `-` reads stdin; put `--` before a prompt that starts with `-`. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age. Order: pinned, needs input, working, idle, rest. `--all` includes archived. |
| `read ID [--last N]` | Conversation on the active branch (user, assistant text, tool calls by intent, failed tools). |
| `last ID` | Final assistant text. |
| `send ID [--queue] TEXT` | Steer the running turn (Enter) or queue a follow-up (Ctrl+Q). A closed or settled thread is reopened with TEXT as its next message. Refuses while the thread waits for an approval or an answer. |
| `wait ID… [--any] [--timeout S]` | Block until idle/needs input/failed/closed. Exit 0 idle, 2 needs input, 3 failed or interrupted, 4 closed/exited/settled, 124 timeout. Prints `<id> <status>` per thread. |
| `stop ID` | Interrupt the running turn (Escape). |
| `focus ID` | Bring its block forward. |
| `fork ID [--worktree [--branch B]] [--model M] [--thinking L] [--split] [--title T] [PROMPT]` | New thread from a copy of the session; records the parent. `--worktree` branches from the parent's branch (committed state only). |
| `settle ID` | Close the block; keep session and worktree. |
| `reopen ID [--split]` | Resume a settled/closed thread in a new tab. |
| `archive ID [--delete-worktree] [--force]` | Close and hide. `--delete-worktree` refuses uncommitted changes unless `--force`; deletes the branch only if merged into its base (or its PR merged). |
| `diff ID [--stat]` | Changes since the thread's base commit: committed, uncommitted and untracked. |
| `fanout --models a,b,c [new options] PROMPT` | One worktree + thread per model, shared group id (`ls --group`). |
| `pr ID [--create]` | Find the branch's PR (`gh pr list --head`); `--create` pushes the branch and runs `gh pr create --fill`. Only create when the user asks. |
| `sweep [--apply]` | Plan to settle threads whose PR merged/closed or idle more than 7 days (pinned, working and needs-input threads are skipped); `--apply` settles them. |
| `pin ID` / `unpin ID` | Keep a thread at the top of `ls` and out of `sweep`. |

IDs are omp session ids; any unique prefix works.

Statuses: `starting` (omp has not written the session yet), `working`, `needs_input` (a tool approval or an
`ask` question is open: only the user answers it, in the block), `idle`, `failed` (model/API error),
`interrupted`, `closed` (block gone, not settled), `exited` (block's program ended and the block stayed open),
`settled`, `archived`.

## T3 Code → here

| T3 Code | omp + Tern |
| --- | --- |
| New thread | `thread new PROMPT` (tab) or `--split` (pane) |
| New worktree thread | `thread new --worktree [--branch B] [--base REF] PROMPT` |
| Sidebar with status | `thread ls` |
| Open a thread | `thread focus ID` |
| Steer / queue a message | `thread send ID TEXT` / `thread send ID --queue TEXT` |
| Stop | `thread stop ID` |
| Fork with lineage | `thread fork ID [--worktree] [PROMPT]` |
| Same prompt on several models | `thread fanout --models a,b PROMPT` |
| Diff panel | `thread diff ID` |
| PR link / create PR | `thread pr ID` / `thread pr ID --create` |
| Settle / snooze, archive | `thread settle ID`, `thread reopen ID`, `thread archive ID [--delete-worktree]` |
| Pin | `thread pin ID` |
| Clean up finished threads | `thread sweep` then `thread sweep --apply` |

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

- Registry: `~/.omp/agent/threads/<id>.json`. Sessions stay in `~/.omp/agent/sessions`; omp's `/resume`
  lists worktree threads too (`session.worktreeScope: repo`).
- Each thread opens with `omp --session-id <id>` (or `--fork`/`--resume`) through `thread _exec`, never by
  putting the prompt on Tern's command line, so quotes, `$` and newlines in prompts are passed verbatim.
- Do not run two omp processes on one thread: omp moves a session that another process opens to a new id.
  `thread` reuses a block that already runs the session (and follows such moves) instead of opening another.
- If the user typed a draft into a thread's composer, `send` appends to it; prefer `send` on threads the
  user is not typing in.
