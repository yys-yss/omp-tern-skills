---
name: session-delegate
description: How an agent hands work to omp sessions in their own Tern agent blocks (session new/wait/last/diff) instead of task subagents. Use when delegating long-running work the user wants to watch or steer, work that needs its own worktree, or the same task on several models for comparison.
---

# Delegating to sessions

The `sessions` skill runs omp sessions in their own Tern agent blocks and tracks them: run
`skill://sessions/bin/session` (below: `session`). Read `skill://sessions` for the full command table.

## Agent-block sessions or `task` subagents?

| Use sessions when | Use `task` subagents when |
| --- | --- |
| The work is long-running and the user wants to watch or steer it | The work is internal and returns a structured result to you |
| Each task needs its own worktree/branch | Tasks share your checkout and finish in minutes |
| The user wants other models, or to compare models | Your configured task agents fit |
| The user asked for tabs/panes/sessions | Nobody needs to see the transcript |

Each one is a full interactive omp session with its own context and cost. Start only as many as the task
needs; say how many you are starting and on which models.

## Recipe

1. Start: `session new --worktree --title T PROMPT` per independent task, or
   `session new --models a,b --title T PROMPT` to compare models. Prompts must be self-contained: the
   session does not see your conversation. Pass long prompts on stdin (`session new … - <<'EOF'`).
2. Tell the user the ids and where they opened.
3. Wait: loop `session wait ID… --any --timeout 1800`, handle the one that finished, wait on the rest.
   - exit 0 (idle): `session last ID`, then `session diff ID --stat` / `session diff ID`.
   - exit 2 (waiting for you): tell the user which session is waiting and why
     (`session read ID --last 2`); Tern also shows it as a "needs you" card. Never approve a session's
     permission prompt or answer its question on the user's behalf; `send` refuses there on purpose.
   - exit 3 (failed/interrupted): read the tail, decide with the user whether to `send` a retry.
   - exit 4 (closed): the user closed it or omp ended; `session read ID` still works.
   - exit 124: still working; report progress or keep waiting.
4. Steer with `session send ID TEXT` (or `--follow-up` for after the current turn). Stop with
   `session stop ID`.
5. Review the diffs yourself before reporting. Compare per-model results on correctness, scope and tests.
6. Merge a branch, or `session pr ID --create`, only when the user asks.
7. Clean up when asked: `session close ID` (keep the worktree), or
   `session remove ID --delete-worktree` (refuses uncommitted changes; `--force` only with the user's ok).

## Rules

- Never drive Tern blocks the user opened; `session` only touches blocks it created.
- Do not `session focus` unless the user asks: it moves their view.
- Prefer worktrees for anything that edits files in parallel; two sessions in one checkout overwrite each
  other. `session` creates them with `omp worktree add`, which clones ignored files such as
  `node_modules` on copy-on-write filesystems, so a worktree usually builds without a fresh install.
- For a quick side question about your own session, use omp's `/btw` instead.
