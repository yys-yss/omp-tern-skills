# omp-tern-skills

omp skills that give [Tern](https://stencil.so) the thread workflow of [T3 Code](https://github.com/pingdotgg/t3code):
one agent conversation per task, optionally in its own git worktree, with live status, forks, model
fan-out, PR links and settle/archive. A thread is one omp session running in its own Tern tab or pane,
managed by `skills/threads/bin/thread`; you drive it with `/skill:threads …` and agents drive it from bash.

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

Needs bash 4+, `jq`, `git`, `tern` (run omp inside a Tern pane); `gh` for `pr` and `sweep`.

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

IDs are omp session ids; any unique prefix works. Worktrees live in `~/.omp/worktrees/<repo>/<slug>` on
branch `thread/<slug>`; the registry is `~/.omp/agent/threads/<id>.json`.

## T3 Code → omp + Tern

| T3 Code | Here |
| --- | --- |
| Thread | omp session (`--session-id`) in a Tern tab or pane |
| Thread sidebar, status dots | `thread ls`; status read from the session file and Tern's pane list |
| Worktree per thread (opt-in) | `thread new --worktree` |
| Composer: send / queue / stop | `thread send`, `send --queue`, `stop` |
| Fork | `thread fork` (`omp --fork`), parent recorded |
| Multi-model | `thread fanout --models …` |
| Diff view | `thread diff` |
| PR link / create | `thread pr [--create]` (gh) |
| Settle, snooze, archive | `thread settle` / `reopen` / `archive` |
| Pinned threads | `thread pin` |
| Auto-settle | none in the background; `thread sweep` on demand |
| Claude / Codex providers | every thread is omp; `--model` picks the model |

## How status works

`thread` reads the tail of the omp session file
(`~/.omp/agent/sessions/<cwd>/<ts>_<id>.jsonl`): an open `tool_approval_requested` or unanswered `ask`
call means needs input; otherwise the last message decides (assistant `stop` idle, `error` failed,
`aborted` interrupted, `toolUse`/user/tool result working). `tern inspect --json` says whether the block
still runs the session. After `send`, a thread counts as working until a user message newer than the send
appears, so `wait` does not return on the previous turn.
