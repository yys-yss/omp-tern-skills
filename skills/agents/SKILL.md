---
name: agents
description: Start omp agents in their own Tern agent blocks (tabs or panes) and manage them from one place - optionally each in its own worktree, with live status (working / waiting for you / idle / closed), forks with lineage, one agent per model for comparison, PR links, close/resume/remove. Use when the user asks for a parallel agent they want to watch, an agent in a separate worktree, a fork of this conversation into a new tab, comparing models on the same prompt, or to list/check/steer/close their agents. Not for task subagents.
---

# Agents

An **agent** here is omp running in its own Tern agent block: one omp session, one block. Tern draws it
like any omp chat, so its "needs you" cards, notifications and Notification Center cover these agents
too. `agent` adds what neither omp nor Tern keeps: one list across blocks, a worktree per agent,
close/resume/remove, pins, model groups and PR links.

Not to be confused with omp's `task` subagents (internal, return results to the calling agent) or a Tern
session (the top level holding tabs).

The script is `bin/agent` in this skill's directory: from the bash tool run it as
`skill://agents/bin/agent`, or through the skill directory printed with this skill
(`<skill dir>/bin/agent`). Below, `agent` means that path.

Requires: running inside Tern (`TERN_PANE` set; check `tern --help` works), `jq`, `git`, `omp`; `gh` for
`pr`/`cleanup`.

## When invoked as `/skill:agents ARGS`

Treat ARGS as an `agent` command line and run it (`/skill:agents ls` → `agent ls`;
`/skill:agents new --worktree "fix flaky auth test"` → `agent new --worktree "fix flaky auth test"`).
A request in prose ("start an agent that …", "open a tab that works on …") maps to `agent new`.
With no ARGS, run `agent ls`.

After every action, tell the user the agent id prefix (8 chars) and where it opened (new tab / split
beside this pane, block id, worktree path and branch). Do not `focus` an agent unless asked.

## Commands

| Command | What it does |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M \| --models a,b,c] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | `omp --session-id` in a new agent block. Default: current checkout, new Tern tab. `--worktree`: `omp worktree add` makes branch `omp/<slug>` in `~/.omp/worktrees/<repo>/<slug>` from `--base` (default: current branch). `--models`: one worktree + agent per model, sharing a group id. `--split`: pane right of the caller. `PROMPT` `-` reads stdin; put `--` before a prompt that starts with `-`. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age. Order: pinned, waiting, working, idle, rest. `--all` includes removed agents. |
| `read ID [--last N]` | Transcript on the active branch (user, assistant text, tool calls by intent, failed tools). |
| `last ID` | Final assistant text. |
| `send ID [--follow-up] TEXT` | Steer the running turn (omp's Enter) or queue a follow-up (Ctrl+Q). A closed agent is resumed with TEXT as its next message. Refuses while the agent waits for an approval or an answer. |
| `wait ID… [--any] [--timeout S]` | Block until idle/waiting/failed/closed. Exit 0 idle, 2 waiting for you, 3 failed or interrupted, 4 closed/exited/removed, 124 timeout. Prints `<id> <status>` per agent. |
| `stop ID` | Interrupt the running turn (omp's Esc). |
| `focus ID` | Bring its block forward (`tern focus`). |
| `fork ID [--worktree [--branch B]] [--model M] [--thinking L] [--split] [--title T] [PROMPT]` | `omp --fork` into a new agent block; records the parent. `--worktree` branches from the parent's branch (committed state only). |
| `close ID` | Close the block; keep the omp session and worktree. |
| `resume ID [--split]` | `omp --resume` in a new tab. |
| `remove ID [--delete-worktree] [--force]` | Close and drop from `ls` (the omp session file stays). `--delete-worktree` refuses uncommitted changes unless `--force`; deletes the branch only if merged into its base (or its PR merged). |
| `diff ID [--stat]` | Changes since the agent's base commit: committed, uncommitted and untracked. |
| `pr ID [--create]` | Find the branch's PR (`gh pr list --head`); `--create` pushes the branch and runs `gh pr create --fill`. Only create when the user asks. |
| `cleanup [--apply]` | List agents to close: PR merged/closed or idle more than 7 days (pinned, working and waiting agents are skipped); `--apply` closes them. |
| `pin ID` / `unpin ID` | Keep an agent at the top of `ls` and out of `cleanup`. |

IDs are the agents' omp session ids; any unique prefix works.

Statuses: `starting` (omp has not written its session yet), `working`, `waiting` (a tool approval or an
`ask` question is open: only the user answers it, in the block or on Tern's card), `idle`, `failed`
(model/API error), `interrupted`, `closed` (block closed; omp session kept), `exited` (omp ended and the
block stayed open), `removed`.

## Native equivalents

| Need | omp / Tern | `agent` |
| --- | --- | --- |
| Worktree for the current conversation | omp `/wt` | — |
| Worktree for a new agent | `omp worktree add` | `new --worktree` |
| Agents that wait for you | Tern "needs you" cards, Notification Center | `ls`, `wait` |
| Steer / follow up / stop | omp Enter / Ctrl+Q / Esc | `send`, `send --follow-up`, `stop` |
| Fork into a tab | omp `/fork tab`, `omp --fork` | `fork` (records the parent) |
| Side question | omp `/btw` | — |
| Edits of one run | Tern's +/− review | `diff` (since the base commit) |
| PR of the branch | omp status line `pr` segment | `pr` |
| Link to an agent's chat | Tern **Copy link to chat** | — |
| Find old conversations | omp `/resume` | `ls --all` |

## Examples

```bash
agent new --worktree "fix the flaky auth test"
agent new --split --model opus --title "API review" "review src/api for error handling gaps"
agent new --models opus,gpt-5.2 --title "parser rewrite" - <<'EOF'
Rewrite src/parse.ts as a recursive-descent parser. Keep the public API.
EOF
agent wait 3f2a --timeout 900; agent last 3f2a
agent diff 3f2a --stat
agent send 3f2a "also cover the empty-input case"
agent close 3f2a
```

## Notes

- Registry: `~/.omp/agent/tern-agents/<id>.json`. The omp sessions stay in `~/.omp/agent/sessions`, so
  `/resume` lists worktree agents too (`session.worktreeScope: repo`).
- Worktrees come from `omp worktree add`: on a copy-on-write filesystem (btrfs, APFS) it clones the
  checkout including ignored files (`node_modules`, build caches, `.env`); elsewhere a plain checkout.
  Uncommitted changes are not carried. Git's `post-checkout` hook runs either way.
- Each agent starts with `omp --session-id <id>` (or `--fork`/`--resume`) through `agent _exec`, never by
  putting the prompt on Tern's command line, so quotes, `$` and newlines in prompts are passed verbatim.
- Do not run two omp processes on one session: omp moves a session that another process opens to a new
  id. `agent` reuses a block that already runs the session (and follows such moves, including blocks Tern
  reopens after a restart) instead of opening another.
- If the user typed a draft into an agent's composer, `send` appends to it; prefer `send` on agents the
  user is not typing in.
