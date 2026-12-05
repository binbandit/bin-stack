---
name: rex-agents
description: >-
  Start, brief, message, wait on and read back other coding agents (Claude Code,
  Codex, Antigravity's agy) running in panes of your Rex session. Use when
  $REX_BLOCK is set and you want to delegate to another agent, use a model from
  another vendor (GPT through Codex, Gemini through agy), run parallel workers the
  user can watch and steer, or check on or message an agent already running in a
  Rex pane.
---

# Rex agents

Run other agents as interactive programs in Rex panes beside you. The user sees
each one, can type into it and can answer its prompts. You start it, send it
messages, wait for it and read its report. Claude Code, Codex and agy report their
state to Rex themselves (working, done, blocked), so you wait on that state instead
of watching their screens.

`$REX_BLOCK` is your own pane. If it is unset you are not in Rex: use your
harness's own sub-agents. The `rex` skill covers Rex in general (tabs, splits,
capture).

The commands below use placeholders. Write each one with literal values, one `rex`
command per call:

| Placeholder | Value |
| --- | --- |
| `SCRIPTS` | absolute path of this skill's `scripts/` folder |
| `ME` | your pane: `$REX_BLOCK`, or `block_id` from `rex whoami --json` |
| `DIR` | absolute path of the project folder |
| `A`, `B` | block IDs of the agents you started |

## Budget

Every agent you start is a full session that bills its own tokens, and everything
you read back lands in your context. Spend on purpose:

- Start an agent only when it pays: another vendor's model, real parallel work, or a
  long job the user wants to watch. Do a quick lookup yourself or with your harness's
  sub-agent. Ask the user before running more than three at once.
- Use the cheapest model that can do the job (table below), and say "no sub-agents"
  unless the task needs them.
- Brief by reference. Point at files, diffs and paths instead of pasting them.
- Never poll. `wait.lua` blocks silently and prints one line per agent.
- Read the report file, not the screen. Ask for a line budget and read it with
  `head`. Read a screen only to diagnose, with `screen.lua`, which prints just its
  last lines. `rex capture` prints the whole scrollback.
- Send follow-ups on the same work to the same agent: it keeps its context. Start a
  fresh agent for unrelated work, and close agents you are done with.

## Start an agent

Create the report folder once with `mkdir -p /tmp/rex-agents`, then start the agent
with its whole first task on the command line. Rex passes the arguments to the
agent unchanged.

```sh
rex split -b ME --split=right --focus=false --label codex:review -c DIR --json -- codex --no-daemon -m gpt-6.2-sol 'BRIEF'
```

The reply's `block_ids[0]` is the agent's address for every later command. Put a
second agent below the first (`rex split -b A --split=below ...`). For more, open a
tab with `rex window new agents --focus=false -c DIR --json -- ...` and split inside
it. `--focus=false` leaves the user's focus where it is.

| Agent | Command | Cheap / strong |
| --- | --- | --- |
| Claude Code | `claude --model M 'BRIEF'` | `haiku`, `sonnet` / `opus` |
| Codex | `codex --no-daemon -m M -c model_reasoning_effort=E 'BRIEF'` | `gpt-6-luna` / `gpt-6.2-sol` |
| agy (Antigravity) | `agy --effort E -i 'BRIEF'` | `--effort low` / `high`; `--model` picks the model |

- Codex needs `--no-daemon`. Without it Codex runs commands in a shared background
  server outside the pane, where `$REX_BLOCK` is missing.
- Start in a folder the agent already trusts, normally your own project. In a new
  folder it stops at a trust dialog and reports `blocked permission`.

A brief that works:

```text
<The task, one paragraph.> Scope: <files or dirs>; change nothing else. <Constraints.>
No sub-agents. When finished or stuck, write your report to /tmp/rex-agents/<name>.md,
at most 40 lines: outcome first, then evidence (commands and results), files changed,
open questions. Then end your turn.
```

Give each agent its own report name. When several agents edit in parallel, give each
its own files.

## Wait

```sh
rex do SCRIPTS/wait.lua blocks=A,B [all=true] [fresh=true] [timeout=300]
```

It returns when any listed agent stops working (with `all=true`, every one) and
prints `<block> <state> [kind] [- msg]` for each:

| State | Meaning | Next |
| --- | --- | --- |
| `working`, `starting` | busy, or not started yet | wait again |
| `done`, `idle` | the turn finished | read the report |
| `blocked` | needs a person: `kind` is `permission`, `question` or `auth`, `msg` says what | see [Blocked agents](#blocked-agents) |
| `error` | the agent failed | read its screen |
| `gone` | the pane closed | |

- Exit 124 means the timeout passed. That is not a failure: wait again.
- Give your shell tool a longer timeout than `timeout`. In Claude Code, run the wait
  as a background command and keep working; you are notified when it returns.
- After handling one agent, wait again on the others only. A finished agent stays
  `done` and would return at once.
- `fresh=true` ignores the state each agent is in when the wait starts.

## Read the result

```sh
head -n 60 /tmp/rex-agents/<name>.md
```

A report is the agent's claim. Check what matters (run the test, read the diff)
before you pass it on. Without a report, read the end of the agent's screen:

```sh
rex do SCRIPTS/screen.lua block=A lines=30
```

## Follow up

```sh
rex do SCRIPTS/send.lua block=A text='Also cover y.rs and update the same report.'
```

`send.lua` pastes the text (newlines stay in the message), presses Enter, and
returns once the agent is working, so the next `wait.lua` waits for the new turn.
Use it instead of `rex send`: Codex drops an Enter that follows typed text. A busy
agent queues the message. It refuses to type into a blocked agent or into your own
pane. Send long instructions as a file path.

## Blocked agents

`blocked` means a person has to act. Read the screen, then:

- `permission` or `auth` (run a command, trust a folder, review hooks, sign in):
  tell the user which pane is asking and what for; they answer in the pane. Never
  answer these yourself. Then wait with `fresh=true`, which waits past the dialog.
- `question` about the task: answer it when the user's request already decides it,
  with `send.lua ... force=true` for free text or `rex send-key -b A down enter`
  for a picker. Otherwise ask the user.

## Clean up

```sh
rex block close A
```

Close the agents you started once their work is done and checked, and only those.

## Agents you didn't start

`rex block ls` lists panes with their labels, and `rex block call -b ID program_status`
shows which agent runs there (`app`) and its state. Message or close an agent you
didn't start only when the user asks.

## Codex as the parent

Codex's sandbox can't reach the Rex server's socket, so `rex` fails with
`connect: operation not permitted`. bin-stack's `codex/rules/rex.rules` (install with
`scripts/install-codex-rules.sh rex`) lets a command run outside the sandbox without
asking, but only when the whole command is plain `rex ...` with literal words. A
`$VARIABLE`, `~`, pipe, `&&` or `$(...)` makes Codex run it sandboxed, and it fails.
Without the rule, rerun the `rex` command with escalation.
