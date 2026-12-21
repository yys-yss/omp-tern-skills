# omp-tern-skills

omp skills for running several omp sessions side by side in [Tern](https://stencil.so): each session in its
own Tern agent block (a tab or pane), optionally in its own worktree, with one list showing which are
working, waiting for you or idle, plus forks with lineage, one session per model for comparison, PR links
and close/resume/remove. `skills/sessions/bin/session` manages them; you drive it with
`/skill:sessions …` and agents drive it from bash.

Nothing is patched or kept running in the background: `session` uses omp's CLI (`--session-id`,
`--fork`, `--resume`, `omp worktree add`), Tern's CLI (`tern new tab`, `split`, `send`, `inspect`) and git.
Tern draws each session as an omp chat, so its "needs you" cards, notifications, Notification Center and
**Copy link to chat** work for them as for any omp block. What `session` adds lives in its registry: the
list across blocks, closed/removed/pinned state, model groups and PR links. omp and Tern do not see those.

| Skill | For |
| --- | --- |
| `sessions` | The `session` command and its user-facing workflow. |
| `tern` | Driving Tern from omp's bash tool: commands, safety rules, forking into a block. |
| `session-delegate` | How agents hand work to agent-block sessions instead of `task` subagents. |

## Install

```bash
git clone git@github.com:yys-yss/omp-tern-skills.git
cd omp-tern-skills
./install.sh            # symlinks skills/<name> into ~/.omp/agent/skills/<name>
omp skill list --json | jq -r '.skills[].name'   # sessions, tern, session-delegate
```

`install.sh` is safe to rerun and drops links to skills this repo no longer has.

Needs bash 4+, `jq`, `git`, `omp`, `tern` (run omp inside a Tern pane); `gh` for `pr` and `cleanup`.

`/skill:sessions …` needs `skills.enableSkillCommands` (on by default; check with
`omp config get skills.enableSkillCommands`). Without it, ask the agent in prose ("start a session that …").

## Commands

From omp: `/skill:sessions ls`. From omp's bash tool: `skill://sessions/bin/session ls`. Anywhere else:
`~/.omp/agent/skills/sessions/bin/session ls`.

| Command | |
| --- | --- |
| `new [--worktree [--branch B] [--base REF]] [--model M \| --models a,b,c] [--thinking L] [--approval MODE] [--split] [--title T] [--cwd DIR] PROMPT` | Start a session in a new tab (`--split`: pane beside the caller); `--models` starts one worktree + session per model. `PROMPT` `-` reads stdin. |
| `ls [--all] [--group G] [--json]` | Status, title, branch/PR, age; pinned, waiting, working, idle, rest. |
| `read ID [--last N]` / `last ID` | Transcript on the active branch / final assistant text. |
| `send ID [--follow-up] TEXT` | Steer (Enter) or follow up (Ctrl+Q); resumes a closed session with TEXT. |
| `wait ID… [--any] [--timeout S]` | Exit 0 idle, 2 waiting for you, 3 failed/interrupted, 4 closed/exited/removed, 124 timeout. |
| `stop ID` / `focus ID` | Interrupt the turn / bring its block forward. |
| `fork ID [--worktree] [--model M] [PROMPT]` | `omp --fork` into a new block, parent recorded. |
| `close ID` / `resume ID` | Close the block, keep session + worktree / `omp --resume` it in a new tab. |
| `remove ID [--delete-worktree] [--force]` | Close and drop from `ls`; delete the worktree (refuses uncommitted changes without `--force`) and the branch if merged. |
| `diff ID [--stat]` | Changes since the session's base commit, untracked files included. |
| `pr ID [--create]` | The branch's PR; `--create` pushes and runs `gh pr create --fill`. |
| `cleanup [--apply]` | Close sessions whose PR merged/closed or idle > 7 days (dry run without `--apply`). |
| `pin ID` / `unpin ID` | Keep at the top of `ls` and out of `cleanup`. |

IDs are omp session ids; any unique prefix works. The registry is `~/.omp/agent/tern-sessions/<id>.json`.

Worktrees come from `omp worktree add`, in `~/.omp/worktrees/<repo>/<slug>` on branch `omp/<slug>`. On a
copy-on-write filesystem (btrfs, APFS) omp clones the checkout including ignored files (`node_modules`,
build caches, `.env`), so a worktree is ready to build at once; elsewhere it is a plain checkout.
Uncommitted changes are not carried. They are not omp-managed worktrees, so `omp worktree clear` leaves
them alone; `session remove --delete-worktree` removes them.

## Native equivalents

| Need | omp / Tern | `session` |
| --- | --- | --- |
| Worktree for the current session | omp `/wt` | — |
| Worktree for a new session | `omp worktree add` | `new --worktree` |
| See what waits for you | Tern "needs you" cards, Notification Center | `ls`, `wait` |
| Steer / follow up / stop | omp Enter / Ctrl+Q or Ctrl+Enter / Esc | `send`, `send --follow-up`, `stop` |
| Fork | omp `/fork`, `/fork tab\|pane` (Tern opens it), `omp --fork` | `fork` (records the parent) |
| Side question | omp `/btw` | — |
| Subagents | omp `task` | — (see `session-delegate`) |
| Edits of one run | Tern's +/− review | `diff` (everything since the base commit) |
| PR of the branch | omp status line `pr` segment; `gh` | `pr [--create]` |
| Link to a session | Tern **Copy link to chat** (`tern://omp?…`, resumes a closed block) | — |
| Find old sessions | omp `/resume` | `ls --all` |

## Coming from T3 Code

| T3 Code | Here |
| --- | --- |
| Thread | session (omp session in a Tern agent block) |
| Project | working directory / repo (`--cwd`) |
| New worktree thread | `session new --worktree` |
| Thread sidebar | `session ls`, Tern Notification Center |
| Needs input | `waiting` |
| Queue a message | `session send --follow-up` |
| Same prompt, multiple models | `session new --models a,b` |
| Thread group | `--group` (shared by `--models` and forks) |
| Settle / un-settle | `session close` / `session resume` |
| Archive | `session remove` |
| Automatic settlement | `session cleanup` (on demand, never in the background) |
| Pin | `session pin` |
| Side chat | omp `/btw` |
| Copy thread link | Tern **Copy link to chat** |
| Snooze | not provided |

## How status works

`session` reads the tail of the omp session file
(`~/.omp/agent/sessions/<cwd>/<ts>_<id>.jsonl`): an open `tool_approval_requested` or unanswered `ask`
call means waiting; otherwise the last message decides (assistant `stop` idle, `error` failed,
`aborted` interrupted, `toolUse`/user/tool result working). `tern inspect --json` says whether the block
still runs the session. After `send`, a session counts as working until a user message newer than the
send appears, so `wait` does not return on the previous turn.
