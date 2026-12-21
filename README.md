# omp-tern-skills

omp skills that give [Tern](https://stencil.so) the thread workflow of [T3 Code](https://github.com/pingdotgg/t3code):
one agent conversation per task, optionally in its own git worktree, with live status, forks, model
fan-out, PR links and settle/archive. A thread is an omp session running in its own Tern agent block (a
tab or pane), managed by `skills/threads/bin/thread`; you drive it with `/skill:threads …` and agents drive
it from bash.

Nothing is patched or kept running in the background: `thread` uses omp's CLI (`--session-id`, `--fork`,
`--resume`, `omp worktree add`), Tern's CLI (`tern new tab`, `split`, `send`, `inspect`) and git. Tern
draws each thread as an omp chat, so its "needs you" cards, notifications, Notification Center and
**Copy link to chat** work for threads as for any omp block. What `thread` adds lives in its registry:
the thread list, settle/archive/pin, fan-out groups and PR links. omp and Tern do not see those states.

| Skill | For |
| --- | --- |
| `threads` | The `thread` command and its user-facing workflow. |
| `tern` | Driving Tern from omp's bash tool: commands, safety rules, manual fork. |
| `thread-delegate` | How agents hand work to visible threads instead of `task` subagents. |

## Install

```bash
git clone git@github.com:yys-yss/omp-tern-skills.git
cd omp-tern-skills
./install.sh            # symlinks skills/<name> into ~/.omp/agent/skills/<name>
omp skill list --json | jq -r '.skills[].name'   # threads, tern, thread-delegate
```

Needs bash 4+, `jq`, `git`, `omp`, `tern` (run omp inside a Tern pane); `gh` for `pr` and `sweep`.

`/skill:threads …` needs `skills.enableSkillCommands` (on by default; check with
`omp config get skills.enableSkillCommands`). Without it, ask the agent in prose ("start a thread that …").

## Commands

From omp: `/skill:threads ls`. From omp's bash tool: `skill://threads/bin/thread ls`. Anywhere else:
`~/.omp/agent/skills/threads/bin/thread ls`.

| Command | |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | Start a thread in a new tab (`--split`: pane beside the caller). `PROMPT` `-` reads stdin. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age; pinned, needs input, working, idle, rest. |
| `read ID [--last N]` / `last ID` | Conversation on the active branch / final assistant text. |
| `send ID [--queue] TEXT` | Steer (Enter) or queue (Ctrl+Q); reopens a closed thread with TEXT. |
| `wait ID… [--any] [--timeout S]` | Exit 0 idle, 2 needs input, 3 failed/interrupted, 4 closed/exited, 124 timeout. |
| `stop ID` / `focus ID` | Interrupt the turn / bring its block forward. |
| `fork ID [--worktree] [--model M] [PROMPT]` | New thread from a copy of the session, parent recorded. |
| `settle ID` / `reopen ID` | Close the block, keep session + worktree / resume it in a new tab. |
| `archive ID [--delete-worktree] [--force]` | Hide; remove the worktree (refuses uncommitted changes without `--force`) and the branch if merged. |
| `diff ID [--stat]` | Changes since the thread's base commit, untracked files included. |
| `fanout --models a,b,c [new opts] PROMPT` | One worktree + thread per model, shared group id. |
| `pr ID [--create]` | The branch's PR; `--create` pushes and runs `gh pr create --fill`. |
| `sweep [--apply]` | Settle threads whose PR merged/closed or idle > 7 days (dry run without `--apply`). |
| `pin ID` / `unpin ID` | Keep at the top of `ls` and out of `sweep`. |

IDs are omp session ids; any unique prefix works. The registry is `~/.omp/agent/threads/<id>.json`.

Worktrees come from `omp worktree add`, in `~/.omp/worktrees/<repo>/<slug>` on branch `thread/<slug>`.
On a copy-on-write filesystem (btrfs, APFS) omp clones the checkout including ignored files
(`node_modules`, build caches, `.env`), so a worktree is ready to build at once; elsewhere it is a plain
checkout. Uncommitted changes are not carried. They are not omp-managed worktrees, so
`omp worktree clear` leaves them alone; `thread archive --delete-worktree` removes them.

## T3 Code terms in omp and Tern

| T3 Code | omp / Tern native | `thread` |
| --- | --- | --- |
| Thread | omp session in a Tern agent block | `new` |
| Project | repo or working directory; omp groups sessions by directory, worktrees by repo | `--cwd` |
| Scratch thread (no project) | omp started in `~` switches to a temp directory | — |
| New worktree | `omp worktree add`; `/wt` moves the current session into one | `new --worktree` |
| Sidebar | Tern Notification Center (needs you, working now), omp `/resume` picker | `ls` |
| Working / needs-input status | Tern's per-block working flag and "needs you" cards | `ls`, `wait` |
| Composer: send / queue / stop | omp Enter (steer) / Ctrl+Q or Ctrl+Enter (follow-up) / Esc | `send`, `send --queue`, `stop` |
| Fork | omp `/fork`, `/fork tab\|pane` (Tern opens it), `omp --fork` | `fork` (records the parent) |
| Side chat (`/side`, `/btw`) | omp `/btw` | — |
| Subagents, lineage panel | omp `task` subagents | — (see `thread-delegate`) |
| Same prompt, several models | — | `fanout --models …` |
| Diff panel | Tern's +/− review of a run's edits | `diff` (everything since the base commit) |
| PR link / create | omp status line `pr` segment; `gh` | `pr [--create]` |
| Copy thread link | Tern **Copy link to chat** (`tern://omp?…`, resumes a closed block) | — |
| Pop out a thread | move the pane to another tab or window | `--split` or a tab |
| Settle / un-settle | — (closing a block keeps the session) | `settle` / `reopen` |
| Archive, pin, thread groups | — | `archive`, `pin`, `--group` |
| Automatic settlement | — | `sweep` on demand, never in the background |
| Snooze | — (closest: put off a Tern "needs you" card) | not provided |
| Claude / Codex providers | Tern ACP chats | every thread is omp; `--model` picks the model |

## How status works

`thread` reads the tail of the omp session file
(`~/.omp/agent/sessions/<cwd>/<ts>_<id>.jsonl`): an open `tool_approval_requested` or unanswered `ask`
call means needs input; otherwise the last message decides (assistant `stop` idle, `error` failed,
`aborted` interrupted, `toolUse`/user/tool result working). `tern inspect --json` says whether the block
still runs the session. After `send`, a thread counts as working until a user message newer than the send
appears, so `wait` does not return on the previous turn.
