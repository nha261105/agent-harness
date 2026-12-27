# AGENTS.md

This repository is a human-gated agent harness: the human decides what to build and confirms they understand it; the agent runs the steps in between.

<!-- Maintainers: this repo is also a template for other projects; setup and reuse steps are in README.md and HARNESS-SETUP.md. HTML comments are stripped before Claude Code loads this file. -->

## Choosing the path

**High risk**, even in one line: changing or deleting data already stored (a new table or an empty column is not), auth or permissions (who may see or do what), a breaking change to an API or contract whose callers this change does not update, payments, or security settings.

A single, plainly small edit (a typo, a rename, one line) that is not high risk goes straight through. Everything else starts with the `brief` skill, which ends with a Small or Large proposal: start it yourself as soon as the human asks for such a change in plain words, or when they type `/brief`. A question or a discussion is not a request for a change. Small: not high risk, and you can build and check it in one session, however many modules it touches; you plan it in `plans/<name>.md` and build it yourself, and when it changes behavior that `openspec/specs/` describes, you update that spec in the same change. Large: high risk, or too big for one session; an OpenSpec change built by a worker through `orca-delegate`.

For a reported bug, find the root cause before changing product code: the brief reports it as `Cause:` with its evidence, next to the proposed fix and its size.

## Workflow

The human types only at the stops below (Small has Stop 1 and Stop 3, Large all three): answers, questions, and "ok"; a high-risk change also waits for the human to merge it (Git). Between stops, run every step yourself without asking for a command. At each stop, report and wait. When compacting, preserve the change name, the last stop passed, and what the human approved. To keep context lean, suggest `/clear` after the human says done and after Stop 2 on a Large change (the plan holds the state), and suggest `/handoff` when the human says the session is long before the change is done.

1. **Brief** (`brief`). **Stop 1:** the human confirms the brief with its assumptions, the planned flow (before and after, in plain words), and the size; for Small also the tasks, and after "ok" you write `plans/<name>.md` and go to Build.
2. **Plan** (Large only). Run `/opsx:propose <name>`, then show the plan with `present-plan`. **Stop 2:** the human reads the planned flow with what is new since the brief, decides the choices that are hard to undo, sees how to go back if it goes wrong, and approves the plan and the model that builds it.
3. **Build.** Large: delegate with `orca-delegate`, answer the worker, and accept its result. Small: build it yourself. Edit only what the tasks name, tick a task only once its outcome is verified, and stop at once when plan and code disagree. After the last task, run the `Verify:` line of this file when it has one, and fix any failure before Review.
4. **Review.** Run `/code-review low` (Small) or `/code-review medium` (Large), then `/ponytail-review`. Fix correctness findings the review marks as confirmed without asking: append each under `## Review fixes` in the plan and build it (Large: send it back to the same worker). Stop after two fix rounds. Keep every other finding (design, scope, deletions) for Stop 3. Last, unless the flow is `none`, try the change for real against each done-when: open the screen, call the endpoint, or run the job, on local or test data only, and note what you did and what you saw. Passing tests do not count as trying. A result that does not match is a confirmed finding, fixed within the same two rounds, or kept for Stop 3 when they are used up. When you cannot run it, or cannot tell that it stays away from production, do not run it: say so at Stop 3 and give the human the steps to try.
5. **Explain** (`/explain-back <name>`). **Stop 3:** the human reads the flow before and now, may answer one quiz question about it, and decides the pending findings, including where the built flow differs from the planned one. "Done" skips the quiz and takes the recommendations. Whatever changes the code goes back to step 3 and is shown at Stop 3 again before anything is pushed. When nothing is left to change and the human has said done: Large, run `/opsx:archive <name>` and pick "Sync now"; Small, report it done.

## Guardrails

`.env` files and credentials are off limits, and every `git push` goes through the human's approval prompt. So does every delete that cannot be undone: a folder, uncommitted work, a stash, a docker volume, or data in any database, test databases included. Write temporary folders out in full (`rm -rf /tmp/<name>`): the guard asks when it cannot see the target, as in `rm -rf $DIR`. When a guardrail blocks a command or the human declines it, report it and do not work around it.

## Git

