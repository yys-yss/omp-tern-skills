# omp-tern-skills

omp skills for running several omp agents side by side in [Tern](https://stencil.so): each agent in its
own Tern agent block (a tab or pane), optionally in its own worktree, with one list showing which are
working, waiting for you or idle, plus forks with lineage, one agent per model for comparison, PR links
and close/resume/remove. `skills/agents/bin/agent` manages them; you drive it with `/skill:agents …` and
agents drive it from bash.

Terms: an **agent** here is omp running in its own Tern agent block (Tern's name for a block running a
coding agent). It is not an omp `task` subagent, and not a Tern session (Tern's top level: session → tabs
→ blocks). Each agent is one omp session; its id is that session's id.

Nothing is patched or kept running in the background: `agent` uses omp's CLI (`--session-id`, `--fork`,
`--resume`, `omp worktree add`), Tern's CLI (`tern new tab`, `split`, `send`, `inspect`) and git. Tern
draws each agent as an omp chat, so its "needs you" cards, notifications, Notification Center and
**Copy link to chat** work for them as for any omp block. What `agent` adds lives in its registry: the
list across blocks, closed/removed/pinned state, model groups and PR links. omp and Tern do not see those.

| Skill | For |
| --- | --- |
| `agents` | The `agent` command and its user-facing workflow. |
| `tern` | Driving Tern from omp's bash tool: commands, safety rules, forking into a block. |
| `agent-delegate` | How an agent hands work to agents in their own blocks instead of `task` subagents. |

## Install

```bash
git clone https://github.com/yys-yss/omp-tern-skills.git
cd omp-tern-skills
./install.sh            # symlinks skills/<name> into ~/.omp/agent/skills/<name>
omp skill list --json | jq -r '.skills[].name'   # agents, tern, agent-delegate
```

`install.sh` is safe to rerun and drops links to skills this repo no longer has.

Needs bash 4+, `jq`, `git`, `omp`, `tern` (run omp inside a Tern pane); `gh` for `pr` and `cleanup`.

`/skill:agents …` needs `skills.enableSkillCommands` (on by default; check with
`omp config get skills.enableSkillCommands`). Without it, ask in prose ("start an agent that …").

## Commands

From omp: `/skill:agents ls`. From omp's bash tool: `skill://agents/bin/agent ls`. Anywhere else:
`~/.omp/agent/skills/agents/bin/agent ls`.

| Command | |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M \| --models a,b,c] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | Start omp in a new tab (`--split`: pane beside the caller); `--models` starts one worktree + agent per model. `PROMPT` `-` reads stdin. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age; pinned, waiting, working, idle, rest. |
| `read ID [--last N]` / `last ID` | Transcript on the active branch / final assistant text. |
| `send ID [--follow-up] TEXT` | Steer (Enter) or follow up (Ctrl+Q); resumes a closed agent with TEXT. |
| `wait ID… [--any] [--timeout S]` | Exit 0 idle, 2 waiting for you, 3 failed/interrupted, 4 closed/exited/removed, 124 timeout. |
| `stop ID` / `focus ID` | Interrupt the turn / bring its block forward. |
| `fork ID [--worktree] [--model M] [PROMPT]` | `omp --fork` into a new block, parent recorded. |
| `close ID` / `resume ID` | Close the block, keep the omp session + worktree / `omp --resume` it in a new tab. |
| `remove ID [--delete-worktree] [--force]` | Close and drop from `ls`; delete the worktree (refuses uncommitted changes without `--force`) and the branch if merged. |
| `diff ID [--stat]` | Changes since the agent's base commit, untracked files included. |
| `pr ID [--create]` | The branch's PR; `--create` pushes and runs `gh pr create --fill`. |
| `cleanup [--apply]` | Close agents whose PR merged/closed or idle > 7 days (dry run without `--apply`). |
| `pin ID` / `unpin ID` | Keep at the top of `ls` and out of `cleanup`. |

IDs are the agents' omp session ids; any unique prefix works. The registry is
`~/.omp/agent/tern-agents/<id>.json`.

Worktrees come from `omp worktree add`, in `~/.omp/worktrees/<repo>/<slug>` on branch `omp/<slug>`. On a
copy-on-write filesystem (btrfs, APFS) omp clones the checkout including ignored files (`node_modules`,
build caches, `.env`), so a worktree is ready to build at once; elsewhere it is a plain checkout.
Uncommitted changes are not carried. They are not omp-managed worktrees, so `omp worktree clear` leaves
them alone; `agent remove --delete-worktree` removes them.

## Native equivalents

| Need | omp / Tern | `agent` |
| --- | --- | --- |
| Worktree for the current conversation | omp `/wt` | — |
| Worktree for a new agent | `omp worktree add` | `new --worktree` |
| See what waits for you | Tern "needs you" cards, Notification Center | `ls`, `wait` |
| Steer / follow up / stop | omp Enter / Ctrl+Q or Ctrl+Enter / Esc | `send`, `send --follow-up`, `stop` |
| Fork | omp `/fork`, `/fork tab\|pane` (Tern opens it), `omp --fork` | `fork` (records the parent) |
| Side question | omp `/btw` | — |
| Subagents | omp `task` | — (see `agent-delegate`) |
| Edits of one run | Tern's +/− review | `diff` (everything since the base commit) |
| PR of the branch | omp status line `pr` segment; `gh` | `pr [--create]` |
| Link to an agent's chat | Tern **Copy link to chat** (`tern://omp?…`, resumes a closed block) | — |
| Find old conversations | omp `/resume` | `ls --all` |

## Coming from T3 Code

| T3 Code | Here |
| --- | --- |
| Thread | agent (omp in its own Tern agent block) |
| Project | working directory / repo (`--cwd`) |
| New worktree thread | `agent new --worktree` |
| Thread sidebar | `agent ls`, Tern Notification Center |
| Needs input | `waiting` |
| Queue a message | `agent send --follow-up` |
| Same prompt, multiple models | `agent new --models a,b` |
| Thread group | `--group` (shared by `--models` and forks) |
| Settle / un-settle | `agent close` / `agent resume` |
| Archive | `agent remove` |
| Automatic settlement | `agent cleanup` (on demand, never in the background) |
| Pin | `agent pin` |
| Side chat | omp `/btw` |
| Copy thread link | Tern **Copy link to chat** |
| Snooze | not provided |

## How status works

`agent` reads the tail of the agent's omp session file
(`~/.omp/agent/sessions/<cwd>/<ts>_<id>.jsonl`): an open `tool_approval_requested` or unanswered `ask`
call means waiting; otherwise the last message decides (assistant `stop` idle, `error` failed,
`aborted` interrupted, `toolUse`/user/tool result working). `tern inspect --json` says whether the block
still runs that session. After `send`, an agent counts as working until a user message newer than the
send appears, so `wait` does not return on the previous turn.
