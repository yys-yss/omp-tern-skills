---
name: tern
description: Drive the Tern terminal from omp's bash tool. Open tabs and panes, send keys or text to a block, capture its screen, wait on it, inspect sessions, fork this omp session into a new block. Use when running inside Tern (TERN_PANE is set) and a task needs another visible terminal block, or the user asks about Tern tabs, panes or blocks.
---

# Tern

Tern is a multiplexing terminal; every tab holds blocks (panes) that run programs. The `tern` CLI scripts
the window from inside any pane.

Terms: a Tern **session** is the top level (session → tabs → blocks; `tern new session NAME`). An omp
session is one conversation (a `.jsonl` under `~/.omp/agent/sessions`). A block running omp is an
**agent block**; the `agents` skill calls one such omp-in-a-block an agent.

## Detect

Inside Tern when both `TERN_PANE` (this block's numeric id) and `TERN_PANE_SOCKET` are set. They exist in the
`bash` tool's environment, not in the eval kernel: drive Tern from bash.

Before relying on a flag, check it: `tern --help`, `tern COMMAND --help`, `tern docs search WORD`.
These notes match Tern 1.0.0.

## Commands

| Command | Use |
| --- | --- |
| `tern new tab [SESSION] [--cwd DIR] [--keep-open] [--end-on-success] [--json] -- CMD…` | New tab in the shown session; `--json` prints `{"session","tab","block"}`. |
| `tern split BLOCK right\|down [same launch options]` | Pane beside BLOCK (`"$TERN_PANE"` = beside this one). |
| `tern inspect --json` | Sessions → tabs → blocks (`id, title, cwd, program, args, exited, keep_open, hibernated, focused, live`) and `panes[]` (`pane, cwd, exited, working, quiet_ms, omp_session_file`, …). |
| `tern send BLOCK text TEXT` / `paste TEXT` / `keys COMBO…` | Type text, bracketed-paste (multi-line safe), or keys: `Enter`, `Escape`, `Shift+Tab`, `Ctrl+q`, `Meta+k`. |
| `tern capture BLOCK [--scrollback] [--surfaces]` | Screen text. |
| `tern wait BLOCK --until exit\|prompt\|idle=MS --timeout S` | Exits with the program's status; 124 on timeout. |
| `tern close BLOCK`, `tern focus BLOCK`, `tern rename …`, `tern keep-open BLOCK on\|off` | Block lifecycle. |
| `tern process BLOCK --json`, `tern ls`, `tern whoami`, `tern docs [search WORD]` | Info. |

BLOCK is an id, `@focused`, a title or a program name (`SESSION/BLOCK` to scope).

Launch commands: Tern runs the command after `--` through the user's login shell. Pass a script and plain
arguments; never splice user text (prompts, quotes, `$`) into the command line. Put such text in a file or
have the launched script read it.

A block whose program exits 0 closes unless `--keep-open`; a failing program leaves the block to read.

## Safety

- Only drive blocks you created; keep their ids. Never `send`, `run` or `close` `@focused` or blocks the
  user opened (other omp sessions may be running there).
- Open panes (`split`) only when the user asks; prefer a tab.
- Never run `tern focus`, `tern ctl shot`, `tern restart` or `tern daemon stop` unless asked.
- `tern wait --until idle=MS` treats a silent command as idle, and `--until prompt` was unreliable in
  community testing (Jaleel-VS/jaleel_skills `tern-panes`, Tern 0.9.0). For omp blocks, read the session
  file instead (the `agents` skill does).
- Keys sent to an omp block answer whatever is open: `Enter` or `Ctrl+Q` on a pending tool approval
  approves it. Check the block is not waiting for input before sending.
- Do not use `tern ctl carly lua` / `cx.agents` for agent work: answers share one slot
  (`state.carly.last_tool`) and it is not a supported route.

## omp in Tern

A block running omp is an **agent block**: Tern draws the session as a chat, records it in
`tern inspect --json` (`panes[].omp_session_file`, `working`), raises "needs you" cards and notifications
when omp waits for an approval or an answer, and reopens it (`--restore`/`--resume`) after a daemon
restart. **Copy link to chat** gives a `tern://omp?…` link that resumes the session once its block closed.

## Fork this omp session into a block

The user can type `/fork tab` or `/fork pane` in omp; Tern opens the fork. From the bash tool:

```bash
tern new tab --cwd "$PWD" --json -- omp --fork "$PI_SESSION_FILE"
```

Only the saved transcript is copied (startup flags such as `--model` are not carried) and the fork does not
report back. For tracked forks with status, use `agent fork` from the `agents` skill.
