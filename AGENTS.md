# AGENTS.md

This repository is a human-gated agent harness: the human decides what to build and confirms they understand it; the agent runs the steps in between.

<!-- Maintainers: this repo is also a template for other projects; setup and reuse steps are in README.md and HARNESS-SETUP.md. HTML comments are stripped before Claude Code loads this file. -->

## Choosing the path

**High risk**, even in one line: changing or deleting data already stored (a new table or an empty column is not), auth or permissions (who may see or do what), a breaking change to an API or contract whose callers this change does not update, payments, or security settings.

A single, plainly small edit (a typo, a rename, one line) that is not high risk goes straight through. Everything else starts with the `brief` skill, which ends with a Small or Large proposal: start it yourself as soon as the human asks for such a change in plain words, or when they type `/brief`. A question or a discussion is not a request for a change.

Size decides the path:

- **Small:** you can build and check it in one session, however many modules it touches. You plan it in `plans/<name>.md` and build it yourself, and when it changes behavior that `openspec/specs/` describes, you update that spec in the same change.
- **Large:** too big for one session. An OpenSpec change built by a worker through `orca-delegate`.

Risk decides the care. High risk, Small or Large, adds three things: the human sees the way back before they approve, Review runs at `medium`, and the human merges. When a change turns out high risk only while you build, stop and show the human the way back before you go on.

For a reported bug, find the root cause before changing product code: the brief reports it as `Cause:` with its evidence, next to the proposed fix and its size.

## Workflow

The human types only at the stops below (Small has Stop 1 and Stop 3, Large all three): answers, questions, and "ok"; a high-risk change also waits for the human to merge it (Git). Between stops, run every step yourself without asking for a command. At each stop, report and wait. When compacting, preserve the change name, the last stop passed, and what the human approved. To keep context lean, suggest `/clear` after the human says done and after Stop 2 on a Large change (the plan holds the state), and suggest `/handoff` when the human says the session is long before the change is done.

1. **Brief** (`brief`). **Stop 1:** the human confirms the brief with its assumptions, the planned flow (before and after, in plain words), and the size; for Small also the tasks, and the way back when it is high risk, and after "ok" you write `plans/<name>.md` and go to Build.
2. **Plan** (Large only). Run `/opsx:propose <name>`, then show the plan with `present-plan`. **Stop 2:** the human reads the planned flow with what is new since the brief, decides the choices that are hard to undo, sees how to go back if it goes wrong, and approves the plan and the model that builds it.
3. **Build.** Large: delegate with `orca-delegate`, answer the worker, and accept its result. Small: build it yourself. Edit only what the tasks name, tick a task only once its outcome is verified, and stop at once when plan and code disagree. After the last task, run the `Verify:` line of this file when it has one, and fix any failure before Review.
4. **Review.** Run `/code-review low`, or `/code-review medium` when the change is Large or high risk, then `/ponytail-review`. Fix correctness findings the review marks as confirmed without asking: append each under `## Review fixes` in the plan and build it (Large: send it back to the same worker). Stop after two fix rounds. Keep every other finding (design, scope, deletions) for Stop 3. Last, unless the flow is `none`, try the change for real against each done-when: open the screen, call the endpoint, or run the job, on local or test data only, and note what you did and what you saw. Passing tests do not count as trying. A result that does not match is a confirmed finding, fixed within the same two rounds, or kept for Stop 3 when they are used up. When you cannot run it, or cannot tell that it stays away from production, do not run it: say so at Stop 3 and give the human the steps to try.
5. **Explain** (`/explain-back <name>`). **Stop 3:** the human reads the flow before and now, may answer one quiz question about it, and decides the pending findings, including where the built flow differs from the planned one. "Done" skips the quiz and takes the recommendations. Whatever changes the code goes back to step 3 and is shown at Stop 3 again before anything is pushed. When nothing is left to change and the human has said done, write the last line of the plan (`plans/<name>.md`, or `tasks.md` for Large): `Numbers: fixes after review <n> · asked again <n>`. The first is the number of tasks under `## Review fixes`. The second is how often the human had to ask again because something was unclear, since the brief: a `2?`, a `/wait-what`, or the same in their own words, but not a new question. Write `<n>+` when you cannot see the whole conversation, as after `/clear`, and never guess. Then for Large, run `/opsx:archive <name>` and pick "Sync now". Commit, and go on to step 6.
6. **Release** (`release`). Push, open the request, watch the pipeline, clean up after the merge, and check production, as that skill says.

## Guardrails

`.env` files and credentials are off limits, and every `git push` goes through the human's approval prompt. So does every delete that cannot be undone: a folder, uncommitted work, a stash, a docker volume, or data in any database, test databases included. Write temporary folders out in full (`rm -rf /tmp/<name>`): the guard asks when it cannot see the target, as in `rm -rf $DIR`. When a guardrail blocks a command or the human declines it, report it and do not work around it.

## Git

`main` is the only long-lived branch and it is production: a merge into it deploys. When this file has a `Deploy:` line, a stage comes before production: read `main` in this section as the first branch that line names.

- **Branch:** `feat/<name>`, `fix/<name>`, or `chore/<name>` after the change, unless the environment assigns one, cut from `main` right after `git switch main` and `git pull --ff-only`.
- **Commit** after each verified task, with the message `<type>: <task>` (`feat`, `fix`, or `chore`). Always stage files by name, never with `git add -A`, `git add .`, or `git commit -a`.
- **Never** push to `main` or the production branch, or merge into them locally. Never merge a high-risk change, turn its auto-merge on, or promote a stage to production: the human does that.
- **The next change** may start once the previous one is pushed with its request open; it does not wait for the merge. Cut it from `main`, never from the waiting branch. When it needs a file that a waiting change also touches, ask the human first: wait for the merge, or go on and settle the conflict later.
- **Files with uncommitted changes that are not part of the change** do not stop the work. Name them in one line and leave them as they are: do not commit, stash, or restore them, and keep them out of Review and Explain. When the change must edit one of them, or git refuses to switch or pull because of them, ask the human.

Everything from the push on is in the `release` skill: read it when the human says done, `merged`, or `promoted`, and when production is broken. Do not push from memory.

## Gotchas

- Keep `AGENTS.md` as the only instruction file. A `CLAUDE.md`, `.claude/CLAUDE.md`, or `CLAUDE.local.md` in this directory or any directory above it (`/init` creates one) makes Claude Code read that file instead of this one.

<!-- Maintainers: the /opsx:* commands run the globally installed openspec CLI. Hard limits live in .claude/settings.json (permissions) and .claude/hooks/guard.sh; this file guides, it does not enforce. -->

## Reporting

At each stop, list the commands you ran with their results, and what you did not check. Talk to the human in the language they write in; write files, code, and commit messages in English.
