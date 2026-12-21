---
name: thread-delegate
description: How an agent hands work to visible omp threads in Tern (thread new/fanout/wait/last/diff) instead of task subagents. Use when delegating long-running work the user wants to watch or steer, work that needs its own git worktree, or the same task on several models for comparison.
---

# Delegating to threads

A thread is an omp session in its own Tern agent block, tracked by the `threads` skill: run
`skill://threads/bin/thread` (below: `thread`). Read `skill://threads` for the full command table.

## Threads or `task` subagents?

| Use threads when | Use `task` subagents when |
| --- | --- |
| The work is long-running and the user wants to watch or steer it | The work is internal and returns a structured result to you |
| Each task needs its own worktree/branch | Tasks share your checkout and finish in minutes |
| The user wants other models, or to compare models | Your configured task agents fit |
| The user asked for threads/tabs | Nobody needs to see the transcript |

Each thread is a full interactive omp session with its own context and cost. Start only as many as the
task needs; say how many you are starting and on which models.

## Recipe

1. Start: `thread new --worktree --title T PROMPT` per independent task, or
   `thread fanout --models a,b --title T PROMPT` to compare models. Prompts must be self-contained: the
   thread does not see your conversation. Pass long prompts on stdin (`thread new … - <<'EOF'`).
2. Tell the user the ids and where they opened.
3. Wait: loop `thread wait ID… --any --timeout 1800`, handle the one that finished, wait on the rest.
   - exit 0 (idle): `thread last ID`, then `thread diff ID --stat` / `thread diff ID`.
   - exit 2 (needs input): tell the user which thread is waiting and why (`thread read ID --last 2`); Tern
     also shows it as a "needs you" card. Never approve a thread's permission prompt or answer its
     question on the user's behalf; `send` refuses there on purpose.
   - exit 3 (failed/interrupted): read the tail, decide with the user whether to `send` a retry.
   - exit 4 (closed): the user closed it or omp ended; `thread read ID` still works.
   - exit 124: still working; report progress or keep waiting.
4. Steer with `thread send ID TEXT` (or `--queue` for after the current turn). Stop with `thread stop ID`.
5. Review the diffs yourself before reporting. Compare fan-out results on correctness, scope and tests.
6. Merge a branch, or `thread pr ID --create`, only when the user asks.
7. Clean up when asked: `thread settle ID` (keep the worktree), or
   `thread archive ID --delete-worktree` (refuses uncommitted changes; `--force` only with the user's ok).

## Rules

- Never drive Tern blocks the user opened; `thread` only touches blocks it created.
- Do not `thread focus` unless the user asks: it moves their view.
- Prefer worktrees for anything that edits files in parallel; two threads in one checkout overwrite each
  other. `thread` creates them with `omp worktree add`, which clones ignored files such as `node_modules`
  on copy-on-write filesystems, so a worktree usually builds without a fresh install.
- For a quick side question about your own session, use omp's `/btw`, not a thread.
