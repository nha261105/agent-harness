---
name: orca-delegate
description: Delegate the Build of an approved Large OpenSpec change to a worker agent through Orca, then send review fixes back to the same worker. Use at Stop 2 for the line that offers the worker, and after the human approves the plan.
---

**Which worker.** The default is agent `claude`, model `claude-sonnet-5-6`, effort `medium`. The human picks at Stop 2, without editing this file: end Stop 2 with this line, in their language, showing the worker you are about to use:

`Worker: Sonnet 5.6, medium. Say "ok" to use it, or name another, for example "ok opus high".`

- When they name another, use it for this change, and offer it instead of the default in later Stop 2 lines of the same session. Turn a short name into the full id of the newest model of that family (`opus` is `claude-opus-5-6`); keep `medium` when they give no effort. `--agent` takes an Orca agent id such as `claude`, `codex`, or `antigravity`.
- After the ok, write the choice as the first line of the change's `tasks.md`, `Worker: <agent> <model> <effort>`, so it survives `/clear`. Read it there when you start the worker; without that line, use the default.

Start the worker with `orca orchestration worker-start --worktree current --agent <agent> --model <model> --effort <effort> --spec "<spec>" --json`. Keep the terminal handle from the result.

- Write the spec so a worker that never saw the conversation can finish from it: Target (`/opsx:apply <name>`), Change, Constraints, Ownership (the exact files it may create or edit), and Observable acceptance.
- Make the acceptance a command that has already run successfully in this environment.
- Tell the worker to ask the coordinator the moment the plan and reality disagree.
- Wait with `orca orchestration check --wait`, answer the worker's questions, and compare the files `worker_done` lists with the Ownership before accepting.
- Keep the worker until review is done. To send review fixes, start a new dispatch on the same terminal (`worker-start --terminal <handle> --worktree current --spec "<fix tasks>"`). Release it with `orca orchestration worker-release` when no fix is left.

**When Orca is not available.** Orca is the default. Only when `orca` is not installed, Orchestration is off, or `worker-start` fails, tell the human which one and ask whether to build with a Claude Code subagent instead. After their ok, start one subagent with the Agent tool (general-purpose, in this working tree, no worktree isolation, the chosen model) and the same spec, with the coordinator's questions going in its final report instead of `ask`. Send review fixes to the same subagent with SendMessage, and check the files it changed against the Ownership the same way.