Unless this file has a `Deploy:` line (below), `main` is the only long-lived branch and it is production: its pipeline runs the verify jobs and deploys when they pass. Name the branch `feat/<name>`, `fix/<name>`, or `chore/<name>` after the change, unless the environment assigns one, and cut it from `main` right after `git switch main` and `git pull --ff-only`. Commit after each verified task, with the message `<type>: <task>` (`feat`, `fix`, or `chore`). When the human says done, archive a Large change first and commit it, then push the branch and open a merge request (GitLab) or pull request (GitHub) into `main` with auto-merge on, so it merges and deploys once the pipeline passes; a high-risk change goes without auto-merge, as the next paragraph says. Watch the pipeline (`gh pr checks --watch` or `glab ci status --live`) and report the result; when it fails, fix it on the same branch. Without a pipeline, open it without auto-merge and wait for the human to merge; without a remote, commit and report. After it merges, run `git switch main` and `git pull --ff-only`, and delete the local branch with `git branch -D` (a squash merge leaves it looking unmerged).

The human merges a high-risk change ("Choosing the path"), also when the risk only showed while building: open its merge request or pull request without auto-merge, and never merge it or turn auto-merge on yourself. When its pipeline is green, or it has none, tell the human in a few lines, then wait: the link, what will change on production, how to go back if it goes wrong (from the plan's rollback), and what stored data to back up before merging, or that there is none. Say so plainly when a revert would not bring the data back. When the human says it is merged, go on with the cleanup above and the production check below.

When the merge deploys, wait for the deploy on `main` to finish and check production before you report the change done: request the address, or open the page in Orca's or the app's own browser, and look for what the change should show. Take the address from a `Production:` line in this file, else from the deploy config, else ask the human. Only look: never submit, save, or delete anything on production. When the page needs a login, do not log in: give the human one or two steps to check it, or use Claude in Chrome when they allow it for this one check. When something is broken, tell the human at once and propose the rollback below. Report what you checked, what you saw, and what is left for the human to check.

A project that deploys to a stage before production says so in one line: `Deploy: <branch> → <stage and its address> → production (<how the human promotes>)`. Then read `main` in this section as `<branch>`: cut from it, open requests into it, and never push to it or to the production branch. The merge deploys to the stage only, so check the stage as you would production, then report what you saw and how to promote, and call the change "on <stage>, waiting for promotion", not done. Never promote it yourself: no release request merged, no promote job run. When the human says it is promoted, check production. The high-risk rule holds for the merge into `<branch>` too, because a stage can share its database with production: say so when it does. For a fix that production cannot wait for, ask the human which branch to cut it from, unless the project's docs say.

The next change may start once the previous one is pushed with its merge request or pull request open; it does not wait for the merge. Cut it from `main` like any other, never from the waiting branch. When it needs a file that a waiting change also touches, ask the human first: wait for the merge, or go on and settle the conflict later. A change that is still being built is finished or set aside first, except for a `fix/` for broken production. When a waiting change needs a fix, commit what you have, fix it on its own branch, and come back. When it merges while you are on another branch, delete only its local branch. Before you push, merge `origin/main` into your branch if it has moved, and check the change again.

Files with uncommitted changes that are not part of the change do not stop the work. Name them in one line and leave them as they are: do not commit, stash, or restore them, and keep them out of Review and Explain. Always stage files by name, never with `git add -A`, `git add .`, or `git commit -a`. When the change must edit one of them, or git refuses to switch or pull because of them, ask the human.

Roll back a bad deploy with `git revert` of its merge commit on a `fix/` branch, through a merge request or pull request like any change. Never push to `main` or merge into it locally.

## Gotchas

- Keep `AGENTS.md` as the only instruction file. A `CLAUDE.md`, `.claude/CLAUDE.md`, or `CLAUDE.local.md` in this directory or any directory above it (`/init` creates one) makes Claude Code read that file instead of this one.

<!-- Maintainers: the /opsx:* commands run the globally installed openspec CLI. Hard limits live in .claude/settings.json (permissions) and .claude/hooks/guard.sh; this file guides, it does not enforce. -->

## Reporting

At each stop, list the commands you ran with their results, and what you did not check. Talk to the human in the language they write in; write files, code, and commit messages in English.
