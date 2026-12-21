---
name: agent-delegate
description: How an agent hands work to other omp agents in their own Tern agent blocks (agent new/wait/last/diff) instead of task subagents. Use when delegating long-running work the user wants to watch or steer, work that needs its own worktree, or the same task on several models for comparison.
---

# Delegating to agents in Tern blocks

The `agents` skill starts omp in its own Tern agent block and tracks it: run `skill://agents/bin/agent`
(below: `agent`). Read `skill://agents` for the full command table.

## Agent blocks or `task` subagents?

| Use agent blocks when | Use `task` subagents when |
| --- | --- |
| The work is long-running and the user wants to watch or steer it | The work is internal and returns a structured result to you |
| Each task needs its own worktree/branch | Tasks share your checkout and finish in minutes |
| The user wants other models, or to compare models | Your configured task agents fit |
| The user asked for tabs/panes/agents | Nobody needs to see the transcript |

Each one is a full interactive omp session with its own context and cost. Start only as many as the task
needs; say how many you are starting and on which models.

## Recipe

1. Start: `agent new --worktree --title T PROMPT` per independent task, or
   `agent new --models a,b --title T PROMPT` to compare models. Prompts must be self-contained: the
   agent does not see your conversation. Pass long prompts on stdin (`agent new … - <<'EOF'`).
2. Tell the user the ids and where they opened.
3. Wait: loop `agent wait ID… --any --timeout 1800`, handle the one that finished, wait on the rest.
   - exit 0 (idle): `agent last ID`, then `agent diff ID --stat` / `agent diff ID`.
   - exit 2 (waiting for you): tell the user which agent is waiting and why (`agent read ID --last 2`);
     Tern also shows it as a "needs you" card. Never approve its permission prompt or answer its question
     on the user's behalf; `send` refuses there on purpose.
   - exit 3 (failed/interrupted): read the tail, decide with the user whether to `send` a retry.
   - exit 4 (closed): the user closed it or omp ended; `agent read ID` still works.
   - exit 124: still working; report progress or keep waiting.
4. Steer with `agent send ID TEXT` (or `--follow-up` for after the current turn). Stop with
   `agent stop ID`.
5. Review the diffs yourself before reporting. Compare per-model results on correctness, scope and tests.
6. Merge a branch, or `agent pr ID --create`, only when the user asks.
7. Clean up when asked: `agent close ID` (keep the worktree), or
   `agent remove ID --delete-worktree` (refuses uncommitted changes; `--force` only with the user's ok).

## Rules

- Never drive Tern blocks the user opened; `agent` only touches blocks it created.
- Do not `agent focus` unless the user asks: it moves their view.
- Prefer worktrees for anything that edits files in parallel; two agents in one checkout overwrite each
  other. `agent` creates them with `omp worktree add`, which clones ignored files such as `node_modules`
  on copy-on-write filesystems, so a worktree usually builds without a fresh install.
- For a quick side question about your own conversation, use omp's `/btw` instead.
